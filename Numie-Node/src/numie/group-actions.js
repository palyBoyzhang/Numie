import {lockActiveUser} from './auth.js';
const parse=v=>typeof v==='string'?JSON.parse(v):v||{};
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
export function createGroupActions(db,{community}){
 const ids=u=>Array.isArray(parse(u.settings_json).blockedGroups)?parse(u.settings_json).blockedGroups.filter(Number.isSafeInteger):[];
 async function block(id,user,blocked){
  await db.withTransaction(async()=>{
   const current=await lockActiveUser(db,user.id);await db.lockRow('groups',id);const g=await db.prepare('SELECT * FROM groups WHERE id=?').get(id);if(!g)fail(404,'Group not found.');
   if(blocked&&g.owner_id===user.id)fail(409,'You cannot block a group you organize.');
   const settings=parse(current.settings_json),set=new Set(ids(current));if(blocked)set.add(id);else set.delete(id);
   if(set.size>500)fail(422,'You can block up to 500 groups.');
   settings.blockedGroups=[...set];await db.prepare('UPDATE users SET settings_json=? WHERE id=?').run(JSON.stringify(settings),user.id);
  });
 }
 async function dissolve(id,user,data){
  if(!data||typeof data!=='object'||Array.isArray(data)||data.confirmation!=='DISSOLVE')fail(422,'Confirm dissolving this group.');
  await db.withTransaction(async()=>{
   await lockActiveUser(db,user.id);await db.lockRow('groups',id);const g=await db.prepare('SELECT * FROM groups WHERE id=?').get(id);
   if(!g)fail(404,'Group not found.');if(g.owner_id!==user.id)fail(403,'Only the group owner can dissolve this group.');
   const old=await community.details('group',id);if(old.dissolvedAt)return;
   const events=await db.prepare('SELECT id FROM events WHERE group_id=? ORDER BY id').all(id);
   for(const e of events)await db.lockRow('events',e.id);
   // Never erase membership, purchases, tickets, check-ins, or moderation history.
   for(const e of events){const meta=await community.details('event',e.id);if(!meta.endAt||Date.parse(meta.endAt)>Date.now())await community.saveDetails('event',e.id,{...meta,status:'cancelled'});}
   const at=new Date().toISOString();
   await community.saveDetails('group',id,{...old,dissolvedAt:at,dissolvedBy:user.id});
   await db.prepare("INSERT INTO moderation_states(entity_type,entity_id,status,reason,updated_at) VALUES('group',?,'disabled','Dissolved by the group owner',?) ON CONFLICT(entity_type,entity_id) DO UPDATE SET status=excluded.status,reason=excluded.reason,updated_at=excluded.updated_at").run(id,at);
   await db.prepare("UPDATE group_join_requests SET status='cancelled',updated_at=? WHERE group_id=? AND status='pending'").run(at,id);
   await db.prepare("UPDATE group_invitations SET status='cancelled',updated_at=? WHERE group_id=? AND status='pending'").run(at,id);
   await db.prepare('DELETE FROM event_waitlist WHERE event_id IN (SELECT id FROM events WHERE group_id=?)').run(id);
   await db.prepare("INSERT INTO group_management_log(group_id,actor_user_id,action,detail_json,created_at) VALUES(?,?,'group_dissolved','{}',?)").run(id,user.id,at);
   const recipients=await db.prepare('SELECT user_id FROM group_members WHERE group_id=? UNION SELECT r.user_id FROM registrations r JOIN events e ON e.id=r.event_id WHERE e.group_id=?').all(id,id);
   for(const r of recipients)await community.notify(r.user_id,'group_dissolved','Group dissolved',g.name+' has been dissolved by its organizer. Upcoming activities are cancelled.','home',{});
  });
 }
 return {block,dissolve,async handle({path,method,user,input,reply,snapshot}){
  const match=/^\/api\/v1\/groups\/(\d+)\/(block|dissolve)$/.exec(path),list=path==='/api/v1/me/blocked-groups'&&method==='GET';
  if(!match&&!list)return false;if(!user)fail(401,'Please log in to continue.');
  if(list){const blocked=new Set(ids(user));reply(200,{groups:(await db.prepare('SELECT id,name,cover,city FROM groups ORDER BY id DESC').all()).filter(g=>blocked.has(Number(g.id)))});return true;}
  const id=Number(match[1]);if(!Number.isSafeInteger(id)||id<1)fail(422,'Invalid group.');
  if(match[2]==='block'&&['PUT','DELETE'].includes(method))await block(id,user,method==='PUT');
  else if(match[2]==='dissolve'&&method==='POST')await dissolve(id,user,await input());else return false;
  reply(200,{saved:true,...await snapshot(await db.prepare('SELECT * FROM users WHERE id=?').get(user.id))});return true;
 }};
}
