import assert from 'node:assert/strict';
import {randomUUID,randomBytes} from 'node:crypto';
import {openDatabase} from '../src/numie/database.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
assert.equal(process.env.MYSQL_DATABASE,'numie_prod');
const base=process.env.NUMIE_VERIFY_BASE_URL||'http://127.0.0.1:3401';
const marker=randomUUID(),email=`connection-check-${marker}@test.invalid`,password=randomBytes(24).toString('hex');
let db,tunnel,userId;
const request=async(path,method='GET',body,token)=>{const response=await fetch(base+'/api/v1'+path,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(token?{authorization:'Bearer '+token}:{})},body:body===undefined?undefined:JSON.stringify(body),signal:AbortSignal.timeout(20000)});const data=await response.json();assert.ok(response.ok,`API ${path}: HTTP ${response.status}`);return data;};
try{
 tunnel=await startDatabaseTunnel();db=await openDatabase();
 const account=await request('/auth/register','POST',{email,password,profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name:'Connection verification',city:'Shanghai',bio:'Temporary check'}});userId=account.userId;let token=account.sessionToken;
 const group=await request('/groups','POST',{name:'Connection check '+marker,city:'Shanghai',description:'Temporary verification'},token);
 const event=await request('/events','POST',{groupId:group.id,title:'Connection verification',date:'2027-01-03',time:'12:00',location:'Library',description:'Temporary verification',capacity:2},token);
 await request(`/events/${event.id}/registration`,'PUT',{guests:1},token);await request(`/events/${event.id}/favorite`,'PUT',{},token);
 const ticket=await request(`/events/${event.id}/registration`,'GET',undefined,token);assert.ok(ticket.ticket.ticket_id);
 await request('/me/settings','PATCH',{notifications:false},token);await request('/me/draft','PUT',{draft:{title:'MySQL persistence check'}},token);
 await request('/auth/logout','POST',{},token);
 token=(await request('/auth/login','POST',{email,password})).sessionToken;
 const state=await request('/bootstrap','GET',undefined,token);assert.equal(state.going[event.id],1);assert.equal(state.settings.notifications,false);assert.equal(state.draft.title,'MySQL persistence check');assert.ok(state.saved.includes(event.id));
 const stored=await db.prepare('SELECT email,password_hash FROM users WHERE id=?').get(userId);assert.equal(stored.email,email);assert.match(stored.password_hash,/^scrypt\$/);
 assert.equal(Number((await db.prepare('SELECT guests FROM registrations WHERE event_id=? AND user_id=?').get(event.id,userId)).guests),1);
 console.log(JSON.stringify({runtimeDatabase:'numie_prod',driver:db.dialect,registration:true,login:true,event:true,guests:true,ticket:true,settings:true,draft:true,favorites:true,persistence:true}));
}finally{
 if(db){
  // Remove only this verification's generated records; no existing account is touched.
  const own=await db.prepare('SELECT id FROM users WHERE email=?').get(email);
  if(own)await db.withTransaction(async()=>{
   userId=own.id;
   for(const table of ['favorites','registrations','user_drafts','sessions','group_members','app_account_tokens'])await db.prepare(`DELETE FROM ${table} WHERE user_id=?`).run(userId);
   await db.prepare('DELETE FROM events WHERE host_id=?').run(userId);await db.prepare('DELETE FROM groups WHERE owner_id=?').run(userId);await db.prepare('DELETE FROM users WHERE id=? AND email=?').run(userId,email);
  });
  await db.close();
 }
 tunnel?.close();
}
