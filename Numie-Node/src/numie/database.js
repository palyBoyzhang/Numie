import { DatabaseSync } from 'node:sqlite';
import mysql from 'mysql2/promise';
import { AsyncLocalStorage } from 'node:async_hooks';
import { mkdirSync, readFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

export const SCHEMA_VERSION = 22;
export function mysqlConfig(env=process.env) {
  let config;
  if(env.DATABASE_URL){ const url=new URL(env.DATABASE_URL);if(url.protocol!=='mysql:')throw new Error('DATABASE_URL must use mysql://');config={host:url.hostname,port:Number(url.port||3306),user:decodeURIComponent(url.username),password:decodeURIComponent(url.password),database:decodeURIComponent(url.pathname.slice(1))}; }
  else config={host:env.MYSQL_HOST,port:Number(env.MYSQL_PORT||3306),user:env.MYSQL_USER,password:env.MYSQL_PASSWORD,database:env.MYSQL_DATABASE};
  if(!config.host||!config.user||!config.database)throw new Error('MySQL host, user and database are required');
  if(!/^[a-zA-Z0-9_]+$/.test(config.database))throw new Error('Invalid MySQL database name');
  if(env.MYSQL_SOCKET_PATH)config.socketPath=env.MYSQL_SOCKET_PATH;
  const local=['localhost','127.0.0.1','::1'].includes(config.host);
  if(!local&&!config.socketPath)config.ssl={rejectUnauthorized:true,verifyIdentity:true,...(env.MYSQL_SSL_CA_FILE?{ca:readFileSync(env.MYSQL_SSL_CA_FILE)}:{})};
  return {...config,charset:'utf8mb4',connectTimeout:8000,supportBigNumbers:true};
}
export function mysqlSql(sql) {
  return sql.replace(/INSERT OR IGNORE/gi,'INSERT IGNORE')
    .replace(/(?<![\w`])groups(?![\w`])/g,'`groups`')
    .replace(/ON CONFLICT\([^)]+\) DO UPDATE SET ([\s\S]*)/i,(_,set)=>'ON DUPLICATE KEY UPDATE '+set.replace(/excluded\.([a-z_]+)/g,'VALUES($1)'));
}
export async function openDatabase(path, options={}) {
  const useMysql=path===undefined&&(process.env.NUMIE_DATABASE_DRIVER==='mysql'||process.env.DATABASE_URL||process.env.MYSQL_HOST);
  if(process.env.NODE_ENV==='production'&&!useMysql)throw new Error('Production requires configured MySQL; SQLite fallback is disabled');
  const context=new AsyncLocalStorage();let tail=Promise.resolve();
  const serialized=async fn=>{const prior=tail;let release;tail=new Promise(resolve=>{release=resolve;});await prior;try{return await fn();}finally{release();}};
  let pool,sqlite;
  if(useMysql){pool=mysql.createPool({...mysqlConfig(),connectionLimit:10,queueLimit:100,waitForConnections:true});try{await pool.query('SELECT 1');}catch(error){await pool.end();throw error;}}
  else {path ||= process.env.NUMIE_DATABASE_PATH||fileURLToPath(new URL('../../data/numie.sqlite',import.meta.url));if(path!==':memory:')mkdirSync(dirname(path),{recursive:true});sqlite=new DatabaseSync(path);sqlite.exec('PRAGMA foreign_keys=ON; PRAGMA journal_mode=WAL; PRAGMA busy_timeout=5000;');}
  const execute=async(sql,args,mode)=>{
    if(pool){const connection=context.getStore()?.connection||pool;const [result]=await connection.execute(mysqlSql(sql),args.map(v=>v===undefined?null:v));return mode==='run'?{changes:result.affectedRows,lastInsertRowid:result.insertId}:mode==='get'?result[0]:result;}
    const fn=()=>sqlite.prepare(sql)[mode](...args);
    return context.getStore()?.sqliteTransaction?fn():serialized(fn);
  };
  const db={
    dialect:pool?'mysql':'sqlite',
    prepare(sql){return {run:(...args)=>execute(sql,args,'run'),get:(...args)=>execute(sql,args,'get'),all:(...args)=>execute(sql,args,'all')};},
    async exec(sql){if(pool){for(const statement of sql.split(';').map(s=>s.trim()).filter(Boolean))await (context.getStore()?.connection||pool).query(statement);}else sqlite.exec(sql);},
    async withTransaction(fn){
      if(context.getStore())return fn();
      if(!pool)return serialized(()=>context.run({sqliteTransaction:true},async()=>{sqlite.exec('BEGIN IMMEDIATE');try{const result=await fn();sqlite.exec('COMMIT');return result;}catch(e){sqlite.exec('ROLLBACK');throw e;}}));
      for(let attempt=0;;attempt++){
        const connection=await pool.getConnection();
        try{await connection.query('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');await connection.beginTransaction();const result=await context.run({connection},fn);await connection.commit();return result;}
        catch(error){await connection.rollback();if(!['ER_LOCK_DEADLOCK','ER_LOCK_WAIT_TIMEOUT'].includes(error.code)||attempt>=2)throw error;}
        finally{connection.release();}
      }
    },
    async withReadSnapshot(fn){
      if(context.getStore())throw new Error('Snapshot must start outside a transaction');
      if(!pool)return serialized(()=>context.run({sqliteTransaction:true},async()=>{sqlite.exec('BEGIN');try{const result=await fn();sqlite.exec('COMMIT');return result;}catch(e){sqlite.exec('ROLLBACK');throw e;}}));
      const connection=await pool.getConnection();try{await connection.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ');await connection.query('START TRANSACTION WITH CONSISTENT SNAPSHOT, READ ONLY');const result=await context.run({connection},fn);await connection.commit();return result;}catch(e){await connection.rollback();throw e;}finally{connection.release();}
    },
    async lockRow(table,id){if(!['events','app_account_tokens','iap_transactions','users','groups','live_rooms','event_comments'].includes(table))throw new Error('Invalid lock target');return db.prepare(`SELECT * FROM ${table} WHERE ${table==='app_account_tokens'?'user_id':table==='iap_transactions'?'transaction_id':'id'}=?${pool?' FOR UPDATE':''}`).get(id);},
    close:async()=>pool?pool.end():sqlite.close()
  };
  const migrate=options.migrate ?? (process.env.NUMIE_AUTO_MIGRATE!==undefined?process.env.NUMIE_AUTO_MIGRATE==='1':process.env.NODE_ENV!=='production');
  try{
    if(migrate){
      await db.exec(readFileSync(new URL(pool?'./schema.mysql.sql':'./schema.sql',import.meta.url),'utf8'));
      if(pool){const [columns]=await pool.query("SHOW COLUMNS FROM users LIKE 'settings_json'");if(!columns.length)await pool.query("ALTER TABLE users ADD COLUMN settings_json JSON NULL");}
      if(sqlite){
        const columns=sqlite.prepare('PRAGMA table_info(users)').all();
        if(columns.find(c=>c.name==='email')?.notnull){
          sqlite.exec(`PRAGMA foreign_keys=OFF;BEGIN;CREATE TABLE users_nullable(id INTEGER PRIMARY KEY AUTOINCREMENT,email TEXT UNIQUE COLLATE NOCASE,password_hash TEXT NOT NULL,profile_json TEXT NOT NULL,created_at TEXT NOT NULL);INSERT INTO users_nullable SELECT id,email,password_hash,profile_json,created_at FROM users;DROP TABLE users;ALTER TABLE users_nullable RENAME TO users;COMMIT;PRAGMA foreign_keys=ON;`);
        }
        if(!sqlite.prepare('PRAGMA table_info(users)').all().some(c=>c.name==='settings_json'))sqlite.exec("ALTER TABLE users ADD COLUMN settings_json TEXT NOT NULL DEFAULT '{}'");
      }
      await db.exec(readFileSync(new URL(pool?'./schema-extra.mysql.sql':'./schema-extra.sql',import.meta.url),'utf8'));
    }
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-admin.mysql.sql':'./schema-admin.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-media.mysql.sql':'./schema-media.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-community.mysql.sql':'./schema-community.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-security.mysql.sql':'./schema-security.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-content.mysql.sql':'./schema-content.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-archive.mysql.sql':'./schema-archive.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-admission.mysql.sql':'./schema-admission.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-groups.mysql.sql':'./schema-groups.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-exports.mysql.sql':'./schema-exports.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-group-access.mysql.sql':'./schema-group-access.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-group-policy.mysql.sql':'./schema-group-policy.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-apple-security.mysql.sql':'./schema-apple-security.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-apple-lifecycle.mysql.sql':'./schema-apple-lifecycle.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-live-comments.mysql.sql':'./schema-live-comments.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-comment-likes.mysql.sql':'./schema-comment-likes.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-coin-orders.mysql.sql':'./schema-coin-orders.sql',import.meta.url),'utf8'));
    if(migrate)await db.exec(readFileSync(new URL(pool?'./schema-group-features.mysql.sql':'./schema-group-features.sql',import.meta.url),'utf8'));
    if(migrate&&pool){const [indexes]=await pool.query("SHOW INDEX FROM event_photos WHERE Key_name='event_photos_url'");if(!indexes.length)await pool.query('CREATE INDEX event_photos_url ON event_photos(url(191))');}
    const version=await db.prepare('SELECT MAX(version) AS version FROM schema_migrations').get();
    if(Number(version.version)!==SCHEMA_VERSION)throw new Error('Database migration required');
  }catch(error){await db.close();throw error;}
  return db;
}
export async function transaction(db,fn){return db.withTransaction(fn);}
