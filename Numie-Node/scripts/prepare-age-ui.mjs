// Explicit historical fixture for the isolated UI-test database; never run on the app database.
import assert from 'node:assert/strict';
import {openDatabase} from '../src/numie/database.js';
import {hashPassword,hashToken} from '../src/numie/auth.js';
import {createAdminAccount} from '../src/numie/admin.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
assert.equal(process.env.MYSQL_DATABASE,'numie_test');
const tunnel=await startDatabaseTunnel();let db;
try{
 db=await openDatabase();await createAdminAccount(db,'admin','new-secret-1234',{reset:true});
 const email='underage-ui@test.invalid',profile={name:'Historical account',birthdate:'2020-01-01',gender:'Prefer not to say',city:'New York',interests:['Reading']},hash=await hashPassword('preview123');
 const old=await db.prepare('SELECT id FROM users WHERE email=?').get(email);
 if(old)await db.prepare('UPDATE users SET password_hash=?,profile_json=? WHERE id=?').run(hash,JSON.stringify(profile),old.id);
 else await db.prepare('INSERT INTO users(email,password_hash,profile_json,created_at) VALUES(?,?,?,?)').run(email,hash,JSON.stringify(profile),new Date().toISOString());
 const appleEmail='apple-safety-ui@test.invalid',appleProfile={name:'Apple safety account',birthdate:'1990-06-15',gender:'Prefer not to say',city:'New York',interests:['Reading']};
 let appleUser=await db.prepare('SELECT id FROM users WHERE email=?').get(appleEmail);
 if(appleUser)await db.prepare('UPDATE users SET password_hash=?,profile_json=? WHERE id=?').run(hash,JSON.stringify(appleProfile),appleUser.id);
 else {const inserted=await db.prepare('INSERT INTO users(email,password_hash,profile_json,created_at) VALUES(?,?,?,?)').run(appleEmail,hash,JSON.stringify(appleProfile),new Date().toISOString());appleUser={id:inserted.lastInsertRowid};}
 await db.prepare("INSERT OR IGNORE INTO auth_identities(provider,subject,user_id) VALUES('apple',?,?)").run('isolated-ui-apple-safety',appleUser.id);
 const unavailableEmail='apple-unavailable-ui@test.invalid',unavailableSubject='isolated-ui-apple-unavailable';let unavailable=await db.prepare('SELECT id FROM users WHERE email=?').get(unavailableEmail);
 if(unavailable)await db.prepare('UPDATE users SET password_hash=?,profile_json=? WHERE id=?').run(hash,JSON.stringify({...appleProfile,name:'Apple account recovery'}),unavailable.id);
 else {const inserted=await db.prepare('INSERT INTO users(email,password_hash,profile_json,created_at) VALUES(?,?,?,?)').run(unavailableEmail,hash,JSON.stringify({...appleProfile,name:'Apple account recovery'}),new Date().toISOString());unavailable={id:inserted.lastInsertRowid};}
 await db.prepare("INSERT OR IGNORE INTO auth_identities(provider,subject,user_id,email) VALUES('apple',?,?,?)").run(unavailableSubject,unavailable.id,unavailableEmail);
 await db.prepare("INSERT OR IGNORE INTO apple_identity_states(subject_hash,user_id,status,revoked_at,status_event_at,email_forwarding,email_event_at,updated_at) VALUES(?,?,'account-deleted',?,?,'disabled',?,?)").run(hashToken(unavailableSubject),unavailable.id,Math.floor(Date.now()/1000)-60,Math.floor(Date.now()/1000)-60,Math.floor(Date.now()/1000)-60,new Date().toISOString());
 await db.prepare('DELETE FROM rate_limits').run();console.log('Isolated age UI fixtures ready.');
}finally{await db?.close();tunnel?.close();}
