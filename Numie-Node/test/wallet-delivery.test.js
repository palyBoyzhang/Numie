import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {createApp} from '../src/app.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
import {createAdminAccount} from '../src/numie/admin.js';
import {COIN_PACKS} from '../src/numie/apple.js';
async function flow(mysql=false){
 let tunnel;if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
 const app=createApp({...(!mysql?{databasePath:':memory:'}:{}),purchaseProvider:{transaction(){throw new Error('Apple verification must not be called');}}});
 await app.ready;await new Promise(r=>app.listen(0,'127.0.0.1',r));
 const db=(await app.ready).db,tag=randomUUID();
 async function api(path,method='GET',body,token){const r=await fetch(`http://127.0.0.1:${app.address().port}/api/v1${path}`,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(token?{authorization:`Bearer ${token}`}:{})},body:body===undefined?undefined:JSON.stringify(body)});return {status:r.status,data:await r.json()};}
 async function account(suffix){const r=await api('/auth/register','POST',{email:`wallet-${tag}-${suffix}@test.invalid`,password:'secure-test-123',profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name:'Wallet check',city:'New York, NY',bio:''}});assert.equal(r.status,201);return r.data;}
 try{
  const owner=await account('a'),other=await account('b'),token=owner.sessionToken,wallet=(await api('/wallet','GET',undefined,token)).data;
  assert.deepEqual(wallet.products.map(x=>[x.coins,x.priceUSD]),[[20,.99],[60,1.99],[120,4.99],[300,9.99],[650,19.99],[1800,49.99],[4000,99.99]]);
  const transactionId=String(Date.now())+String(Math.floor(Math.random()*1000000)).padStart(6,'0'),input={transactionId,productId:COIN_PACKS[2].id,appAccountToken:wallet.appAccountToken,coins:999999};
  const reports=await Promise.all(Array.from({length:5},()=>api('/iap/complete','POST',input,token)));reports.forEach(r=>{assert.equal(r.status,200,JSON.stringify(r));assert.equal(r.data.balance,120);});
  assert.equal((await api('/iap/complete','POST',input)).status,401);
  const otherWallet=(await api('/wallet','GET',undefined,other.sessionToken)).data;
  assert.equal((await api('/iap/complete','POST',{...input,appAccountToken:otherWallet.appAccountToken},other.sessionToken)).status,403);
  assert.equal((await api('/iap/complete','POST',{...input,productId:COIN_PACKS[0].id},token)).status,409);
  assert.equal((await api('/iap/complete','POST',{...input,transactionId:'bogus'},token)).status,422);
  assert.equal((await api('/iap/complete','POST',{...input,productId:'unknown'},token)).status,422);
  const spend={coins:30,requestId:randomUUID(),reason:'Activity access'};
  const debits=await Promise.all(Array.from({length:5},()=>api('/wallet/consume','POST',spend,token)));debits.forEach(r=>{assert.equal(r.status,200,JSON.stringify(r));assert.equal(r.data.balance,90);});
  assert.equal((await api('/wallet/consume','POST',{...spend,coins:1},token)).status,409);
  assert.equal((await api('/wallet/consume','POST',{...spend,requestId:randomUUID(),coins:-1},token)).status,422);
  assert.equal((await api('/wallet/consume','POST',{...spend,requestId:randomUUID(),coins:0},token)).status,422);
  const race=await Promise.all([1,2].map(()=>api('/wallet/consume','POST',{...spend,requestId:randomUUID(),coins:60},token)));assert.deepEqual(race.map(r=>r.status).sort(),[200,409]);
  const final=(await api('/wallet','GET',undefined,token)).data;assert.equal(final.balance,30);assert.equal(final.history.length,3);
  assert.equal((await db.prepare('SELECT COUNT(*) AS n FROM iap_transactions WHERE transaction_id=?').get(transactionId)).n,1);
  const record=await db.prepare('SELECT environment,verified_json FROM iap_transactions WHERE transaction_id=?').get(transactionId);assert.equal(record.environment,'ClientReported');const info=typeof record.verified_json==='string'?JSON.parse(record.verified_json):record.verified_json;assert.equal(info.appleVerified,false);
  assert.equal((await api('/wallet','GET',undefined,other.sessionToken)).data.balance,0);
  if(!mysql){
   await createAdminAccount(db,'admin','wallet-admin-check-123');
   const base=`http://127.0.0.1:${app.address().port}/api/admin/v1`;
   const login=await fetch(base+'/auth/login',{method:'POST',headers:{'content-type':'application/json','x-numie-admin':'1'},body:JSON.stringify({username:'admin',password:'wallet-admin-check-123'})});assert.equal(login.status,200);
   const headers={cookie:login.headers.get('set-cookie').split(';')[0],'x-numie-admin':'1'};
   const orders=await fetch(base+`/transactions?environment=ClientReported&userId=${owner.userId}`,{headers});assert.equal(orders.status,200);const rows=await orders.json();assert.ok(rows.items.some(x=>x.transaction_id===transactionId&&x.environment==='ClientReported'));
   const ledger=await fetch(base+`/ledger?userId=${owner.userId}`,{headers}).then(r=>r.json());assert.equal(ledger.items.filter(x=>Number(x.user_id)===owner.userId).reduce((sum,x)=>sum+Number(x.delta),0),30);
  }

 }finally{await new Promise(r=>app.close(r));tunnel?.close();}
}
test('StoreKit client delivery without Apple verification and atomic coin consumption',{skip:process.env.NUMIE_MYSQL_TEST==='1'},()=>flow());
test('real MySQL wallet client delivery and consumption',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>flow(true));
