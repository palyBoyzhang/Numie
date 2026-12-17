const parse=v=>typeof v==='string'?JSON.parse(v):v||{};
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
export const emailPreferenceDefaults={emailMessages:false,emailComments:false,emailPhotos:false,emailProductNews:false};
export const notificationKeys=['notifications','emailUpdates',...Object.keys(emailPreferenceDefaults),'eventReminders','newEventAnnouncements','messages','friendRequests','photosComments'];
export const groupNotificationDefaults={enabled:true,photosComments:true,newEventAnnouncements:true};
export function validateNotificationPreferences(data,group=false){
 const keys=group?Object.keys(groupNotificationDefaults):notificationKeys;
 if(!data||Array.isArray(data)||!Object.keys(data).length||Object.keys(data).some(k=>!keys.includes(k)||typeof data[k]!=='boolean'))fail(422,'Choose valid notification preferences.');
 return data;
}
export function notificationCategory(type){
 if(['message','new_message'].includes(type))return 'messages';
 if(type.startsWith('friend'))return 'friendRequests';
 if(type==='event_reminder')return 'eventReminders';
 if(/comment|photo|like|group_post|group_introduction/.test(type))return 'photosComments';
 return 'newEventAnnouncements';
}
export function createNotificationPreferences(db){
 async function settings(userId){return parse((await db.prepare('SELECT settings_json FROM users WHERE id=?').get(userId))?.settings_json);}
 async function view(userId){const s=await settings(userId);return {preferences:Object.fromEntries(notificationKeys.map(k=>[k,Object.hasOwn(emailPreferenceDefaults,k)?s[k]===true:s[k]!==false])),groups:s.groupNotifications||{}};}
 async function save(userId,data){validateNotificationPreferences(data);return db.withTransaction(async()=>{await db.lockRow('users',userId);const s=await settings(userId);await db.prepare('UPDATE users SET settings_json=? WHERE id=?').run(JSON.stringify({...s,...data}),userId);return view(userId);});}
 async function groupView(userId,groupId){const s=await settings(userId);return {...groupNotificationDefaults,...s.groupNotifications?.[String(groupId)]};}
 async function saveGroup(userId,groupId,data){validateNotificationPreferences(data,true);return db.withTransaction(async()=>{await db.lockRow('users',userId);const s=await settings(userId),groups={...s.groupNotifications,[String(groupId)]:{...groupNotificationDefaults,...s.groupNotifications?.[String(groupId)],...data}};await db.prepare('UPDATE users SET settings_json=? WHERE id=?').run(JSON.stringify({...s,groupNotifications:groups}),userId);return groups[String(groupId)];});}
 async function notify(userId,type,title,body,route,params={}){
  const s=await settings(userId),category=notificationCategory(type);
  const essential=['group_welcome','group_joined','group_invitation','group_request','event_cancelled','group_privacy','event_registered','event_waitlist','waitlist_promoted','registration','waitlist','waitlist_confirmed'].includes(type);
  let groupId=Number(params.groupId||(['group','groupWelcome','groupFeatures'].includes(route)?params.id:0));
  if(!groupId&&route==='event'&&params.id)groupId=Number((await db.prepare('SELECT group_id FROM events WHERE id=?').get(params.id))?.group_id||0);
  const g={...groupNotificationDefaults,...s.groupNotifications?.[String(groupId)]};
  if(!essential&&groupId&&(!g.enabled||g[category]===false))return {lastInsertRowid:0,changes:0,suppressed:true};
  const result=await db.prepare('INSERT INTO notifications(user_id,type,title,body,route,params_json,created_at) VALUES(?,?,?,?,?,?,?)').run(userId,type,title,body,route,JSON.stringify(params),new Date().toISOString());
  const push=s.notifications!==false&&(essential||s[category]!==false);
  const emailKey=['message','new_message','reply'].includes(type)?'emailMessages':/photo/.test(type)?'emailPhotos':/comment|like/.test(type)?'emailComments':type==='product_news'?'emailProductNews':null;
  const emailRequested=s.emailUpdates!==false&&(type==='group_announcement'||emailKey&&s[emailKey]===true);
  await db.prepare('INSERT INTO notification_delivery(notification_id,category,push_status,email_status) VALUES(?,?,?,?)').run(result.lastInsertRowid,category,push?'unconfigured':'disabled',emailRequested?'unconfigured':'not_requested');
  return result;
 }
 async function remind(userId){
  return db.withTransaction(async()=>{await db.lockRow('users',userId);const s=await settings(userId);if(s.eventReminders===false)return;
   const rows=await db.prepare("SELECT e.id,e.title,e.group_id,d.detail_json FROM registrations r JOIN events e ON e.id=r.event_id JOIN entity_details d ON d.entity_type='event' AND d.entity_id=e.id WHERE r.user_id=? AND NOT EXISTS(SELECT 1 FROM notifications n WHERE n.user_id=? AND n.type='event_reminder' AND JSON_EXTRACT(n.params_json,'$.id')=e.id) AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE (m.entity_type='group' AND m.entity_id=e.group_id AND m.status='disabled') OR (m.entity_type='event' AND m.entity_id=e.id AND m.status='hidden'))").all(userId,userId);
   const now=Date.now();for(const row of rows){const d=parse(row.detail_json),start=Date.parse(d.startAt);if(d.status!=='cancelled'&&start>now&&start<=now+86400000)await notify(userId,'event_reminder','Your plan is coming up',row.title,'event',{id:row.id,groupId:row.group_id});}
  });
 }
 return {view,save,groupView,saveGroup,notify,remind};
}
