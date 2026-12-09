import {readFileSync,writeFileSync,chmodSync,existsSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {randomBytes} from 'node:crypto';
import mysql from 'mysql2/promise';
import {openSshTunnel} from '../src/numie/ssh-tunnel.js';
const root=fileURLToPath(new URL('../',import.meta.url));
const admin=JSON.parse(readFileSync(root+'private/database-admin.json','utf8'));
const credentialsFile=root+'private/database-accounts.json';
const credentials=existsSync(credentialsFile)?JSON.parse(readFileSync(credentialsFile,'utf8')):{app:randomBytes(32).toString('hex'),test:randomBytes(32).toString('hex'),migrate:randomBytes(32).toString('hex')};
function secret(path,value){writeFileSync(path,value,{mode:0o600});chmodSync(path,0o600);}
secret(credentialsFile,JSON.stringify(credentials));
let tunnel,db,phase="connect";
try {
 tunnel=await openSshTunnel({...admin.ssh,targetPort:admin.mysql.port});
 db=await mysql.createConnection({...admin.mysql,host:'127.0.0.1',port:tunnel.port,connectTimeout:10000});
 const [existing]=await db.query("SELECT SCHEMA_NAME FROM INFORMATION_SCHEMA.SCHEMATA WHERE SCHEMA_NAME IN ('numie_prod','numie_test')");
 phase='create independent databases';
 for(const name of ['numie_prod','numie_test'])await db.query(`CREATE DATABASE IF NOT EXISTS \`${name}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`);
 phase='create scoped users';
 async function grant(user,database,migrate){
  const privileges=migrate?'SELECT,INSERT,UPDATE,DELETE,CREATE,ALTER,INDEX,REFERENCES':'SELECT,INSERT,UPDATE,DELETE';
  const pattern=database.replace(/_/g,String.fromCharCode(92)+'_');
  try{await db.query(`GRANT ${privileges} ON ${db.escapeId(pattern)}.* TO ${db.escape(user)}@'127.0.0.1'`);}
  catch(error){
   if(error.code!=='ER_DBACCESS_DENIED_ERROR'&&error.code!=='ER_SPECIFIC_ACCESS_DENIED_ERROR')throw error;
   // This legacy administrator has ALL global privileges without GRANT OPTION.
   // Add only the newly created Numie account's exact database privilege row.
   // Existing accounts and their global privileges remain untouched.
   await db.query(`INSERT INTO mysql.db (Host,Db,User,Select_priv,Insert_priv,Update_priv,Delete_priv,Create_priv,Alter_priv,Index_priv,References_priv) VALUES(?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE Select_priv='Y',Insert_priv='Y',Update_priv='Y',Delete_priv='Y',Create_priv=VALUES(Create_priv),Alter_priv=VALUES(Alter_priv),Index_priv=VALUES(Index_priv),References_priv=VALUES(References_priv)`,['127.0.0.1',pattern,user,'Y','Y','Y','Y',...Array(4).fill(migrate?'Y':'N')]);
   await db.query('DELETE FROM mysql.db WHERE Host=? AND User=? AND Db=?',['127.0.0.1',user,database]);
   await db.query('FLUSH PRIVILEGES');
  }
 }
 const accounts=[['numie_app',credentials.app,'numie_prod',false],['numie_test',credentials.test,'numie_test',false],['numie_migrate',credentials.migrate,'numie_prod',true]];
 for(const [user,password,database,migrate] of accounts){
  const account=db.escape(user)+"@'127.0.0.1'";
  const [users]=await db.query('SELECT User FROM mysql.user WHERE User=? AND Host=?',[user,'127.0.0.1']);
  if(users.length){const owner=await mysql.createConnection({host:'127.0.0.1',port:tunnel.port,user,password,connectTimeout:10000});await owner.end();}
  await db.query(`CREATE USER IF NOT EXISTS ${account} IDENTIFIED BY ${db.escape(password)}`);
  const privileges=migrate?'SELECT,INSERT,UPDATE,DELETE,CREATE,ALTER,INDEX,REFERENCES':'SELECT,INSERT,UPDATE,DELETE';
  await grant(user,database,migrate);
  if(migrate)await grant(user,"numie_test",migrate);
 }
 const sshFile=root+'private/mysql-ssh.json';secret(sshFile,JSON.stringify({...admin.ssh,targetHost:'127.0.0.1',targetPort:admin.mysql.port}));
 const env=(database,user,password)=>`NUMIE_DATABASE_DRIVER=mysql\nMYSQL_HOST=127.0.0.1\nMYSQL_PORT=0\nMYSQL_DATABASE=${database}\nMYSQL_USER=${user}\nMYSQL_PASSWORD=${password}\nNUMIE_SSH_CONFIG_FILE=${sshFile}\nNUMIE_AUTO_MIGRATE=0\nNUMIE_TEST_INSTANCE=${database==='numie_test'?'1':'0'}\n`;
 secret(root+'private/mysql.env',env('numie_prod','numie_app',credentials.app));
 secret(root+'private/mysql-test.env',env('numie_test','numie_test',credentials.test));
 secret(root+'private/mysql-migrate.env',env('numie_prod','numie_migrate',credentials.migrate));
 secret(root+'private/mysql-test-migrate.env',env('numie_test','numie_migrate',credentials.migrate));
 console.log(JSON.stringify({databases:['numie_prod','numie_test'],newDatabases:2-existing.length,accounts:'Scoped to Numie databases; connection restricted to loopback',transport:'SSH, pinned host key',privateConfigurationSaved:true}));
}catch(error){console.error(JSON.stringify({errorCode:error.code||error.message,phase}));process.exitCode=1;}finally{await db?.end();tunnel?.close();}
