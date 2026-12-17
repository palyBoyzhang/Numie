const parse=v=>typeof v==='string'?JSON.parse(v):v||{};
const fail=(status,message,zh='无权查看或操作此私密群组内容。')=>{throw Object.assign(new Error(message),{status,adminMessage:zh});};
export function createGroupPolicy(db){
 async function context(userId=0){
  const [groups,details,members,staff,tickets,bans,disabled]=await Promise.all([
   db.prepare('SELECT id,owner_id,city FROM groups').all(),db.prepare("SELECT entity_id,detail_json FROM entity_details WHERE entity_type='group'").all(),
   db.prepare('SELECT group_id FROM group_members WHERE user_id=?').all(userId),db.prepare('SELECT group_id FROM group_staff WHERE user_id=?').all(userId),
   db.prepare('SELECT event_id FROM registrations WHERE user_id=?').all(userId),db.prepare('SELECT group_id FROM group_bans WHERE user_id=?').all(userId),db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='user' AND entity_id=? AND status IN ('banned','deleted')").get(userId)
  ]);
  const meta=new Map(details.map(r=>[Number(r.entity_id),parse(r.detail_json)])),joined=new Set(members.map(r=>Number(r.group_id))),helpers=new Set(staff.map(r=>Number(r.group_id))),restricted=new Set(bans.map(r=>Number(r.group_id))),registered=new Set(tickets.map(r=>Number(r.event_id))),map=new Map(groups.map(g=>[Number(g.id),g]));
  const isMember=id=>Boolean(userId)&&!disabled&&!restricted.has(Number(id))&&(map.get(Number(id))?.owner_id===userId||joined.has(Number(id)));
  const canReview=id=>isMember(id)&&(map.get(Number(id))?.owner_id===userId||helpers.has(Number(id)));
  const isPrivate=id=>Boolean(meta.get(Number(id))?.private);
  const canGroup=id=>!isPrivate(id)||isMember(id);
  const canEvent=e=>canGroup(e.groupId??e.group_id)||e.host_id===userId||e.hosted===true||registered.has(Number(e.id));
  return {isMember,canReview,isPrivate,canGroup,canEvent,meta,map,registered};
 }
 async function canReview(id,userId){return (await context(userId)).canReview(id);}
 async function requireGroup(id,userId){if(!(await context(userId)).canGroup(id))fail(403,'Join this private group to view its members and discussions.');}
 async function requireEvent(id,userId,{discussion=false,booking=false}={}){const e=await db.prepare('SELECT id,group_id,host_id FROM events WHERE id=?').get(id);if(!e)fail(404,'Event unavailable.');const c=await context(userId);if((discussion||booking)?!c.canGroup(e.group_id):!c.canEvent(e))fail(403,'Join this private group to view event details and participate.');return e;}
 function groupView(row,c){const {welcome:organizerDraft,...publicRow}=row;row=publicRow;const privateGroup=c.isPrivate(row.id),locked=privateGroup&&!c.isMember(row.id);const flags={private:privateGroup,contentLocked:locked,canReview:c.canReview(row.id),requirePhoto:Boolean(c.meta.get(Number(row.id))?.requirePhoto)};
  if(!locked)return {...row,...flags};
  const {id,name,ownerId,cover,coverURL,members,description,city,fixture,approval,pending,invitation}=row;return {id,name,ownerId:null,cover,coverURL,members,description,city,fixture,approval,pending,invitation,...flags,rules:'',topics:[]};
 }
 function eventView(row,c){row={...row,priceCoins:0};const privateGroup=c.isPrivate(row.groupId),locked=privateGroup&&!c.canEvent(row),flags={privateGroup,contentLocked:locked,discussionLocked:privateGroup&&!c.canGroup(row.groupId),canManageAttendance:row.hosted||c.canReview(row.groupId)};if(!locked)return {...row,...flags};const {id,title,cover,coverURL,date,time,group,groupId,count,favoriteCount,fixture,capacity,startAt,endAt,timeZone,priceCoins,status,waitlistCount}=row;return {id,title,cover,coverURL,date,time,group,groupId,count,favoriteCount,fixture,capacity,startAt,endAt,timeZone,priceCoins,status,waitlistCount,...flags,description:'',location:'',hosted:false};}
 async function lockEventGroup(id){const e=await db.prepare('SELECT group_id FROM events WHERE id=?').get(id);if(e)await db.lockRow('groups',e.group_id);}
 return {lockEventGroup,context,canReview,requireGroup,requireEvent,groupView,eventView};
}
