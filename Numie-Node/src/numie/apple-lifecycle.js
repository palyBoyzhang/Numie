import {hashToken,lockActiveUser} from './auth.js';
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
const revocations=new Set(['consent-revoked','account-deleted']);
export function createAppleLifecycle(db,apple){
 async function state(subject,userId=null){
  const key=hashToken(subject);await db.prepare("INSERT OR IGNORE INTO apple_identity_states(subject_hash,user_id,status,updated_at) VALUES(?,?,'unknown',?)").run(key,userId,new Date().toISOString());
  return db.prepare('SELECT * FROM apple_identity_states WHERE subject_hash=?'+(db.dialect==='mysql'?' FOR UPDATE':'')).get(key);
 }
 async function recordLogin(user,identity){
  const row=await state(identity.subject,user.id),issuedAt=identity.issuedAt??Math.floor(Date.now()/1000);
  if(row.revoked_at&&issuedAt<=Number(row.revoked_at))fail(401,'Apple authorization changed. Sign in with Apple again.');
  await db.prepare("UPDATE apple_identity_states SET user_id=?,status='authorized',status_event_at=?,updated_at=? WHERE subject_hash=?").run(user.id,Math.max(issuedAt,Number(row.status_event_at)),new Date().toISOString(),hashToken(identity.subject));
  await db.prepare('UPDATE apple_identity_events SET user_id=? WHERE subject_hash=? AND user_id IS NULL').run(user.id,hashToken(identity.subject));
  return {method:'apple',appleUser:identity.subject,authenticatedAt:issuedAt};
 }
 async function receive(payload){
  const event=await apple.notification(payload),payloadHash=hashToken(payload),key=hashToken(event.subject),jti=hashToken(event.id);
  return db.withTransaction(async()=>{
   const linked=await db.prepare("SELECT user_id FROM auth_identities WHERE provider='apple' AND subject=?").get(event.subject);
   if(linked)await db.lockRow('users',linked.user_id);
   const row=await state(event.subject,linked?.user_id||null),prior=await db.prepare('SELECT payload_hash FROM apple_identity_events WHERE jti_hash=?').get(jti);
   if(prior){if(prior.payload_hash!==payloadHash)fail(409,'Conflicting Apple notification');return {received:true,duplicate:true};}
   const known=revocations.has(event.type)||['email-enabled','email-disabled'].includes(event.type),now=new Date().toISOString();let applied=false;
   if(revocations.has(event.type)){
    // Keep the historical cutoff even after a later, freshly verified Apple login.
    const latest=event.eventAt>=Number(row.status_event_at);
    await db.prepare('UPDATE apple_identity_states SET user_id=?,revoked_at=?,status=?,status_event_at=?,updated_at=? WHERE subject_hash=?').run(linked?.user_id||row.user_id,Math.max(Number(row.revoked_at),event.eventAt),latest?event.type:row.status,Math.max(Number(row.status_event_at),event.eventAt),now,key);
    if(linked){
     const sessions=await db.prepare("SELECT s.token_hash,a.method,a.apple_subject,a.authenticated_at FROM sessions s LEFT JOIN session_auth a ON a.token_hash=s.token_hash WHERE s.user_id=?").all(linked.user_id);
     for(const session of sessions)if(!session.method||(session.method==='apple'&&session.apple_subject===event.subject&&Number(session.authenticated_at)<=event.eventAt))await db.prepare('DELETE FROM sessions WHERE token_hash=?').run(session.token_hash);
     await db.prepare('DELETE FROM apple_challenges WHERE user_id=?').run(linked.user_id);
     await db.prepare('DELETE FROM apple_security_challenges WHERE user_id=?').run(linked.user_id);
    }
    if(event.type==='account-deleted'&&event.eventAt>=Number(row.email_event_at))await db.prepare("UPDATE apple_identity_states SET email_forwarding='disabled',email_event_at=? WHERE subject_hash=?").run(event.eventAt,key);
    applied=true;
   }else if(known&&event.eventAt>=Number(row.email_event_at)){
    await db.prepare('UPDATE apple_identity_states SET user_id=?,email_forwarding=?,email_event_at=?,updated_at=? WHERE subject_hash=?').run(linked?.user_id||row.user_id,event.type==='email-enabled'?'enabled':'disabled',event.eventAt,now,key);applied=true;
   }
   await db.prepare('INSERT INTO apple_identity_events(jti_hash,payload_hash,subject_hash,user_id,type,event_at,received_at,applied) VALUES(?,?,?,?,?,?,?,?)').run(jti,payloadHash,key,linked?.user_id||null,event.type,event.eventAt,now,applied?1:0);
   return {received:true,ignored:!known};
  });
 }
 async function details(userId){
  const linked=await db.prepare("SELECT subject FROM auth_identities WHERE provider='apple' AND user_id=?").get(userId),key=linked?hashToken(linked.subject):'';
  const row=key?await db.prepare('SELECT * FROM apple_identity_states WHERE subject_hash=?').get(key):await db.prepare('SELECT * FROM apple_identity_states WHERE user_id=? ORDER BY updated_at DESC LIMIT 1').get(userId);
  const events=await db.prepare('SELECT type,event_at,received_at,applied FROM apple_identity_events WHERE user_id=? OR subject_hash=? ORDER BY event_at DESC LIMIT 10').all(userId,row?.subject_hash||key);
  return {linked:Boolean(linked),status:row?.status||'unknown',emailForwarding:row?.email_forwarding||'unknown',updatedAt:row?.updated_at||null,events:events.map(e=>({type:e.type,eventAt:Number(e.event_at),receivedAt:e.received_at,applied:Boolean(e.applied)}))};
 }
 async function requireForwarding(user){
  const identities=await db.prepare("SELECT subject,email FROM auth_identities WHERE provider='apple' AND user_id=?").all(user.id);
  for(const identity of identities)if(identity.email&&identity.email===user.email){const row=await db.prepare('SELECT email_forwarding FROM apple_identity_states WHERE subject_hash=?').get(hashToken(identity.subject));if(row?.email_forwarding==='disabled')fail(409,'Apple email forwarding is off. Use Apple to verify your account or update your email address.');}
 }
 return {recordLogin,receive,details,requireForwarding};
}
