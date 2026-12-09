const parse=v=>{try{const p=typeof v==='string'?JSON.parse(v):v;return p&&typeof p==='object'&&!Array.isArray(p)?p:{};}catch{return {};}};
const fail=message=>{throw Object.assign(new Error(message),{status:422});};
export const genders=['Female','Male','Woman','Man','Non-binary','Prefer not to say'];
export function adultCutoff(now=new Date()){
 const year=now.getUTCFullYear()-18,month=now.getUTCMonth(),day=Math.min(now.getUTCDate(),new Date(Date.UTC(year,month+1,0)).getUTCDate());
 return new Date(Date.UTC(year,month,day)).toISOString().slice(0,10);
}
export function birthdateStatus(value,now=new Date()){
 if(value==null||value==='')return 'missing';
 if(typeof value!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(value)||!Number.isFinite(Date.parse(value))||new Date(value).toISOString().slice(0,10)!==value||value<'1900-01-01'||value>now.toISOString().slice(0,10))return 'invalid';
 return value<=adultCutoff(now)?'adult':'underage';
}
export function validateBirthdate(value,now=new Date()){
 const state=birthdateStatus(value,now);
 if(state==='missing')fail('Choose your birth date.');
 if(state==='invalid')fail('Choose a valid birth date.');
 if(state==='underage')fail('You must be at least 18 to use Numie.');
 return value;
}
export function profileEligibility(value,now=new Date()){
 const p=parse(value),ageStatus=birthdateStatus(p.birthdate,now),missingFields=[];
 if(typeof p.name!=='string'||!p.name.trim()||p.name.length>80)missingFields.push('name');
 if(ageStatus!=='adult')missingFields.push('birthdate');
 if(!genders.includes(p.gender))missingFields.push('gender');
 if(typeof p.city!=='string'||!p.city.trim()||p.city.length>120)missingFields.push('city');
 if(!Array.isArray(p.interests)||!p.interests.length||p.interests.length>20||p.interests.some(v=>typeof v!=='string'||!v.trim()||v.length>80))missingFields.push('interests');
 return {ready:missingFields.length===0,minimumAge:18,ageStatus,missingFields};
}
export function requireCompleteProfile(p){
 validateBirthdate(p.birthdate);
 const state=profileEligibility(p);if(!state.ready)fail('Complete your name, gender, city and interests.');return p;
}
export function eligibilityRouteAllowed(path,method){
 return path.startsWith('/api/v1/auth/') || (method==='GET'&&['/api/v1/bootstrap','/api/v1/me'].includes(path)) ||
  (path==='/api/v1/me/onboarding'&&method==='PATCH') || path.startsWith('/api/v1/me/security/') || path.startsWith('/api/v1/me/exports') ||
  (path==='/api/v1/me/password'&&method==='PATCH') || (path==='/api/v1/me/account'&&method==='DELETE');
}
export function restrictedSnapshot(user){
 const profile=parse(user.profile_json),eligibility=profileEligibility(profile);
 return {authenticated:true,userId:user.id,email:user.email||'',hasPassword:Boolean(user.password_hash),profile,eligibility,profileCompletionRequired:true,
  settings:{},people:[],conversations:[],liveRooms:[],events:[],groups:[],saved:[],joined:[],going:{},waitlisted:{},notificationItems:[],notificationUnread:0,balance:0,draft:null};
}
