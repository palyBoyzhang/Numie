import {fundedFetch} from './support/funded-fetch.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {createApp} from '../src/app.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
import {BUNDLE_ID,PRODUCTS} from '../src/numie/apple.js';

test('real MySQL: accounts, permission isolation, capacity locking, private messages and wallet idempotency',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},async()=>{
 assert.equal(process.env.MYSQL_DATABASE,'numie_test','Integration writes must use the isolated test database');
 const tunnel=await startDatabaseTunnel();let app,db,tx;
 try{
  const provider={environment:'Sandbox',transaction:async()=>({...tx}),notification:async()=>({data:{notificationUUID:'mysql-refund-'+tx.transactionId,notificationType:'REFUND'},transaction:{...tx}})};
  app=createApp({purchaseProvider:provider});db=(await app.ready).db;assert.equal(db.dialect,'mysql');
  await db.prepare('DELETE FROM rate_limits').run();
  await assert.rejects(db.prepare('SELECT User FROM mysql.user LIMIT 1').all(),e=>e.code==='ER_TABLEACCESS_DENIED_ERROR');
  await new Promise(resolve=>app.listen(0,'127.0.0.1',resolve));
  const base=`http://127.0.0.1:${app.address().port}/api/v1`;
  const request=async(path,method='GET',body,token)=>{
   const response=await fundedFetch(app,base+path,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(token?{authorization:'Bearer '+token}:{})},body:body===undefined?undefined:JSON.stringify(body)});
   return {status:response.status,data:await response.json()};
  };
  const tag=Date.now();
  const register=async label=>{const result=await request('/auth/register','POST',{email:`mysql-${label}-${tag}@test.invalid`,password:'mysql-test-123',profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name:'MySQL '+label,city:'Shanghai',bio:'Real MySQL verification'}});assert.equal(result.status,201,JSON.stringify(result));return result.data;};
  const [owner,a,b]=[await register('owner'),await register('member-a'),await register('member-b')];
  assert.equal((await request('/auth/login','POST',{email:`mysql-owner-${tag}@test.invalid`,password:'wrong-password'})).status,401);
  const token=owner.sessionToken;
  const group=await request('/groups','POST',{name:`MySQL capacity ${tag}`,city:'Shanghai',description:'Integration check'},token);assert.equal(group.status,201,JSON.stringify(group));
  const event=await request('/events','POST',{groupId:group.data.id,title:'MySQL seat locking',date:'2027-01-03',time:'12:00',location:'Library',description:'Integration check',capacity:2},token);assert.equal(event.status,201,JSON.stringify(event));
  const id=event.data.id;
  assert.equal((await request(`/events/${id}/registration`,'PUT',{guests:1},a.sessionToken)).status,200,'SUM from MySQL must be treated as a number');
  assert.equal((await request(`/events/${id}/registration`,'PUT',{guests:0},b.sessionToken)).status,409);
  await request(`/events/${id}/registration`,'DELETE',undefined,a.sessionToken);
  await db.prepare('UPDATE events SET capacity=1 WHERE id=?').run(id);
  const registrations=await Promise.all([a,b].map(user=>request(`/events/${id}/registration`,'PUT',{guests:0},user.sessionToken)));
  assert.deepEqual(registrations.map(r=>r.status).sort(),[200,409]);
  await request('/me/draft','PUT',{draft:{title:'Persistent MySQL draft'}},token);
  assert.equal((await request('/bootstrap','GET',undefined,token)).data.draft.title,'Persistent MySQL draft');
  await request(`/people/${a.userId}/friend`,'POST',{},token);
  assert.equal((await request(`/people/${owner.userId}/friend`,'PUT',{},a.sessionToken)).status,200);
  const message={clientId:`mysql-message-${tag}`,text:'Saved in MySQL'};
  const sent=await Promise.all([request(`/people/${a.userId}/messages`,'POST',message,token),request(`/people/${a.userId}/messages`,'POST',message,token)]);
  sent.forEach(result=>{assert.equal(result.status,200);assert.equal(result.data.messages.length,1);});
  assert.equal((await request(`/people/${owner.userId}/messages`,'GET',undefined,b.sessionToken)).status,403);
  const wallet=(await request('/wallet','GET',undefined,token)).data;
  tx={transactionId:String(900000000000000+tag),bundleId:BUNDLE_ID,productId:Object.keys(PRODUCTS)[0],type:'Consumable',quantity:1,environment:'Sandbox',appAccountToken:wallet.appAccountToken};
  const verify=()=>request('/iap/verify','POST',{transactionId:tx.transactionId},token);
  const purchases=await Promise.all([verify(),verify(),verify()]);purchases.forEach(result=>{assert.equal(result.status,200);assert.equal(result.data.balance,20);});
  tx.revocationDate=Date.now();assert.equal((await request('/iap/notifications','POST',{signedPayload:'verified-test-fixture'})).status,200);
  assert.equal((await request('/wallet','GET',undefined,token)).data.balance,0);
  assert.equal((await request('/auth/logout','POST',{},token)).status,200);assert.equal((await request('/me','GET',undefined,token)).status,401);
  console.log('MySQL verified: scoped account, JSON, capacity race, messages, wallet dedup/refund and session revocation.');
 }finally{if(app?.listening)await new Promise(resolve=>app.close(resolve));else await db?.close();tunnel?.close();}
});
