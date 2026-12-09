import {randomUUID} from 'node:crypto';
import {lockActiveUser} from './auth.js';
const parse=v=>typeof v==='string'?JSON.parse(v):v||{};
const fail=(status,message,zh='操作失败，请稍后重试。')=>{throw Object.assign(new Error(message),{status,adminMessage:zh});};
const now=()=>new Date().toISOString();
const active="NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=w.user_id AND m.status IN ('banned','deleted'))";
export function createAdmission(db,{community,availableEvent,policy}){
 async function open(id){const e=await availableEvent(id),meta=await community.details('event',id);if(meta.status==='cancelled')fail(409,'This event has been cancelled.','活动已取消，不能继续操作。');return {e,meta};}
 function writable(meta){if(meta.status==='cancelled')fail(409,'This event has been cancelled.','活动已取消。');if(meta.endAt&&Date.parse(meta.endAt)<=Date.now())fail(409,'This event is no longer open for registration.','活动已结束，不能报名或确认候补。');if(Number(meta.priceCoins||meta.price)>0)fail(409,'Paid event registration is not available yet.','收费活动报名暂未开放。');}
 async function queue(id){return db.prepare('SELECT w.*,u.profile_json FROM event_waitlist w JOIN users u ON u.id=w.user_id WHERE w.event_id=? AND '+active+' ORDER BY w.id LIMIT 1001').all(id);}
 async function occupied(id){return Number((await db.prepare('SELECT COALESCE(SUM(guests+1),0) AS n FROM registrations WHERE event_id=?').get(id)).n);}
 async function requireHost(id,user,admin){const e=await availableEvent(id),result={e,meta:await community.details('event',id)};if(!admin&&result.e.host_id!==user?.id&&!(policy&&await policy.canReview(result.e.group_id,user?.id||0)))fail(403,'Only the event organizer can manage admissions.','仅活动主办人可以管理入场。');return result;}
 async function log(id,attendee,actor,action,details){await db.prepare('INSERT INTO event_admission_log(event_id,user_id,actor_user_id,actor_admin_id,action,detail_json,created_at) VALUES(?,?,?,?,?,?,?)').run(id,attendee,actor.user?.id||null,actor.admin?.id||null,action,JSON.stringify(details),now());}
 const person=r=>({id:r.user_id,name:parse(r.profile_json).name||'',avatar:parse(r.profile_json).avatar||'',avatarPreset:parse(r.profile_json).avatarPreset||0,guests:r.guests,createdAt:r.created_at});
 async function roster(id,user,admin,{page=1,q='',tab='attendees'}={}){
  const {e}=await requireHost(id,user,admin);if(!Number.isSafeInteger(page)||page<1||page>10000||q.length>120||!['attendees','waitlist','checked'].includes(tab))fail(422,'Invalid guest list filter.','名单筛选参数无效。');
  const waiting=await queue(id),seats=await occupied(id),counts=await db.prepare('SELECT COUNT(*) AS n,COALESCE(SUM(r.guests+1),0) AS seats FROM event_checkins c JOIN registrations r ON r.event_id=c.event_id AND r.user_id=c.user_id WHERE c.event_id=?').get(id);
  let rows,total;
  if(tab==='waitlist'){const all=waiting.map((r,i)=>({...person(r),queueId:r.id,position:i+1,canPromote:i===0&&e.capacity-seats>=r.guests+1})).filter(r=>!q||r.name.toLowerCase().includes(q.toLowerCase()));total=all.length;rows=all.slice((page-1)*30,page*30);}
  else{const filter="r.event_id=?"+(tab==='checked'?' AND c.checked_at IS NOT NULL':'')+(q?' AND CAST(u.profile_json AS CHAR) LIKE ?':'');const args=[id,...(q?['%'+q+'%']:[])];const from=' FROM registrations r JOIN users u ON u.id=r.user_id LEFT JOIN event_checkins c ON c.event_id=r.event_id AND c.user_id=r.user_id WHERE '+filter;total=Number((await db.prepare('SELECT COUNT(*) AS n'+from).get(...args)).n);rows=(await db.prepare('SELECT r.*,u.profile_json,c.checked_at'+from+' ORDER BY r.created_at,r.user_id LIMIT 30 OFFSET ?').all(...args,(page-1)*30)).map(r=>({...person(r),ticketCode:r.ticket_id,checkedAt:r.checked_at||null}));}
  const audit=(await db.prepare('SELECT id,user_id,action,detail_json,created_at FROM event_admission_log WHERE event_id=? ORDER BY id DESC LIMIT 30').all(id)).map(r=>({...r,details:parse(r.detail_json),detail_json:undefined}));
  return {event:{id:e.id,title:e.title,capacity:e.capacity},summary:{registered:Number((await db.prepare('SELECT COUNT(*) AS n FROM registrations WHERE event_id=?').get(id)).n),seats,checkedIn:Number(counts.n),checkedSeats:Number(counts.seats),waiting:waiting.length,available:Math.max(0,e.capacity-seats)},people:rows,total,page,hasMore:page*30<total,audit};
 }
 async function waitState(id,user){await availableEvent(id);const waiting=await queue(id),index=waiting.findIndex(r=>r.user_id===user.id);return {waitlist:index<0?null:{...person(waiting[index]),position:index+1},registered:Boolean(await db.prepare('SELECT user_id FROM registrations WHERE event_id=? AND user_id=?').get(id,user.id))};}
 async function wait(id,user,method,data){await db.withTransaction(async()=>{await lockActiveUser(db,user.id);if(policy)await policy.lockEventGroup(id);await db.lockRow('events',id);const e=await availableEvent(id),meta=await community.details('event',id);
  if(method==='DELETE'){await db.prepare('DELETE FROM event_waitlist WHERE event_id=? AND user_id=?').run(id,user.id);return;}
  if(policy)await policy.requireEvent(id,user.id,{booking:true});writable(meta);if(await db.prepare('SELECT user_id FROM group_bans WHERE group_id=? AND user_id=?').get(e.group_id,user.id))fail(403,'You cannot make new bookings in this group.');if(e.host_id===user.id)fail(409,'The organizer cannot join the waitlist.');const guests=data.guests;if(!Number.isInteger(guests)||guests<0||guests>3||guests+1>e.capacity)fail(422,'Choose a party size that fits this event.');
  if(await db.prepare('SELECT user_id FROM registrations WHERE event_id=? AND user_id=?').get(id,user.id))fail(409,'You already have a ticket for this event.');
  const previous=await db.prepare('SELECT id FROM event_waitlist WHERE event_id=? AND user_id=?').get(id,user.id);
  if(!previous&&e.capacity-await occupied(id)>=guests+1&&!(await queue(id)).length)fail(409,'Places are available. Please register for this event.');
  if(!previous&&(await db.prepare('SELECT COUNT(*) AS n FROM event_waitlist WHERE event_id=?').get(id)).n>=1000)fail(409,'This waitlist is full. Please try another event.');
  if(!previous&&(await db.prepare('SELECT COUNT(*) AS n FROM event_waitlist WHERE user_id=?').get(user.id)).n>=100)fail(429,'You have reached the limit of 100 waitlisted events.');
  await db.prepare('INSERT INTO event_waitlist(event_id,user_id,guests,created_at) VALUES(?,?,?,?) ON CONFLICT(event_id,user_id) DO UPDATE SET guests=excluded.guests').run(id,user.id,guests,now());
  if(!previous&&e.host_id)await community.notify(e.host_id,'waitlist','New waitlist request',parse(user.profile_json).name+' joined the waitlist.','admissions',{id});
 });return waitState(id,user);}
 async function promote(id,target,actor){let ticket;await db.withTransaction(async()=>{
  if(actor.user)await lockActiveUser(db,actor.user.id);if(policy)await policy.lockEventGroup(id);await db.lockRow('events',id);const {e,meta}=await requireHost(id,actor.user,actor.admin);writable(meta);
  const first=(await queue(id))[0];const existing=await db.prepare('SELECT ticket_id FROM registrations WHERE event_id=? AND user_id=?').get(id,target);
  if(existing){ticket=existing.ticket_id;return;}
  if(!first||first.user_id!==target)fail(409,'Confirm the first person on the waitlist first.','请按候补顺序确认第一位用户。');await lockActiveUser(db,target);if(policy)await policy.requireEvent(id,target,{booking:true});
  if(await occupied(id)+first.guests+1>e.capacity)fail(409,'Not enough places for this party.','剩余名额不足以容纳该用户及同行人。');
  ticket=randomUUID();await db.prepare('INSERT INTO registrations(event_id,user_id,guests,ticket_id,created_at) VALUES(?,?,?,?,?)').run(id,target,first.guests,ticket,now());await db.prepare('DELETE FROM event_waitlist WHERE id=?').run(first.id);
  await log(id,target,actor,'waitlist_confirmed',{guests:first.guests});await community.notify(target,'waitlist_confirmed',"You're going!",'The organizer confirmed your place for '+e.title+'.','ticket',{id});
 });return {ticket};}
 async function check(id,data,actor,undo=false){let result;await db.withTransaction(async()=>{
  if(actor.user)await lockActiveUser(db,actor.user.id);if(policy)await policy.lockEventGroup(id);await db.lockRow('events',id);const {meta}=await requireHost(id,actor.user,actor.admin);if(!undo&&meta.status==='cancelled')fail(409,'This event has been cancelled.','活动已取消，不能核销。');
  if(typeof data.code!=='string'||!/^[-a-f0-9]{36}$/i.test(data.code.trim()))fail(422,'Enter the full ticket code shown on the ticket.','请输入票券上完整的票号。');
  const r=await db.prepare('SELECT * FROM registrations WHERE event_id=? AND ticket_id=?').get(id,data.code.trim().toLowerCase());if(!r)fail(404,'Ticket not found for this event.','当前活动中没有找到该票券。');
  const existing=await db.prepare('SELECT checked_at FROM event_checkins WHERE event_id=? AND user_id=?').get(id,r.user_id);
  if(undo){if(existing){await db.prepare('DELETE FROM event_checkins WHERE event_id=? AND user_id=?').run(id,r.user_id);await log(id,r.user_id,actor,'check_in_undone',{guests:r.guests});}}
  else if(!existing){await lockActiveUser(db,r.user_id);await db.prepare('INSERT INTO event_checkins(event_id,user_id,checked_at,actor_user_id,actor_admin_id) VALUES(?,?,?,?,?)').run(id,r.user_id,now(),actor.user?.id||null,actor.admin?.id||null);await log(id,r.user_id,actor,'checked_in',{guests:r.guests});}
  result={userId:r.user_id,guests:r.guests,alreadyCheckedIn:Boolean(existing)&&!undo,checkedIn:!undo};
 });return result;}
 async function registration(id,user,method,data){
  const e=await availableEvent(id);
  if(method==='GET'){const ticket=await db.prepare('SELECT r.ticket_id,r.guests,r.created_at,c.checked_at FROM registrations r LEFT JOIN event_checkins c ON c.event_id=r.event_id AND c.user_id=r.user_id WHERE r.event_id=? AND r.user_id=?').get(id,user.id);if(!ticket)fail(404,'Registration not found');return {ticket,eventId:id};}
  await db.withTransaction(async()=>{await lockActiveUser(db,user.id);if(policy)await policy.lockEventGroup(id);const locked=await db.lockRow('events',id);await availableEvent(id);
   const existing=await db.prepare('SELECT guests FROM registrations WHERE event_id=? AND user_id=?').get(id,user.id),checked=await db.prepare('SELECT checked_at FROM event_checkins WHERE event_id=? AND user_id=?').get(id,user.id);
   if(checked&&(method==='DELETE'||data.guests!==existing.guests))fail(409,'Ask the organizer to undo check-in before changing or cancelling this ticket.');
   if(method==='DELETE'){await db.prepare('DELETE FROM registrations WHERE event_id=? AND user_id=?').run(id,user.id);if(existing&&e.host_id)await community.notify(e.host_id,'registration_cancelled','A place is available',e.title+' has a cancelled registration. Review the waitlist.','admissions',{id});return;}
   if(policy)await policy.requireEvent(id,user.id,{booking:true});const {meta}=await open(id);writable(meta);if(!existing&&await db.prepare('SELECT user_id FROM group_bans WHERE group_id=? AND user_id=?').get(locked.group_id,user.id))fail(403,'You cannot make new bookings in this group.');const guests=data.guests;if(!Number.isInteger(guests)||guests<0||guests>3)fail(422,'Guests must be between 0 and 3');
   const waiting=await queue(id);if(!existing&&waiting.length)fail(409,'Please join the waitlist. The organizer is confirming existing requests.');
   const seats=await occupied(id)-(existing?existing.guests+1:0);if(seats+guests+1>locked.capacity)fail(409,'This event is full');
   await db.prepare('INSERT INTO registrations(event_id,user_id,guests,ticket_id,created_at) VALUES(?,?,?,?,?) ON CONFLICT(event_id,user_id) DO UPDATE SET guests=excluded.guests').run(id,user.id,guests,randomUUID(),now());
   await db.prepare('DELETE FROM event_waitlist WHERE event_id=? AND user_id=?').run(id,user.id);
   if(!existing){await community.notify(user.id,'registration','You are going',e.title,'event',{id});if(e.host_id&&e.host_id!==user.id)await community.notify(e.host_id,'registration','New attendee',e.title,'attendees',{id});}
  });return {};
 }
 return {roster,waitState,promote,check,async handle({path,method,user,input,reply,url,snapshot}){
  const m=/^\/api\/v1\/events\/(\d+)\/(waitlist|manage|check-in|registration)(?:\/(\d+)\/(confirm))?$/.exec(path);if(!m)return false;
  if(!user)fail(401,'Please log in to continue.');const id=Number(m[1]),kind=m[2];if(!Number.isSafeInteger(id)||id<1)fail(422,'Invalid event.');
  if(kind==='registration'&&!m[3]&&['GET','PUT','DELETE'].includes(method)){const data=await registration(id,user,method,method==='PUT'?await input():{});reply(200,method==='GET'?data:await snapshot(user));return true;}
  if(kind==='waitlist'&&m[3]&&method==='POST'){const result=await promote(id,Number(m[3]),{user});reply(200,{...result,...await roster(id,user)});return true;}
  if(kind==='waitlist'&&!m[3]&&['GET','PUT','DELETE'].includes(method)){const result=method==='GET'?await waitState(id,user):await wait(id,user,method,method==='PUT'?await input():{});reply(200,{...result,...(method==='GET'?{}:await snapshot(user))});return true;}
  if(kind==='manage'&&method==='GET'){reply(200,await roster(id,user,null,{page:Number(url.searchParams.get('page')||1),q:url.searchParams.get('q')||'',tab:url.searchParams.get('tab')||'attendees'}));return true;}
  if(kind==='check-in'&&['POST','DELETE'].includes(method)){const result=await check(id,await input(),{user},method==='DELETE');reply(200,{result,...await roster(id,user)});return true;}
  return false;
 }};
}
