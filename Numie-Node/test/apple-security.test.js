import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {mkdtemp,readFile,rm} from 'node:fs/promises';
import {join} from 'node:path';import {tmpdir} from 'node:os';
import {createApp} from '../src/app.js';
import {createAdminAccount} from '../src/numie/admin.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
async function flow(mysql=false){
 const directory=await mkdtemp(join(tmpdir(),'numie-apple-security-'));let app,tunnel;let revocationUnavailable=true,wrongIdentity=false;const revoked=[];
 const subject='security-'+randomUUID(),secret='sensitive-apple-refresh-'+randomUUID();
 const provider={verify:async data=>{assert.match(data.nonce,/^[a-f0-9]{64}$/);if(data.code==='bad-signature')throw Object.assign(new Error('Invalid identity'),{status:401});return {subject:wrongIdentity?'wrong-apple-account':subject,email:null,...(data.requiresRevocation?{revocation:{token:secret,type:'refresh_token'}}:{})};},revoke:async value=>{assert.deepEqual(value,{token:secret,type:'refresh_token'});if(revocationUnavailable)throw new Error('Unavailable');revoked.push(value);}};
 const options={...(!mysql?{databasePath:join(directory,'db.sqlite')}:{}),appleProvider:provider,exportDirectory:join(directory,'exports'),securityEnvironment:{NODE_ENV:'test',NUMIE_APPLE_TOKEN_KEY_FILE:join(directory,'apple.key')}};
 async function start(){app=createApp(options);await app.ready;await new Promise(r=>app.listen(0,'127.0.0.1',r));}
 async function stop(){if(!app)return;await (await app.ready).close();await new Promise(r=>app.close(r));app=null;}
 try{
  if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
  await start();let {db,appleSecurity}=await app.ready;if(mysql)await db.prepare('DELETE FROM rate_limits').run();
  const request=async(path,method='GET',body,token,cookie)=>{const r=await fetch(`http://127.0.0.1:${app.address().port}${path}`,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(token?{authorization:'Bearer '+token}:{}),...(path.startsWith('/api/admin/')?{'x-numie-admin':'1'}:{}),...(cookie?{cookie}:{})},body:body===undefined?undefined:JSON.stringify(body)});return {status:r.status,data:await r.json(),cookie:r.headers.get('set-cookie')?.split(';')[0]};};
  const api=(p,m,b,t)=>request('/api/v1'+p,m,b,t);
  async function login(){const c=await api('/auth/apple/challenge','POST',{});return (await api('/auth/apple','POST',{challengeId:c.data.id,code:'login',identityToken:'signed-token',name:'Apple member'})).data;}
  const a=await login(),token=a.sessionToken,id=a.userId;assert.ok(token);assert.equal(a.email,'');assert.equal(a.hasPassword,false);
  assert.equal((await api('/me/security/status','GET',undefined,token)).data.appleLinked,true);
  const challenge=async(purpose,t=token)=>{const r=await api('/me/security/apple/challenge','POST',{purpose},t);assert.equal(r.status,200,JSON.stringify(r.data));return {challengeId:r.data.id,code:'fresh-code',identityToken:'signed-token'};};
  assert.equal((await api('/me/security/apple/challenge','POST',{purpose:'login'},token)).status,422);
  const wrongPurpose=await challenge('export');assert.equal((await api('/me/account','DELETE',{confirmation:'DELETE',apple:wrongPurpose},token)).status,403);
  const exportResponse=await api('/me/exports','POST',{clientId:randomUUID(),apple:wrongPurpose},token);assert.equal(exportResponse.status,202,JSON.stringify(exportResponse));assert.ok(exportResponse.data.job.id);assert.ok(!JSON.stringify(exportResponse.data).includes(secret));
  assert.equal((await api('/me/exports','POST',{clientId:randomUUID(),apple:wrongPurpose},token)).status,403);
  const wrongAccount=await challenge('export');wrongIdentity=true;assert.equal((await api('/me/exports','POST',{clientId:randomUUID(),apple:wrongAccount},token)).status,403);wrongIdentity=false;
  const oldSession=await challenge('export'),otherSession=await login();assert.equal((await api('/me/exports','POST',{clientId:randomUUID(),apple:oldSession},otherSession.sessionToken)).status,403);
  const expired=await challenge('export');await db.prepare('UPDATE apple_security_challenges SET expires_at=0 WHERE id=?').run(expired.challengeId);assert.equal((await api('/me/exports','POST',{clientId:randomUUID(),apple:expired},token)).status,403);
  // Five per minute; advance only isolated fixture timestamps, never weaken the production limiter.
  await db.prepare('UPDATE apple_security_challenges SET created_at=0 WHERE user_id=?').run(id);
  const signature=await challenge('delete');signature.code='bad-signature';assert.equal((await api('/me/account','DELETE',{confirmation:'DELETE',apple:signature},token)).status,403);
  assert.equal((await api('/bootstrap','GET',undefined,token)).data.userId,id);
  const deletion=await challenge('delete');
  const concurrent=await Promise.all([1,2].map(()=>api('/me/account','DELETE',{confirmation:'DELETE',apple:deletion},token)));assert.equal(concurrent.filter(r=>r.status===200).length,1);
  await appleSecurity.retry();
  assert.equal((await api('/bootstrap','GET',undefined,token)).data.authenticated,false);
  assert.equal(await db.prepare("SELECT subject FROM auth_identities WHERE user_id=?").get(id),undefined);
  const stored=await db.prepare('SELECT * FROM apple_revocations WHERE user_id=?').get(id);assert.equal(stored.status,'pending');assert.ok(stored.encrypted_token.length);assert.ok(!stored.encrypted_token.includes(secret));assert.equal((await readFile(join(directory,'apple.key'))).length,32);
  const user=await db.prepare('SELECT * FROM users WHERE id=?').get(id);assert.equal(user.email,null);assert.equal(user.password_hash,'');
  // A process restart retries the durable encrypted outbox without re-opening the deleted account.
  revocationUnavailable=false;await stop();await start();({db,appleSecurity}=await app.ready);await appleSecurity.retry();
  const complete=await db.prepare('SELECT * FROM apple_revocations WHERE user_id=?').get(id);assert.equal(complete.status,'revoked');assert.equal(complete.encrypted_token,'');assert.equal(revoked.length,1);
  await appleSecurity.retry();assert.equal(revoked.length,1);
  const pass='admin-'+randomUUID();await createAdminAccount(db,'admin',pass,{reset:mysql});const administrator=await request('/api/admin/v1/auth/login','POST',{username:'admin',password:pass});assert.equal(administrator.status,200);
  const jobs=await request(`/api/admin/v1/users/${id}/apple-revocations`,'GET',undefined,undefined,administrator.cookie);assert.equal(jobs.status,200);assert.equal(jobs.data.jobs[0].status,'revoked');assert.ok(!JSON.stringify(jobs.data).includes(secret));assert.ok(!JSON.stringify(jobs.data).includes('encrypted_token'));
  assert.equal((await request(`/api/admin/v1/users/${id}/apple-revocations`)).status,401);
  assert.equal((await request(`/api/admin/v1/users/${id}/apple-revocations/retry`,'POST',{},undefined,administrator.cookie)).status,200);
 }finally{await stop();tunnel?.close();await rm(directory,{recursive:true,force:true});}
}
test('Apple account safety: purpose/session/identity binding, no-email export, atomic deletion and encrypted retryable revocation',{skip:process.env.NUMIE_MYSQL_TEST==='1'},()=>flow());
test('real MySQL Apple account safety',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>flow(true));

