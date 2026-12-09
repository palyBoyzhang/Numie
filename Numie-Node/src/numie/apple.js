import {readFileSync} from 'node:fs';
import {createRemoteJWKSet, jwtVerify, importPKCS8, SignJWT} from 'jose';
import {AppStoreServerAPIClient, SignedDataVerifier, Environment} from '@apple/app-store-server-library';
export const BUNDLE_ID='com.numieapps.cn';
export const COIN_PACKS=Object.freeze([[20,0.99],[60,1.99],[120,4.99],[300,9.99],[650,19.99],[1800,49.99],[4000,99.99]].map(([coins,priceUSD])=>Object.freeze({id:`${BUNDLE_ID}.coins${coins}`,coins,priceUSD,currency:'USD'})));
// Keep previously shipped identifiers stable for pending transactions.
export const PRODUCTS=Object.freeze({...Object.fromEntries(COIN_PACKS.map(p=>[p.id,p.coins])),[`${BUNDLE_ID}.coins150`]:150});
export class ServiceError extends Error {constructor(status,message){super(message);this.status=status;}}
const unavailable=()=>{throw new ServiceError(503,'Apple service is not configured. Please try again later.');};
export function createAppleIdentityProvider(env=process.env,dependencies={}) {
 const clientId=env.APPLE_SIGNIN_CLIENT_ID||BUNDLE_ID;
 const keys=dependencies.keys||createRemoteJWKSet(new URL('https://appleid.apple.com/auth/keys'));
 function assertConfigured(){if(!env.APPLE_TEAM_ID||!env.APPLE_SIGNIN_KEY_ID||!env.APPLE_SIGNIN_KEY_FILE)unavailable();}
 async function secret(){assertConfigured();const key=await importPKCS8(readFileSync(env.APPLE_SIGNIN_KEY_FILE,'utf8'),'ES256');return new SignJWT({}).setProtectedHeader({alg:'ES256',kid:env.APPLE_SIGNIN_KEY_ID}).setIssuer(env.APPLE_TEAM_ID).setAudience('https://appleid.apple.com').setSubject(clientId).setIssuedAt().setExpirationTime('5m').sign(key);}
 async function post(path,values){return (dependencies.fetch||fetch)('https://appleid.apple.com/auth/'+path,{method:'POST',headers:{'content-type':'application/x-www-form-urlencoded'},body:new URLSearchParams({client_id:clientId,client_secret:await secret(),...values}),signal:AbortSignal.timeout(12000)});}
 return {assertConfigured,
  async verify({code,identityToken,nonce,requiresRevocation=false}){
   const response=await post('token',{code,grant_type:'authorization_code'});if(!response.ok)throw new ServiceError(401,'Apple authorization failed');
   const exchanged=await response.json();
   const verify=async token=>{try{const {payload}=await jwtVerify(token,keys,{issuer:'https://appleid.apple.com',audience:clientId,algorithms:['RS256'],maxTokenAge:'10m'});if(!payload.sub||payload.nonce!==nonce)throw new Error('Identity mismatch');return payload;}catch{throw new ServiceError(401,'Invalid Apple identity');}};
   const [native,server]=await Promise.all([verify(identityToken),verify(exchanged.id_token)]);if(native.sub!==server.sub)throw new ServiceError(401,'Apple identity mismatch');
   const identity={subject:server.sub,issuedAt:server.iat,email:(server.email_verified===true||server.email_verified==='true')?server.email:null};
   if(requiresRevocation){const type=exchanged.refresh_token?'refresh_token':'access_token',token=exchanged[type];if(typeof token!=='string'||!token.length||token.length>20000)throw new ServiceError(503,'Apple verification is unavailable');identity.revocation={token,type};}
   return identity;
  },
  async notification(token){
   if(typeof token!=='string'||!token.length||token.length>32000)throw new ServiceError(400,'Invalid Apple notification');
   try{
    const {payload}=await jwtVerify(token,keys,{issuer:'https://appleid.apple.com',audience:clientId,algorithms:['RS256'],requiredClaims:['iat','jti','events']});
    const event=typeof payload.events==='string'?JSON.parse(payload.events):payload.events,now=Math.floor(Date.now()/1000);
    if(typeof payload.jti!=='string'||!payload.jti.length||payload.jti.length>255||!Number.isSafeInteger(payload.iat)||payload.iat<0||payload.iat>now+60||!event||Array.isArray(event)||typeof event.type!=='string'||!event.type.length||event.type.length>40||typeof event.sub!=='string'||!event.sub.length||event.sub.length>255||!Number.isSafeInteger(event.event_time)||event.event_time<0||event.event_time>now+60||event.event_time>payload.iat+60)throw new Error('Invalid event');
    return {id:payload.jti,subject:event.sub,type:event.type,eventAt:event.event_time};
   }catch{throw new ServiceError(401,'Invalid Apple notification');}
  },
  async revoke({token,type}){if(typeof token!=='string'||!token.length||token.length>20000||!['refresh_token','access_token'].includes(type))throw new ServiceError(422,'Invalid Apple token');const response=await post('revoke',{token,token_type_hint:type});if(response.status!==200)throw new ServiceError(503,'Apple token revocation unavailable');}
 };
}
export function createApplePurchaseProvider(env=process.env) {
 let instance;
 function configured(){
  if(instance)return instance;
  if(!env.APPLE_IAP_KEY_ID||!env.APPLE_IAP_ISSUER_ID||!env.APPLE_IAP_KEY_FILE||!env.APPLE_ROOT_CA_FILES)unavailable();
  const environment=env.APPLE_IAP_ENVIRONMENT==='Sandbox'?Environment.SANDBOX:Environment.PRODUCTION;
  if(environment===Environment.PRODUCTION&&!/^\d+$/.test(env.APPLE_APP_ID||''))unavailable();
  const client=new AppStoreServerAPIClient(readFileSync(env.APPLE_IAP_KEY_FILE,'utf8'),env.APPLE_IAP_KEY_ID,env.APPLE_IAP_ISSUER_ID,BUNDLE_ID,environment);
  const verifier=new SignedDataVerifier(env.APPLE_ROOT_CA_FILES.split(',').map(p=>readFileSync(p.trim())),true,environment,BUNDLE_ID,environment===Environment.PRODUCTION?Number(env.APPLE_APP_ID):undefined);
  instance={client,verifier,environment};return instance;
 }
 return {
  async transaction(id){const {client,verifier}=configured();try{const data=await client.getTransactionInfo(id);return await verifier.verifyAndDecodeTransaction(data.signedTransactionInfo);}catch(error){if(error.status)throw error;throw new ServiceError(422,'Apple transaction verification failed');}},
  async notification(payload){const {verifier}=configured();try{const data=await verifier.verifyAndDecodeNotification(payload);return {data,transaction:data.data?.signedTransactionInfo?await verifier.verifyAndDecodeTransaction(data.data.signedTransactionInfo):null};}catch{throw new ServiceError(422,'Invalid Apple notification');}},
  get environment(){return configured().environment;}
 };
}
