import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,rm,readdir} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import sharp from 'sharp';
import {createApp} from '../src/app.js';
import {createAdminAccount} from '../src/numie/admin.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';

async function workflow(mysql=false){
 const directory=await mkdtemp(join(tmpdir(),'numie-media-test-'));let app,tunnel;
 if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
 try{
  app=createApp({...(!mysql?{databasePath:':memory:'}:{}),uploadDirectory:directory});const {db}=await app.ready;
  if(mysql)await db.prepare('DELETE FROM rate_limits').run();
  await createAdminAccount(db,'admin','admin-media-test-123',{reset:mysql});
  await new Promise(r=>app.listen(0,'127.0.0.1',r));const base=`http://127.0.0.1:${app.address().port}`;
  async function request(path,method='GET',body,headers={}){const r=await fetch(base+path,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...headers},body:body===undefined?undefined:JSON.stringify(body)});return {status:r.status,headers:r.headers,data:await r.json()};}
  const register=async name=>(await request('/api/v1/auth/register','POST',{email:`${name.replace(/\s/g,'-')}-${Date.now()}@test.invalid`,password:'avatar-test-123',profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name,city:'Shanghai',bio:'Real avatar test'}})).data;
  const user=await register('Avatar owner'),other=await register('Avatar viewer');const headers={authorization:`Bearer ${user.sessionToken}`};
  const input=await sharp({create:{width:900,height:600,channels:3,background:'#9c6bdb'}}).jpeg().withMetadata({exif:{IFD0:{Artist:'Must be removed'}}}).toBuffer();
  const image=input.toString('base64');
  assert.equal((await request('/api/v1/me/avatar','POST',{image})).status,401);
  assert.equal((await request('/api/v1/me/avatar','POST',{image:Buffer.from('<svg><script>alert(1)</script></svg>').toString('base64')},headers)).status,422);
  assert.equal((await request('/api/v1/me/avatar','POST',{image:'not an image'},headers)).status,422);
  assert.equal((await request('/api/v1/me/avatar','POST',{image:'A'.repeat(7*1024*1024)},headers)).status,413);
  const uploaded=await request('/api/v1/me/avatar','POST',{image},headers);assert.equal(uploaded.status,200,JSON.stringify(uploaded.data));const url=uploaded.data.profile.avatar;assert.match(url,/^\/media\/avatars\/[-a-f0-9]+\.webp$/);
  const bytes=await fetch(base+url);assert.equal(bytes.status,200);assert.equal(bytes.headers.get('content-type'),'image/webp');assert.equal(bytes.headers.get('x-content-type-options'),'nosniff');const metadata=await sharp(Buffer.from(await bytes.arrayBuffer())).metadata();assert.equal(metadata.width,512);assert.equal(metadata.height,512);assert.ok(!metadata.exif);
  assert.equal((await request('/api/v1/me','GET',undefined,headers)).data.profile.avatar,url);
  assert.ok((await request('/api/v1/people','GET',undefined,{authorization:`Bearer ${other.sessionToken}`})).data.people.some(p=>p.id===user.userId&&p.avatar===url));
  const edit=await request('/api/v1/me','PATCH',{profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name:'Edited name',city:'London',bio:'Updated',avatar:'/media/avatars/other.webp'}},headers);assert.equal(edit.data.profile.avatar,url,'Profile edits must preserve the server-controlled avatar');
  const again=await request('/api/v1/me/avatar','POST',{image},headers);assert.equal(again.status,200);assert.notEqual(again.data.profile.avatar,url);assert.equal((await fetch(base+url)).status,404);assert.equal((await readdir(directory)).length,1);
  const adminLogin=await request('/api/admin/v1/auth/login','POST',{username:'admin',password:'admin-media-test-123'},{'x-numie-admin':'1'});assert.equal(adminLogin.status,200);const admin={'x-numie-admin':'1',cookie:adminLogin.headers.get('set-cookie').split(';')[0]};
  const adminUpload=await request(`/api/admin/v1/users/${user.userId}/avatar`,'POST',{image},admin);assert.equal(adminUpload.status,200);const adminUrl=adminUpload.data.profile.avatar;
  assert.equal((await request(`/api/admin/v1/users/${user.userId}`,'PATCH',{email:`updated-${Date.now()}@test.invalid`,profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name:'Managed owner',city:'Shanghai',bio:'Edited by admin'}},admin)).status,200);
  assert.equal((await request(`/api/admin/v1/users/${user.userId}`,'GET',undefined,admin)).data.profile.avatar,adminUrl);
  assert.equal((await request(`/api/admin/v1/users/${other.userId}/avatar`,'POST',{image},headers)).status,403,'App sessions must not upload on behalf of another user');
  assert.equal((await request(`/api/admin/v1/users/${user.userId}/avatar`,'DELETE',{},admin)).status,200);assert.equal((await fetch(base+adminUrl)).status,404);assert.equal((await readdir(directory)).length,0);
  const audit=await request('/api/admin/v1/audit','GET',undefined,admin);assert.ok(audit.data.items.some(r=>r.action==='avatar_updated'));assert.ok(audit.data.items.some(r=>r.action==='avatar_removed'));
  const otherHeaders={authorization:`Bearer ${other.sessionToken}`};await request('/api/v1/me/avatar','POST',{image},otherHeaders);assert.equal((await request('/api/v1/me/avatar','DELETE',{},otherHeaders)).status,200);assert.equal((await readdir(directory)).length,0);
 }finally{if(app)await new Promise(r=>app.close(r));tunnel?.close();await rm(directory,{recursive:true,force:true});}
}
test('avatar images are authenticated, decoded, resized, stripped and persisted without losing profile data',()=>workflow());
test('real MySQL avatar integration',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>workflow(true));
