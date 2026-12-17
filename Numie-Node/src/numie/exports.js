import {randomUUID,randomBytes,createHash} from 'node:crypto';
import {mkdir,mkdtemp,writeFile,rm,readdir,stat,rename} from 'node:fs/promises';
import {createReadStream,createWriteStream} from 'node:fs';
import {pipeline} from 'node:stream/promises';
import {resolve,join} from 'node:path';
import {tmpdir} from 'node:os';
import {fileURLToPath} from 'node:url';
import yazl from 'yazl';
import {hashToken} from './auth.js';
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
const uuid=/^[a-f\d-]{36}$/i;
const view=j=>({id:j.id,status:j.status,createdAt:j.created_at,expiresAt:Number(j.expires_at),completedAt:j.completed_at,bytes:Number(j.bytes),records:Number(j.records),mediaCount:Number(j.media_count),missingCount:Number(j.missing_count),error:j.error_text||''});
export async function scopedExportDirectory(db,namespace,base=fileURLToPath(new URL('../../data/exports',import.meta.url))){
 if(!/^[a-zA-Z0-9_-]{1,96}$/.test(namespace))throw new Error('Invalid export storage namespace');
 const root=resolve(base,namespace);await mkdir(root,{recursive:true,mode:0o700});
 for(const row of await db.prepare('SELECT id FROM data_exports').all()){
  if(!uuid.test(row.id))continue;
  try{await stat(join(root,row.id));continue;}catch(error){if(error.code!=='ENOENT')throw error;}
  try{await rename(join(base,row.id),join(root,row.id));}catch(error){if(!['ENOENT','EEXIST','ENOTEMPTY'].includes(error.code))throw error;}
 }
 return root;
}
export async function createDataExports(db,{security,media,directory,ephemeral=false,namespace='local'}={}){
 const root=directory?resolve(directory):ephemeral?await mkdtemp(join(tmpdir(),'numie-exports-')):await scopedExportDirectory(db,namespace,process.env.NUMIE_EXPORT_DIR); 
 await mkdir(root,{recursive:true,mode:0o700});
 // Jobs cannot retain an authenticated download grant across a process restart.
 await db.prepare("UPDATE data_exports SET status='failed',access_hash=NULL,error_text='Export interrupted. Please create a new copy.' WHERE status IN ('queued','processing')").run();
 let closing=false,running=null,cleanup=null;
 const folder=id=>{if(!uuid.test(id))throw new Error('Invalid export ID');return join(root,id);};
 const erase=id=>rm(folder(id),{recursive:true,force:true});
 async function sweep(){
  for(const j of await db.prepare("SELECT e.id,e.status,e.expires_at,e.credential_hash,u.password_hash FROM data_exports e JOIN users u ON u.id=e.user_id").all()){
   const invalid=Number(j.expires_at)<=Date.now()||j.credential_hash!==hashToken(j.password_hash||'');
   if(invalid&&['queued','processing','ready'].includes(j.status))await db.prepare("UPDATE data_exports SET status='expired',access_hash=NULL WHERE id=?").run(j.id);
   if(!invalid&&j.status==='ready')try{await stat(join(folder(j.id),'archive.zip'));}catch(error){
    if(error.code!=='ENOENT')throw error;
    await db.prepare("UPDATE data_exports SET status='failed',access_hash=NULL,error_text='Export file is no longer available. Create a new copy.' WHERE id=? AND status='ready'").run(j.id);await erase(j.id);
   }
   if(invalid||['cancelled','expired','failed'].includes(j.status))await erase(j.id);
  }
  for(const name of await readdir(root)){if(!uuid.test(name))continue;if(!await db.prepare('SELECT id FROM data_exports WHERE id=?').get(name))await erase(name);}
 }
 async function current(id){return db.prepare('SELECT e.*,u.password_hash FROM data_exports e JOIN users u ON u.id=e.user_id WHERE e.id=?').get(id);}
 async function valid(j){if(!j)return false;if(j.credential_hash!==hashToken(j.password_hash||'')||Number(j.expires_at)<=Date.now())return false;return !await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='user' AND entity_id=? AND status IN ('deleted','banned')").get(j.user_id);}
 async function build(job){
  const dir=folder(job.id);await mkdir(join(dir,'media'),{recursive:true,mode:0o700});
  try{
   let records=1,bytes=0,jsonBytes=0;const started=Date.now();const files=[],missing=[];const data={format:'Numie personal data',version:1,generatedAt:new Date().toISOString()};
   await db.withReadSnapshot(async()=>{
    const own=await db.prepare('SELECT id,email,profile_json,settings_json,created_at FROM users WHERE id=?').get(job.user_id);
    data.account={id:own.id,email:own.email,profile:typeof own.profile_json==='string'?JSON.parse(own.profile_json):own.profile_json||{},settings:typeof own.settings_json==='string'?JSON.parse(own.settings_json):own.settings_json||{},createdAt:own.created_at};
    const queries={
     appleAccountEvents:['SELECT type,event_at,received_at,applied FROM apple_identity_events WHERE user_id=?',1],
     groups:['SELECT id,name,description,city,cover FROM groups WHERE owner_id=?',1],
     organizerRoles:['SELECT group_id,created_at FROM group_staff WHERE user_id=?',1],
     joinRequests:['SELECT group_id,status,created_at,updated_at FROM group_join_requests WHERE user_id=?',1],
     invitations:['SELECT group_id,user_id,sender_id,status,expires_at,created_at,updated_at FROM group_invitations WHERE user_id=? OR sender_id=?',2],
     memberships:['SELECT group_id,role FROM group_members WHERE user_id=?',1],
     hostedEvents:['SELECT id,group_id,title,date,time,location,description,category,cover,capacity FROM events WHERE host_id=?',1],
     registrations:['SELECT event_id,guests,ticket_id,created_at FROM registrations WHERE user_id=?',1],
     waitlist:['SELECT event_id,guests,created_at FROM event_waitlist WHERE user_id=?',1],
     checkins:['SELECT event_id,checked_at FROM event_checkins WHERE user_id=?',1],
     savedEvents:['SELECT event_id FROM favorites WHERE user_id=?',1],
     drafts:['SELECT * FROM user_drafts WHERE user_id=?',1],
     messages:['SELECT id,sender_id,recipient_id,text,created_at,read_at FROM messages WHERE sender_id=? OR recipient_id=?',2],
     friendRequests:['SELECT sender_id,recipient_id,status FROM friend_requests WHERE sender_id=? OR recipient_id=?',2],
     blockedAccounts:['SELECT blocked_id FROM blocks WHERE user_id=?',1],
     archivedConversations:['SELECT person_id,created_at FROM conversation_archives WHERE user_id=?',1],
     notifications:['SELECT id,type,title,body,route,params_json,read_at,created_at FROM notifications WHERE user_id=?',1],
     groupPosts:['SELECT id,group_id,kind,body,url,status,created_at FROM group_entries WHERE user_id=?',1],
     liveComments:['SELECT id,room_id,text,created_at FROM live_comments WHERE user_id=?',1],
     commentLikes:['SELECT comment_id,created_at FROM event_comment_likes WHERE user_id=?',1],
     comments:['SELECT id,event_id,text,created_at FROM event_comments WHERE user_id=?',1],
     photos:['SELECT p.id,p.event_id,p.url,p.created_at,x.caption FROM event_photos p JOIN event_photo_posts x ON x.photo_id=p.id WHERE x.user_id=?',1],
     wallet:['SELECT id,delta,reason,transaction_id,created_at FROM wallet_ledger WHERE user_id=?',1],
     purchases:['SELECT transaction_id,product_id,coins,status,environment,created_at FROM iap_transactions WHERE user_id=?',1],
     submittedReports:['SELECT id,entity_type,entity_id,reason,body,status,created_at,updated_at FROM user_reports WHERE user_id=?',1],
     uploads:['SELECT id,filename,mime,bytes,created_at FROM media_files WHERE user_id=?',1]
    };
    for(const [name,[sql,count]] of Object.entries(queries)){
     const rows=[];
     for(let offset=0;;offset+=500){
      if(Date.now()-started>300000)fail(413,'This account needs an assisted export. Please contact support.');
      const page=await db.prepare(sql+' LIMIT 500 OFFSET '+offset).all(...Array(count).fill(job.user_id));
      jsonBytes+=Buffer.byteLength(JSON.stringify(page));
      if(jsonBytes>24*1024*1024||rows.length+page.length>50000)fail(413,'This account needs an assisted export. Please contact support.');
      rows.push(...page);if(page.length<500)break;
     }
     records+=rows.length;data[name]=rows;
    }
    for(const row of data.uploads){
     bytes+=Number(row.bytes);if(bytes>256*1024*1024)fail(413,'This account needs an assisted media export. Please contact support.');
     const name=await media.copyForExport(row,join(dir,'media'));
     if(name)files.push({path:'media/'+name,bytes:Number(row.bytes)});else missing.push({id:row.id,reason:'Original file is no longer available'});
    }
   });
   data.media={files,missing};data.references='Other account IDs identify participants; other users’ private account information is excluded.';
   const json=JSON.stringify(data,null,2);if(Buffer.byteLength(json)>64*1024*1024)fail(413,'This account needs an assisted export. Please contact support.');
   await writeFile(join(dir,'data.json'),json,{mode:0o600,flag:'wx'});
   const zip=new yazl.ZipFile();zip.addFile(join(dir,'data.json'),'data.json');for(const f of files)zip.addFile(join(dir,f.path),f.path);zip.end();
   await pipeline(zip.outputStream,createWriteStream(join(dir,'archive.zip'),{flags:'wx',mode:0o600}));
   const digest=createHash('sha256');for await(const chunk of createReadStream(join(dir,'archive.zip')))digest.update(chunk);
   const size=(await stat(join(dir,'archive.zip'))).size;
   const fresh=await current(job.id);if(!await valid(fresh)||fresh.status!=='processing'){await erase(job.id);return;}
   await db.prepare("UPDATE data_exports SET status='ready',completed_at=?,bytes=?,sha256=?,records=?,media_count=?,missing_count=? WHERE id=? AND status='processing'").run(new Date().toISOString(),size,digest.digest('hex'),records,files.length,missing.length,job.id);
   await rm(join(dir,'data.json'),{force:true});await rm(join(dir,'media'),{force:true,recursive:true});
  }catch(error){console.error('Data export generation failed:',error.code||error.name);await db.prepare("UPDATE data_exports SET status='failed',access_hash=NULL,error_text=? WHERE id=? AND status IN ('queued','processing')").run(error.status===413?error.message:'Unable to prepare the export. Please try again.',job.id);await erase(job.id);}
 }
 function schedule(){if(closing||running)return;running=(async()=>{while(!closing){const j=await db.prepare("SELECT * FROM data_exports WHERE status='queued' ORDER BY created_at LIMIT 1").get();if(!j)break;await db.prepare("UPDATE data_exports SET status='processing' WHERE id=? AND status='queued'").run(j.id);await build(j);}})().catch(e=>console.error('Data export worker:',e.code||e.message)).finally(()=>{running=null;});}
 await sweep();const timer=setInterval(()=>{if(!running&&!cleanup)cleanup=sweep().catch(e=>console.error('Export cleanup:',e.code)).finally(()=>{cleanup=null;});},60000);timer.unref();
 return {
  async close(){closing=true;clearInterval(timer);if(running)await running;if(cleanup)await cleanup;if(ephemeral)await rm(root,{recursive:true,force:true});},
  async handle({path,method,user,request,response,input,reply}){
   if(!path.startsWith('/api/v1/me/exports'))return false;
   if(!user)fail(401,'Please log in to continue');
   const match=/^\/api\/v1\/me\/exports(?:\/([a-f\d-]{36})(?:\/(access|file))?)?$/.exec(path);if(!match)return false;
   const id=match[1],action=match[2];
   if(!id&&method==='GET'){await db.prepare("UPDATE data_exports SET status='expired',access_hash=NULL WHERE user_id=? AND expires_at<=? AND status IN ('queued','processing','ready')").run(user.id,Date.now());const rows=await db.prepare('SELECT * FROM data_exports WHERE user_id=? ORDER BY created_at DESC LIMIT 10').all(user.id);reply(200,{exports:rows.map(view)});return true;}
   let job=id?await current(id):null;if(id&&(!job||Number(job.user_id)!==user.id))fail(404,'Export not found');
   if(job&&!await valid(job)){await db.prepare("UPDATE data_exports SET status='expired',access_hash=NULL WHERE id=?").run(id);await erase(id);job.status='expired';}
   if(id&&!action&&method==='GET'){reply(200,{job:view(job)});return true;}
   if(id&&!action&&method==='DELETE'){await db.prepare("UPDATE data_exports SET status='cancelled',access_hash=NULL WHERE id=?").run(id);if(!running)await erase(id);reply(200,{revoked:true});return true;}
   if((!id||action==='access')&&method==='POST'){
    const data=await input();const result=await security.authorizeExport(user,data,request,async account=>{
     if(!id){
      if(typeof data.clientId!=='string'||!uuid.test(data.clientId))fail(422,'A valid request ID is required');
      const previous=await db.prepare('SELECT * FROM data_exports WHERE user_id=? AND client_id=?').get(user.id,data.clientId);if(previous)return {job:view(previous)};
      const active=await db.prepare("SELECT id FROM data_exports WHERE user_id=? AND status IN ('queued','processing')").get(user.id);if(active)fail(409,'An export is already being prepared. Refresh its status.');
      const n=await db.prepare('SELECT COUNT(*) AS n FROM data_exports WHERE user_id=? AND created_at>?').get(user.id,new Date(Date.now()-86400000).toISOString());if(n.n>=3)fail(429,'You can create up to three exports per day.');
      const pending=await db.prepare("SELECT COUNT(*) AS n FROM data_exports WHERE status IN ('queued','processing')").get();if(pending.n>=20)fail(503,'Export service is busy. Please try again later.');
      const identifier=randomUUID();await db.prepare("INSERT INTO data_exports(id,user_id,client_id,status,credential_hash,created_at,expires_at,error_text) VALUES(?,?,?,'queued',?,?,?,'')").run(identifier,user.id,data.clientId,hashToken(account.password_hash||''),new Date().toISOString(),Date.now()+86400000);job=await current(identifier);
     }else if(job.status!=='ready')fail(409,'This export is not available. Create a new copy.');
     const token=randomBytes(32).toString('hex');await db.prepare('UPDATE data_exports SET access_hash=?,access_expires_at=? WHERE id=?').run(hashToken(token),Date.now()+900000,job.id);
     return {job:view(job),accessToken:token};
    });schedule();reply(id?200:202,result);return true;
   }
   if(action==='file'&&method==='GET'){
    if(job.status!=='ready')fail(409,'This export is not available.');
    const token=request.headers['x-numie-export-access'];if(typeof token!=='string'||token.length!==64||hashToken(token)!==job.access_hash||Number(job.access_expires_at)<=Date.now())fail(403,'Verify your identity again to download this export.');
    const location=join(folder(id),'archive.zip');let size;try{size=(await stat(location)).size;}catch{fail(410,'The export file has expired. Create a new copy.');}
    await db.prepare('UPDATE data_exports SET downloaded_at=? WHERE id=?').run(new Date().toISOString(),id);
    response.writeHead(200,{'content-type':'application/zip','content-length':size,'cache-control':'no-store, private','x-content-type-options':'nosniff','x-numie-sha256':job.sha256,'content-disposition':'attachment; filename="Numie-personal-data.zip"'});await pipeline(createReadStream(location),response).catch(()=>response.destroy());return true;
   }
   return false;
  }
 };
}
