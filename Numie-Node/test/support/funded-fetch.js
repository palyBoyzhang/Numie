// Explicit fixture funding for unrelated community tests. Business coin tests use real fetch.
import {randomUUID} from 'node:crypto';
import {hashToken} from '../../src/numie/auth.js';
export async function fundedFetch(app,url,options={}) {
 if(options.method==='POST'&&/^\/api\/v1\/(groups|events)$/.test(new URL(url).pathname)){
  const {db}=await app.ready;
  if(db.dialect==='mysql'&&process.env.MYSQL_DATABASE!=='numie_test')throw new Error('Fixture funding requires isolated numie_test');
  const headers=new Headers(options.headers),token=(headers.get('authorization')||'').replace(/^Bearer /,'');
  const session=token?await db.prepare('SELECT user_id FROM sessions WHERE token_hash=?').get(hashToken(token)):null;
  if(session)await db.withTransaction(async()=>{await db.lockRow('users',session.user_id);await db.prepare('INSERT INTO wallet_ledger(user_id,event_key,delta,reason,created_at) VALUES(?,?,?,?,?)').run(session.user_id,'fixture:'+randomUUID(),20,'fixture_funding',new Date().toISOString());});
  options={...options,body:JSON.stringify({...JSON.parse(options.body||'{}'),acceptedFeeCoins:20,requestId:randomUUID()})};
 }
 return fetch(url,options);
}
