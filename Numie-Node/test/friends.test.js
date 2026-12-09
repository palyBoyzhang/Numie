import {fundedFetch} from './support/funded-fetch.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {createApp} from '../src/app.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';

async function flow(mysql=false){
 let tunnel,app;
 try{
  if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
  app=createApp(mysql?{}:{databasePath:':memory:'});await app.ready;await new Promise(r=>app.listen(0,'127.0.0.1',r));
  const base=`http://127.0.0.1:${app.address().port}/api/v1`,suffix=Date.now()+'-'+Math.random().toString(16).slice(2);
  const request=async(path,method='GET',data,token)=>{const r=await fundedFetch(app,base+path,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(token?{authorization:'Bearer '+token}:{})},body:data===undefined?undefined:JSON.stringify(data)});return {status:r.status,body:await r.json()};};
  const create=async(name,city,birthdate)=>{const r=await request('/auth/register','POST',{email:`${name}-${suffix}@test.invalid`,password:'friend-flow-123',profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name,city,birthdate,bio:'A friendly person who enjoys meeting people.',interests:['Reading','Art']}});assert.equal(r.status,201);return r.body;};
  const owner=await create('Owner','New York, NY','1995-01-01'),maya=await create('Maya','New York, NY','2000-05-01'),chris=await create('Chris','New York, NY','1989-01-01'),avery=await create('Avery','London','1972-01-01'),token=owner.sessionToken;
  const discover=async(query)=>{const r=await request('/people/discover?'+query,'GET',undefined,token);assert.equal(r.status,200);return r.body.people;};
  assert.ok((await discover('scope=nearby&age=18-30')).some(p=>p.id===maya.userId));assert.ok(!(await discover('scope=nearby&age=18-30')).some(p=>p.id===chris.userId));
  assert.ok((await discover('scope=nearby&age=31-45')).some(p=>p.id===chris.userId));assert.ok(!(await discover('scope=nearby')).some(p=>p.id===avery.userId));
  assert.equal((await request('/people/discover?age=invalid','GET',undefined,token)).status,422);
  const group=await request('/groups','POST',{name:'Friends '+suffix,city:'New York, NY',description:'A group for meeting people.'},token);assert.equal(group.status,201);
  await request(`/groups/${group.body.id}/membership`,'PUT',{},chris.sessionToken);
  assert.deepEqual((await discover('scope=groups&groupId='+group.body.id)).map(p=>p.id),[chris.userId]);
  await request(`/people/${owner.userId}/friend`,'POST',{},chris.sessionToken);
  await request(`/people/${maya.userId}/friend`,'POST',{},token);await request(`/people/${owner.userId}/friend`,'PUT',{},maya.sessionToken);
  await request(`/people/${avery.userId}/friend`,'POST',{},token);
  let known=(await request('/people/connections','GET',undefined,token)).body.connections;
  assert.equal(known.find(p=>p.id===chris.userId).relationship,'received');assert.equal(known.find(p=>p.id===maya.userId).relationship,'friends');assert.equal(known.find(p=>p.id===avery.userId).relationship,'sent');
  await request('/me/settings','PATCH',{privateProfile:true},maya.sessionToken);
  assert.equal((await request(`/people/${maya.userId}/profile`,'GET',undefined,token)).status,200);
  assert.equal((await request(`/people/${maya.userId}/profile`,'GET',undefined,chris.sessionToken)).status,404);
  assert.ok((await request('/people/connections','GET',undefined,token)).body.connections.some(p=>p.id===maya.userId));
  await request(`/people/${chris.userId}/friend`,'DELETE',undefined,token);await request(`/people/${avery.userId}/friend`,'DELETE',undefined,token);
  known=(await request('/people/connections','GET',undefined,token)).body.connections;assert.equal(known.length,1);assert.equal(known[0].relationship,'friends');
  const publicProfile=(await request(`/people/${maya.userId}/profile`,'GET',undefined,token)).body.person;assert.equal(publicProfile.groupsPublic,false);assert.equal(publicProfile.interestsPublic,true);assert.ok(Array.isArray(publicProfile.rsvps));assert.ok(!JSON.stringify(publicProfile).includes('birthdate'));
  await request(`/people/${maya.userId}/block`,'PUT',{},token);assert.equal((await request('/people/connections','GET',undefined,token)).body.connections.length,0);
 }finally{if(app)await new Promise(r=>app.close(r));tunnel?.close();}
}
test('friends discovery, connection states, private friend profiles and request decisions',()=>flow());
test('real MySQL friends flow',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>flow(true));
