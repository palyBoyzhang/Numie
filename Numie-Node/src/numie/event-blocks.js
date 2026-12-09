import {lockActiveUser} from './auth.js';
const parse=v=>typeof v==='string'?JSON.parse(v):v||{};
export const blockedEventIDs=user=>new Set((Array.isArray(parse(user?.settings_json).blockedEvents)?parse(user.settings_json).blockedEvents:[]).filter(n=>Number.isSafeInteger(n)&&n>0));
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
export function createEventBlocks(db,{policy,community}){
 return async({path,method,user,reply,snapshot})=>{
  const match=/^\/api\/v1\/events\/([1-9]\d*)\/block$/.exec(path),list=path==='/api/v1/me/blocked-events'&&method==='GET';if(!match&&!list)return false;if(!user)fail(401,'Please log in to continue.');
  if(list){const events=[];for(const id of blockedEventIDs(user)){
   const row=await db.prepare("SELECT e.id,e.group_id,e.title,e.cover FROM events e WHERE e.id=? AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE (m.entity_type='event' AND m.entity_id=e.id AND m.status='hidden') OR (m.entity_type='group' AND m.entity_id=e.group_id AND m.status='disabled'))").get(id);
   if(!row){events.push({id,title:'Unavailable event',cover:1});continue;}
   try{await policy.requireEvent(id,user.id);const details=await community.details('event',id);events.push({id,title:row.title,cover:row.cover,coverURL:details.coverURL||''});}catch(error){if(![403,404].includes(error.status))throw error;events.push({id,title:'Unavailable event',cover:1});}
  }reply(200,{events});return true;}
  if(!['PUT','DELETE'].includes(method))return false;const id=Number(match[1]);if(!Number.isSafeInteger(id))fail(422,'Invalid event.');
  await db.withTransaction(async()=>{const current=await lockActiveUser(db,user.id),ids=blockedEventIDs(current);if(method==='PUT'){
    const event=await policy.requireEvent(id,user.id);if(event.host_id===user.id)fail(409,'You cannot block an event you organize.');ids.add(id);if(ids.size>500)fail(422,'You can block up to 500 events.');
   }else ids.delete(id);
   const settings=parse(current.settings_json);settings.blockedEvents=[...ids];await db.prepare('UPDATE users SET settings_json=? WHERE id=?').run(JSON.stringify(settings),user.id);
  });reply(200,{saved:true,...await snapshot(await db.prepare('SELECT * FROM users WHERE id=?').get(user.id))});return true;
 };
}
