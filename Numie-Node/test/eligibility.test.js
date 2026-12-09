import {fundedFetch} from './support/funded-fetch.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {createApp} from '../src/app.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
import {adultCutoff,birthdateStatus,profileEligibility} from '../src/numie/eligibility.js';
import {createAdminAccount} from '../src/numie/admin.js';
const full={name:'Alex River',birthdate:'1990-06-15',gender:'Prefer not to say',city:'New York',interests:['Reading','Hiking']};
test('18+ calendar boundary is inclusive, strict and consistent across leap years',()=>{
 const today=new Date('2026-12-07T23:59:59Z');
 assert.equal(adultCutoff(today),'2008-12-07');
 for(const [date,status] of [['2008-12-07','adult'],['2008-12-08','underage'],['2027-01-01','invalid'],['2008-02-30','invalid'],['2026-12-07','underage'],['1990-6-15','invalid'],['1899-01-01','invalid'],['','missing'],[null,'missing'],[123,'invalid']])assert.equal(birthdateStatus(date,today),status,String(date));
 assert.equal(birthdateStatus('2008-02-29',new Date('2026-02-28T12:00Z')),'underage');
 assert.equal(birthdateStatus('2008-02-29',new Date('2026-03-01T00:00Z')),'adult');
 assert.equal(adultCutoff(new Date('2024-02-29T00:00Z')),'2006-02-28');
 assert.equal(profileEligibility(full,today).ready,true);
 assert.deepEqual(profileEligibility({...full,gender:'',city:'',interests:[]},today).missingFields,['gender','city','interests']);
});
async function flow(mysql=false){
 let app,tunnel;
 try{
  if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
  // Only this isolated integration server replaces the Apple provider; production still verifies Apple's signed identity.
  const identity={subject:'eligibility-'+randomUUID(),email:null};
  app=createApp({...(!mysql?{databasePath:':memory:'}:{}),appleProvider:{verify:async()=>identity}});
  const {db}=await app.ready;if(mysql)await db.prepare('DELETE FROM rate_limits').run();
  await new Promise(r=>app.listen(0,'127.0.0.1',r));const base=`http://127.0.0.1:${app.address().port}`;
  const request=async(path,method='GET',data,token,adminCookie)=>{
   const r=await fundedFetch(app,base+path,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(path.startsWith('/api/admin/')?{'x-numie-admin':'1'}:{}),...(token?{authorization:'Bearer '+token}:{}),...(adminCookie?{'x-numie-admin':'1',cookie:adminCookie}:{})},body:data===undefined?undefined:JSON.stringify(data)});
   return {status:r.status,data:await r.json(),cookie:r.headers.get('set-cookie')?.split(';')[0]};
  };
  const api=(p,m,b,t)=>request('/api/v1'+p,m,b,t);
  const email=randomUUID()+'@test.invalid',password='eligibility-pass-123';
  for(const p of [{...full,birthdate:''},{...full,birthdate:'2020-01-01'},{...full,birthdate:'2000-02-30'},{...full,gender:''},{...full,interests:[]}])assert.equal((await api('/auth/register','POST',{email,password,profile:p})).status,422);
  assert.equal(await db.prepare('SELECT id FROM users WHERE email=?').get(email),undefined);
  const valid=await api('/auth/register','POST',{email,password,profile:full});assert.equal(valid.status,201);assert.equal(valid.data.profileCompletionRequired,false);
  const apple=async()=>{const c=await api('/auth/apple/challenge','POST',{});assert.equal(c.status,200);return api('/auth/apple','POST',{challengeId:c.data.id,code:'isolated-code',identityToken:'isolated-token',name:'Apple member'});};
  const first=await apple();assert.equal(first.status,200);assert.equal(first.data.profileCompletionRequired,true);assert.equal(first.data.hasPassword,false);assert.equal(first.data.email,'');assert.equal(first.data.profile.birthdate,undefined);
  const token=first.data.sessionToken,id=first.data.userId;
  assert.ok(!(await api('/people','GET',undefined,valid.data.sessionToken)).data.people.some(p=>p.id===id));
  assert.equal((await api(`/people/${id}/profile`,'GET',undefined,valid.data.sessionToken)).status,404);
  assert.equal((await api(`/people/${id}/friend`,'POST',{},valid.data.sessionToken)).status,403);
  assert.equal((await apple()).data.userId,id);
  const ownPending=await api('/me','GET',undefined,token);assert.equal(ownPending.data.profileCompletionRequired,true);assert.equal(ownPending.data.userId,id);
  const restricted=await api('/bootstrap','GET',undefined,token);assert.equal(restricted.status,200);for(const key of ['people','groups','events','conversations','notificationItems'])assert.deepEqual(restricted.data[key],[]);
  for(const [p,m,b] of [['/groups','GET'],['/people','GET'],['/notifications','GET'],['/wallet','GET'],['/groups','POST',{name:'Not yet'}],['/media/avatar','POST',{}],['/iap/verify','POST',{}],['/iap/complete','POST',{}],['/wallet/consume','POST',{}]]){const r=await api(p,m,b,token);assert.equal(r.status,403,p);assert.equal(r.data.code,'PROFILE_COMPLETION_REQUIRED');}
  assert.equal((await api('/me/security/status','GET',undefined,token)).status,200);
  assert.equal((await api('/me/onboarding','PATCH',{profile:full})).status,401);
  assert.equal((await api('/me/onboarding','PATCH',{profile:{...full,birthdate:'2020-01-01'}},token)).status,422);
  assert.equal((await api('/me/onboarding','PATCH',{profile:{...full,city:''}},token)).status,422);
  const unchanged=(await db.prepare('SELECT profile_json FROM users WHERE id=?').get(id)).profile_json;assert.deepEqual(typeof unchanged==='string'?JSON.parse(unchanged):unchanged,first.data.profile);
  await db.prepare('UPDATE users SET profile_json=? WHERE id=?').run(JSON.stringify({...first.data.profile,bio:'Keep my introduction',avatarPreset:13,looking:['Make Friends']}),id);
  const completed=await api('/me/onboarding','PATCH',{profile:full,email:'inject@test.invalid',password:'inject-password'},token);assert.equal(completed.status,200);assert.equal(completed.data.userId,id);assert.equal(completed.data.profileCompletionRequired,false);assert.equal(completed.data.profile.bio,'Keep my introduction');assert.equal(completed.data.profile.avatarPreset,13);assert.deepEqual(completed.data.profile.looking,['Make Friends']);assert.equal(completed.data.email,'');assert.equal(completed.data.hasPassword,false);
  assert.equal((await api('/wallet','GET',undefined,token)).status,200);
  assert.ok((await api('/people','GET',undefined,valid.data.sessionToken)).data.people.some(p=>p.id===id));
  const again=await apple();assert.equal(again.data.userId,id);assert.equal(again.data.profileCompletionRequired,false);assert.equal(again.data.profile.birthdate,full.birthdate);
  assert.equal(Number((await db.prepare("SELECT COUNT(*) AS n FROM auth_identities WHERE provider='apple' AND subject=?").get(identity.subject)).n),1);
  for(const birthdate of ['', '2020-01-01','2000-02-30'])assert.equal((await api('/me/account','PATCH',{name:full.name,email:'',birthdate,gender:full.gender},token)).status,422);
  // Historical account with no DOB must complete after password login; existing credentials and identity stay unchanged.
  const legacy=valid.data,stored={...full,bio:'Legacy bio'};delete stored.birthdate;
  await db.prepare('UPDATE users SET profile_json=? WHERE id=?').run(JSON.stringify(stored),legacy.userId);
  const pending=await api('/auth/login','POST',{email,password});assert.equal(pending.data.profileCompletionRequired,true);
  assert.equal((await api('/groups','GET',undefined,legacy.sessionToken)).status,403);
  const fixed=await api('/me/onboarding','PATCH',{profile:full},pending.data.sessionToken);assert.equal(fixed.status,200);assert.equal(fixed.data.userId,legacy.userId);assert.equal(fixed.data.profile.bio,'Legacy bio');assert.equal(fixed.data.hasPassword,true);
  // A recorded minor cannot replace their birthday through onboarding to evade the server gate.
  await db.prepare('UPDATE users SET profile_json=? WHERE id=?').run(JSON.stringify({...full,birthdate:'2020-01-01'}),legacy.userId);
  assert.equal((await api('/bootstrap','GET',undefined,legacy.sessionToken)).data.eligibility.ageStatus,'underage');
  assert.equal((await api('/me/onboarding','PATCH',{profile:full},legacy.sessionToken)).status,403);
  assert.equal((await api('/me/account','PATCH',{...full,email},legacy.sessionToken)).status,403);
  const adminUsername='age-'+randomUUID().slice(0,8),adminPassword='admin-'+randomUUID();await createAdminAccount(db,adminUsername,adminPassword,{reset:mysql});
  const login=await request('/api/admin/v1/auth/login','POST',{username:adminUsername,password:adminPassword});assert.equal(login.status,200);
  const admin=(p,m,b)=>request('/api/admin/v1'+p,m,b,undefined,login.cookie);
  assert.equal((await admin(`/users/${legacy.userId}`)).data.eligibility.ageStatus,'underage');
  assert.equal((await admin(`/users/${legacy.userId}`,'PATCH',{email,profile:{...full,birthdate:'2020-01-01'}})).status,422);
  assert.equal((await admin(`/users/${legacy.userId}`,'PATCH',{email,profile:full})).status,200);
  assert.equal((await api('/bootstrap','GET',undefined,legacy.sessionToken)).data.profileCompletionRequired,false);
  // Explicit admin clearing is persisted and sends the existing user through the same completion gate.
  assert.equal((await admin(`/users/${legacy.userId}`,'PATCH',{email,profile:{...full,birthdate:''}})).status,200);
  assert.equal((await api('/bootstrap','GET',undefined,legacy.sessionToken)).data.profileCompletionRequired,true);
  // Restricted users retain the ability to delete their own password account.
  assert.equal((await api('/me/account','DELETE',{currentPassword:password,confirmation:'DELETE'},legacy.sessionToken)).status,200);
  assert.equal((await api('/bootstrap','GET',undefined,legacy.sessionToken)).data.authenticated,false);
  assert.equal((await api('/auth/logout','POST',{},token)).status,200);
 }finally{if(app){await (await app.ready).close();await new Promise(r=>app.close(r));}tunnel?.close();}
}
test('age gate and Apple profile completion preserve identity, restrict incomplete accounts and persist eligibility',{skip:process.env.NUMIE_MYSQL_TEST==='1'},()=>flow());
test('real MySQL age eligibility and Apple first-login completion',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>flow(true));
