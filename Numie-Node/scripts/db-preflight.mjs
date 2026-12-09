import mysql from 'mysql2/promise';
import {mysqlConfig,SCHEMA_VERSION} from '../src/numie/database.js';
import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
let connection,tunnel;
try {
 tunnel=await startDatabaseTunnel();connection=await mysql.createConnection(mysqlConfig());
 const [version]=await connection.query('SELECT VERSION() AS version');
 const [schema]=await connection.query('SELECT MAX(version) AS version FROM schema_migrations');
 const [grants]=await connection.query('SHOW GRANTS');
 let isolated=false;try{await connection.query('SELECT User FROM mysql.user LIMIT 1');}catch(error){isolated=error.code==='ER_TABLEACCESS_DENIED_ERROR';}
 const [counts]=await connection.query('SELECT (SELECT COUNT(*) FROM users) AS users,(SELECT COUNT(*) FROM events) AS events');
 const [tls]=await connection.query("SHOW STATUS LIKE 'Ssl_cipher'");
 console.log(JSON.stringify({connected:true,database:process.env.MYSQL_DATABASE,version:version[0].version,schemaVersion:schema[0].version,schemaReady:schema[0].version===SCHEMA_VERSION,transport:tunnel?'SSH with pinned host key':tls[0]?.Value?'TLS':'local',counts:counts[0],systemTablesBlocked:isolated,runtimeCannotGrant:grants.every(r=>!Object.values(r)[0].includes('WITH GRANT OPTION')),readOnlyCheck:true}));
}catch(error){console.log(JSON.stringify({connected:false,errorCode:error.code||'CONNECTION_FAILED',readOnlyCheck:true}));process.exitCode=1;}
finally{await connection?.end();tunnel?.close();}
