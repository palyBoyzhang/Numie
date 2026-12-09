import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {generateKeyPair,exportPKCS8,exportJWK,SignJWT,createLocalJWKSet} from 'jose';
import {createApp} from '../src/app.js';
import {hashToken} from '../src/numie/auth.js';
import {createAppleIdentityProvider,createApplePurchaseProvider,BUNDLE_ID,PRODUCTS} from '../src/numie/apple.js';
import {mysqlConfig,mysqlSql,openDatabase} from '../src/numie/database.js';
async function start(options={}){
 const app=createApp({databasePath:':memory:',...options});await app.ready;await new Promise(r=>app.listen(0,'127.0.0.1',r));
 return {db:(await app.ready).db,close:()=>new Promise(r=>app.close(r)),async request(path,method='GET',data,token){const response=await fetch(`http://127.0.0.1:${app.address().port}/api/v1${path}`,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(token?{authorization:`Bearer ${token}`}:{})},body:data===undefined?undefined:JSON.stringify(data)});return {status:response.status,data:await response.json()};}};
}
async function register(s,email){const r=await s.request('/auth/register','POST',{email,password:'secure-test-123',profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name:email.split('@')[0],city:'Shanghai',bio:''}});assert.equal(r.status,201);return r.data;}
test('Apple verification checks signature, audience, nonce and exchanged identity',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'numie-apple-'));
 try{
  const signing=await generateKeyPair('ES256',{extractable:true}),appleKey=await generateKeyPair('RS256',{extractable:true});
  const keyfile=join(dir,'AuthKey.p8');await writeFile(keyfile,await exportPKCS8(signing.privateKey));
  const jwk=await exportJWK(appleKey.publicKey);jwk.kid='apple-test';jwk.alg='RS256';
  const nonce=hashToken('testnonce');
  const token=async(claims={},key=appleKey.privateKey)=>new SignJWT({sub:'apple-sub',nonce,email:'apple@example.com',email_verified:true,...claims}).setProtectedHeader({alg:'RS256',kid:'apple-test'}).setIssuer('https://appleid.apple.com').setAudience(BUNDLE_ID).setIssuedAt().setExpirationTime('5m').sign(key);
  let exchanged=await token();
  const provider=createAppleIdentityProvider({APPLE_TEAM_ID:'TEAM',APPLE_SIGNIN_KEY_ID:'KEY',APPLE_SIGNIN_KEY_FILE:keyfile},{keys:createLocalJWKSet({keys:[jwk]}),fetch:async(url,options)=>{assert.equal(url,'https://appleid.apple.com/auth/token');assert.equal(options.body.get('client_id'),BUNDLE_ID);assert.equal(options.body.get('code'),'auth-code');return {ok:true,json:async()=>({id_token:exchanged})};}});
  const input={code:'auth-code',identityToken:await token(),nonce};
  const identity=await provider.verify(input);assert.equal(identity.subject,'apple-sub');assert.equal(identity.email,'apple@example.com');assert.ok(Number.isSafeInteger(identity.issuedAt));
  await assert.rejects(provider.verify({...input,nonce:'wrong'}),e=>e.status===401);
  const wrongAudience=await new SignJWT({sub:'apple-sub',nonce}).setProtectedHeader({alg:'RS256',kid:'apple-test'}).setIssuer('https://appleid.apple.com').setAudience('another.app').setIssuedAt().setExpirationTime('5m').sign(appleKey.privateKey);
  await assert.rejects(provider.verify({...input,identityToken:wrongAudience}),e=>e.status===401);
  const attacker=await generateKeyPair('RS256');await assert.rejects(provider.verify({...input,identityToken:await token({},attacker.privateKey)}),e=>e.status===401);
  exchanged=await token({sub:'different-user'});await assert.rejects(provider.verify(input),e=>e.status===401);
  await assert.rejects(createAppleIdentityProvider({}).verify(input),e=>e.status===503);
 }finally{await rm(dir,{recursive:true,force:true});}
});
test('Apple account creation, challenge replay, expiry and explicit account linking',async()=>{
 let identity={subject:'apple-user',email:'apple@example.com'};
 const s=await start({appleProvider:{verify:async input=>{assert.match(input.nonce,/^[a-f0-9]{64}$/);return identity;}}});
 const login=async(token)=>{const c=await s.request('/auth/apple/challenge','POST',{},token);return {challengeId:c.data.id,code:'code',identityToken:'token',name:'Apple member'};};
 try{
  const input=await login();const first=await s.request('/auth/apple','POST',input);assert.equal(first.status,200);assert.equal(first.data.profile.name,'Apple member');assert.ok(first.data.sessionToken);
  assert.equal((await s.request('/auth/apple','POST',input)).status,401);
  const again=await s.request('/auth/apple','POST',await login());assert.equal(again.data.userId,first.data.userId);
  const expired=await login();await s.db.prepare('UPDATE apple_challenges SET expires_at=0 WHERE id=?').run(expired.challengeId);assert.equal((await s.request('/auth/apple','POST',expired)).status,401);
  const local=await register(s,'local@example.com');identity={subject:'second-apple-user',email:'local@example.com'};
  assert.equal((await s.request('/auth/apple','POST',await login())).status,409);
  const linked=await s.request('/auth/apple','POST',await login(local.sessionToken),local.sessionToken);assert.equal(linked.status,200);assert.equal(linked.data.userId,local.userId);
  identity={subject:'apple-user',email:'apple@example.com'};assert.equal((await s.request('/auth/apple','POST',await login(local.sessionToken),local.sessionToken)).status,409);
 }finally{await s.close();}
});
test('IAP credits once under concurrency, enforces ownership and applies refund once',async()=>{
 const productId=Object.keys(PRODUCTS)[0];let tx;
 const provider={environment:'Sandbox',transaction:async()=>({...tx}),notification:async()=>({data:{notificationUUID:'notification-1',notificationType:'REFUND'},transaction:{...tx}})};
 const s=await start({purchaseProvider:provider});
 try{
  const owner=await register(s,'owner@example.com'),other=await register(s,'other@example.com');
  const wallet=(await s.request('/wallet','GET',undefined,owner.sessionToken)).data;
  tx={transactionId:'10001',bundleId:BUNDLE_ID,productId,type:'Consumable',quantity:1,environment:'Sandbox',appAccountToken:wallet.appAccountToken};
  const calls=await Promise.all(Array.from({length:5},()=>s.request('/iap/verify','POST',{transactionId:'10001',coins:999999},owner.sessionToken)));
  calls.forEach(c=>{assert.equal(c.status,200);assert.equal(c.data.balance,20);});
  assert.equal((await s.request('/iap/verify','POST',{transactionId:'10001'},other.sessionToken)).status,403);
  assert.equal((await s.request('/iap/verify','POST',{transactionId:'10001'})).status,401);
  tx.revocationDate=Date.now();assert.equal((await s.request('/iap/notifications','POST',{signedPayload:'verified-test-notification'})).status,200);
  assert.equal((await s.request('/iap/notifications','POST',{signedPayload:'verified-test-notification'})).status,200);
  assert.equal((await s.request('/wallet','GET',undefined,owner.sessionToken)).data.balance,0);
  delete tx.revocationDate;assert.equal((await s.request('/iap/verify','POST',{transactionId:'10001'},owner.sessionToken)).data.balance,0);
  tx.transactionId='10002';tx.revocationDate=Date.now();assert.equal((await s.request('/iap/verify','POST',{transactionId:'10002'},owner.sessionToken)).data.balance,0);
  delete tx.revocationDate;assert.equal((await s.request('/iap/verify','POST',{transactionId:'10002'},owner.sessionToken)).data.balance,0);
  tx.transactionId='10003';tx.bundleId='wrong.app';assert.equal((await s.request('/iap/verify','POST',{transactionId:'10003'},owner.sessionToken)).status,422);
  tx.bundleId=BUNDLE_ID;tx.quantity=2;assert.equal((await s.request('/iap/verify','POST',{transactionId:'10003'},owner.sessionToken)).status,422);
  tx.quantity=1;tx.environment='Production';assert.equal((await s.request('/iap/verify','POST',{transactionId:'10003'},owner.sessionToken)).status,422);
  assert.equal((await s.db.prepare('SELECT COUNT(*) AS count FROM wallet_ledger').get()).count,2);
  await assert.rejects(createApplePurchaseProvider({}).transaction('10001'),e=>e.status===503);
 }finally{await s.close();}
});
test('social privacy, accepted friendships, message idempotency and blocking',async()=>{
 const s=await start();
 try{
  const a=await register(s,'a@example.com'),b=await register(s,'b@example.com'),c=await register(s,'c@example.com');
  const path=`/people/${b.userId}`;
  assert.equal((await s.request(path+'/messages','GET',undefined,a.sessionToken)).status,403);
  const people=(await s.request('/people','GET',undefined,a.sessionToken)).data.people;assert.ok(!JSON.stringify(people).includes('@example.com'));
  await s.request(path+'/friend','POST',{},a.sessionToken);assert.equal((await s.request(path+'/friend','PUT',{},a.sessionToken)).status,404);
  assert.equal((await s.request(`/people/${a.userId}/friend`,'PUT',{},b.sessionToken)).status,200);
  const message={text:'Hello',clientId:'message-id-123456789'};
  for(let i=0;i<2;i++){const response=await s.request(path+'/messages','POST',message,a.sessionToken);assert.equal(response.status,200);assert.equal(response.data.messages.length,1);}
  assert.equal((await s.request(`/people/${a.userId}/messages`,'GET',undefined,c.sessionToken)).status,403);
  assert.equal((await s.request(path+'/messages','POST',{...message,text:'Different'},a.sessionToken)).status,409);
  assert.equal((await s.request('/me/settings','PATCH',{notifications:false},a.sessionToken)).status,200);
  assert.equal((await s.request('/bootstrap','GET',undefined,a.sessionToken)).data.settings.notifications,false);
  await s.request(path+'/block','PUT',{},a.sessionToken);
  assert.equal((await s.request(`/people/${a.userId}/messages`,'GET',undefined,b.sessionToken)).status,403);
  assert.equal((await s.request('/conversations','GET',undefined,a.sessionToken)).data.conversations.length,0);
 }finally{await s.close();}
});
test('MySQL uses verified TLS remotely and SQL conversion preserves transaction upserts',()=>{
 const config=mysqlConfig({MYSQL_HOST:'db.example.com',MYSQL_DATABASE:'numie_prod',MYSQL_USER:'numie'});assert.equal(config.ssl.rejectUnauthorized,true);assert.equal(config.ssl.verifyIdentity,true);
 assert.throws(()=>mysqlConfig({MYSQL_HOST:'db.example.com',MYSQL_USER:'numie'}));
 assert.equal(mysqlSql('INSERT OR IGNORE INTO groups(name) VALUES(?)'),'INSERT IGNORE INTO `groups`(name) VALUES(?)');
 assert.match(mysqlSql('INSERT INTO favorites(event_id,user_id) VALUES(?,?) ON CONFLICT(event_id,user_id) DO UPDATE SET event_id=excluded.event_id'),/ON DUPLICATE KEY UPDATE event_id=VALUES\(event_id\)/);
});
