import {createAdminLive} from './admin-live.js';
import {profileEligibility} from './eligibility.js';
import {createGroupPolicy} from './group-policy.js';
import {createGroupAccess} from './group-access.js';
import {createGroupFeatures} from './group-features.js';
import {createNotificationPreferences} from './notification-preferences.js';
import {createGroupManagement} from './group-management.js';
import {createAdmission} from './admission.js';
import {createContent} from './content.js';
import {createAdminCommunity} from './admin-community.js';
import {createCommunity} from './community.js';
import {readImageBody} from './media.js';
import {createAdminContent} from './admin-content.js';
import { randomBytes } from 'node:crypto';
import { hashPassword, verifyPassword, hashToken } from './auth.js';

const json = value => typeof value === 'string' ? JSON.parse(value) : value;
const now = () => new Date().toISOString();
const fail = (status, message) => { throw Object.assign(new Error(message), {status}); };
const required = (value, label, max = 500) => {
  if (typeof value !== 'string' || !value.trim() || value.length > max) fail(422, `请正确填写${({username:"账号",password:"密码",reason:"操作原因"})[label]||label}`);
  return value.trim();
};
const cookie = token => `numie_admin=${token || ''}; HttpOnly; SameSite=Strict; Path=/api/admin/v1/; Max-Age=${token ? 28800 : 0}${process.env.NODE_ENV === 'production' ? '; Secure' : ''}`;
const readToken = req => /(?:^|;\s*)numie_admin=([a-f0-9]{64})(?:;|$)/i.exec(req.headers.cookie || '')?.[1];
const parseUser = row => {
  const {profile_json, ...rest} = row;
  return {...rest, profile:json(profile_json || '{}'), balance:Number(row.balance || 0)};
};
export async function createAdminAccount(db, username, password, {reset = false} = {}) {
  required(username, 'username', 80);
  if (!/^[a-zA-Z0-9_.-]{3,80}$/.test(username) || typeof password !== 'string' || password.length < 12 || password.length > 128) fail(422, '管理员账号需为 3–80 个字母或数字，密码需为 12–128 个字符');
  const hash = await hashPassword(password);
  await db.withTransaction(async () => {
    const existing = await db.prepare('SELECT id FROM admin_accounts WHERE id=1').get();
    if (existing && !reset) fail(409, '管理员已存在，请使用明确的重置命令');
    if (existing) {
      await db.prepare('UPDATE admin_accounts SET username=?,password_hash=? WHERE id=1').run(username, hash);
      await db.prepare('DELETE FROM admin_sessions').run();
      await db.prepare('INSERT INTO admin_audit(admin_id,action,entity_type,entity_id,detail_json,created_at) VALUES(1,?,?,?,?,?)').run('password_reset_cli','admin','1',JSON.stringify({username}),now());
    } else await db.prepare('INSERT INTO admin_accounts(id,username,password_hash,created_at) VALUES(1,?,?,?)').run(username,hash,now());
  });
}
export function createAdminApi(db,media,appleSecurity,appleLifecycle) {
  const audit = (admin, action, entity, id, detail) => db.prepare('INSERT INTO admin_audit(admin_id,action,entity_type,entity_id,detail_json,created_at) VALUES(?,?,?,?,?,?)').run(admin.id, action, entity, String(id), JSON.stringify(detail), now());
  const community=createCommunity(db);
  const policy=createGroupPolicy(db);
  const content=createAdminContent(db,audit);
  const liveCatalog=createAdminLive(db,audit);
  const groupAccess=createGroupAccess(db,{community,policy});
  const groupFeatures=createGroupFeatures(db,{community,policy,access:groupAccess});
  const notificationPreferences=createNotificationPreferences(db);
  const groupManagement=createGroupManagement(db,{community,media,access:groupAccess});
  const admissions=createAdmission(db,{community,availableEvent:createContent(db,{community,media,policy}).availableEvent,policy});
  const communityModeration=createAdminCommunity(db,audit);
  async function body(req) {
    let size=0; const parts=[];
    for await (const part of req) { size+=part.length; if(size>65536)fail(413,'提交内容过大'); parts.push(part); }
    let data; try {data=JSON.parse(Buffer.concat(parts).toString());} catch {fail(400,'提交的数据格式不正确');}
    if(!data || Array.isArray(data) || typeof data!=='object')fail(400,'提交的数据格式不正确'); return data;
  }
  async function limit(req) {
    const key=hashToken('admin:'+req.socket.remoteAddress),expires=Date.now()+900000;
    const count=await db.withTransaction(async()=>{
      await db.prepare('DELETE FROM rate_limits WHERE expires_at<=?').run(Date.now());
      await db.prepare('INSERT INTO rate_limits(key_hash,count,expires_at) VALUES(?,1,?) ON CONFLICT(key_hash) DO UPDATE SET count=rate_limits.count+1').run(key,expires);
      return Number((await db.prepare('SELECT count FROM rate_limits WHERE key_hash=?').get(key)).count);
    });
    if(count>10)fail(429,'登录尝试过多，请在 15 分钟后重试');
  }
  const status = async (type,id) => (await db.prepare('SELECT * FROM moderation_states WHERE entity_type=? AND entity_id=?').get(type,id)) || {status:'active',reason:''};
  async function paged(url, select, from, where, args, order) {
    const page=Number(url.searchParams.get('page')||1),size=Number(url.searchParams.get('size')||20);
    if(!Number.isInteger(page)||page<1||page>100000||!Number.isInteger(size)||size<1||size>100)fail(422,'分页参数不正确');
    const filter=where.length?' WHERE '+where.join(' AND '):'';
    const total=Number((await db.prepare(`SELECT COUNT(*) AS total ${from}${filter}`).get(...args)).total);
    const items=await db.prepare(`SELECT ${select} ${from}${filter} ORDER BY ${order} LIMIT ${size} OFFSET ${(page-1)*size}`).all(...args);
    return {items,total,page,size};
  }
  function filters(url, where, args, alias, searchColumns, statusColumn='COALESCE(m.status,\'active\')') {
    const q=(url.searchParams.get('q')||'').trim();if(q.length>200)fail(422,'搜索内容过长');
    if(q){where.push('('+searchColumns.map(c=>`${c} LIKE ?`).join(' OR ')+')');args.push(...searchColumns.map(()=>`%${q}%`));}
    const state=url.searchParams.get('status');
    if(state){if(!['active','banned','deleted','hidden','disabled','credited','revoked'].includes(state))fail(422,'状态参数不正确');where.push(`${statusColumn}=?`);args.push(state);}
    const userId=url.searchParams.get('userId');
    if(userId){if(!['t','w'].includes(alias)||!/^\d+$/.test(userId))fail(422,'用户编号不正确');where.push(`${alias}.user_id=?`);args.push(Number(userId));}
  }
  return {async handle(req,res,url) {
    if(!url.pathname.startsWith('/api/admin/v1/'))return false;
    const reply=(code,data,headers={})=>{res.writeHead(code,{'content-type':'application/json; charset=utf-8','cache-control':'no-store','x-content-type-options':'nosniff',...headers});res.end(JSON.stringify(data));};
    try {
      const method=req.method,path=url.pathname.slice('/api/admin/v1'.length);
      // Custom header forces a CORS preflight for cross-site mutations. This API
      // never allows CORS; the browser UI is served from the same origin.
      if(!['GET','HEAD'].includes(method)&&req.headers['x-numie-admin']!=='1')fail(403,'缺少管理操作请求头，请刷新后重试');
      const origin=req.headers.origin;
      const expected=process.env.NUMIE_ADMIN_ORIGIN || `${process.env.NODE_ENV==='production'?'https':'http'}://${req.headers.host}`;
      if(origin&&origin!==expected)fail(403,'不允许从此来源访问管理系统');
      const token=readToken(req);
      let admin=token?await db.prepare('SELECT a.id,a.username FROM admin_accounts a JOIN admin_sessions s ON s.admin_id=a.id WHERE s.token_hash=? AND s.expires_at>?').get(hashToken(token),Date.now()):null;
      if(path==='/auth/login'&&method==='POST') {
        await limit(req); const input=await body(req);
        const username=required(input.username,'username',80),password=input.password;
        if(typeof password!=='string'||password.length<1||password.length>128)fail(422,'密码格式不正确');
        const account=await db.prepare('SELECT * FROM admin_accounts WHERE id=1 AND username=?').get(username);
        const fallback='scrypt$'+'0'.repeat(32)+'$'+'0'.repeat(128);
        if(!await verifyPassword(password,account?.password_hash||fallback)||!account)fail(401,'账号或密码不正确');
        const session=randomBytes(32).toString('hex');
        await db.withTransaction(async()=>{
          await db.prepare('DELETE FROM admin_sessions WHERE expires_at<=?').run(Date.now());
          await db.prepare('INSERT INTO admin_sessions(token_hash,admin_id,expires_at) VALUES(?,?,?)').run(hashToken(session),account.id,Date.now()+28800000);
          await audit(account,'login','admin',account.id,{});
        });
        reply(200,{username:account.username},{'set-cookie':cookie(session)});return true;
      }
      if(!admin)fail(401,'请先登录管理后台');
      const appleJobs=/^\/users\/(\d+)\/apple-revocations(?:\/(retry))?$/.exec(path);
      if(appleJobs&&appleSecurity){const userId=Number(appleJobs[1]);if(!await db.prepare('SELECT id FROM users WHERE id=?').get(userId))fail(404,'用户不存在');
       if(method==='GET'&&!appleJobs[2]){reply(200,{jobs:await appleSecurity.list(userId),identity:await appleLifecycle.details(userId)});return true;}
       if(method==='POST'&&appleJobs[2]){await appleSecurity.retry(userId);await audit(admin,'apple_revocation_retry','user',userId,{});reply(200,{jobs:await appleSecurity.list(userId),identity:await appleLifecycle.details(userId)});return true;}
      }
      if(path==='/data-exports'&&method==='GET'){
       const q=String(url.searchParams.get('q')||'').slice(0,200),status=String(url.searchParams.get('status')||'');const where=['1=1'],args=[];
       if(q){where.push('(u.email LIKE ? OR CAST(e.user_id AS CHAR) = ?)');args.push('%'+q+'%',q);}
       if(status){if(!['queued','processing','ready','failed','expired','cancelled'].includes(status))fail(422,'导出状态不正确');where.push('e.status=?');args.push(status);}
       const select='e.id,e.user_id,u.email,e.status,e.created_at,e.expires_at,e.completed_at,e.downloaded_at,e.bytes,e.records,e.media_count,e.missing_count';
       reply(200,await paged(url,select,'FROM data_exports e JOIN users u ON u.id=e.user_id',where,args,'e.created_at DESC'));return true;
      }
      const exportMatch=/^\/data-exports\/([a-f\d-]{36})$/.exec(path);
      if(exportMatch&&method==='DELETE'){
       await db.withTransaction(async()=>{const row=await db.prepare('SELECT id,user_id FROM data_exports WHERE id=?').get(exportMatch[1]);if(!row)fail(404,'导出任务不存在');await db.prepare("UPDATE data_exports SET status='cancelled',access_hash=NULL WHERE id=?").run(row.id);await audit(admin,'export_revoked','data_export',row.id,{userId:row.user_id});});reply(200,{revoked:true});return true;
      }
      if(path==='/auth/me'&&method==='GET'){reply(200,admin);return true;}
      if(path==='/auth/logout'&&method==='POST'){
        await db.withTransaction(async()=>{await db.prepare('DELETE FROM admin_sessions WHERE token_hash=?').run(hashToken(token));await audit(admin,'logout','admin',admin.id,{});});reply(200,{ok:true},{'set-cookie':cookie(null)});return true;
      }
      if(path==='/auth/password'&&method==='POST'){
        const input=await body(req),account=await db.prepare('SELECT password_hash FROM admin_accounts WHERE id=?').get(admin.id);
        if(typeof input.currentPassword!=='string'||input.currentPassword.length>128||!await verifyPassword(input.currentPassword,account.password_hash))fail(401,'当前密码不正确');
        if(typeof input.newPassword!=='string'||input.newPassword.length<12||input.newPassword.length>128)fail(422,'新密码需为 12–128 个字符');
        const hash=await hashPassword(input.newPassword);
        await db.withTransaction(async()=>{await db.prepare('UPDATE admin_accounts SET password_hash=? WHERE id=?').run(hash,admin.id);await db.prepare('DELETE FROM admin_sessions WHERE admin_id=?').run(admin.id);await audit(admin,'password_changed','admin',admin.id,{});});
        reply(200,{ok:true},{'set-cookie':cookie(null)});return true;
      }
      if(['/media/covers','/media/photos'].includes(path)&&method==='POST'){
       const ownerId=Number(url.searchParams.get('ownerId'));if(!Number.isSafeInteger(ownerId)||ownerId<1||!await db.prepare('SELECT id FROM users WHERE id=?').get(ownerId))fail(422,'请先选择有效的群主');
       const result=await (path==='/media/photos'?media.savePhoto(ownerId,await readImageBody(req)):media.saveCover(ownerId,await readImageBody(req)));await audit(admin,'cover_uploaded','user',ownerId,{});reply(200,result);return true;
      }
      const avatarMatch=/^\/users\/(\d+)\/avatar$/.exec(path);
      if(avatarMatch&&['POST','DELETE'].includes(method)){
        const userId=Number(avatarMatch[1]);
        const result=method==='POST'?await media.saveAvatar(userId,await readImageBody(req),info=>audit(admin,'avatar_updated','user',userId,{fileId:info.id})):await media.removeAvatar(userId,()=>audit(admin,'avatar_removed','user',userId,{}));
        reply(200,result);return true;
      }
      const feature=/^\/groups\/(\d+)\/(settings|entries)(?:\/(\d+))?$/.exec(path);
      if(feature){try{const id=Number(feature[1]),actor={admin};
       if(feature[2]==='settings'&&method==='GET'){reply(200,await groupFeatures.view(id,actor));return true;}
       if(feature[2]==='settings'&&method==='PATCH'){const values=await body(req);await db.withTransaction(async()=>{await groupFeatures.save(id,values,actor);await audit(admin,'group_settings_updated','group',id,{fields:Object.keys(values)});});reply(200,await groupFeatures.view(id,actor));return true;}
       if(feature[2]==='entries'&&method==='GET'){reply(200,await groupFeatures.list(id,url.searchParams.get('kind')||'board',Number(url.searchParams.get('page')||1),actor));return true;}
       if(feature[2]==='entries'&&method==='POST'){const g=await db.prepare('SELECT owner_id FROM groups WHERE id=?').get(id);const values=await body(req);let result;await db.withTransaction(async()=>{result=await groupFeatures.post(id,values,{admin,authorId:g?.owner_id});await audit(admin,'group_content_created','group',id,{entryId:result.id,kind:values.kind});});reply(201,result);return true;}
       if(feature[2]==='entries'&&feature[3]&&method==='PATCH'){const values=await body(req);await db.withTransaction(async()=>{await groupFeatures.moderate(id,Number(feature[3]),values,actor);await audit(admin,'group_content_moderated','group',id,{entryId:Number(feature[3]),status:values.status});});reply(200,{saved:true});return true;}
      }catch(e){e.message=e.adminMessage||'群组设置操作失败，请检查输入。';throw e;}}
      const pref=/^\/users\/(\d+)\/notification-preferences$/.exec(path);
      const groupPref=/^\/users\/(\d+)\/groups\/(\d+)\/notification-preferences$/.exec(path);
      if(groupPref&&method==='PATCH'){const userId=Number(groupPref[1]),groupId=Number(groupPref[2]);if(!await db.prepare('SELECT user_id FROM group_members WHERE group_id=? AND user_id=?').get(groupId,userId))fail(404,'用户不是该群组成员');const values=await body(req);try{await db.withTransaction(async()=>{await notificationPreferences.saveGroup(userId,groupId,values);await audit(admin,'group_notification_preferences_updated','user',userId,{groupId,values});});}catch(e){e.message='群组通知偏好参数无效';throw e;}reply(200,await notificationPreferences.view(userId));return true;}
      if(pref){const id=Number(pref[1]);if(!await db.prepare('SELECT id FROM users WHERE id=?').get(id))fail(404,'用户不存在');
       if(method==='GET'){reply(200,await notificationPreferences.view(id));return true;}
       if(method==='PATCH'){const values=await body(req);try{await db.withTransaction(async()=>{await notificationPreferences.save(id,values);await audit(admin,'notification_preferences_updated','user',id,{values});});}catch(e){e.message='通知偏好参数无效';throw e;}reply(200,await notificationPreferences.view(id));return true;}
      }
      const access=/^\/groups\/(\d+)\/access$/.exec(path),accessAction=/^\/groups\/(\d+)\/(requests|invitations)\/(\d+)\/(approve|decline|invite|revoke)$/.exec(path);
      if(access||accessAction){try{
       if(access&&method==='GET'){reply(200,await groupAccess.roster(Number(access[1]),{admin},{tab:url.searchParams.get('tab')||'requests',q:url.searchParams.get('q')||'',page:Number(url.searchParams.get('page')||1)}));return true;}
       if(access&&method==='PATCH'){const rules=await body(req);await groupAccess.configure(Number(access[1]),rules,{admin});await audit(admin,'group_approval_configured','group',access[1],{approval:rules.approval,private:rules.private,requirePhoto:rules.requirePhoto,...(rules.welcome!==undefined?{welcomeLength:rules.welcome.trim().length}:{})});reply(200,{saved:true});return true;}
       if(accessAction&&method==='POST'){await groupAccess.action(Number(accessAction[1]),Number(accessAction[3]),accessAction[2],accessAction[4],{admin});await audit(admin,'group_'+accessAction[4],'group',accessAction[1],{userId:Number(accessAction[3])});reply(200,{saved:true});return true;}
      }catch(e){e.message=e.adminMessage||'操作失败，请刷新后重试。';throw e;}}
      const gm=/^\/groups\/(\d+)\/management$/.exec(path),ga=/^\/groups\/(\d+)\/members\/(\d+)\/(remove|ban|unban|transfer|grant-role|revoke-role)$/.exec(path);
      if(gm||ga){try{
       if(gm&&method==='GET'){reply(200,await groupManagement.roster(Number(gm[1]),{admin},{tab:url.searchParams.get('tab')||'members',q:url.searchParams.get('q')||'',page:Number(url.searchParams.get('page')||1)}));return true;}
       if(ga&&method==='POST'){const data=await body(req);await groupManagement.mutate(Number(ga[1]),Number(ga[2]),ga[3],data,{admin});await audit(admin,'group_'+ga[3],'group',ga[1],{userId:Number(ga[2]),reason:data.reason||''});reply(200,{saved:true});return true;}
      }catch(e){e.message=e.adminMessage||({403:'无权管理该群组。',404:'群组或用户不存在。',409:'群组状态已变更，请刷新重试。'}[e.status]||'操作失败，请检查输入后重试。');throw e;}}
      const admissionMatch=/^\/events\/(\d+)\/(admissions|check-in|waitlist)(?:\/(\d+)\/confirm)?$/.exec(path);
      if(admissionMatch){const id=Number(admissionMatch[1]);try{
       if(admissionMatch[2]==='admissions'&&method==='GET'){reply(200,await admissions.roster(id,null,admin,{page:Number(url.searchParams.get('page')||1),q:url.searchParams.get('q')||'',tab:url.searchParams.get('tab')||'attendees'}));return true;}
       if(admissionMatch[2]==='check-in'&&['POST','DELETE'].includes(method)){const result=await admissions.check(id,await body(req),{admin},method==='DELETE');await audit(admin,method==='DELETE'?'check_in_undone':'checked_in','event',id,{userId:result.userId});reply(200,{result,...await admissions.roster(id,null,admin)});return true;}
       if(admissionMatch[2]==='waitlist'&&admissionMatch[3]&&method==='POST'){await admissions.promote(id,Number(admissionMatch[3]),{admin});await audit(admin,'waitlist_confirmed','event',id,{userId:Number(admissionMatch[3])});reply(200,await admissions.roster(id,null,admin));return true;}
      }catch(e){e.message=e.adminMessage||({403:'无权管理该活动。',404:'活动或票券不存在。',409:'活动状态已变更，请刷新重试。'}[e.status]||'操作失败，请检查输入后重试。');throw e;}}
      if(await liveCatalog({path,method,admin,input:()=>body(req),reply,url}))return true;
      if(await content({path,method,admin,input:()=>body(req),reply}))return true;
      if(await communityModeration({path,method,admin,input:()=>body(req),reply,url}))return true;
      if(path==='/notifications'&&method==='POST'){
       const data=await body(req),title=required(data.title,'标题',160),message=required(data.body,'内容',2000);
       if(data.userId!=null&&(!Number.isSafeInteger(data.userId)||data.userId<1))fail(422,'接收用户编号不正确');
       const ids=data.userId!=null?await db.prepare('SELECT id FROM users WHERE id=?').all(data.userId):await db.prepare("SELECT id FROM users WHERE NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=users.id AND m.status IN ('banned','deleted'))").all();
       if(!ids.length)fail(404,'没有可用的接收用户');
       await db.withTransaction(async()=>{for(const u of ids)await community.notify(u.id,'announcement',title,message,'home',{});await audit(admin,'notification_sent','notification','all',{recipients:ids.length,title});});reply(201,{recipients:ids.length});return true;
      }
      if(path==='/notifications'&&method==='GET'){
       const q=(url.searchParams.get('q')||'').trim().slice(0,100);const where=q?["(n.title LIKE ? OR n.body LIKE ? OR u.email LIKE ?)"]:[],args=q?['%'+q+'%','%'+q+'%','%'+q+'%']:[];
       const result=await paged(url,"n.id,n.user_id,u.email,n.type,n.title,n.body,n.read_at,n.created_at,d.category,COALESCE(d.push_status,'legacy') AS push_status,COALESCE(d.email_status,'not_requested') AS email_status",'FROM notifications n JOIN users u ON u.id=n.user_id LEFT JOIN notification_delivery d ON d.notification_id=n.id',where,args,'n.id DESC');reply(200,result);return true;
      }
      if(path==='/overview'&&method==='GET'){
        const count=async(sql,...args)=>Number((await db.prepare(sql).get(...args)).value);
        const [users,events,groups,registrations,seats,transactions,coins,banned,newUsers,refunds,messages]=await Promise.all([
          count('SELECT COUNT(*) AS value FROM users'),count('SELECT COUNT(*) AS value FROM events'),count('SELECT COUNT(*) AS value FROM groups'),count('SELECT COUNT(*) AS value FROM registrations'),count('SELECT COALESCE(SUM(guests+1),0) AS value FROM registrations'),count("SELECT COUNT(*) AS value FROM iap_transactions WHERE status='credited'"),count('SELECT COALESCE(SUM(delta),0) AS value FROM wallet_ledger'),count("SELECT COUNT(*) AS value FROM moderation_states WHERE entity_type='user' AND status='banned'"),count('SELECT COUNT(*) AS value FROM users WHERE created_at>=?',new Date(Date.now()-7*86400000).toISOString()),count("SELECT COUNT(*) AS value FROM iap_transactions WHERE status='revoked'"),count('SELECT COUNT(*) AS value FROM messages')]);
        const rows=await db.prepare('SELECT SUBSTR(created_at,1,10) AS day,COUNT(*) AS count FROM users WHERE created_at>=? GROUP BY SUBSTR(created_at,1,10) ORDER BY day').all(new Date(Date.now()-13*86400000).toISOString().slice(0,10));
        const trend=Array.from({length:14},(_,i)=>{const day=new Date(Date.now()-(13-i)*86400000).toISOString().slice(0,10);return {day,count:Number(rows.find(r=>r.day===day)?.count||0)};});
        reply(200,{users,events,groups,registrations,seats,transactions,coins,banned,newUsers,refunds,messages,trend,generatedAt:now()});return true;
      }
      if(path==='/users'&&method==='GET'){
        const where=[],args=[];filters(url,where,args,'u',['CAST(u.id AS CHAR)','u.email','CAST(u.profile_json AS CHAR)']);
        const result=await paged(url,"u.id,u.email,u.profile_json,u.created_at,CASE WHEN u.password_hash='' THEN 0 ELSE 1 END AS hasPassword,COALESCE(m.status,'active') AS status,(SELECT COALESCE(SUM(delta),0) FROM wallet_ledger w WHERE w.user_id=u.id) AS balance,(SELECT COUNT(*) FROM auth_identities a WHERE a.user_id=u.id AND a.provider='apple') AS apple", "FROM users u LEFT JOIN moderation_states m ON m.entity_type='user' AND m.entity_id=u.id",where,args,'u.id DESC');
        reply(200,{...result,items:result.items.map(row=>({...parseUser(row),email:row.email}))});return true;
      }
      const userMatch=/^\/users\/(\d+)$/.exec(path);
      if(userMatch&&method==='GET'){
        const id=Number(userMatch[1]);const user=await db.prepare("SELECT id,email,profile_json,settings_json,created_at,CASE WHEN password_hash='' THEN 0 ELSE 1 END AS hasPassword FROM users WHERE id=?").get(id);if(!user)fail(404,'用户不存在');
        const [moderation,wallet,identities,memberships,registrations,sessionCount]=await Promise.all([status('user',id),db.prepare('SELECT COALESCE(SUM(delta),0) AS balance FROM wallet_ledger WHERE user_id=?').get(id),db.prepare('SELECT provider FROM auth_identities WHERE user_id=?').all(id),db.prepare('SELECT g.id,g.name,m.role FROM groups g JOIN group_members m ON m.group_id=g.id WHERE m.user_id=? ORDER BY g.id DESC LIMIT 50').all(id),db.prepare('SELECT e.id,e.title,r.guests,r.created_at FROM events e JOIN registrations r ON r.event_id=e.id WHERE r.user_id=? ORDER BY r.created_at DESC LIMIT 50').all(id),db.prepare('SELECT COUNT(*) AS count FROM sessions WHERE user_id=? AND expires_at>?').get(id,Date.now())]);
        const archiveStats=await db.prepare('SELECT COUNT(*) AS count FROM conversation_archives WHERE user_id=?').get(id);
        const security=await db.prepare('SELECT verified_email,verified_at,deleted_at FROM account_security WHERE user_id=?').get(id);
        reply(200,{...parseUser({...user,balance:wallet.balance}),eligibility:profileEligibility(user.profile_json),settings:json(user.settings_json||'{}'),settings_json:undefined,emailVerified:Boolean(security?.verified_at&&security.verified_email===user.email),deletedAt:security?.deleted_at||null,moderation,identities,memberships,registrations,sessionCount:Number(sessionCount.count),archivedConversationCount:Number(archiveStats.count)});return true;
      }
      const entityMatch=/^\/(users|events|groups)\/(\d+)\/status$/.exec(path);
      if(entityMatch&&method==='PATCH'){
        const [,table,rawId]=entityMatch,id=Number(rawId),type={users:'user',events:'event',groups:'group'}[table],input=await body(req);
        if(!['active',{users:'banned',events:'hidden',groups:'disabled'}[table]].includes(input.status))fail(422,'状态参数不正确');
        const reason=required(input.reason,'reason');
        await db.withTransaction(async()=>{
          if(!await db.lockRow(table,id))fail(404,'记录不存在');
          const before=await status(type,id);
          if(table==='groups'&&input.status==='active'&&(await community.details('group',id)).dissolvedAt)fail(409,'群主已解散的群组不能重新启用。');
          if(table==='users'&&before.status==='deleted')fail(409,'已注销账号不能恢复');
          await db.prepare('INSERT INTO moderation_states(entity_type,entity_id,status,reason,updated_at) VALUES(?,?,?,?,?) ON CONFLICT(entity_type,entity_id) DO UPDATE SET status=excluded.status,reason=excluded.reason,updated_at=excluded.updated_at').run(type,id,input.status,reason,now());
          if(table==='users'&&input.status==='banned')await db.prepare('DELETE FROM sessions WHERE user_id=?').run(id);
          await audit(admin,'status_changed',type,id,{before:before.status,after:input.status,reason});
        }); reply(200,{ok:true});return true;
      }
      if(path==='/events'&&method==='GET'){
        const where=[],args=[];filters(url,where,args,'e',['CAST(e.id AS CHAR)','e.title','e.location','g.name']);
        const result=await paged(url,"e.id,e.title,e.date,e.time,e.location,e.category,e.capacity,e.host_id,e.group_id,e.fixture,g.name AS group_name,u.profile_json AS host_profile,COALESCE(m.status,'active') AS status,(SELECT COUNT(*) FROM registrations r WHERE r.event_id=e.id) AS registrations,(SELECT COALESCE(SUM(guests+1),0) FROM registrations r WHERE r.event_id=e.id) AS attendees", "FROM events e JOIN groups g ON g.id=e.group_id LEFT JOIN users u ON u.id=e.host_id LEFT JOIN moderation_states m ON m.entity_type='event' AND m.entity_id=e.id",where,args,'e.id DESC');
        reply(200,{...result,items:(await community.enrich('event',result.items.map(r=>({...r,host:json(r.host_profile||'{}').name||'—',host_profile:undefined})))).map(r=>({...r,status:result.items.find(i=>i.id===r.id).status==='active'?r.status:result.items.find(i=>i.id===r.id).status}))});return true;
      }
      if(path==='/groups'&&method==='GET'){
        const where=[],args=[];filters(url,where,args,'g',['CAST(g.id AS CHAR)','g.name','g.city']);
        const result=await paged(url,"g.id,g.name,g.city,g.owner_id,g.description,g.fixture,u.profile_json AS owner_profile,COALESCE(m.status,'active') AS status,(SELECT COUNT(*) FROM group_members gm WHERE gm.group_id=g.id) AS members,(SELECT COUNT(*) FROM events e WHERE e.group_id=g.id) AS events", "FROM groups g LEFT JOIN users u ON u.id=g.owner_id LEFT JOIN moderation_states m ON m.entity_type='group' AND m.entity_id=g.id",where,args,'g.id DESC');
        reply(200,{...result,items:result.items.map(r=>({...r,owner:json(r.owner_profile||'{}').name||'—',owner_profile:undefined}))});return true;
      }
      const detailMatch=/^\/(events|groups)\/(\d+)$/.exec(path);
      if(detailMatch&&method==='GET'){
        const [,table,raw]=detailMatch,id=Number(raw),record=await db.prepare(`SELECT * FROM ${table} WHERE id=?`).get(id);if(!record)fail(404,'记录不存在');
        const isEvent=table==='events';const moderation=await status(isEvent?'event':'group',id);
        const members=await db.prepare(isEvent?'SELECT u.id,u.profile_json,r.guests,r.created_at FROM registrations r JOIN users u ON u.id=r.user_id WHERE r.event_id=? ORDER BY r.created_at DESC LIMIT 100':'SELECT u.id,u.profile_json,m.role FROM group_members m JOIN users u ON u.id=m.user_id WHERE m.group_id=? ORDER BY u.id DESC LIMIT 100').all(id);
        reply(200,{...record,...await community.details(isEvent?'event':'group',id),moderation,members:members.map(r=>({...parseUser(r)}))});return true;
      }
      if(path==='/transactions'&&method==='GET'){
        const where=[],args=[];filters(url,where,args,'t',['t.transaction_id','t.product_id','u.email'],'t.status');
        const environment=url.searchParams.get('environment');if(environment){if(!['Production','Sandbox','ClientReported'].includes(environment))fail(422,'环境参数不正确');where.push('t.environment=?');args.push(environment);}
        const result=await paged(url,'t.transaction_id,t.user_id,t.product_id,t.coins,t.status,t.environment,t.created_at,u.profile_json', 'FROM iap_transactions t JOIN users u ON u.id=t.user_id',where,args,'t.created_at DESC,t.transaction_id DESC');
        reply(200,{...result,items:result.items.map(r=>({...r,name:json(r.profile_json).name,profile_json:undefined}))});return true;
      }
      if(path==='/ledger'&&method==='GET'){
        const where=[],args=[];filters(url,where,args,'w',['w.event_key','w.reason','w.transaction_id','u.email'],'w.reason');
        const result=await paged(url,'w.id,w.user_id,w.event_key,w.delta,w.reason,w.transaction_id,w.created_at,u.profile_json','FROM wallet_ledger w JOIN users u ON u.id=w.user_id',where,args,'w.id DESC');
        reply(200,{...result,items:result.items.map(r=>({...r,name:json(r.profile_json).name,profile_json:undefined,delta:Number(r.delta)}))});return true;
      }
      const walletMatch=/^\/users\/(\d+)\/wallet$/.exec(path);
      if(walletMatch&&method==='POST'){
        const id=Number(walletMatch[1]),input=await body(req),reason=required(input.reason,'reason');
        if(!Number.isInteger(input.delta)||input.delta===0||Math.abs(input.delta)>100000)fail(422,'金币调整数量必须是非零整数，且不能超过正负 100000');
        if(typeof input.requestId!=='string'||!/^[-a-f0-9]{36}$/i.test(input.requestId))fail(422,'操作编号不正确，请重新打开弹窗');
        const result=await db.withTransaction(async()=>{
          if(!await db.lockRow('users',id))fail(404,'用户不存在');
          const key='admin:'+input.requestId;
          const prior=await db.prepare('SELECT user_id,delta FROM wallet_ledger WHERE event_key=?').get(key);
          if(prior&&(Number(prior.user_id)!==id||Number(prior.delta)!==input.delta))fail(409,'此操作编号已用于其他调整，请重新打开弹窗');
          let balance=Number((await db.prepare('SELECT COALESCE(SUM(delta),0) AS balance FROM wallet_ledger WHERE user_id=?').get(id)).balance);
          if(!prior){
            if((await status('user',id)).status==='deleted')fail(409,'已注销账号不能调整金币');
            if(balance+input.delta<0)fail(409,'扣减后余额将小于零，无法执行');
            await db.prepare('INSERT INTO wallet_ledger(user_id,event_key,delta,reason,created_at) VALUES(?,?,?,?,?)').run(id,key,input.delta,'admin_adjustment',now());
            await audit(admin,'wallet_adjusted','user',id,{delta:input.delta,reason,requestId:input.requestId,before:balance,after:balance+input.delta});balance+=input.delta;
          }
          return {balance};
        });reply(200,result);return true;
      }
      if(path==='/audit'&&method==='GET'){
        const where=[],args=[];const q=url.searchParams.get('q')||'';if(q.length>200)fail(422,'搜索内容过长');
        if(q){where.push('(a.action LIKE ? OR a.entity_id LIKE ? OR a.detail_json LIKE ?)');args.push(...Array(3).fill(`%${q}%`));}
        const result=await paged(url,'a.id,a.action,a.entity_type,a.entity_id,a.detail_json,a.created_at,u.username','FROM admin_audit a JOIN admin_accounts u ON u.id=a.admin_id',where,args,'a.id DESC');
        reply(200,{...result,items:result.items.map(r=>({...r,detail:json(r.detail_json),detail_json:undefined}))});return true;
      }
      fail(404,'接口不存在');
    } catch(error) {
      if(error.code==='ER_DUP_ENTRY'||String(error.message).includes('UNIQUE constraint failed')){reply(409,{error:'邮箱账号或群组名称已存在，请更换后重试'});return true;}
      if(!error.status)console.error('Admin API error:',error.code||error.name);
      reply(error.status||500,{error:error.status?(error.messageZh||error.message):'后台服务异常，请稍后重试'});
    }
    return true;
  }};
}
