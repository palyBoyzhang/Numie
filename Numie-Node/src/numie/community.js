import {createHash} from 'node:crypto';
import {lockActiveUser} from './auth.js';
import {createNotificationPreferences} from './notification-preferences.js';
const parse=v=>typeof v==='string'?JSON.parse(v):v;
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
const text=(v,key,max,optional=false)=>{if(optional&&(v==null||v===''))return '';if(typeof v!=='string'||!v.trim()||v.length>max)fail(422,'Enter a valid '+key);return v.trim();};
export function localInstant(value,timeZone){
 if(typeof value!=='string'||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(value))fail(422,'Enter date and time as YYYY-MM-DD HH:mm');
 let formatter;try{formatter=new Intl.DateTimeFormat('en-CA',{timeZone,year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit',second:'2-digit',hourCycle:'h23'});}catch{fail(422,'Choose a valid time zone');}
 const desired=Date.parse(value+'Z');if(!Number.isFinite(desired))fail(422,'Invalid date');let instant=desired;
 const parts=ms=>Object.fromEntries(formatter.formatToParts(new Date(ms)).map(p=>[p.type,p.value]));
 for(let i=0;i<4;i++){const p=parts(instant),shown=Date.parse(`${p.year}-${p.month}-${p.day}T${p.hour}:${p.minute}:${p.second}Z`);const delta=desired-shown;if(!delta)break;instant+=delta;}
 const p=parts(instant);if(`${p.year}-${p.month}-${p.day}T${p.hour}:${p.minute}`!==value)fail(422,'This local time does not exist. Choose another time');return new Date(instant).toISOString();
}
export function eventDetails(data,previous={}){
 if(data.localStart!==undefined||data.localEnd!==undefined){data={...data,startAt:localInstant(data.localStart,data.timeZone||previous.timeZone||'America/New_York'),endAt:localInstant(data.localEnd,data.timeZone||previous.timeZone||'America/New_York')};}
 const value={...previous,priceCoins:0};
 if(data.priceCoins!==undefined&&data.priceCoins!==0)fail(422,'Attendance does not use coins.');
 if(data.startAt!==undefined||data.endAt!==undefined){
  const start=new Date(data.startAt??previous.startAt),end=new Date(data.endAt??previous.endAt);
  if(!Number.isFinite(start.getTime())||!Number.isFinite(end.getTime())||end<=start)fail(422,'Choose valid start and end times');
  const timeZone=data.timeZone||previous.timeZone||'America/New_York';try{new Intl.DateTimeFormat('en-US',{timeZone}).format(start);}catch{fail(422,'Choose a valid time zone');}
  value.startAt=start.toISOString();value.endAt=end.toISOString();value.timeZone=timeZone;
 }
 if(data.status!==undefined){if(!['published','cancelled'].includes(data.status))fail(422,'Invalid event status');value.status=data.status;}
 return value;
}
export function createCommunity(db){
 const details=async(type,id)=>parse((await db.prepare('SELECT detail_json FROM entity_details WHERE entity_type=? AND entity_id=?').get(type,id))?.detail_json||'{}');
 const saveDetails=async(type,id,value)=>db.prepare('INSERT INTO entity_details(entity_type,entity_id,detail_json) VALUES(?,?,?) ON CONFLICT(entity_type,entity_id) DO UPDATE SET detail_json=excluded.detail_json').run(type,id,JSON.stringify(value));
 const notify=createNotificationPreferences(db).notify;
 const groupNotice=async(groupId,actor,type,title,body,route,params)=>{for(const m of await db.prepare('SELECT user_id FROM group_members WHERE group_id=? AND user_id<>?').all(groupId,actor))await notify(m.user_id,type,title,body,route,params);};
 const enrich=async(type,rows)=>{const extras=await db.prepare('SELECT entity_id,detail_json FROM entity_details WHERE entity_type=?').all(type),map=new Map(extras.map(r=>[Number(r.entity_id),parse(r.detail_json)]));return rows.map(row=>({...row,...map.get(Number(row.id))}));};
 return {details,saveDetails,notify,groupNotice,enrich,async handle({path,method,user,input,reply,snapshot}){
  if(path==='/api/v1/notifications'&&method==='GET'){
   await createNotificationPreferences(db).remind(user.id);
   const items=(await db.prepare('SELECT * FROM notifications WHERE user_id=? ORDER BY id DESC LIMIT 100').all(user.id)).map(n=>({id:n.id,type:n.type,title:n.title,body:n.body,route:n.route,params:parse(n.params_json),readAt:n.read_at,createdAt:n.created_at}));const unread=Number((await db.prepare('SELECT COUNT(*) AS n FROM notifications WHERE user_id=? AND read_at IS NULL').get(user.id)).n);reply(200,{notifications:items,unread});return true;
  }
  const notification=/^\/api\/v1\/notifications\/(\d+)\/read$/.exec(path);
  if((notification||path==='/api/v1/notifications/read-all')&&method==='PATCH'){
   if(notification&&!await db.prepare('SELECT id FROM notifications WHERE id=? AND user_id=?').get(Number(notification[1]),user.id))fail(404,'Notification not found');
   await db.prepare('UPDATE notifications SET read_at=? WHERE user_id=? AND read_at IS NULL'+(notification?' AND id=?':'')).run(new Date().toISOString(),user.id,...(notification?[Number(notification[1])]:[]));reply(200,{ok:true,unread:Number((await db.prepare('SELECT COUNT(*) AS n FROM notifications WHERE user_id=? AND read_at IS NULL').get(user.id)).n)});return true;
  }
  const match=/^\/api\/v1\/(groups|events)(?:\/(\d+))?$/.exec(path);
  if(!match||!['POST','PATCH'].includes(method))return false;
  const type=match[1],id=Number(match[2]),isGroup=type==='groups';if((method==='PATCH'&&!id)||(method==='POST'&&id))return false;
  const data=await input();let resultId,duplicate=false;
  const fee=20,entityType=isGroup?'group':'event';
  // Price is fixed by the server; clients explicitly consent before content creation.
  if(!id&&(data.acceptedFeeCoins!==fee||typeof data.requestId!=='string'||!/^[-a-zA-Z0-9_]{16,80}$/.test(data.requestId)))fail(422,'Confirm the 20-coin fee before continuing.');
  const canonical=value=>Array.isArray(value)?value.map(canonical):value&&typeof value==='object'?Object.fromEntries(Object.keys(value).sort().map(k=>[k,canonical(value[k])])):value;
  const requestHash=createHash('sha256').update(JSON.stringify(canonical({type:entityType,...data}))).digest('hex');
  if(data.coverURL){const match=/^\/media\/covers\/([a-f0-9-]{36})\.webp$/.exec(data.coverURL);if(!match||!await db.prepare('SELECT id FROM media_files WHERE id=? AND user_id=?').get(match[1],user.id))fail(422,'Choose your own uploaded cover');}
  await db.withTransaction(async()=>{
   await lockActiveUser(db,user.id);
   if(!id){
    const prior=await db.prepare('SELECT * FROM coin_content_orders WHERE user_id=? AND request_id=?').get(user.id,data.requestId);
    if(prior){if(prior.entity_type!==entityType||prior.request_hash!==requestHash)fail(409,'This payment request was already used. Reopen the confirmation to submit your changes.');resultId=Number(prior.entity_id);duplicate=true;return;}
   }
   if(id&&isGroup&&(await details('group',id)).dissolvedAt)fail(409,'This group has been dissolved.');
   const previous=id?await db.lockRow(type,id):null;if(id&&!previous)fail(404,'Not found');if(previous&&Number(previous[isGroup?'owner_id':'host_id'])!==Number(user.id))fail(403,'Only the owner can edit this');
   const merged={...previous,...data},cover=merged.cover??(isGroup?2:3);if(!Number.isInteger(cover)||cover<1||cover>15)fail(422,'Choose a valid cover');
   if(isGroup){
    const name=text(merged.name,'name',120),city=text(merged.city,'city',120),description=text(merged.description,'description',3000);
    const extra={...(id?await details('group',id):{}),...(data.coverURL!==undefined?{coverURL:data.coverURL}:{})};
    if(data.topics!==undefined){if(!Array.isArray(data.topics)||data.topics.length>10)fail(422,'Choose up to 10 topics');extra.topics=data.topics.map(v=>text(v,'topic',80));}if(data.rules!==undefined)extra.rules=text(data.rules,'rules',3000,true);
    if(id)await db.prepare('UPDATE groups SET name=?,city=?,description=?,cover=? WHERE id=?').run(name,city,description,cover,id);
    else{const r=await db.prepare('INSERT INTO groups(owner_id,name,city,description,cover) VALUES(?,?,?,?,?)').run(user.id,name,city,description,cover);resultId=Number(r.lastInsertRowid);await db.prepare("INSERT INTO group_members(group_id,user_id,role) VALUES(?,?,'owner')").run(resultId,user.id);}
    resultId ||= id;await saveDetails('group',resultId,extra);
   }else{
    const groupId=Number(data.groupId??previous?.group_id),group=await db.prepare('SELECT * FROM groups WHERE id=?').get(groupId);
    if(!group||Number(group.owner_id)!==Number(user.id))fail(403,'Only the group owner can publish events');
    if(await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='group' AND entity_id=? AND status='disabled'").get(groupId))fail(403,'This group is unavailable');
    const extra=eventDetails(data,id?await details('event',id):{}),capacity=merged.capacity??100;
    if(!Number.isInteger(capacity)||capacity<1||capacity>10000)fail(422,'Invalid capacity');
    if(id){const occupied=Number((await db.prepare('SELECT COALESCE(SUM(guests+1),0) AS n FROM registrations WHERE event_id=?').get(id)).n);if(capacity<occupied)fail(409,'Capacity cannot be lower than existing bookings');}
    let date=merged.date,time=merged.time;
    if(extra.startAt){const d=new Date(extra.startAt);date=new Intl.DateTimeFormat('en-US',{dateStyle:'full',timeZone:extra.timeZone}).format(d);time=new Intl.DateTimeFormat('en-US',{timeStyle:'short',timeZone:extra.timeZone}).format(d);}
    const values=[groupId,text(merged.title,'title',120),text(date,'date',80),text(time,'time',100),text(merged.location,'location',250),text(merged.description,'description',10000),text(merged.category||'Social Activities','category',100),capacity,cover];
    if(id)await db.prepare('UPDATE events SET group_id=?,title=?,date=?,time=?,location=?,description=?,category=?,capacity=?,cover=? WHERE id=?').run(...values,id);
    else{const r=await db.prepare('INSERT INTO events(group_id,title,date,time,location,description,category,capacity,cover,host_id) VALUES(?,?,?,?,?,?,?,?,?,?)').run(...values,user.id);resultId=Number(r.lastInsertRowid);}
    resultId ||= id;await saveDetails('event',resultId,{status:'published',...extra,...(data.coverURL!==undefined?{coverURL:data.coverURL}:{})});
    const title=data.status==='cancelled'?'Event cancelled':id?'Event updated':'New event';
    const recipients=new Set((await db.prepare('SELECT user_id FROM group_members WHERE group_id=? UNION SELECT user_id FROM registrations WHERE event_id=? UNION SELECT user_id FROM event_waitlist WHERE event_id=?').all(groupId,resultId,resultId)).map(r=>Number(r.user_id)));recipients.delete(Number(user.id));
    for(const recipient of recipients)await notify(recipient,data.status==='cancelled'?'event_cancelled':id?'event_updated':'event_published',title,values[1], 'event',{id:resultId});
    if(data.status==='cancelled')await db.prepare('DELETE FROM event_waitlist WHERE event_id=?').run(resultId);
   }
   if(!id){
    const balance=Number((await db.prepare('SELECT COALESCE(SUM(delta),0) AS n FROM wallet_ledger WHERE user_id=?').get(user.id)).n);
    if(balance<fee)fail(409,'Not enough coins. Add coins to continue. Your details are kept here.');
    const at=new Date().toISOString();
    await db.prepare('INSERT INTO coin_content_orders(user_id,request_id,entity_type,entity_id,request_hash,coins,created_at) VALUES(?,?,?,?,?,?,?)').run(user.id,data.requestId,entityType,resultId,requestHash,fee,at);
    await db.prepare('INSERT INTO wallet_ledger(user_id,event_key,delta,reason,created_at) VALUES(?,?,?,?,?)').run(user.id,`content:${user.id}:${data.requestId}`,-fee,`${isGroup?'group_creation':'event_publication'}:${resultId}`,at);
   }
  });
  reply(method==='POST'?201:200,{id:resultId,duplicate,...await snapshot(user)});return true;
 }};
}
