import {fundedFetch} from './support/funded-fetch.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,rm,readFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createApp} from '../src/app.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
async function flow(mysql=false){
 const directory=await mkdtemp(join(tmpdir(),'numie-profile-'));let tunnel,app;
 try{
  if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
  app=createApp({...(!mysql?{databasePath:':memory:'}:{}),uploadDirectory:directory});const {db}=await app.ready;if(mysql)await db.prepare('DELETE FROM rate_limits').run();
  await new Promise(r=>app.listen(0,'127.0.0.1',r));const base=`http://127.0.0.1:${app.address().port}/api/v1`;
  const request=async(path,method='GET',body,token)=>{const r=await fundedFetch(app,base+path,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(token?{authorization:'Bearer '+token}:{})},body:body===undefined?undefined:JSON.stringify(body)});return {status:r.status,data:await r.json()};};
  const tag=Date.now();const email=`profile-${tag}@test.invalid`,password='profile-test-123';
  const create=async suffix=>(await request('/auth/register','POST',{email:suffix?suffix+'-'+email:email,password,profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name:suffix||'Profile owner',city:'New York, NY',bio:''}})).data;
  const owner=await create(''),viewer=await create('viewer');let token=owner.sessionToken;
  for(const [field,value] of [['looking',['Practice Hobbies','Make Friends']],['lifeStages',['New In Town']],['bio','Always up for a good book and a new experience.'],['interests',['Reading','Art']],['city','London']]){
   const result=await request('/me/profile','PATCH',{field,value},token);assert.equal(result.status,200,JSON.stringify(result));assert.deepEqual(result.data.profile[field],value);
  }
  assert.equal((await request('/me/profile','PATCH',{field:'email',value:'inject@test.invalid'},token)).status,422);
  assert.equal((await request('/me/profile','PATCH',{field:'looking',value:['not an option']},token)).status,422);
  assert.equal((await request('/me/profile','PATCH',{field:'lifeStages',value:'bad'},token)).status,422);
  const image=await request('/me/avatar/preset','POST',{preset:13},token);assert.equal(image.status,200,JSON.stringify(image));assert.equal(image.data.profile.avatarPreset,13);
  assert.equal((await request('/me/avatar/preset','POST',{preset:19},token)).status,422);
  await request('/me/profile','PATCH',{field:'bio',value:'Edited after avatar selection'},token);
  assert.equal((await request('/me','GET',undefined,token)).data.profile.avatar,image.data.profile.avatar);
  const account={name:'Sam Lee',email,birthdate:'1995-06-30',gender:'Woman'};
  assert.equal((await request('/me/account','PATCH',{...account,birthdate:'2026-02-31'},token)).status,422);
  const saved=await request('/me/account','PATCH',account,token);assert.equal(saved.status,200);assert.equal(saved.data.profile.birthdate,'1995-06-30');assert.equal(saved.data.profile.looking.length,2);
  const newEmail=`changed-${email}`;assert.equal((await request('/me/account','PATCH',{...account,email:newEmail},token)).status,403);
  const rotated=await request('/me/account','PATCH',{...account,email:newEmail,currentPassword:password},token);assert.equal(rotated.status,200);assert.ok(rotated.data.sessionToken);assert.equal((await request('/me','GET',undefined,token)).status,401);token=rotated.data.sessionToken;
  const group=await request('/groups','POST',{name:`Profile group ${tag}`,city:'London',description:'Profile privacy test'},token);assert.equal(group.status,201);
  await request('/me/settings','PATCH',{showGroupsOnProfile:false,showInterestsOnProfile:false,allowFriendRequests:false},token);
  let publicInfo=await request(`/people/${owner.userId}/profile`,'GET',undefined,viewer.sessionToken);assert.equal(publicInfo.status,200);assert.deepEqual(publicInfo.data.person.interests,[]);assert.deepEqual(publicInfo.data.person.groups,[]);assert.ok(!JSON.stringify(publicInfo.data).includes(newEmail));assert.ok(!JSON.stringify(publicInfo.data).includes('birthdate'));
  assert.equal((await request(`/people/${owner.userId}/friend`,'POST',{},viewer.sessionToken)).status,403);
  await request('/me/settings','PATCH',{showGroupsOnProfile:true,showInterestsOnProfile:true,allowFriendRequests:true},token);
  publicInfo=await request(`/people/${owner.userId}/profile`,'GET',undefined,viewer.sessionToken);assert.equal(publicInfo.data.person.groups.length,1);assert.deepEqual(publicInfo.data.person.interests,['Reading','Art']);
  const cover=await request('/media/covers','POST',{image:(await readFile(new URL('../../Numie-App/Numie/NativeResources/Media/numie/cover-01.webp',import.meta.url))).toString('base64')},token);assert.equal(cover.status,200);
  const groupId=group.data.id;assert.equal((await request(`/groups/${groupId}`,'PATCH',{coverURL:cover.data.coverURL},token)).status,200);
  const activity=await request('/events','POST',{groupId,title:'A shared reading evening',description:'Bring a book.',location:'Library',category:'Reading',startAt:new Date(Date.now()+86400000).toISOString(),endAt:new Date(Date.now()+90000000).toISOString(),timeZone:'Europe/London',coverURL:cover.data.coverURL},token);assert.equal(activity.status,201,JSON.stringify(activity));
  assert.equal((await request(`/events/${activity.data.id}/registration`,'PUT',{guests:0},token)).status,200);
  publicInfo=await request(`/people/${owner.userId}/profile`,'GET',undefined,viewer.sessionToken);assert.equal(publicInfo.data.person.groups[0].coverURL,cover.data.coverURL);assert.ok(publicInfo.data.person.rsvps.some(e=>e.id===activity.data.id&&e.coverURL===cover.data.coverURL));assert.ok(!JSON.stringify(publicInfo.data).includes('currentPassword'));
  assert.equal((await request(`/people/${owner.userId}/friend`,'POST',{},viewer.sessionToken)).status,200);
  const reloaded=await request('/auth/login','POST',{email:newEmail,password});assert.equal(reloaded.status,200);assert.equal(reloaded.data.profile.name,'Sam Lee');assert.equal(reloaded.data.profile.lifeStages[0],'New In Town');assert.equal(reloaded.data.email,newEmail);assert.equal(reloaded.data.hasPassword,true);
  assert.equal((await request('/me/avatar','DELETE',{},token)).status,200);
 }finally{if(app)await new Promise(r=>app.close(r));tunnel?.close();await rm(directory,{recursive:true,force:true});}
}
test('profile flow persists fields, presets, account data and enforces public visibility and friend preferences',()=>flow());
test('real MySQL profile flow',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>flow(true));
