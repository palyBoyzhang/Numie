// Consistent, read-only MySQL backup. Keep output in the ignored private directory.
import mysql from 'mysql2/promise';
import {mkdir,writeFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {gzipSync} from 'node:zlib';
import {createHash} from 'node:crypto';
import {mysqlConfig} from '../src/numie/database.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';

const directory=resolve(process.argv[2]||'');
if(!process.argv[2]||!directory.startsWith(resolve('private')+'/'))throw new Error('Output must be under ignored private/');
await mkdir(directory,{recursive:true,mode:0o700});
let connection,tunnel;
try {
  tunnel=await startDatabaseTunnel();
  connection=await mysql.createConnection({...mysqlConfig(),supportBigNumbers:true,bigNumberStrings:true,dateStrings:true});
  const [tables]=await connection.query('SHOW FULL TABLES WHERE Table_type = \'BASE TABLE\'');
  const names=tables.map(row=>Object.values(row)[0]);
  const identifier=name=>'`'+name.replaceAll('`','``')+'`';
  await connection.query('SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ');
  await connection.query('START TRANSACTION WITH CONSISTENT SNAPSHOT, READ ONLY');
  const statements=['-- Numie consistent snapshot; restore into a new empty database only.',
    'SET NAMES utf8mb4;','SET FOREIGN_KEY_CHECKS=0;'];
  const counts={};
  for(const name of names){
    const [ddl]=await connection.query('SHOW CREATE TABLE '+identifier(name));
    statements.push(Object.values(ddl[0])[1]+';');
  }
  statements.push('START TRANSACTION;');
  for(const name of names){
    const [rows,fields]=await connection.query('SELECT * FROM '+identifier(name));
    counts[name]=rows.length;
    for(const row of rows){
      const values=fields.map(field=>{const value=row[field.name];return mysql.escape(value!==null&&typeof value==='object'&&!Buffer.isBuffer(value)?JSON.stringify(value):value);});
      statements.push('INSERT INTO '+identifier(name)+' ('+fields.map(f=>identifier(f.name)).join(',')+') VALUES ('+values.join(',')+');');
    }
  }
  statements.push('COMMIT;','SET FOREIGN_KEY_CHECKS=1;');
  await connection.commit();
  const archive=gzipSync(Buffer.from(statements.join('\n')+'\n'));
  await writeFile(resolve(directory,'database.sql.gz'),archive,{mode:0o600,flag:'wx'});
  const report={database:process.env.MYSQL_DATABASE,createdAt:new Date().toISOString(),consistentSnapshot:true,
    preliminary:true,counts,sha256:createHash('sha256').update(archive).digest('hex'),bytes:archive.length};
  await writeFile(resolve(directory,'manifest.json'),JSON.stringify(report,null,2)+'\n',{mode:0o600,flag:'wx'});
  console.log(JSON.stringify({backedUp:true,tables:names.length,users:counts.users,events:counts.events,bytes:archive.length}));
} finally {await connection?.end();tunnel?.close();}
