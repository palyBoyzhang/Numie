import {fundedFetch} from './support/funded-fetch.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import sharp from 'sharp';
import {createApp} from '../src/app.js';
import {createAdminAccount} from '../src/numie/admin.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
async function flow(mysql=false){
 let app,tunnel;const dir=await mkdtemp(join(tmpdir(),'numie-content-'));
 try{
 if(mysql){assert.equal(process.env.MYSQL_DATABASE,'numie_test');tunnel=await startDatabaseTunnel();}
 app=createApp({...(!mysql?{databasePath:':memory:'}:{}),uploadDirectory:dir});const {db}=await app.ready;
 const tag=randomUUID(),username='admin',password=mysql?'new-secret-1234':'content-secret-123';await createAdminAccount(db,username,password,{reset:mysql});
 await new Promise(r=>app.listen(0,'127.0.0.1',r));const base='http://127.0.0.1:'+app.address().port;
 const req=async(path,method='GET',body,headers={})=>{const r=await fundedFetch(app,base+path,{method,headers:{'content-type':'application/json','x-numie-client':'ios',...headers},body:body===undefined?undefined:JSON.stringify(body)});return {status:r.status,data:await r.json(),headers:r.headers};};
 const register=async name=>(await req('/api/v1/auth/register','POST',{email:name+tag+'@test.invalid',password:'content-pass-123',profile:{birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],name,city:'New York, NY'}})).data;
 const owner=await register('Owner'),member=await register('Member'),other=await register('Other');
 const auth=u=>({authorization:'Bearer '+u.sessionToken});
 const api=(p,m,b,u)=>req('/api/v1'+p,m,b,u?auth(u):{});
 const g=await api('/groups','POST',{name:'Content '+tag,city:'New York, NY',description:'Shared interests'},owner);assert.equal(g.status,201);
 const event=await api('/events','POST',{groupId:g.data.id,title:'Book circle '+tag,date:'2027-02-10',time:'12:00',location:'Library',description:'Bring a book'},owner);assert.equal(event.status,201);const id=event.data.id;
 await api(`/events/${id}/registration`,'PUT',{guests:0},member);
 assert.equal((await api(`/events/${id}/comments`,'POST',{text:'Hi',clientId:randomUUID()})).status,401);
 assert.equal((await api(`/events/${id}/comments`,'POST',{text:' ',clientId:randomUUID()},member)).status,422);
 const post={text:'Looking forward to meeting everyone.',clientId:randomUUID()};const comment=await api(`/events/${id}/comments`,'POST',post,member);assert.equal(comment.status,200,JSON.stringify(comment.data));const cid=comment.data.id;
 const likePath=`/comments/${cid}/like`;assert.equal((await api(likePath,'PUT',{})).status,401);
 for(let i=0;i<2;i++){const liked=await api(likePath,'PUT',{},other);assert.equal(liked.status,200);assert.equal(liked.data.comments.find(c=>c.id===cid).likeCount,1);assert.equal(liked.data.comments.find(c=>c.id===cid).liked,true);}
 assert.equal((await api(likePath,'PUT',{},member)).data.comments.find(c=>c.id===cid).likeCount,2);
 assert.equal((await api(likePath,'DELETE',{},other)).data.comments.find(c=>c.id===cid).likeCount,1);
 // Likes are scoped to one comment and one viewer, including after reload/unlike.
 const second=await api(`/events/${id}/comments`,'POST',{text:'Bringing another book.',clientId:randomUUID()},member);const secondID=second.data.id;
 let independent=await api(`/comments/${secondID}/like`,'PUT',{},other);
 assert.equal(independent.data.comments.find(c=>c.id===secondID).liked,true);
 assert.equal(independent.data.comments.find(c=>c.id===cid).liked,false);
 assert.equal(independent.data.comments.find(c=>c.id===cid).likeCount,1);
 independent=await api(`/events/${id}/content`,'GET',undefined,member);
 assert.equal(independent.data.comments.find(c=>c.id===cid).liked,true);
 assert.equal(independent.data.comments.find(c=>c.id===secondID).liked,false);
 await api(`/comments/${secondID}/like`,'DELETE',{},other);
 independent=await api(`/events/${id}/content`,'GET',undefined,other);
 assert.equal(independent.data.comments.find(c=>c.id===secondID).liked,false);
 assert.equal(independent.data.comments.find(c=>c.id===secondID).likeCount,0);
 await api(`/comments/${secondID}`,'DELETE',undefined,member);
 const author=comment.data.comments.find(c=>c.id===cid).userId;await api(`/people/${author}/block`,'PUT',{},other);assert.equal((await api(likePath,'PUT',{},other)).status,404);await api(`/people/${author}/block`,'DELETE',{},other);

 assert.equal((await api(`/events/${id}/comments`,'POST',post,member)).data.id,cid);
 assert.equal((await api(`/events/${id}/comments`,'POST',{...post,text:'Different'},member)).status,409);
 assert.ok((await api('/notifications','GET',undefined,owner)).data.notifications.some(n=>n.type==='comment'));
 assert.equal((await api(`/comments/${cid}`,'DELETE',undefined,other)).status,403);
 const image=(await sharp({create:{width:900,height:600,channels:3,background:'#b592c5'}}).jpeg().withMetadata().toBuffer()).toString('base64');
 const upload=await api('/media/photos','POST',{image},member);assert.equal(upload.status,200,JSON.stringify(upload.data));const url=upload.data.photoURL;assert.match(url,/^\/media\/photos\//);
 assert.equal((await fundedFetch(app,base+url)).status,404);const served=await fundedFetch(app,base+url,{headers:auth(member)});const meta=await sharp(Buffer.from(await served.arrayBuffer())).metadata();assert.equal(meta.width/meta.height,1.5);assert.ok(!meta.exif);
 assert.equal((await api(`/events/${id}/photos`,'POST',{url,clientId:randomUUID()},other)).status,403);
 assert.equal((await api(`/events/${id}/photos`,'POST',{url,clientId:randomUUID()},owner)).status,422);
 const photo={url,caption:'A great afternoon',clientId:randomUUID()};const added=await api(`/events/${id}/photos`,'POST',photo,member);assert.equal(added.status,200,JSON.stringify(added.data));const pid=added.data.id;
 assert.equal((await api(`/events/${id}/photos`,'POST',photo,member)).data.id,pid);
 assert.ok(added.data.photos.some(p=>p.id===pid&&p.owned&&p.caption===photo.caption));
 await db.prepare('INSERT INTO event_photos(event_id,url,created_at) VALUES(?,?,?)').run(id,'./assets/numie/cover-01.webp',new Date().toISOString());
 const listed=(await api(`/events/${id}/content`,'GET',undefined,member)).data;assert.ok(listed.photos.some(p=>p.assetPath==='numie/cover-01.webp'&&!p.url));assert.equal((await api(`/events/${id}/content?beforeComment=bad`)).status,422);
 const report={entityType:'comment',entityId:cid,reason:'spam',body:'Please review this comment.',clientId:randomUUID()};const sent=await api('/reports','POST',report,other);assert.equal(sent.status,201);assert.equal((await api('/reports','POST',report,other)).data.id,sent.data.id);assert.equal((await api('/reports','POST',{...report,body:'Changed'},other)).status,409);
 const feedback=await api('/feedback','POST',{body:'Please add more reading categories.',clientId:randomUUID()},member);assert.equal(feedback.status,201);
 assert.equal((await req('/api/admin/v1/community/content')).status,401);
 const login=await req('/api/admin/v1/auth/login','POST',{username,password},{'x-numie-admin':'1'});assert.equal(login.status,200);const ah={'x-numie-admin':'1',cookie:login.headers.get('set-cookie').split(';')[0]},admin=(p,m,b)=>req('/api/admin/v1'+p,m,b,ah);
 assert.ok((await admin('/community/content?kind=reports&q=review')).data.items.some(r=>r.id===sent.data.id));assert.ok((await admin('/community/content?kind=feedback')).data.items.some(r=>r.id===feedback.data.id));
 assert.equal((await admin(`/community/reports/${sent.data.id}`,'PATCH',{status:'resolved',note:''})).status,422);assert.equal((await admin(`/community/reports/${sent.data.id}`,'PATCH',{status:'resolved',note:'Reviewed and hidden.'})).status,200);
 for(const [kind,contentID] of [['comments',cid],['photos',pid]])assert.equal((await admin(`/community/${kind}/${contentID}`,'PATCH',{status:'hidden',reason:'Community review'})).status,200);
 assert.equal((await api(likePath,'PUT',{},other)).status,404);
 const hidden=(await api(`/events/${id}/content`,'GET',undefined,member)).data;assert.ok(!hidden.comments.some(c=>c.id===cid));assert.ok(!hidden.photos.some(p=>p.id===pid));assert.equal((await fundedFetch(app,base+url)).status,404);assert.equal((await fundedFetch(app,base+url.replace('/photos/','/avatars/'))).status,404);
 assert.equal((await admin(`/community/photos/${pid}`,'PATCH',{status:'active',reason:'Approved'})).status,200);assert.equal((await fundedFetch(app,base+url)).status,200);
 assert.ok((await admin('/audit')).data.items.some(a=>a.action==='report_reviewed'));
 assert.equal((await api(`/photos/${pid}`,'DELETE',undefined,other)).status,403);assert.equal((await api(`/photos/${pid}`,'DELETE',undefined,member)).status,200);assert.equal((await fundedFetch(app,base+url)).status,404);
 assert.equal((await api(`/comments/${cid}`,'DELETE',undefined,member)).status,200);assert.equal(Number((await db.prepare('SELECT COUNT(*) AS n FROM event_comment_likes WHERE comment_id=?').get(cid)).n),0);
 }finally{if(app)await new Promise(r=>app.close(r));tunnel?.close();await rm(dir,{recursive:true,force:true});}
}
test('event photos, comments, ownership, idempotency and administration moderation',{skip:process.env.NUMIE_MYSQL_TEST==='1'},()=>flow());
test('real MySQL content moderation',{skip:process.env.NUMIE_MYSQL_TEST!=='1'},()=>flow(true));
