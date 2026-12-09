import {readFileSync} from 'node:fs';
import mysql from 'mysql2/promise';
import {openSshTunnel} from '../src/numie/ssh-tunnel.js';
const config=JSON.parse(readFileSync(new URL('../private/database-admin.json',import.meta.url),'utf8'));
let tunnel,db;
try {
 tunnel=await openSshTunnel({...config.ssh,targetPort:config.mysql.port});
 db=await mysql.createConnection({...config.mysql,host:'127.0.0.1',port:tunnel.port,connectTimeout:10000});
 const [version]=await db.query('SELECT VERSION() AS version');
 const [grants]=await db.query('SHOW GRANTS');
 const [variables]=await db.query("SHOW VARIABLES WHERE Variable_name IN ('have_ssl','require_secure_transport')");
 const [databases]=await db.query("SELECT SCHEMA_NAME FROM INFORMATION_SCHEMA.SCHEMATA WHERE SCHEMA_NAME='numie_prod'");
 const permissions=grants.map(r=>{const grant=Object.values(r)[0];return {privileges:grant.split(' ON ')[0].replace(/^GRANT /,''),global:grant.includes(' ON *.* '),numie:grant.includes('numie')};});
 const [identity]=await db.query('SELECT CURRENT_USER() AS account');
 console.log(JSON.stringify({connected:true,transport:'SSH with pinned host key',version:version[0].version,ssl:variables,numieDatabaseExists:databases.length>0,admin:grants.some(r=>/ALL PRIVILEGES ON \*\.\*|CREATE.*ON \*\.\*/.test(Object.values(r).join(' '))),accountHost:identity[0].account.split('@').at(-1),permissions,readOnlyCheck:true}));
}catch(error){console.error(JSON.stringify({connected:false,errorCode:error.code||error.message}));process.exitCode=1;}finally{await db?.end();tunnel?.close();}
