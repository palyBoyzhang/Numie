import {fundedFetch} from './support/funded-fetch.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {createApp} from '../src/app.js';
import {createAdminAccount} from '../src/numie/admin.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';

async function fixture(mysql=false){
 let tunnel;if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
 const app=createApp(mysql?{}:{databasePath:':memory:'});const db=(await app.ready).db;
 if(mysql){await db.prepare('DELETE FROM rate_limits').run();await db.prepare('DELETE FROM admin_sessions').run();}
 const password='admin-test-secret-123';await createAdminAccount(db,'admin',password,{reset:mysql});
 await new Promise(r=>app.listen(0,'127.0.0.1',r));const base=`http://127.0.0.1:${app.address().port}`;
 let cookie='';
 const request=async(path,method='GET',body,headers={})=>{const r=await fundedFetch(app,base+path,{method,headers:{'content-type':'application/json','x-numie-admin':'1',...(cookie?{cookie}:{}),...headers},body:body===undefined?undefined:JSON.stringify(body)});return {status:r.status,data:await r.json(),cookie:r.headers.get('set-cookie')};};
 const admin=(p,...args)=>request('/api/admin/v1'+p,...args);
 const appRequest=(p,method='GET',body,token)=>request('/api/v1'+p,method,body,{'x-numie-client':'ios',...(token?{authorization:'Bearer '+token}:{})});
 return {db,admin,appRequest,async login(){const r=await admin('/auth/login','POST',{username:'admin',password});assert.equal(r.status,200,JSON.stringify(r));cookie=r.cookie.split(';')[0];return r;},close:()=>new Promise(r=>app.close(()=>{tunnel?.close();r();}))};
}
async function workflows(mysql=false){
 const password="admin-test-secret-123";const s=await fixture(mysql);try{
  assert.equal((await s.admin('/users')).status,401);
  assert.equal((await s.admin('/auth/login','POST',{username:'admin',password:'wrong'})).status,401);
  assert.equal((await s.admin('/auth/login','POST',{username:'admin',password:'wrong'},{'x-numie-admin':''})).status,403);
  const login=await s.login();assert.match(login.cookie,/HttpOnly/);assert.match(login.cookie,/SameSite=Strict/);
  assert.equal((await s.admin('/overview','GET',undefined,{origin:'https://attacker.invalid'})).status,403);
  const tag=randomUUID();const registration=await s.appRequest('/auth/register','POST',{email:`admin-${tag}@test.invalid`,password:'user-test-123',profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name:`Admin test ${tag}`,city:'Shanghai',bio:'User profile'}});
  assert.equal(registration.status,201);const {userId,sessionToken:token}=registration.data;
  const announcement=await s.admin('/notifications','POST',{userId,title:'Welcome to your community',body:'Find your next good plan.'});assert.equal(announcement.status,201);assert.equal(announcement.data.recipients,1);
  const announcements=await s.appRequest('/notifications','GET',undefined,token);assert.ok(announcements.data.notifications.some(n=>n.type==='announcement'));
  assert.equal((await s.admin('/notifications?q=Welcome')).status,200);assert.equal((await s.admin('/notifications','POST',{userId:-1,title:'Bad',body:'Bad'})).status,422);

  assert.equal((await s.admin('/users','GET',undefined,{'cookie':'',authorization:`Bearer ${token}`})).status,401,'App credentials must not authenticate an administrator');
  const list=await s.admin('/users?q='+encodeURIComponent(tag));assert.equal(list.status,200);assert.equal(list.data.total,1);assert.ok(!JSON.stringify(list.data).includes('password_hash'));assert.equal(list.data.items[0].email,`admin-${tag}@test.invalid`);
  assert.equal((await s.admin('/users?page=-1')).status,422);
  assert.equal((await s.admin('/users?userId=1')).status,422);
  const detail=await s.admin(`/users/${userId}`);assert.equal(detail.data.profile.bio,'User profile');assert.ok(!('password_hash' in detail.data));
  const adjustment={delta:40,reason:'Integration test credit',requestId:randomUUID()};
  const credits=await Promise.all(Array.from({length:4},()=>s.admin(`/users/${userId}/wallet`,'POST',adjustment)));credits.forEach(r=>{assert.equal(r.status,200,JSON.stringify(r));assert.equal(r.data.balance,40);});
  assert.equal((await s.admin(`/users/${userId}/wallet`,'POST',{...adjustment,delta:50})).status,409);
  assert.equal((await s.admin(`/users/${userId}/wallet`,'POST',{delta:-41,reason:'Must not overdraw',requestId:randomUUID()})).status,409);
  assert.equal((await s.admin(`/users/${userId}/wallet`,'POST',{delta:10,reason:'',requestId:randomUUID()})).status,422);
  assert.equal((await s.appRequest('/wallet','GET',undefined,token)).data.balance,40);
  const ledger=await s.admin(`/ledger?userId=${userId}`);assert.equal(ledger.data.total,1);assert.equal(ledger.data.items[0].delta,40);
  const group=await s.appRequest('/groups','POST',{name:`Admin group ${tag}`,city:'Shanghai',description:'A test community'},token);assert.equal(group.status,201);
  const event=await s.appRequest('/events','POST',{groupId:group.data.id,title:`Moderated event ${tag}`,date:'2027-01-03',time:'12:00',location:'Library',description:'Moderation integration test'},token);assert.equal(event.status,201);
  const eventId=event.data.id,groupId=group.data.id;
  assert.equal((await s.admin('/events?q='+encodeURIComponent(tag))).data.total,1);
  assert.equal((await s.admin(`/events/${eventId}`)).data.title,`Moderated event ${tag}`);
  assert.equal((await s.admin(`/groups/${groupId}`)).data.members.length,1);
  assert.equal((await s.admin(`/events/${eventId}/status`,'PATCH',{status:'hidden',reason:'Needs review'})).status,200);
  assert.ok(!(await s.appRequest('/events')).data.events.some(e=>e.id===eventId));
  assert.equal((await s.appRequest(`/events/${eventId}/registration`,'PUT',{guests:0},token)).status,404);
  assert.equal((await s.admin(`/events/${eventId}/status`,'PATCH',{status:'active',reason:'Reviewed'})).status,200);
  assert.ok((await s.appRequest('/events')).data.events.some(e=>e.id===eventId));
  assert.equal((await s.admin(`/groups/${groupId}/status`,'PATCH',{status:'disabled',reason:'Community review'})).status,200);
  const snapshot=await s.appRequest('/bootstrap','GET',undefined,token);assert.ok(!snapshot.data.groups.some(g=>g.id===groupId));assert.ok(!snapshot.data.events.some(e=>e.id===eventId));
  assert.equal((await s.appRequest(`/groups/${groupId}/membership`,'PUT',{},token)).status,404);
  assert.equal((await s.appRequest('/events','POST',{groupId,title:'Blocked',date:'2027-01-03',time:'12:00',location:'L',description:'D'},token)).status,403);
  assert.equal((await s.admin(`/groups/${groupId}/status`,'PATCH',{status:'active',reason:'Restored'})).status,200);
  assert.equal((await s.admin(`/users/${userId}/status`,'PATCH',{status:'banned',reason:'Account review'})).status,200);
  assert.equal((await s.appRequest('/me','GET',undefined,token)).status,401);
  assert.equal((await s.appRequest('/auth/login','POST',{email:`admin-${tag}@test.invalid`,password:'user-test-123'})).status,403);
  assert.equal((await s.admin(`/users/${userId}/status`,'PATCH',{status:'active',reason:'Review completed'})).status,200);
  assert.equal((await s.appRequest('/auth/login','POST',{email:`admin-${tag}@test.invalid`,password:'user-test-123'})).status,200);
  const audit=await s.admin('/audit?q='+encodeURIComponent(String(userId)));assert.ok(audit.data.items.some(r=>r.action==='wallet_adjusted'));assert.ok(audit.data.items.some(r=>r.detail.reason==='Review completed'));assert.ok(!JSON.stringify(audit).includes(password));
  await adminCrud(s,tag);
  const overview=await s.admin('/overview');assert.equal(overview.status,200);assert.equal(overview.data.trend.length,14);assert.ok(overview.data.users>=1);
  assert.equal((await s.admin('/transactions?environment=Fake')).status,422);
  assert.equal((await s.admin('/transactions?environment=Production')).status,200);
  assert.equal((await s.admin('/auth/password','POST',{currentPassword:'wrong',newPassword:'new-secret-1234'})).status,401);
  assert.equal((await s.admin('/auth/password','POST',{currentPassword:password,newPassword:'new-secret-1234'})).status,200);
  assert.equal((await s.admin('/auth/me')).status,401);
  assert.equal((await s.admin('/auth/login','POST',{username:'admin',password})).status,401);
  assert.equal((await s.admin('/auth/login','POST',{username:'admin',password:'new-secret-1234'})).status,200);
 }finally{await s.close();}
}
async function adminCrud(s,tag){
 const account=`console-${tag}@test.invalid`,secret='created-user-test-123';
 const details={birthdate:'1990-06-15',gender:'Prefer not to say',name:'Console created owner',city:'Shanghai',bio:'Created in the management console',interests:['Reading']};
 const created=await s.admin('/users','POST',{email:account,password:secret,profile:details});assert.equal(created.status,201,JSON.stringify(created));const userId=created.data.id;
 assert.equal((await s.admin('/users','POST',{email:account,password:secret,profile:details})).status,409);
 assert.equal((await s.admin('/users','POST',{email:'not-an-email',password:secret,profile:details})).status,422);
 const session=await s.appRequest('/auth/login','POST',{email:account,password:secret});assert.equal(session.status,200);const token=session.data.sessionToken;
 const group=await s.admin('/groups','POST',{name:`Console group ${tag}`,ownerId:userId,city:'Shanghai',description:'A real community created by an administrator',cover:3});assert.equal(group.status,201,JSON.stringify(group));
 const groupId=group.data.id;assert.equal((await s.admin(`/groups/${groupId}`)).data.members[0].role,'owner');
 assert.equal((await s.admin('/groups','POST',{name:'Invalid owner',ownerId:999999999,city:'S',description:'D'})).status,404);
 const plan={title:`Console event ${tag}`,groupId,date:'2027-03-12',time:'12:00 PM',location:'Library',category:'Reading',description:'Bring your favourite book',capacity:2,cover:4};
 const event=await s.admin('/events','POST',plan);assert.equal(event.status,201,JSON.stringify(event));const eventId=event.data.id;
 assert.equal((await s.admin('/events','POST',{...plan,date:'2027-02-30'})).status,422);
 const eventDetails=await s.admin(`/events/${eventId}`);assert.equal(eventDetails.data.host_id,userId);assert.match(eventDetails.data.date,/March/);
 assert.equal((await s.appRequest(`/events/${eventId}/registration`,'PUT',{guests:1},token)).status,200);
 assert.equal((await s.admin(`/events/${eventId}`,'PATCH',{...plan,capacity:1})).status,409);
 assert.equal((await s.admin(`/events/${eventId}`,'PATCH',{...plan,title:'Edited from console',capacity:3})).status,200);
 assert.equal((await s.admin(`/groups/${groupId}`,'PATCH',{name:`Edited group ${tag}`,city:'London',description:'Edited by administrator',cover:5})).status,200);
 const state=(await s.appRequest('/bootstrap','GET',undefined,token)).data;assert.ok(state.events.some(e=>e.id===eventId&&e.title==='Edited from console'&&e.capacity===3));assert.ok(state.groups.some(g=>g.id===groupId&&g.city==='London'&&g.ownerId===userId));
 const reset='reset-user-password-123';assert.equal((await s.admin(`/users/${userId}`,'PATCH',{email:account,password:reset,profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],...details,name:'Edited owner'}})).status,200);
 assert.equal((await s.appRequest('/me','GET',undefined,token)).status,401);
 assert.equal((await s.appRequest('/auth/login','POST',{email:account,password:secret})).status,401);
 assert.equal((await s.appRequest('/auth/login','POST',{email:account,password:reset})).status,200);
 const result=await s.admin(`/users/${userId}`);assert.equal(result.data.hasPassword,1);assert.ok(!JSON.stringify(result).includes(reset));assert.ok(!JSON.stringify(result).includes('password_hash'));
 const log=await s.admin('/audit?q='+userId);assert.ok(log.data.items.some(r=>r.action==='updated'&&r.detail.passwordReset));assert.ok(!JSON.stringify(log).includes(reset));
}
test('administrator authorization, moderation, wallet idempotency and audit trail',()=>workflows());
test('real MySQL admin integration',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>workflows(true));
test('administrator bootstrap is explicit and login attempts are limited',async()=>{
 const s=await fixture();try{
  await assert.rejects(createAdminAccount(s.db,'admin','another-password-123'),e=>e.status===409);
  await assert.rejects(createAdminAccount(s.db,'admin','short'),e=>e.status===422);
  for(let i=0;i<10;i++)assert.equal((await s.admin('/auth/login','POST',{username:'unknown',password:'wrong'})).status,401);
  assert.equal((await s.admin('/auth/login','POST',{username:'admin',password:'admin-test-secret-123'})).status,429);
 }finally{await s.close();}
});