test('Apple provider verifies the configured client audience and only exposes a revocation token for deletion',async()=>{
 const {generateKeyPair,exportPKCS8,exportJWK,SignJWT,createLocalJWKSet,decodeJwt}=await import('jose');
 const {createAppleIdentityProvider}=await import('../src/numie/apple.js');
 const directory=await mkdtemp(join(tmpdir(),'numie-apple-provider-'));
 try{
  const signing=await generateKeyPair('ES256',{extractable:true}),apple=await generateKeyPair('RS256',{extractable:true}),keyfile=join(directory,'key.p8');
  const {writeFile}=await import('node:fs/promises');await writeFile(keyfile,await exportPKCS8(signing.privateKey));
  const jwk=await exportJWK(apple.publicKey);jwk.kid='apple-key';jwk.alg='RS256';
  const clientId='com.configured.numie',nonce='verified-nonce',token=await new SignJWT({sub:'verified-user',nonce,email:'relay@privaterelay.appleid.com',email_verified:true}).setProtectedHeader({alg:'RS256',kid:jwk.kid}).setIssuer('https://appleid.apple.com').setAudience(clientId).setIssuedAt().setExpirationTime('5m').sign(apple.privateKey);
  let revoked=false,unavailable=false;
  const provider=createAppleIdentityProvider({APPLE_TEAM_ID:'TEAM',APPLE_SIGNIN_KEY_ID:'KEY',APPLE_SIGNIN_KEY_FILE:keyfile,APPLE_SIGNIN_CLIENT_ID:clientId},{keys:createLocalJWKSet({keys:[jwk]}),fetch:async(url,options)=>{
   assert.equal(options.body.get('client_id'),clientId);assert.equal(decodeJwt(options.body.get('client_secret')).sub,clientId);
   if(url.endsWith('/token'))return {ok:true,json:async()=>({id_token:token,refresh_token:'private-refresh-token'})};
   assert.equal(url,'https://appleid.apple.com/auth/revoke');assert.equal(options.body.get('token'),'private-refresh-token');assert.equal(options.body.get('token_type_hint'),'refresh_token');revoked=true;return {status:unavailable?503:200};
  }});
  const input={code:'auth-code',identityToken:token,nonce};const normal=await provider.verify(input);assert.equal(normal.subject,'verified-user');assert.equal(normal.revocation,undefined);
  const deletion=await provider.verify({...input,requiresRevocation:true});assert.deepEqual(deletion.revocation,{token:'private-refresh-token',type:'refresh_token'});
  await provider.revoke(deletion.revocation);assert.equal(revoked,true);unavailable=true;await assert.rejects(provider.revoke(deletion.revocation),e=>e.status===503);
  await assert.rejects(provider.verify({...input,nonce:'wrong'}),e=>e.status===401);
 }finally{await rm(directory,{recursive:true,force:true});}
});
