import {fundedFetch} from './support/funded-fetch.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {createApp} from '../src/app.js';
import {createAdminAccount} from '../src/numie/admin.js';
import {calendarEvent,calendarFile} from '../src/numie/calendar.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
test('calendar files preserve instants, escape text and fold UTF-8 without injecting components',()=>{
 const e=calendarEvent({id:42,title:'Coffee, books; friends\\\nBEGIN:VEVENT '+ '🎉朋友'.repeat(40),location:'Library; Room, 2',description:'First\r\nSecond'}, {startAt:'2027-03-14T07:00:00Z',endAt:'2027-03-14T09:00:00Z',timeZone:'America/New_York'});
 const ics=calendarFile(e,new Date('2026-12-07T04:00:00Z'));assert.ok(ics.endsWith('END:VCALENDAR\r\n'));for(const line of ics.split('\r\n'))assert.ok(Buffer.byteLength(line)<=75);
 const unfolded=ics.replace(/\r\n /g,'');assert.equal(unfolded.split('\r\n').filter(l=>l==='BEGIN:VEVENT').length,1);assert.ok(unfolded.includes('DTSTART:20270314T070000Z'));assert.ok(unfolded.includes('DTEND:20270314T090000Z'));assert.ok(unfolded.includes('UID:numie-event-42@numieapps.cn'));assert.ok(unfolded.includes('LOCATION:Library\\; Room\\, 2'));assert.ok(unfolded.includes('DESCRIPTION:First\\nSecond'));assert.ok(unfolded.includes('🎉朋友'.repeat(40)));assert.ok(!unfolded.includes('�'));
 assert.throws(()=>calendarEvent({id:1},{startAt:'bad',endAt:'bad',timeZone:'UTC'}),{status:422});assert.throws(()=>calendarEvent({id:1},{startAt:'2027-01-01',endAt:'2027-01-02',timeZone:'invalid'}),{status:422});
});
async function flow(mysql=false){let app,tunnel;try{
 if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
 app=createApp(mysql?{}:{databasePath:':memory:'});const {db}=await app.ready;await new Promise(r=>app.listen(0,'127.0.0.1',r));const base=`http://127.0.0.1:${app.address().port}/api/v1`;
 const req=async(path,method='GET',body,token)=>{const r=await fundedFetch(app,base+path,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...(token?{authorization:'Bearer '+token}:{})},body:body===undefined?undefined:JSON.stringify(body)});return {status:r.status,data:await r.json()};};
 const register=async name=>(await req('/auth/register','POST',{email:randomUUID()+'@test.invalid',password:'calendar-pass-123',profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name,city:'New York, NY'}})).data;
 const host=await register('Host'),guest=await register('Guest'),other=await register('Other');const g=(await req('/groups','POST',{name:'Calendar '+randomUUID(),city:'New York, NY',description:'Books and good company'},host.sessionToken)).data;
 const schedule={localStart:'2027-03-14T03:00',localEnd:'2027-03-14T05:00',timeZone:'America/New_York'};
 const result=await req('/events','POST',{...schedule,groupId:g.id,title:'Reading, coffee and friends',location:'Library',description:'Bring your book'},host.sessionToken);assert.equal(result.status,201);const id=result.data.id;
 const current=await req(`/events/${id}/calendar`);assert.equal(current.status,200,JSON.stringify(current.data));assert.equal(current.data.event.startAt,'2027-03-14T07:00:00.000Z');assert.equal(current.data.event.endAt,'2027-03-14T09:00:00.000Z');assert.equal(current.data.event.timeZone,'America/New_York');assert.match(current.data.filename,/^numie-event-\d+\.ics$/);assert.ok(current.data.ics.includes('SUMMARY:Reading\\, coffee and friends'));
 assert.equal((await req('/me/calendar')).status,401);assert.ok((await req('/me/calendar','GET',undefined,host.sessionToken)).data.events.some(e=>e.id===id&&e.hosted));assert.ok(!(await req('/me/calendar','GET',undefined,other.sessionToken)).data.events.some(e=>e.id===id));
 await req(`/events/${id}/registration`,'PUT',{guests:0},guest.sessionToken);assert.ok((await req('/me/calendar','GET',undefined,guest.sessionToken)).data.events.some(e=>e.id===id&&!e.hosted));
 const updated=await req(`/events/${id}`,'PATCH',{localStart:'2027-03-15T18:00',localEnd:'2027-03-15T20:00',timeZone:'America/New_York',title:'Updated reading circle'},host.sessionToken);assert.equal(updated.status,200);const next=(await req(`/events/${id}/calendar`)).data;assert.equal(next.event.uid,current.data.event.uid);assert.equal(next.event.startAt,'2027-03-15T22:00:00.000Z');assert.equal(next.event.title,'Updated reading circle');
 // Administrative schedule edits feed the same calendar response used by the App.
 const password=mysql?'new-secret-1234':'calendar-admin-secret-123';await createAdminAccount(db,'admin',password,{reset:mysql});
 const management=base.replace('/api/v1','/api/admin/v1');const login=await fundedFetch(app,management+'/auth/login',{method:'POST',headers:{'content-type':'application/json','x-numie-admin':'1'},body:JSON.stringify({username:'admin',password})});assert.equal(login.status,200);const cookie=login.headers.get('set-cookie').split(';')[0];
 const edited=await fundedFetch(app,management+`/events/${id}`,{method:'PATCH',headers:{'content-type':'application/json','x-numie-admin':'1',cookie},body:JSON.stringify({groupId:g.id,title:'Managed calendar plan',date:'2027-03-16',time:'6:00 PM',localStart:'2027-03-16T18:00',localEnd:'2027-03-16T20:00',timeZone:'America/New_York',location:'Main Library',category:'Reading',description:'Updated by the organizer',capacity:100,cover:3})});assert.equal(edited.status,200);
 const managed=(await req(`/events/${id}/calendar`)).data.event;assert.equal(managed.title,'Managed calendar plan');assert.equal(managed.startAt,'2027-03-16T22:00:00.000Z');assert.equal(managed.uid,current.data.event.uid);
 await req(`/events/${id}/registration`,'DELETE',undefined,guest.sessionToken);assert.ok(!(await req('/me/calendar','GET',undefined,guest.sessionToken)).data.events.some(e=>e.id===id));
 await db.prepare("INSERT INTO moderation_states(entity_type,entity_id,status,reason,updated_at) VALUES('event',?,'hidden','Review',?)").run(id,new Date().toISOString());assert.equal((await req(`/events/${id}/calendar`)).status,404);assert.ok(!(await req('/me/calendar','GET',undefined,host.sessionToken)).data.events.some(e=>e.id===id));await db.prepare("DELETE FROM moderation_states WHERE entity_type='event' AND entity_id=?").run(id);
 await req(`/events/${id}`,'PATCH',{status:'cancelled'},host.sessionToken);assert.equal((await req(`/events/${id}/calendar`)).status,409);assert.ok(!(await req('/me/calendar','GET',undefined,host.sessionToken)).data.events.some(e=>e.id===id));
 const legacy=(await req('/events','POST',{groupId:g.id,title:'Date to be confirmed',description:'Waiting for a time',location:'Library',date:'2027-05-10',time:'12:00'},host.sessionToken)).data.id;assert.equal((await req(`/events/${legacy}/calendar`)).status,422);assert.ok((await req('/me/calendar','GET',undefined,host.sessionToken)).data.unscheduled>=1);
 assert.equal((await req('/events/999999999/calendar')).status,404);
}finally{if(app)await new Promise(r=>app.close(r));tunnel?.close();}}
test('calendar metadata and personal plans follow current schedules, registrations and moderation',()=>flow());
test('real MySQL calendar',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>flow(true));
