import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
import {openDatabase} from '../src/numie/database.js';
assert.ok(process.argv.includes('--apply'),'Pass --apply to add curated room messages.');
const entries=[
 ['What are you reading?',[
  ['Chloe Rivera','A quiet reading break is always a good idea.'],
  ['Liam Parker','I love finding a book that makes me slow down.'],
  ['Emma Carter','Does anyone have a favorite book to recommend?'],
  ['Oliver Hayes','Adding a little more reading time to my week.']]],
 ['Coffee & a little catch-up',[
  ['Maya Brooks','That looks like a lovely coffee break.'],
  ['Noah Ellis','A warm drink and good company sounds perfect.'],
  ['Isabella Chen','Taking a small afternoon break with you all.'],
  ['Lucas Reed','What is everyone’s favorite coffee order?']]],
 ['A little time in the garden',[
  ['Emma Carter','The flowers are such a lovely color.'],
  ['Ethan Cole','A little time outdoors makes my day better.'],
  ['Chloe Rivera','I would love to grow a few plants this spring.'],
  ['Alex Morgan','Such a peaceful little corner of the garden.']]]
];
const tunnel=await startDatabaseTunnel();const db=await openDatabase();
try {
 const users=await db.prepare("SELECT id,profile_json FROM users WHERE NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=users.id AND m.status IN ('banned','deleted'))").all();
 const named=new Map(users.map(u=>[(typeof u.profile_json==='string'?JSON.parse(u.profile_json):u.profile_json).name,u.id]));
 let added=0;const result=[];
 await db.withTransaction(async()=>{
  for(const [title,messages] of entries){
   const rooms=await db.prepare("SELECT id FROM live_rooms WHERE title=? AND status='published'").all(title);assert.equal(rooms.length,1,'Expected one published room: '+title);const room=rooms[0].id;await db.lockRow('live_rooms',room);
   for(let i=0;i<messages.length;i++){
    const [name,text]=messages[i],user=named.get(name);assert.ok(user,'Existing author required: '+name);
    const hash=createHash('sha256').update('numie-curated-live-v1/'+title+'/'+i).digest('hex');const key=`${hash.slice(0,8)}-${hash.slice(8,12)}-${hash.slice(12,16)}-${hash.slice(16,20)}-${hash.slice(20,32)}`;
    const prior=await db.prepare('SELECT room_id,text FROM live_comments WHERE user_id=? AND client_id=?').get(user,key);
    if(prior){assert.equal(Number(prior.room_id),Number(room));assert.equal(prior.text,text);continue;}
    const now=new Date().toISOString();const inserted=await db.prepare('INSERT INTO live_comments(room_id,user_id,client_id,text,created_at) VALUES(?,?,?,?,?)').run(room,user,key,text,now);
    await db.prepare("INSERT INTO admin_audit(admin_id,action,entity_type,entity_id,detail_json,created_at) VALUES(1,'created','live_comment',?,?,?)").run(String(inserted.lastInsertRowid),JSON.stringify({source:'curated-room-conversation',roomId:room}),now);added++;
   }
   result.push({roomId:room,title,messages:messages.length});
  }
 });console.log(JSON.stringify({added,rooms:result}));
}finally{await db.close();tunnel?.close();}
