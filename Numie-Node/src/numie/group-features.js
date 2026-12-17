import {lockActiveUser} from './auth.js';
import {createNotificationPreferences} from './notification-preferences.js';
const parse=v=>typeof v==='string'?JSON.parse(v):v||{};
const fail=(status,message)=>{throw Object.assign(new Error(message),{status,adminMessage:({403:'无权操作该群组或该功能已关闭。',404:'群组或内容不存在。',409:'状态已变更，请刷新后重试。',422:'请检查输入内容。'}[status])});};
export const groupFeatureDefaults={messageBoard:true,photoAlbums:true,mailingList:true,memberIntroductions:true};
const kindFeature={board:'messageBoard',photo:'photoAlbums',announcement:'mailingList',introduction:'memberIntroductions'};
const clean=(v,max,required=false)=>{if(typeof v!=='string'||v.length>max||required&&!v.trim()||/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/.test(v))fail(422,'Enter valid text.');return v.trim();};
export function createGroupFeatures(db,{community,policy,access}){
 const preferences=createNotificationPreferences(db);
 async function group(id,actor,{owner=false,member=false}={}){
  const g=await db.prepare('SELECT * FROM groups WHERE id=?').get(id);
  if(!g||await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='group' AND entity_id=? AND status='disabled'").get(id))fail(404,'Group unavailable.');
  const details=await community.details('group',id);if(details.dissolvedAt)fail(404,'Group unavailable.');
  const c=await policy.context(actor.user?.id||0);
  if(!actor.admin&&(owner?g.owner_id!==actor.user?.id:member?!c.isMember(id):!c.canGroup(id)))fail(403,owner?'Only the group owner can change group settings.':'Join this group to continue.');
  return {...g,...details,features:{...groupFeatureDefaults,...details.features},canManage:!!actor.admin||g.owner_id===actor.user?.id,canPost:!!actor.admin||c.isMember(id)};
 }
 async function view(id,actor){const g=await group(id,actor,{owner:true});const members=Number((await db.prepare('SELECT COUNT(*) AS n FROM group_members WHERE group_id=?').get(id)).n);return {group:{id:g.id,ownerId:g.owner_id,name:g.name,description:g.description,city:g.city,cover:g.cover,coverURL:g.coverURL||'',members,topics:g.topics||[],country:g.country||'United States',zipCode:g.zipCode||'',videoURL:g.videoURL||'',memberLabel:g.memberLabel||'Members',slug:g.slug||'',approval:!!g.approval,requirePhoto:!!g.requirePhoto,private:!!g.private,welcome:g.welcome||'',features:g.features}};}
 async function save(id,data,actor){
  if(!data||Array.isArray(data)||!Object.keys(data).length||Object.keys(data).some(k=>!['basic','approval','requirePhoto','welcome','private','confirmation','features'].includes(k)))fail(422,'Invalid group settings.');
  await db.withTransaction(async()=>{
   if(actor.user)await lockActiveUser(db,actor.user.id);await db.lockRow('groups',id);const g=await group(id,actor,{owner:true});
   const rules=Object.fromEntries(['approval','requirePhoto','welcome','private','confirmation'].filter(k=>data[k]!==undefined).map(k=>[k,data[k]]));
   if(Object.keys(rules).length){await access.configure(id,rules,actor);if(!g.private&&data.private===true)await community.groupNotice(id,actor.user?.id||0,'group_privacy','Group privacy updated',g.name+' is now a private group.','group',{id,groupId:id});}
   const next=await community.details('group',id);
   if(data.features!==undefined){if(!data.features||Array.isArray(data.features)||Object.keys(data.features).some(k=>!Object.hasOwn(groupFeatureDefaults,k)||typeof data.features[k]!=='boolean'))fail(422,'Invalid group features.');next.features={...g.features,...data.features};}
   if(data.basic!==undefined){const b=data.basic;if(!b||Array.isArray(b)||Object.keys(b).some(k=>!['name','description','city','cover','coverURL','topics','country','zipCode','videoURL','memberLabel','slug'].includes(k)))fail(422,'Invalid group information.');
    const name=b.name===undefined?g.name:clean(b.name,120,true),city=b.city===undefined?g.city:clean(b.city,120,true),description=b.description===undefined?g.description:clean(b.description,3000,true),cover=b.cover??g.cover;
    if(!Number.isInteger(cover)||cover<1||cover>15)fail(422,'Choose a valid cover.');
    if(await db.prepare('SELECT id FROM groups WHERE name=? AND id<>?').get(name,id))fail(409,'A group already uses this name.');
    for(const [key,max] of Object.entries({country:100,zipCode:20,videoURL:500,memberLabel:60,slug:80}))if(b[key]!==undefined)next[key]=clean(b[key],max);
    if(next.videoURL){let u;try{u=new URL(next.videoURL);}catch{fail(422,'Enter a valid video link.');}if(u.protocol!=='https:'||!/(^|\.)(youtube\.com|youtu\.be|vimeo\.com)$/.test(u.hostname))fail(422,'Use an HTTPS YouTube or Vimeo link.');}
    if(next.slug){if(!/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(next.slug))fail(422,'Use lowercase letters, numbers and hyphens for the group URL.');if(await db.prepare("SELECT entity_id FROM entity_details WHERE entity_type='group' AND entity_id<>? AND JSON_EXTRACT(detail_json,'$.slug')=?").get(id,next.slug))fail(409,'This group URL is already used.');}
    if(b.topics!==undefined){if(!Array.isArray(b.topics)||b.topics.length>15)fail(422,'Choose up to 15 topics.');next.topics=[...new Set(b.topics.map(v=>clean(v,80,true)))];}
    if(b.coverURL!==undefined){const m=/^\/media\/covers\/([a-f0-9-]{36})\.webp$/.exec(b.coverURL);if(b.coverURL&&(!m||!await db.prepare('SELECT id FROM media_files WHERE id=? AND user_id=?').get(m[1],g.owner_id)))fail(422,'Choose a cover uploaded by the group owner.');next.coverURL=b.coverURL;}
    await db.prepare('UPDATE groups SET name=?,city=?,description=?,cover=? WHERE id=?').run(name,city,description,cover,id);
   }
   await community.saveDetails('group',id,next);
  });return view(id,actor);
 }
 async function list(id,kind,page,actor){
  if(!Object.hasOwn(kindFeature,kind)||!Number.isSafeInteger(page)||page<1||page>10000)fail(422,'Invalid group content filter.');
  const g=await group(id,actor);if(!g.features[kindFeature[kind]]&&!actor.admin)fail(403,'The organizer has turned off this group feature.');
  const uid=actor.user?.id||0;const where="e.group_id=? AND e.kind=?"+(actor.admin?'':" AND e.status='active' AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=e.user_id AND m.status IN ('banned','deleted')) AND NOT EXISTS(SELECT 1 FROM blocks b WHERE (b.user_id=? AND b.blocked_id=e.user_id) OR (b.blocked_id=? AND b.user_id=e.user_id))");
  const args=[id,kind,...(actor.admin?[]:[uid,uid])];const total=Number((await db.prepare('SELECT COUNT(*) AS n FROM group_entries e WHERE '+where).get(...args)).n);
  const rows=await db.prepare('SELECT e.*,u.profile_json FROM group_entries e LEFT JOIN users u ON u.id=e.user_id WHERE '+where+' ORDER BY e.id DESC LIMIT 20 OFFSET ?').all(...args,(page-1)*20);
  return {group:{id,name:g.name,features:g.features,canPost:g.canPost&&(kind!=='announcement'||g.canManage),canManage:g.canManage},items:rows.map(r=>{const p=parse(r.profile_json);return {id:r.id,userId:r.user_id,kind:r.kind,body:r.body,url:r.url,status:r.status,createdAt:r.created_at,name:p.name||'Numie member',avatar:p.avatar||'',avatarPreset:p.avatarPreset||0,canDelete:!!actor.admin||g.canManage||uid===r.user_id};}),total,page,hasMore:page*20<total};
 }
 async function post(id,data,actor){
  if(!data||!Object.hasOwn(kindFeature,data.kind)||typeof data.clientId!=='string'||!/^[-a-zA-Z0-9_]{16,80}$/.test(data.clientId)||Object.keys(data).some(k=>!['kind','clientId','body','url'].includes(k)))fail(422,'Invalid group post.');
  const body=clean(data.body||'',2000,data.kind!=='photo');
  return db.withTransaction(async()=>{const userId=actor.user?.id||actor.authorId;if(!Number.isSafeInteger(userId)||!await lockActiveUser(db,userId))fail(404,'User unavailable.');await db.lockRow('groups',id);const g=await group(id,actor,{member:true});
   if(!g.features[kindFeature[data.kind]])fail(403,'The organizer has turned off this group feature.');if(data.kind==='announcement'&&!g.canManage)fail(403,'Only the group owner can publish mailing-list updates.');
   const old=await db.prepare('SELECT * FROM group_entries WHERE group_id=? AND user_id=? AND client_id=?').get(id,userId,data.clientId);
   if(old){if(old.kind!==data.kind||old.body!==body||old.url!==(data.url||''))fail(409,'This request was already used for different content.');return {id:old.id,duplicate:true};}
   if(Number((await db.prepare('SELECT COUNT(*) AS n FROM group_entries WHERE user_id=? AND created_at>?').get(userId,new Date(Date.now()-60000).toISOString())).n)>=10)fail(429,'Please wait before posting again.');
   let url='';if(data.kind==='photo'){url=data.url;const m=typeof url==='string'&&/^\/media\/photos\/([a-f0-9-]{36})\.webp$/.exec(url);if(!m||!await db.prepare("SELECT f.id FROM media_files f JOIN media_kinds k ON k.file_id=f.id AND k.kind='photo' WHERE f.id=? AND f.user_id=?").get(m[1],userId))fail(422,'Choose your own uploaded photo.');}else if(data.url)fail(422,'Only photo posts accept an image.');
   const result=await db.prepare('INSERT INTO group_entries(group_id,user_id,kind,body,url,client_id,created_at) VALUES(?,?,?,?,?,?,?)').run(id,userId,data.kind,body,url,data.clientId,new Date().toISOString());
   const type=data.kind==='announcement'?'group_announcement':data.kind==='photo'?'group_photo':data.kind==='introduction'?'group_introduction':'group_post';
   await community.groupNotice(id,userId,type,data.kind==='announcement'?'Group update':'New activity in '+g.name,body||'A new photo was shared.','groupFeatures',{id,groupId:id,kind:data.kind});
   return {id:Number(result.lastInsertRowid)};
  });
 }
 async function moderate(id,entryId,data,actor){if(!['active','hidden'].includes(data.status))fail(422,'Invalid content state.');await db.withTransaction(async()=>{await db.lockRow('groups',id);const g=await group(id,actor,{member:!actor.admin});const e=await db.prepare('SELECT * FROM group_entries WHERE id=? AND group_id=?').get(entryId,id);if(!e)fail(404,'Content unavailable.');if(!actor.admin&&!g.canManage&&e.user_id!==actor.user?.id)fail(403,'Only the author or owner can remove this content.');if(data.status==='active'&&!g.canManage)fail(403,'Only the owner can restore content.');await db.prepare('UPDATE group_entries SET status=? WHERE id=?').run(data.status,entryId);});return {saved:true};}
 return {view,save,list,post,moderate,async handle({path,method,user,input,reply,url}){
  const m=/^\/api\/v1\/groups\/(\d+)\/(settings|notification-preferences|entries)(?:\/(\d+))?$/.exec(path);if(!m)return false;if(!user)fail(401,'Please log in.');const id=Number(m[1]),actor={user};
  if(m[2]==='settings'&&!m[3]){if(method==='GET')reply(200,await view(id,actor));else if(method==='PATCH')reply(200,await save(id,await input(),actor));else return false;return true;}
  if(m[2]==='notification-preferences'&&!m[3]){const g=await group(id,actor,{member:true});if(method==='GET')reply(200,{group:{id,name:g.name},preferences:await preferences.groupView(user.id,id)});else if(method==='PATCH')reply(200,{preferences:await preferences.saveGroup(user.id,id,await input())});else return false;return true;}
  if(m[2]==='entries'){if(method==='GET'&&!m[3])reply(200,await list(id,url.searchParams.get('kind')||'board',Number(url.searchParams.get('page')||1),actor));else if(method==='POST'&&!m[3])reply(201,await post(id,await input(),actor));else if(method==='PATCH'&&m[3])reply(200,await moderate(id,Number(m[3]),await input(),actor));else return false;return true;}return false;
 }};
}
