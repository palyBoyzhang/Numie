import {randomBytes,randomUUID,createCipheriv,createDecipheriv} from 'node:crypto';
import {mkdir,readFile,writeFile} from 'node:fs/promises';
import {dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
import {hashToken,readToken,lockActiveUser} from './auth.js';
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
const safeRows=rows=>rows.map(({id,user_id,status,attempts,last_error,created_at,updated_at})=>({id,userId:Number(user_id),status,attempts,lastError:last_error,createdAt:created_at,updatedAt:updated_at}));
export function createAppleSecurity(db,{apple,lifecycle,ephemeral=false,env=process.env}={}){
 let memoryKey=ephemeral?randomBytes(32):null,worker=null,closing=false;
 const keyfile=env.NUMIE_APPLE_TOKEN_KEY_FILE||fileURLToPath(new URL(`../../private/apple-token-${env.MYSQL_DATABASE||'local'}.key`,import.meta.url));
 async function key(create=false){
  if(memoryKey)return memoryKey;
  try{memoryKey=await readFile(keyfile);}catch(error){
   if(error.code!=='ENOENT'||!create)throw new Error('Apple token key unavailable');
   // Never replace a missing key while encrypted jobs still depend on it.
   if(await db.prepare("SELECT id FROM apple_revocations WHERE encrypted_token<>'' LIMIT 1").get())throw new Error('Apple token key unavailable');
   await mkdir(dirname(keyfile),{recursive:true,mode:0o700});
   try{await writeFile(keyfile,randomBytes(32),{flag:'wx',mode:0o600});}catch(e){if(e.code!=='EEXIST')throw e;}
   memoryKey=await readFile(keyfile);
  }
  if(memoryKey.length!==32){memoryKey=null;throw new Error('Invalid Apple token key');}return memoryKey;
 }
 async function encrypt(id,value){const nonce=randomBytes(12),cipher=createCipheriv('aes-256-gcm',await key(true),nonce);cipher.setAAD(Buffer.from(id));const payload=Buffer.concat([cipher.update(JSON.stringify(value),'utf8'),cipher.final()]);return Buffer.concat([nonce,cipher.getAuthTag(),payload]).toString('base64');}
 async function decrypt(id,value){const data=Buffer.from(value,'base64'),cipher=createDecipheriv('aes-256-gcm',await key(),data.subarray(0,12));cipher.setAAD(Buffer.from(id));cipher.setAuthTag(data.subarray(12,28));return JSON.parse(Buffer.concat([cipher.update(data.subarray(28)),cipher.final()]).toString('utf8'));}
 async function identity(userId){return db.prepare("SELECT subject FROM auth_identities WHERE user_id=? AND provider='apple'").get(userId);}
 async function challenge(user,purpose,request){
  if(!['delete','export'].includes(purpose))fail(422,'Choose a valid verification purpose.');
  apple.assertConfigured?.();const linked=await identity(user.id);if(!linked)fail(409,'This account is not linked to Apple.');
  const id=randomUUID(),nonce=randomBytes(32).toString('hex'),now=Date.now();
  await db.withTransaction(async()=>{
   const current=await lockActiveUser(db,user.id);
   await db.prepare('DELETE FROM apple_security_challenges WHERE expires_at<?').run(now-86400000);
   const count=await db.prepare('SELECT COUNT(*) AS n FROM apple_security_challenges WHERE user_id=? AND created_at>?').get(user.id,now-60000);if(Number(count.n)>=5)fail(429,'Too many verification attempts. Please try again later.');
   await db.prepare('UPDATE apple_security_challenges SET consumed_at=? WHERE user_id=? AND purpose=? AND consumed_at IS NULL').run(now,user.id,purpose);
   await db.prepare('INSERT INTO apple_security_challenges(id,user_id,purpose,nonce_hash,subject_hash,credential_hash,session_hash,expires_at,created_at) VALUES(?,?,?,?,?,?,?,?,?)').run(id,user.id,purpose,hashToken(nonce),hashToken(linked.subject),hashToken(current.password_hash||''),hashToken(readToken(request)||''),now+300000,now);
  });return {id,nonce,purpose,expiresIn:300};
 }
 async function authorize(user,proof,purpose,request,action){
  if(!proof||typeof proof.challengeId!=='string'||typeof proof.code!=='string'||!proof.code.length||proof.code.length>10000||typeof proof.identityToken!=='string'||!proof.identityToken.length||proof.identityToken.length>20000)fail(422,'Verify your identity with Apple.');
  const row=await db.withTransaction(async()=>{
   await lockActiveUser(db,user.id);const row=await db.prepare('SELECT * FROM apple_security_challenges WHERE id=?').get(proof.challengeId);
   if(!row||Number(row.user_id)!==user.id||row.purpose!==purpose||row.consumed_at||Number(row.expires_at)<=Date.now()||row.session_hash!==hashToken(readToken(request)||'')||row.credential_hash!==hashToken(user.password_hash||''))fail(403,'Apple verification expired. Please try again.');
   const claim=await db.prepare('UPDATE apple_security_challenges SET consumed_at=? WHERE id=? AND consumed_at IS NULL').run(Date.now(),row.id);if(claim.changes!==1)fail(403,'Apple verification was already used.');return row;
  });
  let verified;try{verified=await apple.verify({code:proof.code,identityToken:proof.identityToken,nonce:row.nonce_hash,requiresRevocation:purpose==='delete'});}catch(error){if(error.status===401)fail(403,'Apple verification failed. Please try again.');throw error;}
  if(hashToken(verified.subject)!==row.subject_hash)fail(403,'Use the Apple Account linked to this Numie account.');
  // Prepare encrypted outbox payload before opening the business transaction.
  let job=null;if(purpose==='delete'){
   if(!verified.revocation?.token||!['refresh_token','access_token'].includes(verified.revocation.type))fail(503,'Apple verification is unavailable. Please try again.');
   const id=randomUUID();job={id,encrypted:await encrypt(id,verified.revocation)};
  }
  return db.withTransaction(async()=>{
   const current=await lockActiveUser(db,user.id),linked=await identity(user.id);
   const session=await db.prepare('SELECT user_id FROM sessions WHERE token_hash=? AND expires_at>?').get(row.session_hash,Date.now());
   if(!linked||hashToken(linked.subject)!==row.subject_hash||!session||Number(session.user_id)!==user.id||hashToken(current.password_hash||'')!==row.credential_hash)fail(403,'Your account changed. Verify with Apple again.');
   try{await lifecycle?.recordLogin(current,verified);}catch(error){if(error.status===401)fail(403,'Apple authorization changed. Verify with Apple again.');throw error;}
   if(job){const now=new Date().toISOString();await db.prepare("INSERT INTO apple_revocations(id,user_id,status,encrypted_token,created_at,updated_at) VALUES(?,?,'pending',?,?,?)").run(job.id,user.id,job.encrypted,now,now);}
   return action(current);
  });
 }
 async function noteMissingToken(userId){if(!await identity(userId))return;if(await db.prepare('SELECT id FROM apple_revocations WHERE user_id=?').get(userId))return;const now=new Date().toISOString();await db.prepare("INSERT INTO apple_revocations(id,user_id,status,encrypted_token,last_error,created_at,updated_at) VALUES(?,?,'authorization_required','','fresh_apple_authorization_unavailable',?,?)").run(randomUUID(),userId,now,now);}
 function retry(userId=null){
  if(closing)return Promise.resolve();if(worker)return worker;
  worker=(async()=>{
   // One bounded pass; no timer or polling. Retry on startup, deletion or explicit admin action.
   const rows=await db.prepare("SELECT * FROM apple_revocations WHERE (status='pending' OR (status='processing' AND lease_until<?))"+(userId?' AND user_id=?':'')+' ORDER BY created_at LIMIT 50').all(Date.now(),...(userId?[userId]:[]));
   for(const job of rows){if(closing)break;const now=Date.now(),claimed=await db.prepare("UPDATE apple_revocations SET status='processing',lease_until=?,attempts=attempts+1 WHERE id=? AND (status='pending' OR (status='processing' AND lease_until<?))").run(now+60000,job.id,now);if(claimed.changes!==1)continue;
    try{const payload=await decrypt(job.id,job.encrypted_token);await apple.revoke(payload);await db.prepare("UPDATE apple_revocations SET status='revoked',encrypted_token='',last_error='',lease_until=0,updated_at=? WHERE id=?").run(new Date().toISOString(),job.id);}
    catch{await db.prepare("UPDATE apple_revocations SET status='pending',last_error='apple_revocation_unavailable',lease_until=0,updated_at=? WHERE id=?").run(new Date().toISOString(),job.id);}
   }
  })().finally(()=>{worker=null;});return worker;
 }
 return {challenge,authorize,noteMissingToken,retry,async linked(userId){return Boolean(await identity(userId));},async list(userId){return safeRows(await db.prepare('SELECT * FROM apple_revocations WHERE user_id=? ORDER BY created_at DESC LIMIT 20').all(userId));},async close(){closing=true;if(worker)await worker;memoryKey=null;}};
}
