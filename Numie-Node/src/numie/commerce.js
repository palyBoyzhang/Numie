import {randomUUID} from 'node:crypto';
import {PRODUCTS,COIN_PACKS,BUNDLE_ID,ServiceError} from './apple.js';
const fail=(status,message)=>{throw new ServiceError(status,message);};
export function createCommerce(db,provider){
 const balance=async userId=>Number((await db.prepare('SELECT COALESCE(SUM(delta),0) AS balance FROM wallet_ledger WHERE user_id=?').get(userId)).balance);
 async function context(userId){return db.withTransaction(async()=>{
  await db.lockRow('users',userId);
  let row=await db.prepare('SELECT token FROM app_account_tokens WHERE user_id=?').get(userId);
  if(!row){row={token:randomUUID()};await db.prepare('INSERT INTO app_account_tokens(user_id,token) VALUES(?,?)').run(userId,row.token);}
  return {appAccountToken:row.token,products:COIN_PACKS,contentFees:{groupCreation:20,eventPublication:20},balance:await balance(userId),history:await db.prepare('SELECT id,delta,reason,created_at FROM wallet_ledger WHERE user_id=? ORDER BY id DESC LIMIT 50').all(userId)};
 });}
 // Deliberately trusts the authenticated StoreKit client's success report. No Apple lookup.
 async function completePurchase(input,userId){
  const {transactionId,productId,appAccountToken}=input;
  if(typeof transactionId!=='string'||!/^\d{1,40}$/.test(transactionId)||typeof productId!=='string'||!Object.hasOwn(PRODUCTS,productId)||typeof appAccountToken!=='string')fail(422,'Invalid purchase');
  try{return await db.withTransaction(async()=>{
   await db.lockRow('users',userId);
   const token=await db.prepare('SELECT token FROM app_account_tokens WHERE user_id=?').get(userId);
   if(!token||token.token.toLowerCase()!==appAccountToken.toLowerCase())fail(403,'Purchase belongs to another account');
   const previous=await db.prepare('SELECT * FROM iap_transactions WHERE transaction_id=?').get(transactionId);
   if(previous){
    if(Number(previous.user_id)!==Number(userId))fail(403,'Purchase belongs to another account');
    if(previous.product_id!==productId)fail(409,'Transaction product mismatch');
    return {balance:await balance(userId),transactionId,duplicate:true,revoked:previous.status==='revoked'};
   }
   const now=new Date().toISOString(),coins=PRODUCTS[productId];
   await db.prepare('INSERT INTO iap_transactions(transaction_id,user_id,product_id,coins,status,environment,verified_json,created_at) VALUES(?,?,?,?,?,?,?,?)').run(transactionId,userId,productId,coins,'credited','ClientReported',JSON.stringify({source:'storekit1_client',appleVerified:false,transactionId,productId}),now);
   await db.prepare('INSERT INTO wallet_ledger(user_id,event_key,delta,reason,transaction_id,created_at) VALUES(?,?,?,?,?,?)').run(userId,`purchase:${transactionId}`,coins,'purchase',transactionId,now);
   return {balance:await balance(userId),transactionId,duplicate:false};
  });}catch(error){if(error.code==='ER_DUP_ENTRY'||error.code?.startsWith('SQLITE_CONSTRAINT'))fail(409,'This transaction has already been submitted');throw error;}
 }
 async function consume(input,userId){
  const {coins,requestId,reason}=input;
  if(!Number.isSafeInteger(coins)||coins<1||coins>1000000||typeof requestId!=='string'||!/^[-a-zA-Z0-9_]{16,80}$/.test(requestId)||typeof reason!=='string'||!reason.trim()||reason.length>60)fail(422,'Invalid coin consumption');
  return db.withTransaction(async()=>{
   await db.lockRow('users',userId);
   const key=`spend:${userId}:${requestId}`,prior=await db.prepare('SELECT delta,reason FROM wallet_ledger WHERE event_key=?').get(key),entryReason=`spend:${reason.trim()}`;
   if(prior){if(Number(prior.delta)!==-coins||prior.reason!==entryReason)fail(409,'Consumption request mismatch');return {balance:await balance(userId),requestId,duplicate:true};}
   if(await balance(userId)<coins)fail(409,'Not enough coins');
   await db.prepare('INSERT INTO wallet_ledger(user_id,event_key,delta,reason,created_at) VALUES(?,?,?,?,?)').run(userId,key,-coins,entryReason,new Date().toISOString());
   return {balance:await balance(userId),requestId,duplicate:false};
  });
 }
 function validate(tx){
  if(tx.bundleId!==BUNDLE_ID||!PRODUCTS[tx.productId]||tx.type!=='Consumable'||tx.quantity!==1||!/^\d{1,40}$/.test(tx.transactionId||'')||!tx.appAccountToken||tx.environment!==provider.environment)fail(422,'Transaction does not match this application');
 }
 async function record(tx,userId){
  validate(tx);
  return db.withTransaction(async()=>{
   await db.lockRow('users',userId);
   const token=await db.prepare('SELECT token FROM app_account_tokens WHERE user_id=?').get(userId);
   if(token?.token.toLowerCase()!==tx.appAccountToken.toLowerCase())fail(403,'Purchase belongs to another account');
   let previous=await db.prepare('SELECT * FROM iap_transactions WHERE transaction_id=?').get(tx.transactionId);
   if(previous&&Number(previous.user_id)!==Number(userId))fail(403,'Purchase belongs to another account');
   const revoked=Boolean(tx.revocationDate);
   const now=new Date().toISOString();
   if(!previous){
    await db.prepare('INSERT INTO iap_transactions(transaction_id,user_id,product_id,coins,status,environment,verified_json,created_at) VALUES(?,?,?,?,?,?,?,?)').run(tx.transactionId,userId,tx.productId,PRODUCTS[tx.productId],revoked?'revoked':'credited',tx.environment,JSON.stringify(tx),now);
    if(!revoked)await db.prepare('INSERT INTO wallet_ledger(user_id,event_key,delta,reason,transaction_id,created_at) VALUES(?,?,?,?,?,?)').run(userId,`purchase:${tx.transactionId}`,PRODUCTS[tx.productId],'purchase',tx.transactionId,now);
   }else if(revoked&&previous.status==='credited'){
    await db.prepare('INSERT INTO wallet_ledger(user_id,event_key,delta,reason,transaction_id,created_at) VALUES(?,?,?,?,?,?)').run(userId,`revoke:${tx.transactionId}`,-Number(previous.coins),'refund',tx.transactionId,now);
    await db.prepare("UPDATE iap_transactions SET status='revoked',verified_json=? WHERE transaction_id=?").run(JSON.stringify(tx),tx.transactionId);
   }
   return {balance:await balance(userId),transactionId:tx.transactionId,revoked:revoked||previous?.status==='revoked'};
  });
 }
 return {balance,context,completePurchase,consume,async verify(id,userId){if(typeof id!=='string'||!/^\d{1,40}$/.test(id))fail(422,'Invalid transaction ID');const tx=await provider.transaction(id);if(tx.transactionId!==id)fail(422,'Transaction mismatch');return record(tx,userId);},async notification(signedPayload){
  if(typeof signedPayload!=='string'||signedPayload.length>60000)fail(422,'Invalid notification');
  const {data,transaction:tx}=await provider.notification(signedPayload);
  if(!data.notificationUUID)fail(422,'Missing notification ID');
  if(await db.prepare('SELECT id FROM iap_notifications WHERE id=?').get(data.notificationUUID))return {ok:true};
  if(tx){validate(tx);const owner=await db.prepare('SELECT user_id FROM app_account_tokens WHERE token=?').get(tx.appAccountToken);if(!owner)fail(409,'Account mapping is not available yet');await record(tx,owner.user_id);}
  await db.prepare('INSERT OR IGNORE INTO iap_notifications(id,processed_at,type,payload_hash) VALUES(?,?,?,?)').run(data.notificationUUID,Date.now(),data.notificationType||'',(await import('./auth.js')).hashToken(signedPayload));
  return {ok:true};
 }};
}
