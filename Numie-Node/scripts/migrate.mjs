import {startDatabaseTunnel} from '../src/numie/ssh-tunnel.js';
import {openDatabase,SCHEMA_VERSION} from '../src/numie/database.js';
let tunnel,db;
try{
 tunnel=await startDatabaseTunnel();
 db=await openDatabase(undefined,{migrate:true});
 console.log(`Database migration complete: ${db.dialect}, schema ${SCHEMA_VERSION}`);
}catch(error){console.error('Migration failed:',error.code||error.name);process.exitCode=1;}
finally{await db?.close();tunnel?.close();}
