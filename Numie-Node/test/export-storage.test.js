import test from 'node:test';import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';import {mkdtemp,mkdir,writeFile,readFile,rm,stat} from 'node:fs/promises';import {join} from 'node:path';import {tmpdir} from 'node:os';
import {openDatabase} from '../src/numie/database.js';import {hashToken} from '../src/numie/auth.js';import {scopedExportDirectory,createDataExports} from '../src/numie/exports.js';
test('export storage isolates databases, preserves owned legacy files and marks missing copies unavailable',async()=>{
 const base=await mkdtemp(join(tmpdir(),'numie-export-isolation-')),dbA=await openDatabase(':memory:'),dbB=await openDatabase(':memory:');let serviceA,serviceB;
 try{
  async function fixture(db,name){const account=await db.prepare('INSERT INTO users(email,password_hash,profile_json,created_at) VALUES(NULL,?,?,?)').run('fixture-hash','{}',new Date().toISOString());const id=randomUUID();await db.prepare("INSERT INTO data_exports(id,user_id,client_id,status,credential_hash,created_at,expires_at,error_text) VALUES(?,?,?,'ready',?,?,?,'')").run(id,account.lastInsertRowid,randomUUID(),hashToken('fixture-hash'),new Date().toISOString(),Date.now()+86400000);await mkdir(join(base,id));await writeFile(join(base,id,'archive.zip'),name);return id;}
  const a=await fixture(dbA,'database A private ZIP'),b=await fixture(dbB,'database B private ZIP');
  const rootA=await scopedExportDirectory(dbA,'mysql-numie_prod',base);assert.equal(await readFile(join(rootA,a,'archive.zip'),'utf8'),'database A private ZIP');assert.ok(await stat(join(base,b,'archive.zip')));
  const rootB=await scopedExportDirectory(dbB,'mysql-numie_test',base);assert.notEqual(rootA,rootB);assert.equal(await readFile(join(rootB,b,'archive.zip'),'utf8'),'database B private ZIP');
  assert.equal(await scopedExportDirectory(dbA,'mysql-numie_prod',base),rootA,'Migration can run more than once');
  serviceA=await createDataExports(dbA,{directory:rootA});serviceB=await createDataExports(dbB,{directory:rootB});
  assert.equal(await readFile(join(rootA,a,'archive.zip'),'utf8'),'database A private ZIP');assert.equal(await readFile(join(rootB,b,'archive.zip'),'utf8'),'database B private ZIP');
  await serviceA.close();serviceA=null;await rm(join(rootA,a,'archive.zip'));serviceA=await createDataExports(dbA,{directory:rootA});
  const missing=await dbA.prepare('SELECT status,error_text FROM data_exports WHERE id=?').get(a);assert.equal(missing.status,'failed');assert.match(missing.error_text,/Create a new copy/);assert.equal(await readFile(join(rootB,b,'archive.zip'),'utf8'),'database B private ZIP');
  await assert.rejects(scopedExportDirectory(dbA,'../escape',base),/Invalid export storage namespace/);
 }finally{await serviceA?.close();await serviceB?.close();await dbA.close();await dbB.close();await rm(base,{recursive:true,force:true});}
});
