// Local-only, disposable API for native acceptance tests. Never uses the configured MySQL database.
import assert from 'node:assert/strict';
import {createServer, request} from 'node:http';
import {mkdtemp, mkdir, readFile, copyFile, rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {randomUUID} from 'node:crypto';
import {createApp} from '../src/app.js';
import {createAdminAccount} from '../src/numie/admin.js';
import {hashPassword, hashToken} from '../src/numie/auth.js';
import {createCommunity} from '../src/numie/community.js';

assert.notEqual(process.env.NODE_ENV, 'production', 'Acceptance fixtures are forbidden in production');
Object.assign(process.env, {NODE_ENV:'test', NUMIE_TEST_INSTANCE:'1', NUMIE_DATABASE_DRIVER:'sqlite',
  NUMIE_AUTO_MIGRATE:'1', NUMIE_AUTH_CODE_DELIVERY:'local', NUMIE_SEED_DESIGN:'0'});
const directory = await mkdtemp(join(tmpdir(), 'numie-acceptance-'));
const app = createApp({databasePath:':memory:', seed:false, uploadDirectory:directory});
const {db} = await app.ready;
await createAdminAccount(db, 'admin', 'new-secret-1234');
const hash = await hashPassword('preview123');
for (const [email, underage, subject, revoked] of [
  ['underage-ui@test.invalid', true, '', false],
  ['apple-safety-ui@test.invalid', false, 'isolated-ui-apple-safety', false],
  ['apple-unavailable-ui@test.invalid', false, 'isolated-ui-apple-unavailable', true],
]) {
  const profile = {name:'Account safety fixture', birthdate:underage?'2020-01-01':'1990-06-15',
    gender:'Prefer not to say', city:'New York', interests:['Reading']};
  const result = await db.prepare('INSERT INTO users(email,password_hash,profile_json,created_at) VALUES(?,?,?,?)')
    .run(email, hash, JSON.stringify(profile), new Date().toISOString());
  if (subject) {
    await db.prepare("INSERT INTO auth_identities(provider,subject,user_id,email) VALUES('apple',?,?,?)")
      .run(subject, result.lastInsertRowid, email);
    if (revoked) {
      const time = Math.floor(Date.now()/1000)-60;
      await db.prepare("INSERT INTO apple_identity_states(subject_hash,user_id,status,revoked_at,status_event_at,email_forwarding,email_event_at,updated_at) VALUES(?,?,'account-deleted',?,?,'disabled',?,?)")
        .run(hashToken(subject), result.lastInsertRowid, time, time, time, new Date().toISOString());
    }
  }
}
await new Promise(resolve => app.listen(0, '127.0.0.1', resolve));
const ownerResponse = await fetch(`http://127.0.0.1:${app.address().port}/api/v1/auth/register`, {
  method:'POST', headers:{'content-type':'application/json'},
  body:JSON.stringify({email:'room-host@test.invalid',password:'preview123',profile:{name:'Maya',
    city:'New York',birthdate:'1990-01-01',gender:'Female',interests:['Reading'],avatarPreset:1}}),
});
assert.equal(ownerResponse.status, 201);
const owner = await ownerResponse.json();
const library = fileURLToPath(new URL('../data/live-library/', import.meta.url));
const manifest = JSON.parse(await readFile(join(library, 'manifest.json'), 'utf8'));
manifest.sort((a,b) => (a.sourceID===4948?-1:b.sourceID===4948?1:0));
await mkdir(join(directory, 'live'), {recursive:true});
for (const media of manifest) {
  const key = randomUUID();
  await copyFile(join(library, media.video), join(directory, 'live', key+'.mp4'));
  await copyFile(join(library, media.cover), join(directory, 'live', key+'.jpg'));
  const result = await db.prepare("INSERT INTO live_rooms(host_id,title,category,cover,status) VALUES(?,?,?,1,'published')")
    .run(owner.userId, media.title, media.category);
  await createCommunity(db).saveDetails('live', Number(result.lastInsertRowid), {
    mediaKey:key,duration:media.duration,credit:media.credit,sourceURL:media.sourceURL,licenseURL:media.licenseURL,
  });
}
const proxy = createServer((req,res) => {
  const start = () => {
    const upstream = request({hostname:'127.0.0.1',port:app.address().port,path:req.url,
      method:req.method,headers:req.headers}, response => {
      res.writeHead(response.statusCode, response.headers); response.pipe(res);
    });
    upstream.on('error', () => {if(!res.headersSent)res.writeHead(502);res.end();});
    req.on('aborted', () => upstream.destroy()); req.pipe(upstream);
  };
  // Deterministic latency lets UI tests observe loading and confirm navigation stays responsive.
  if(req.url.startsWith('/api/v1/bootstrap')||req.url.startsWith('/api/v1/live-rooms'))setTimeout(start,2200);
  else start();
});
await new Promise((resolve,reject) => {proxy.once('error',reject);proxy.listen(3402,'127.0.0.1',resolve);});
console.log('Native acceptance API: 127.0.0.1:3402, disposable SQLite, local verification codes, licensed media.');
let closing = false;
async function close() {
  if(closing)return;closing=true;
  proxy.closeAllConnections();await new Promise(resolve => proxy.close(resolve));
  app.closeAllConnections();await new Promise(resolve => app.close(resolve));
  await rm(directory,{recursive:true,force:true});
}
process.once('SIGINT',close);process.once('SIGTERM',close);
