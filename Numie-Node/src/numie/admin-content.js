import {validateBirthdate} from './eligibility.js';
import {createCommunity,eventDetails} from './community.js';
import {hashPassword} from './auth.js';
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
const text=(value,label,max,optional=false)=>{
 if(optional&&(value==null||value===''))return '';
 if(typeof value!=='string'||!value.trim()||value.length>max)fail(422,`${label}填写不正确（最多 ${max} 个字符）`);
 return value.trim();
};
const id=(value,label)=>{const n=Number(value);if(!Number.isSafeInteger(n)||n<1)fail(422,`请选择${label}`);return n;};
const json=value=>typeof value==='string'?JSON.parse(value):value;
const email=value=>{const result=text(value,'邮箱',254).toLowerCase();if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(result))fail(422,'请输入有效的邮箱账号');return result;};
function profile(value){
 if(!value||typeof value!=='object'||Array.isArray(value))fail(422,'请填写用户资料');
 const result={name:text(value.name,'姓名',80),city:text(value.city,'城市',120),bio:text(value.bio,'个人简介',2000,true)};
 if(value.birthdate!==undefined){
  try{if(value.birthdate!=='')validateBirthdate(value.birthdate);}catch{fail(422,'生日必须有效且用户已满18岁（YYYY-MM-DD）。');}
  result.birthdate=value.birthdate;
 }
 if(value.gender!==undefined)result.gender=text(value.gender,'性别',50,true);
 if(value.interests){if(!Array.isArray(value.interests)||value.interests.length>20)fail(422,'最多选择 20 个兴趣');result.interests=[...new Set(value.interests.map(v=>text(v,'兴趣',80)))];}
 return result;
}
const password=value=>{if(typeof value!=='string'||value.length<8||value.length>128)fail(422,'用户密码需为 8–128 个字符');return value;};
const cover=value=>{if(!Number.isInteger(value)||value<1||value>15)fail(422,'请选择有效的封面');return value;};
export function createAdminContent(db,audit){
 const community=createCommunity(db);
 async function validateCover(url,owner){const m=/^\/media\/covers\/([a-f0-9-]{36})\.webp$/.exec(url);if(!m||!await db.prepare('SELECT id FROM media_files WHERE id=? AND user_id=?').get(m[1],owner))fail(422,'请使用该群主上传的封面');}
 async function activeUser(userId){
  const user=await db.lockRow('users',userId);if(!user)fail(404,'所选用户不存在');
  if(await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='user' AND entity_id=? AND status IN ('banned','deleted')").get(userId))fail(409,'不能选择已封禁的用户作为创建者');return user;
 }
 return async({path,method,admin,input,reply})=>{
  if(path==='/users'&&method==='POST'){
   const data=await input(),details=profile(data.profile),account=email(data.email),hash=await hashPassword(password(data.password));
   const userId=await db.withTransaction(async()=>{
    const result=await db.prepare('INSERT INTO users(email,password_hash,profile_json,created_at) VALUES(?,?,?,?)').run(account,hash,JSON.stringify(details),new Date().toISOString());
    await audit(admin,'created','user',result.lastInsertRowid,{name:details.name,email:account});return Number(result.lastInsertRowid);
   });reply(201,{id:userId});return true;
  }
  const user=/^\/users\/(\d+)$/.exec(path);
  if(user&&method==='PATCH'){
   const userId=id(user[1],'用户'),data=await input(),details=profile(data.profile);
   const account=data.email==null||data.email===''?null:email(data.email);
   const hash=data.password?await hashPassword(password(data.password)):null;
   await db.withTransaction(async()=>{
    const previous=await db.lockRow('users',userId);if(!previous)fail(404,'用户不存在');
    if(await db.prepare("SELECT user_id FROM account_security WHERE user_id=? AND deleted_at IS NOT NULL").get(userId))fail(409,'已注销账号不能编辑');
    const apple=await db.prepare("SELECT user_id FROM auth_identities WHERE user_id=? AND provider='apple'").get(userId);
    if(!account&&!apple)fail(422,'邮箱密码账号必须保留邮箱');
    if(hash&&!account)fail(422,'设置密码时需先填写邮箱账号');
    const merged={...json(previous.profile_json),...details,...(json(previous.profile_json).avatar?{avatar:json(previous.profile_json).avatar}:{})};
    await db.prepare('UPDATE users SET email=?,profile_json=? WHERE id=?').run(account,JSON.stringify(merged),userId);
    if(hash){await db.prepare('UPDATE users SET password_hash=? WHERE id=?').run(hash,userId);}
    const credentialsChanged=Boolean(hash)||account!==previous.email;
    if(credentialsChanged){await db.prepare('DELETE FROM sessions WHERE user_id=?').run(userId);await db.prepare('DELETE FROM account_codes WHERE user_id=?').run(userId);if(account!==previous.email)await db.prepare('UPDATE account_security SET verified_email=NULL,verified_at=NULL WHERE user_id=?').run(userId);}
    await audit(admin,'updated','user',userId,{name:details.name,emailChanged:account!==previous.email,passwordReset:Boolean(hash),sessionsRevoked:credentialsChanged,birthdateChanged:(json(previous.profile_json).birthdate||'')!==(merged.birthdate||'')});
   });reply(200,{id:userId});return true;
  }
  if(path==='/groups'&&method==='POST'){
   const data=await input(),owner=id(data.ownerId,'群主'),name=text(data.name,'群组名称',120),city=text(data.city,'城市',120),description=text(data.description,'群组介绍',3000),image=cover(data.cover??2);
   const groupId=await db.withTransaction(async()=>{
    await activeUser(owner);
    if(data.coverURL)await validateCover(data.coverURL,owner);
    const group=await db.prepare('INSERT INTO groups(owner_id,name,city,description,cover) VALUES(?,?,?,?,?)').run(owner,name,city,description,image);
    await db.prepare("INSERT INTO group_members(group_id,user_id,role) VALUES(?,?,'owner')").run(group.lastInsertRowid,owner);
    await community.saveDetails('group',Number(group.lastInsertRowid),{coverURL:data.coverURL||'',topics:Array.isArray(data.topics)?data.topics.slice(0,10):[],rules:text(data.rules,'规则',3000,true)});
    await audit(admin,'created','group',group.lastInsertRowid,{name,ownerId:owner});return Number(group.lastInsertRowid);
   });reply(201,{id:groupId});return true;
  }
  const group=/^\/groups\/(\d+)$/.exec(path);
  if(group&&method==='PATCH'){
   const groupId=id(group[1],'群组'),data=await input(),name=text(data.name,'群组名称',120),city=text(data.city,'城市',120),description=text(data.description,'群组介绍',3000),image=cover(data.cover??2);
   await db.withTransaction(async()=>{
    const previous=await db.lockRow('groups',groupId);if(!previous)fail(404,'群组不存在');
    if(data.ownerId!=null&&Number(data.ownerId)!==Number(previous.owner_id))fail(422,'编辑资料不能变更群主');
    if(data.coverURL)await validateCover(data.coverURL,previous.owner_id);
    if(data.coverURL!==undefined)await community.saveDetails('group',groupId,{...await community.details('group',groupId),coverURL:data.coverURL});
    await db.prepare('UPDATE groups SET name=?,city=?,description=?,cover=? WHERE id=?').run(name,city,description,image,groupId);
    if(data.rules!==undefined||data.topics!==undefined)await community.saveDetails('group',groupId,{...await community.details('group',groupId),...(data.rules!==undefined?{rules:text(data.rules,'规则',3000,true)}:{}),...(Array.isArray(data.topics)?{topics:data.topics.slice(0,10).map(t=>text(t,'话题',80))}:{})});
    await audit(admin,'updated','group',groupId,{before:previous.name,after:name,city});
   });reply(200,{id:groupId});return true;
  }
  const event=/^\/events\/(\d+)$/.exec(path);
  if((path==='/events'&&method==='POST')||(event&&method==='PATCH')){
   const data=await input(),eventId=event?id(event[1],'活动'):null,groupId=id(data.groupId,'所属群组');
   const title=text(data.title,'活动名称',120),location=text(data.location,'地点',250),description=text(data.description,'活动介绍',10000),category=text(data.category,'分类',100),image=cover(data.cover??3);
   let eventDate=text(data.date,'日期',80),time=text(data.time,'时间',100);
   const schedule=eventDetails(data,eventId?await community.details('event',eventId):{});
   if(schedule.startAt){eventDate=new Intl.DateTimeFormat('en-CA',{timeZone:schedule.timeZone,year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date(schedule.startAt));time=new Intl.DateTimeFormat('en-US',{timeZone:schedule.timeZone,timeStyle:'short'}).format(new Date(schedule.startAt));}
   // New dates use an ISO input and English display to match the App. Existing
   // descriptive dates may be retained verbatim when editing older content.
   const iso=/^\d{4}-\d{2}-\d{2}$/.test(eventDate);
   let displayDate=eventDate;
   if(iso){if(!Number.isFinite(Date.parse(eventDate))||new Date(eventDate).toISOString().slice(0,10)!==eventDate)fail(422,'请输入有效的活动日期');displayDate=new Intl.DateTimeFormat('en-US',{weekday:'long',year:'numeric',month:'long',day:'numeric',timeZone:'UTC'}).format(new Date(eventDate+'T12:00:00Z'));}
   if(!eventId&&!iso)fail(422,'活动日期请使用 YYYY-MM-DD 格式');
   if(!Number.isInteger(data.capacity)||data.capacity<1||data.capacity>10000)fail(422,'名额需为 1–10000 的整数');
   const result=await db.withTransaction(async()=>{
    const selected=await db.lockRow('groups',groupId);if(!selected)fail(404,'所选群组不存在');
    if(await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='group' AND entity_id=? AND status='disabled'").get(groupId))fail(409,'不能向已停用群组发布活动');
    if(!selected.owner_id)fail(409,'此群组没有群主，请选择由用户创建的群组');
    await activeUser(selected.owner_id);
    if(data.coverURL)await validateCover(data.coverURL,selected.owner_id);
    if(eventId){
     const previous=await db.lockRow('events',eventId);if(!previous)fail(404,'活动不存在');
     if(Number(previous.group_id)!==groupId)fail(422,'已有活动不能移动到其他群组');
     if(!iso&&eventDate!==previous.date)fail(422,'修改日期时请使用 YYYY-MM-DD 格式');
     const seats=Number((await db.prepare('SELECT COALESCE(SUM(guests+1),0) AS seats FROM registrations WHERE event_id=?').get(eventId)).seats);
     if(data.capacity<seats)fail(409,`已有 ${seats} 个座位被预订，名额不能更少`);
     await db.prepare('UPDATE events SET title=?,date=?,time=?,location=?,category=?,description=?,capacity=?,cover=? WHERE id=?').run(title,displayDate,time,location,category,description,data.capacity,image,eventId);
     const extra={...eventDetails(data,await community.details('event',eventId)),...(data.coverURL!==undefined?{coverURL:data.coverURL}:{})};await community.saveDetails('event',eventId,extra);
     const recipients=await db.prepare('SELECT user_id FROM registrations WHERE event_id=? UNION SELECT user_id FROM event_waitlist WHERE event_id=?').all(eventId,eventId);for(const r of recipients)await community.notify(r.user_id,extra.status==='cancelled'?'event_cancelled':'event_updated',extra.status==='cancelled'?'Event cancelled':'Event updated',title,'event',{id:eventId});
     if(extra.status==='cancelled')await db.prepare('DELETE FROM event_waitlist WHERE event_id=?').run(eventId);
     await audit(admin,'updated','event',eventId,{before:previous.title,after:title,capacity:data.capacity});return eventId;
    }
    const created=await db.prepare('INSERT INTO events(group_id,host_id,title,date,time,location,category,description,capacity,cover) VALUES(?,?,?,?,?,?,?,?,?,?)').run(groupId,selected.owner_id,title,displayDate,time,location,category,description,data.capacity,image);
    await community.saveDetails('event',Number(created.lastInsertRowid),{...eventDetails(data),coverURL:data.coverURL||''});
    await community.groupNotice(groupId,selected.owner_id,'event_published','New event',title,'event',{id:Number(created.lastInsertRowid)});
    await audit(admin,'created','event',created.lastInsertRowid,{title,groupId,hostId:selected.owner_id});return Number(created.lastInsertRowid);
   });reply(eventId?200:201,{id:result});return true;
  }
  return false;
 };
}
