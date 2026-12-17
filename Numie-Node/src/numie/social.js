import {blockedEventIDs} from './event-blocks.js';
import {profileEligibility} from './eligibility.js';
import {lockActiveUser} from './auth.js';
import {ServiceError} from './apple.js';
const fail=(status,message)=>{throw new ServiceError(status,message);};
const json=value=>typeof value==='string'?JSON.parse(value):value;
export function createSocial(db,notify=async()=>{},{policy}={}){
 async function withCoverURLs(type,rows){
  if(!rows.length)return rows;
  const details=await db.prepare('SELECT entity_id,detail_json FROM entity_details WHERE entity_type=? AND entity_id IN ('+rows.map(()=>'?').join(',')+')').all(type,...rows.map(r=>r.id));
  const covers=new Map(details.map(r=>[Number(r.entity_id),json(r.detail_json)?.coverURL||'']));
  return rows.map(row=>({...row,coverURL:covers.get(Number(row.id))||''}));
 }
 async function blocked(a,b){return Boolean(await db.prepare('SELECT user_id FROM blocks WHERE (user_id=? AND blocked_id=?) OR (user_id=? AND blocked_id=?)').get(a,b,b,a));}
 async function connected(a,b){return Boolean(await db.prepare("SELECT sender_id FROM friend_requests WHERE status='accepted' AND ((sender_id=? AND recipient_id=?) OR (sender_id=? AND recipient_id=?))").get(a,b,b,a));}
 async function people(userId,relationsOnly=false){
  const users=await db.prepare(`SELECT id,profile_json,settings_json FROM users WHERE id<>? AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=users.id AND m.status IN ('banned','deleted')) AND NOT EXISTS(SELECT 1 FROM blocks WHERE (user_id=? AND blocked_id=users.id) OR (user_id=users.id AND blocked_id=?)) ${relationsOnly?"AND EXISTS(SELECT 1 FROM friend_requests f WHERE (f.sender_id=users.id AND f.recipient_id=?) OR (f.recipient_id=users.id AND f.sender_id=?))":""} ORDER BY id DESC LIMIT ${relationsOnly?500:100}`).all(userId,userId,userId,...(relationsOnly?[userId,userId]:[]));
  const requests=await db.prepare('SELECT * FROM friend_requests WHERE sender_id=? OR recipient_id=?').all(userId,userId);
  return users.filter(u=>profileEligibility(u.profile_json).ready&&(relationsOnly||!json(u.settings_json)?.privateProfile)).map(u=>{
   const profile=json(u.profile_json);const relation=requests.find(r=>(r.sender_id===u.id||r.recipient_id===u.id)&&r.status==='accepted')||requests.find(r=>r.sender_id===u.id||r.recipient_id===u.id);
   return {id:u.id,name:profile.name,avatar:profile.avatar,avatarPreset:profile.avatarPreset,city:profile.city,bio:profile.bio,interests:json(u.settings_json)?.showInterestsOnProfile===false?[]:profile.interests||[],looking:profile.looking||[],lifeStages:profile.lifeStages||[],allowFriendRequests:json(u.settings_json)?.allowFriendRequests!==false,relationship:relation?.status==='accepted'?'friends':relation?.sender_id===userId?'sent':relation?'received':'none'};
  });
 }
 async function inbox(userId){
 const rows=await db.prepare(`SELECT m.*,u.profile_json,EXISTS(SELECT 1 FROM conversation_archives a WHERE a.user_id=? AND a.person_id=u.id) AS archived,(SELECT COUNT(*) FROM messages unread WHERE unread.sender_id=u.id AND unread.recipient_id=? AND unread.read_at IS NULL) AS unread_count FROM messages m JOIN users u ON u.id=CASE WHEN m.sender_id=? THEN m.recipient_id ELSE m.sender_id END WHERE (m.sender_id=? OR m.recipient_id=?) AND NOT EXISTS(SELECT 1 FROM messages newer WHERE newer.id>m.id AND ((newer.sender_id=m.sender_id AND newer.recipient_id=m.recipient_id) OR (newer.sender_id=m.recipient_id AND newer.recipient_id=m.sender_id))) AND NOT EXISTS(SELECT 1 FROM blocks b WHERE (b.user_id=? AND b.blocked_id=u.id) OR (b.user_id=u.id AND b.blocked_id=?)) AND NOT EXISTS(SELECT 1 FROM moderation_states s WHERE s.entity_type='user' AND s.entity_id=u.id AND s.status IN ('banned','deleted')) ORDER BY m.id DESC LIMIT 500`).all(userId,userId,userId,userId,userId,userId,userId);
 return rows.map(m=>({id:m.sender_id===userId?m.recipient_id:m.sender_id,name:json(m.profile_json).name,avatar:json(m.profile_json).avatar,avatarPreset:json(m.profile_json).avatarPreset,text:m.text,createdAt:m.created_at,unread:Number(m.unread_count)>0,unreadCount:Number(m.unread_count),archived:Boolean(m.archived)}));
 }
 return {people,inbox,async handle({path,method,user,input,reply,url}){
  if(['/api/v1/me/blocked-users','/api/v1/me/blocked-live'].includes(path)&&method==='GET'){
   const before=url.searchParams.get('before');if(before&&(!/^[1-9]\d{0,15}$/.test(before)||!Number.isSafeInteger(Number(before))))fail(422,'Invalid blocked user cursor');
   const hostsOnly=path.endsWith('/blocked-live');
   const rows=await db.prepare('SELECT u.id,u.profile_json FROM blocks b JOIN users u ON u.id=b.blocked_id WHERE b.user_id=?'+(hostsOnly?' AND EXISTS(SELECT 1 FROM live_rooms l WHERE l.host_id=u.id)':'')+(before?' AND u.id<?':'')+' ORDER BY u.id DESC LIMIT 51').all(user.id,...(before?[Number(before)]:[]));
   const selected=rows.slice(0,50),people=selected.map(row=>{const p=json(row.profile_json)||{};return {id:Number(row.id),name:p.name||'',avatar:p.avatar||'',avatarPreset:p.avatarPreset||0,city:p.city||''};});
   reply(200,{people,hasMore:rows.length>50,nextCursor:rows.length>50?String(selected.at(-1).id):null});return true;
  }
  if(path==='/api/v1/people/connections'&&method==='GET'){reply(200,{connections:await people(user.id,true)});return true;}
  if(path==='/api/v1/people/discover'&&method==='GET'){
   const scope=url.searchParams.get('scope')||'nearby',age=url.searchParams.get('age')||'any',groupId=url.searchParams.get('groupId');
   if(!['nearby','groups'].includes(scope)||!['any','18-30','31-45','46-60','60+'].includes(age)||groupId&&!/^\d+$/.test(groupId))fail(422,'Invalid people filter');
   const own=json(user.profile_json),city=(own.city||'').trim().toLowerCase();let candidates=await people(user.id);
   if(scope==='nearby'&&city)candidates=candidates.filter(p=>(p.city||'').trim().toLowerCase()===city);
   if(scope==='groups'){
    const members=await db.prepare("SELECT DISTINCT other.user_id FROM group_members mine JOIN group_members other ON other.group_id=mine.group_id WHERE mine.user_id=?"+(groupId?" AND mine.group_id=?":"")).all(user.id,...(groupId?[Number(groupId)]:[]));const ids=new Set(members.map(r=>Number(r.user_id)));candidates=candidates.filter(p=>ids.has(Number(p.id)));
   }
   if(age!=='any'){
    const ids=candidates.map(p=>p.id);const rows=ids.length?await db.prepare('SELECT id,profile_json FROM users WHERE id IN ('+ids.map(()=>'?').join(',')+')').all(...ids):[],now=new Date(),ages=new Map();
    for(const r of rows){const date=json(r.profile_json).birthdate;if(!date)continue;const dob=new Date(date+'T00:00:00Z');if(!Number.isFinite(dob.getTime()))continue;let years=now.getUTCFullYear()-dob.getUTCFullYear();if(now.getUTCMonth()<dob.getUTCMonth()||(now.getUTCMonth()===dob.getUTCMonth()&&now.getUTCDate()<dob.getUTCDate()))years--;ages.set(Number(r.id),years);}
    const [min,max]=age==='60+'?[60,Infinity]:age.split('-').map(Number);candidates=candidates.filter(p=>ages.has(Number(p.id))&&ages.get(Number(p.id))>=min&&ages.get(Number(p.id))<=max);
   }
   reply(200,{people:candidates});return true;
  }
  if(path==='/api/v1/people'&&method==='GET'){reply(200,{people:await people(user.id)});return true;}
  if(path==='/api/v1/conversations'&&method==='GET'){reply(200,{conversations:await inbox(user.id)});return true;}
  const archive=/^\/api\/v1\/conversations\/([1-9]\d{0,15})\/archive$/.exec(path);
  if(archive&&['PUT','DELETE'].includes(method)){
   const person=Number(archive[1]);if(!Number.isSafeInteger(person)||person===user.id)fail(422,'Invalid conversation');
   await db.withTransaction(async()=>{
    await lockActiveUser(db,user.id);
    if(!await db.prepare('SELECT id FROM messages WHERE (sender_id=? AND recipient_id=?) OR (sender_id=? AND recipient_id=?) LIMIT 1').get(user.id,person,person,user.id))fail(404,'Conversation not found');
    if(await blocked(user.id,person)||await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='user' AND entity_id=? AND status IN ('banned','deleted')").get(person))fail(403,'This conversation is unavailable');
    if(method==='PUT')await db.prepare('INSERT OR IGNORE INTO conversation_archives(user_id,person_id,created_at) VALUES(?,?,?)').run(user.id,person,new Date().toISOString());
    else await db.prepare('DELETE FROM conversation_archives WHERE user_id=? AND person_id=?').run(user.id,person);
   });
   reply(200,{conversations:await inbox(user.id)});return true;
  }
  const publicMatch=/^\/api\/v1\/people\/(\d+)\/profile$/.exec(path);
  if(publicMatch&&method==='GET'){
   const target=Number(publicMatch[1]),account=await db.prepare("SELECT id,profile_json,settings_json FROM users WHERE id=? AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=users.id AND m.status IN ('banned','deleted'))").get(target);
   if(!account||!profileEligibility(account.profile_json).ready||await blocked(user.id,target))fail(404,'Profile unavailable');
   const settings=json(account.settings_json)||{},profile=json(account.profile_json);if(settings.privateProfile&&target!==user.id&&!await connected(user.id,target))fail(404,'Profile unavailable');
   const relation=await db.prepare("SELECT * FROM friend_requests WHERE (sender_id=? AND recipient_id=?) OR (sender_id=? AND recipient_id=?) ORDER BY CASE WHEN status='accepted' THEN 0 ELSE 1 END LIMIT 1").get(user.id,target,target,user.id);
   const person={id:target,name:profile.name,avatar:profile.avatar,avatarPreset:profile.avatarPreset,city:profile.city,bio:profile.bio,looking:profile.looking||[],lifeStages:profile.lifeStages||[],interests:settings.showInterestsOnProfile===false?[]:profile.interests||[],allowFriendRequests:settings.allowFriendRequests!==false,relationship:relation?.status==='accepted'?'friends':relation?.sender_id===user.id?'sent':relation?'received':'none'};
   let groups=settings.showGroupsOnProfile===true?await db.prepare("SELECT g.id,g.name,g.cover,g.owner_id FROM groups g JOIN group_members m ON m.group_id=g.id WHERE m.user_id=? AND NOT EXISTS(SELECT 1 FROM moderation_states s WHERE s.entity_type='group' AND s.entity_id=g.id AND s.status='disabled') LIMIT 100").all(target):[];
   const count=await db.prepare('SELECT COUNT(*) AS count FROM registrations WHERE user_id=?').get(target);
   let rsvps=await db.prepare("SELECT e.id,e.group_id,e.title,e.cover,e.date FROM events e JOIN registrations r ON r.event_id=e.id WHERE r.user_id=? AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='event' AND m.entity_id=e.id AND m.status='cancelled') ORDER BY e.id DESC LIMIT 100").all(target);
   let visibleRsvpCount=Number(count.count);if(policy&&target!==user.id){const c=await policy.context(user.id);groups=groups.filter(g=>c.canGroup(g.id));rsvps=rsvps.filter(e=>c.canGroup(e.group_id));const counts=await db.prepare('SELECT e.group_id,COUNT(*) AS n FROM registrations r JOIN events e ON e.id=r.event_id WHERE r.user_id=? GROUP BY e.group_id').all(target);visibleRsvpCount=counts.filter(r=>c.canGroup(r.group_id)).reduce((n,r)=>n+Number(r.n),0);}
   // Return public media URLs without exposing unrelated entity detail fields.
   groups=await withCoverURLs('group',groups);
   rsvps=await withCoverURLs('event',rsvps.filter(e=>!blockedEventIDs(user).has(Number(e.id))));
   reply(200,{person:{...person,groups,rsvps,rsvpCount:visibleRsvpCount,groupsPublic:settings.showGroupsOnProfile===true,interestsPublic:settings.showInterestsOnProfile!==false}});return true;
  }
  const relation=/^\/api\/v1\/people\/(\d+)\/(friend|block|messages)$/.exec(path);
  if(!relation)return false;
  const id=Number(relation[1]);if(id===user.id||!await db.prepare('SELECT id FROM users WHERE id=?').get(id))fail(404,'Person not found');
  if(relation[2]==='block'&&['PUT','DELETE'].includes(method)){
   if(method==='PUT')await db.prepare('INSERT OR IGNORE INTO blocks(user_id,blocked_id) VALUES(?,?)').run(user.id,id);
   else await db.prepare('DELETE FROM blocks WHERE user_id=? AND blocked_id=?').run(user.id,id);
   reply(200,{people:await people(user.id),conversations:await inbox(user.id)});return true;
  }
  if(await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='user' AND entity_id=? AND status IN ('banned','deleted')").get(id))fail(403,'This account is unavailable');
  if(await blocked(user.id,id))fail(403,'This conversation is unavailable');
  if(method!=='DELETE'&&!profileEligibility((await db.prepare('SELECT profile_json FROM users WHERE id=?').get(id)).profile_json).ready)fail(403,'This account is unavailable');
  if(relation[2]==='friend'&&['POST','PUT','DELETE'].includes(method)){
   if(method==='POST'){
    const account=await db.prepare('SELECT settings_json FROM users WHERE id=?').get(id);if(json(account.settings_json)?.allowFriendRequests===false)fail(403,'This person is not accepting friend requests');
    if(await connected(user.id,id))fail(409,'Already friends');
    const previous=await db.prepare('SELECT sender_id FROM friend_requests WHERE sender_id=? AND recipient_id=?').get(user.id,id);
    await db.prepare("INSERT OR IGNORE INTO friend_requests(sender_id,recipient_id,status) VALUES(?,?,'pending')").run(user.id,id);
    if(!previous)await notify(id,'friend_request','New friend request',json(user.profile_json).name+' wants to be your friend','myFriends',{tab:'Requests'});
   }else if(method==='PUT'){
    const result=await db.prepare("UPDATE friend_requests SET status='accepted' WHERE sender_id=? AND recipient_id=? AND status='pending'").run(id,user.id);if(!result.changes)fail(404,'Friend request not found');await notify(id,'friend_accepted','Friend request accepted',json(user.profile_json).name+' is now your friend','person',{id:user.id});
   }else await db.prepare('DELETE FROM friend_requests WHERE (sender_id=? AND recipient_id=?) OR (sender_id=? AND recipient_id=?)').run(user.id,id,id,user.id);
   reply(200,{people:await people(user.id)});return true;
  }
  if(relation[2]==='messages'&&['GET','POST'].includes(method)){
   if(!await connected(user.id,id))fail(403,'Connect as friends before messaging');
   if(method==='POST'){
    const data=await input();if(typeof data.text!=='string'||!data.text.trim()||data.text.length>4000||typeof data.clientId!=='string'||!/^[-a-zA-Z0-9]{16,64}$/.test(data.clientId))fail(422,'Invalid message');
    await db.withTransaction(async()=>{
     await lockActiveUser(db,user.id);
     const prior=await db.prepare('SELECT recipient_id,text FROM messages WHERE sender_id=? AND client_id=?').get(user.id,data.clientId);
     if(prior&&(prior.recipient_id!==id||prior.text!==data.text.trim()))fail(409,'Message ID already used');
     const inserted=await db.prepare('INSERT OR IGNORE INTO messages(sender_id,recipient_id,client_id,text,created_at) VALUES(?,?,?,?,?)').run(user.id,id,data.clientId,data.text.trim(),new Date().toISOString());
     if(inserted.changes)await notify(id,'message','New message',json(user.profile_json).name+' sent you a message.','chat',{id:user.id});
    });
   }
   const before=url.searchParams.get('before');if(before&&!/^[1-9]\d{0,17}$/.test(before))fail(422,'Invalid message cursor');
   const rows=await db.prepare('SELECT id,text,sender_id,created_at,read_at FROM messages WHERE ((sender_id=? AND recipient_id=?) OR (sender_id=? AND recipient_id=?))'+(before?' AND id<?':'')+' ORDER BY id DESC LIMIT 101').all(user.id,id,id,user.id,...(before?[before]:[]));
   const hasMore=rows.length>100,selected=rows.slice(0,100),readAt=new Date().toISOString(),unread=selected.filter(m=>m.sender_id!==user.id&&!m.read_at).map(m=>m.id);
   if(unread.length)await db.prepare('UPDATE messages SET read_at=? WHERE recipient_id=? AND id IN ('+unread.map(()=>'?').join(',')+') AND read_at IS NULL').run(readAt,user.id,...unread);
   const messages=selected.reverse().map(m=>({id:String(m.id),text:m.text,incoming:m.sender_id!==user.id,createdAt:m.created_at,readAt:m.read_at||(m.sender_id!==user.id?readAt:null)}));
   reply(200,{messages,hasMore,conversations:await inbox(user.id)});return true;
  }
  return false;
 }};
}
