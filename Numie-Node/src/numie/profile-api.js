import {validateBirthdate} from './eligibility.js';
import {lockActiveUser} from './auth.js';
import {verifyPassword,issueSession,sessionCookie} from './auth.js';
const parse=v=>typeof v==='string'?JSON.parse(v):v;
const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
export const lookingOptions=['Practice Hobbies','Socialize','Make Friends','Professionally Network','Learn Something New'];
export const lifeStageOptions=['New In Town','Empty Nesters','New Parents','Recently Retired','College Students','Career Change'];
export function profileValue(field,value){
 if(['looking','lifeStages','interests'].includes(field)){
  const max=field==='interests'?20:field==='looking'?5:6;
  if(!Array.isArray(value)||value.length>max||value.some(v=>typeof v!=='string'||!v.trim()||v.length>80))fail(422,'Invalid profile selection');
  const allowed=field==='looking'?lookingOptions:field==='lifeStages'?lifeStageOptions:null;
  if(allowed&&value.some(v=>!allowed.includes(v)))fail(422,'Invalid profile selection');return [...new Set(value.map(v=>v.trim()))];
 }
 if(!['city','bio'].includes(field)||typeof value!=='string'||value.length>(field==='bio'?2000:120)||(field==='city'&&!value.trim()))fail(422,'Enter a valid '+field);
 return value.trim();
}
export function createProfileApi(db,media){return async({path,method,user,input,reply,request})=>{
 if(path==='/api/v1/me/profile'&&method==='PATCH'){
  const data=await input(),value=profileValue(data.field,data.value);
  const profile=await db.withTransaction(async()=>{const current=await lockActiveUser(db,user.id),profile={...parse(current.profile_json),[data.field]:value};await db.prepare('UPDATE users SET profile_json=? WHERE id=?').run(JSON.stringify(profile),user.id);return profile;});reply(200,{profile});return true;
 }
 if(path==='/api/v1/me/avatar/preset'&&method==='POST'){reply(200,await media.savePreset(user.id,(await input()).preset));return true;}
 if(path==='/api/v1/me/account'&&method==='PATCH'){
  const data=await input();
  if(typeof data.name!=='string'||!data.name.trim()||data.name.length>80)fail(422,'Enter your name');
  const gender=data.gender||'';if(!['','Female','Male','Woman','Man','Non-binary','Prefer not to say'].includes(gender))fail(422,'Choose a valid gender');
  const birthdate=validateBirthdate(data.birthdate);
  const email=data.email==null||data.email===''?null:String(data.email).trim().toLowerCase();if(email&&(email.length>254||!/^\S+@[^\s@]+\.[^\s@]+$/.test(email)))fail(422,'Enter a valid email address');
  let result;try{result=await db.withTransaction(async()=>{
   const current=await lockActiveUser(db,user.id),changed=email!==current.email;
   if(changed){
    if(!current.password_hash)fail(409,'Your email is managed by Apple');
    if(!email)fail(422,'Enter a valid email address');
    if(typeof data.currentPassword!=='string'||data.currentPassword.length>128||!await verifyPassword(data.currentPassword,current.password_hash))fail(403,'Verify your current password to change your email');
   }
   const profile={...parse(current.profile_json),name:data.name.trim()};
   if(birthdate)profile.birthdate=birthdate;else delete profile.birthdate;
   if(gender)profile.gender=gender;else delete profile.gender;
   await db.prepare('UPDATE users SET email=?,profile_json=? WHERE id=?').run(email,JSON.stringify(profile),user.id);
   if(changed){await db.prepare('DELETE FROM sessions WHERE user_id=?').run(user.id);await db.prepare('UPDATE account_security SET verified_email=NULL,verified_at=NULL WHERE user_id=?').run(user.id);await db.prepare('DELETE FROM account_codes WHERE user_id=?').run(user.id);}
   return {profile,email,token:changed?await issueSession(db,user.id):null};
  });}catch(error){if(error.code==='ER_DUP_ENTRY'||String(error.message).includes('UNIQUE constraint failed'))fail(409,'This email is already registered');throw error;}
  const headers={};if(result.token)headers['set-cookie']=sessionCookie(result.token);
  reply(200,{profile:result.profile,email:result.email,...(result.token?{authentication:{method:'password'}}:{}),...(result.token&&request.headers['x-numie-client']==='ios'?{sessionToken:result.token}:{})},headers);return true;
 }
 return false;
};}
