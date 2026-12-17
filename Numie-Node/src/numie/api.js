import {visibleGroupMemberSQL} from './group-members.js';
import {createLiveComments} from './live-comments.js';
import {liveVideoFields} from './live-media.js';
import {createEventBlocks,blockedEventIDs} from './event-blocks.js';
import {createAppleLifecycle} from './apple-lifecycle.js';
import {createAppleSecurity} from './apple-security.js';
import {profileEligibility,validateBirthdate,requireCompleteProfile,restrictedSnapshot,eligibilityRouteAllowed} from './eligibility.js';
import {createGroupActions} from './group-actions.js';
import {createGroupFeatures} from './group-features.js';
import {createNotificationPreferences,notificationKeys} from './notification-preferences.js';
import {createGroupPolicy} from './group-policy.js';
import {createGroupAccess} from './group-access.js';
import {createDataExports} from './exports.js';
import {createGroupManagement} from './group-management.js';
import {createAdmission} from './admission.js';
import {createCalendar} from './calendar.js';
import {createContent} from './content.js';
import {lockActiveUser} from './auth.js';
import {createAccountSecurity} from './account-security.js';
import {createCommunity} from './community.js';
import {createProfileApi,profileValue} from './profile-api.js';
import {createMediaStore,readImageBody} from './media.js';
import {createSocial} from "./social.js";
import {createAppleIdentityProvider,createApplePurchaseProvider,ServiceError} from "./apple.js";
import {createCommerce} from "./commerce.js";
const parseJson=value=>typeof value==="string"?JSON.parse(value):value;
import { randomUUID, randomBytes } from "node:crypto";
import { openDatabase, transaction, mysqlConfig } from "./database.js";
import { hashPassword, verifyPassword, issueSession, readToken, hashToken, sessionUser, sessionCookie, sessionAuthentication, } from "./auth.js";
class ApiError extends Error {
    constructor(status, message) {
        super(message);
        this.status = status;
    }
}
const fail = (status, message) => {
    throw new ApiError(status, message);
};
function text(value, label, max = 200, optional = false) {
    if (optional && value == null)
        return "";
    if (typeof value !== "string" ||
        (!optional && !value.trim()) ||
        value.length > max)
        fail(422, `Invalid ${label}`);
    return value.trim();
}
function profile(input) {
    if (!input || typeof input !== "object")
        fail(422, "Profile is required");
    const value = {
        name: text(input.name, "name", 80),
        city: text(input.city, "city", 120),
        bio: text(input.bio, "bio", 2000, true),
    };
    value.birthdate = validateBirthdate(input.birthdate);
    if (input.gender)
        value.gender = text(input.gender, "gender", 50);
    if (input.interests) {
        if (!Array.isArray(input.interests) || input.interests.length > 20)
            fail(422, "Invalid interests");
        value.interests = [
            ...new Set(input.interests.map((item) => text(item, "interest", 80))),
        ];
    }
    for(const field of ['looking','lifeStages'])if(input[field]!==undefined)value[field]=profileValue(field,input[field]);
    return value;
}
async function body(request) {
    let bytes = 0;
    const chunks = [];
    for await (const chunk of request) {
        bytes += chunk.length;
        if (bytes > 65536)
            fail(413, "Request too large");
        chunks.push(chunk);
    }
    try {
        const data = parseJson(Buffer.concat(chunks).toString("utf8"));
        if (!data || Array.isArray(data) || typeof data !== "object")
            fail(400, "Invalid JSON");
        return data;
    }
    catch {
        fail(400, "Invalid JSON");
    }
}
export async function createNumieApi({ databasePath, seed, appleProvider, purchaseProvider, uploadDirectory, exportDirectory, securityEnvironment } = {}) {
    const db = await openDatabase(databasePath);
    if (seed)
        await transaction(db, async () => {
            for (const group of seed.groups)
                await db.prepare("INSERT OR IGNORE INTO groups(name,cover,description,fixture) VALUES(?,?,?,1)").run(group.name, group.cover, "Design sample community");
            for (const event of seed.events) {
                const group = await db
                    .prepare("SELECT id FROM groups WHERE name=?")
                    .get(event.group);
                if (!group)
                    continue;
                await db.prepare("INSERT OR IGNORE INTO events(id,group_id,title,cover,date,time,location,category,description,capacity,fixture) VALUES(?,?,?,?,?,?,?,?,?,?,1)").run(event.id, group.id, event.title, event.cover, event.date, event.time, event.location, event.category, event.description, 500);
            }
        });
    const policy=createGroupPolicy(db);
    const media=createMediaStore(db,{directory:uploadDirectory});
    const profileApi=createProfileApi(db,media);
    const community=createCommunity(db);
    const social=createSocial(db,community.notify,{policy});
    const commerce=createCommerce(db,purchaseProvider||createApplePurchaseProvider());
    const apple=appleProvider||createAppleIdentityProvider();
    async function limit(request) {
      const key=hashToken(request.socket.remoteAddress||'unknown');const now=Date.now();
      await transaction(db,async()=>{
        await db.prepare('DELETE FROM rate_limits WHERE expires_at<=?').run(now);
        await db.prepare('INSERT INTO rate_limits(key_hash,count,expires_at) VALUES(?,1,?) ON CONFLICT(key_hash) DO UPDATE SET count=rate_limits.count+1').run(key,now+60000);
        const row=await db.prepare('SELECT count FROM rate_limits WHERE key_hash=?').get(key);
        if(row.count>20)fail(429,'Too many attempts. Try again later.');
      });
    }
    const events = async (userId,c) => {c ||= await policy.context(userId);const blocked=blockedEventIDs(userId?await db.prepare('SELECT settings_json FROM users WHERE id=?').get(userId):null);const visible = (await community.enrich('event',(await db
        .prepare(`SELECT e.*,g.name AS group_name,(SELECT COUNT(*) FROM favorites f WHERE f.event_id=e.id AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=f.user_id AND m.status IN ('banned','deleted'))) AS favorite_count,(SELECT COUNT(*) FROM event_waitlist w WHERE w.event_id=e.id AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=w.user_id AND m.status IN ('banned','deleted'))) AS waitlist_count,COALESCE((SELECT SUM(guests+1) FROM registrations r WHERE r.event_id=e.id),0) AS attendees FROM events e JOIN groups g ON g.id=e.group_id WHERE NOT EXISTS(SELECT 1 FROM moderation_states m WHERE (m.entity_type='event' AND m.entity_id=e.id AND m.status='hidden') OR (m.entity_type='group' AND m.entity_id=e.group_id AND m.status='disabled')) ORDER BY e.id`)
        .all()).filter(e=>!blocked.has(Number(e.id))).map((e) => ({
        id: e.id,
        title: e.title,
        cover: e.cover,
        date: e.date,
        time: e.time,
        location: e.location,
        category: e.category,
        description: e.description,
        group: e.group_name,
        groupId: e.group_id,
        hostId: e.host_id,
        count: Number(e.attendees),
        favoriteCount: Number(e.favorite_count),
        hosted: e.host_id === userId,
        fixture: Boolean(e.fixture),
        capacity: e.capacity,waitlistCount:Number(e.waitlist_count),
    })))).map(e=>policy.eventView(e,c));
        const ids=visible.filter(e=>!e.discussionLocked).map(e=>Number(e.id));const previews=new Map();
        if(ids.length){const rows=await db.prepare(`SELECT r.event_id,u.id,u.profile_json FROM registrations r JOIN users u ON u.id=r.user_id WHERE r.event_id IN (${ids.map(()=>'?').join(',')}) AND NOT EXISTS(SELECT 1 FROM blocks b WHERE (b.user_id=? AND b.blocked_id=u.id) OR (b.user_id=u.id AND b.blocked_id=?)) AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=u.id AND m.status IN ('banned','deleted')) ORDER BY r.event_id,u.id`).all(...ids,userId||0,userId||0);
         for(const row of rows){const key=Number(row.event_id),list=previews.get(key)||[];if(list.length>=3)continue;const p=parseJson(row.profile_json);list.push({id:row.id,avatar:p.avatar||'',avatarPreset:p.avatarPreset||0});previews.set(key,list);}}
        return visible.map(e=>({...e,attendeePreviews:previews.get(Number(e.id))||[]}));};
    const contentService=createContent(db,{community,media,policy});
    const groupAccess=createGroupAccess(db,{community,policy});
    const groupFeatures=createGroupFeatures(db,{community,policy,access:groupAccess});
    const liveComments=createLiveComments(db);
    const eventBlocks=createEventBlocks(db,{policy,community});
    const groupActions=createGroupActions(db,{community});
    const groupManagement=createGroupManagement(db,{community,media,access:groupAccess});
    const admissionService=createAdmission(db,{community,availableEvent:contentService.availableEvent,policy});
    const calendarService=createCalendar(db,{community,availableEvent:contentService.availableEvent});
    const appleLifecycle=createAppleLifecycle(db,apple);
    const appleSecurity=createAppleSecurity(db,{apple,lifecycle:appleLifecycle,ephemeral:databasePath===':memory:',env:securityEnvironment||process.env});
    const security=createAccountSecurity(db,{media,community,appleSecurity,appleLifecycle,env:securityEnvironment||process.env});
    appleSecurity.retry().catch(()=>{});
    const dataExports=await createDataExports(db,{security,media,directory:exportDirectory,namespace:db.dialect==='mysql'?'mysql-'+mysqlConfig().database:'sqlite-'+hashToken(databasePath||'local').slice(0,16),ephemeral:databasePath===':memory:'&&!exportDirectory});
    const snapshot = async (user) => {
        if(user&&!profileEligibility(user.profile_json).ready)return restrictedSnapshot(user);
        const permissions=await policy.context(user?.id||0);
        const reads = {
            people: user ? social.people(user.id) : [],
            conversations: user ? social.inbox(user.id) : [],
            liveRooms: db.prepare("SELECT l.id,l.title,l.category,l.cover,u.profile_json FROM live_rooms l JOIN users u ON u.id=l.host_id WHERE l.status='live' LIMIT 100").all().then(rows => rows.map(r => ({id:r.id,title:r.title,category:r.category,cover:r.cover,name:parseJson(r.profile_json).name}))),
            notificationUnread:user?db.prepare('SELECT COUNT(*) AS n FROM notifications WHERE user_id=? AND read_at IS NULL').get(user.id).then(r=>Number(r.n)):0,
            balance: user ? commerce.balance(user.id) : 0,
            settings: user ? (parseJson(user.settings_json) || {}) : {},
            authenticated: Boolean(user),
            userId: user?.id || null,
            draft: user ? db.prepare("SELECT draft_json FROM user_drafts WHERE user_id=?").get(user.id).then(row => parseJson(row?.draft_json || "null")) : null,
            email:user?.email||"",hasPassword:Boolean(user?.password_hash),
            emailVerified:user?db.prepare('SELECT verified_email,verified_at FROM account_security WHERE user_id=?').get(user.id).then(s=>Boolean(s?.verified_at&&s.verified_email===user.email)):false,
            profile: user ? parseJson(user.profile_json) : {name:"Guest",city:"",bio:""},
            events: events(user?.id,permissions),
            groups: db.prepare("SELECT g.*, (SELECT 1 FROM group_join_requests r WHERE r.group_id=g.id AND r.user_id=? AND r.status='pending') AS pending_request,(SELECT 1 FROM group_invitations i WHERE i.group_id=g.id AND i.user_id=? AND i.status='pending' AND i.expires_at>?) AS invited, (SELECT COUNT(*) FROM group_members m JOIN users u ON u.id=m.user_id WHERE m.group_id=g.id AND "+visibleGroupMemberSQL+") AS members FROM groups g WHERE NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='group' AND m.entity_id=g.id AND m.status='disabled')").all(user?.id||0,user?.id||0,Date.now(),user?.id||0,user?.id||0).then(rows => rows.map(g => ({id:g.id,pending:Boolean(g.pending_request),invitation:g.invited?true:false,ownerId:g.owner_id,name:g.name,cover:g.cover,members:g.members,description:g.description,city:g.city,fixture:Boolean(g.fixture)}))).then(rows=>community.enrich('group',rows)).then(rows=>rows.map(g=>policy.groupView(g,permissions))),
            saved: user ? db.prepare("SELECT event_id FROM favorites WHERE user_id=?").all(user.id).then(rows => rows.map(r => r.event_id)) : [],
            waitlisted:user?db.prepare('SELECT event_id,guests FROM event_waitlist WHERE user_id=?').all(user.id).then(rows=>Object.fromEntries(rows.map(r=>[r.event_id,r.guests]))):{},
            going: user ? db.prepare("SELECT event_id,guests FROM registrations WHERE user_id=?").all(user.id).then(rows => Object.fromEntries(rows.map(r => [r.event_id,r.guests]))) : {},
            joined: user ? db.prepare("SELECT g.name FROM groups g JOIN group_members m ON g.id=m.group_id WHERE m.user_id=?").all(user.id).then(rows => rows.map(g => g.name)) : [],
        };
        const result=Object.fromEntries(await Promise.all(Object.entries(reads).map(async ([key,value]) => [key,await value])));
        const blockedValue=parseJson(user?.settings_json||'{}').blockedGroups;const blocked=new Set((Array.isArray(blockedValue)?blockedValue:[]).filter(Number.isSafeInteger));
        result.groups=result.groups.filter(g=>!blocked.has(Number(g.id)));
        result.events=result.events.filter(e=>!blocked.has(Number(e.groupId)));
        const visibleNames=new Set(result.groups.map(g=>g.name));result.joined=result.joined.filter(name=>visibleNames.has(name));
        result.profileCompletionRequired=false;
        result.eligibility=user?profileEligibility(user.profile_json):null;
        return result;
    };
    let closing;
    return {
        db,media,appleSecurity,appleLifecycle,
        close: () => closing ||= (async () => {await dataExports.close();await appleSecurity.close();await db.close();})(),
        async handle(request, response, url) {
            if (!url.pathname.startsWith("/api/v1/"))
                return false;
            let authentication={method:'guest'};
            const reply = (status, data, headers = {}) => {
                if(status>=200&&status<300&&data&&Object.hasOwn(data,'authenticated'))data={...data,authentication};
                response.writeHead(status, {
                    "content-type": "application/json; charset=utf-8",
                    "cache-control": "no-store",
                    ...(process.env.NUMIE_TEST_INSTANCE==="1"?{"x-numie-test-instance":"1"}:{}),
                    ...headers,
                });
                response.end(JSON.stringify(data));
            };
            try {
                if(url.pathname==='/api/v1/auth/apple/notifications'&&request.method==='POST'){const data=await body(request);reply(200,await appleLifecycle.receive(data.payload));return true;}
                const origin = request.headers.origin;
                const allowed = new Set((process.env.NUMIE_ALLOWED_ORIGINS ||
                    "http://localhost:5173,http://127.0.0.1:5173,http://localhost:3401,http://127.0.0.1:3401").split(","));
                allowed.add(`${process.env.NODE_ENV === "production" ? "https" : "http"}://${request.headers.host}`);
                if (origin && !allowed.has(origin))
                    fail(403, "Origin not allowed");
                const method = request.method;
                const path = url.pathname;
                let user = await sessionUser(db, request);authentication=sessionAuthentication(user);
                if(user&&!profileEligibility(user.profile_json).ready&&!eligibilityRouteAllowed(path,method)){
                    reply(403,{error:'Complete your profile before continuing.',code:'PROFILE_COMPLETION_REQUIRED',profileCompletionRequired:true,eligibility:profileEligibility(user.profile_json)});return true;
                }
                if(path==='/api/v1/me/onboarding'&&method==='PATCH'){
                    if(!user)fail(401,'Please log in to continue.');
                    const data=await body(request);if(!data||typeof data.profile!=='object'||!data.profile)fail(422,'Complete your profile.');
                    const details=requireCompleteProfile(profile(data.profile));
                    const current=await db.withTransaction(async()=>{
                        const row=await lockActiveUser(db,user.id);
                        if(profileEligibility(row.profile_json).ageStatus==='underage')fail(403,'Your account is age restricted. Contact support if your birthday is incorrect.');
                        const previous=parseJson(row.profile_json),merged={...previous,...details,bio:data.profile.bio===undefined?(previous.bio||''):details.bio};
                        await db.prepare('UPDATE users SET profile_json=? WHERE id=?').run(JSON.stringify(merged),user.id);
                        return {...row,profile_json:JSON.stringify(merged)};
                    });
                    reply(200,await snapshot(current));return true;
                }
                const protectedEvent=/^\/api\/v1\/events\/(\d+)\/(attendees|calendar)$/.exec(path);
                if(protectedEvent)await policy.requireEvent(Number(protectedEvent[1]),user?.id||0,{discussion:protectedEvent[2]!=='calendar'});
                const protectedMembers=/^\/api\/v1\/groups\/(\d+)\/members$/.exec(path);
                if(protectedMembers)await policy.requireGroup(Number(protectedMembers[1]),user?.id||0);
                if(await eventBlocks({path,method,user,reply,snapshot}))return true;
                if(await security.handle({path,method,user,request,input:()=>body(request),reply}))return true;
                if(await dataExports.handle({path,method,user,request,response,input:()=>body(request),reply}))return true;
                if(await groupActions.handle({path,method,user,input:()=>body(request),reply,snapshot}))return true;
                if(await groupFeatures.handle({path,method,user,input:()=>body(request),reply,url}))return true;
                if(await groupAccess.handle({path,method,user,input:()=>body(request),reply,url,snapshot}))return true;
                if(await groupManagement.handle({path,method,user,input:()=>body(request),reply,url,snapshot}))return true;
                if(await admissionService.handle({path,method,user,input:()=>body(request),reply,url,snapshot}))return true;
                if(await calendarService.handle({path,method,user,reply}))return true;
                if(await contentService.handle({path,method,user,input:()=>body(request),reply,url}))return true;
                const affectedEvent=/^\/api\/v1\/events\/(\d+)\/(content|attendees|favorite|registration)$/.exec(path);
                if(affectedEvent && (['content','attendees'].includes(affectedEvent[2]) || method==='PUT')){
                  const unavailable=await db.prepare("SELECT e.id FROM events e WHERE e.id=? AND EXISTS(SELECT 1 FROM moderation_states m WHERE (m.entity_type='event' AND m.entity_id=e.id AND m.status='hidden') OR (m.entity_type='group' AND m.entity_id=e.group_id AND m.status='disabled'))").get(Number(affectedEvent[1]));
                  if(unavailable)fail(404,'This event is unavailable');
                }
                const affectedGroup=/^\/api\/v1\/groups\/(\d+)\/(membership|members)$/.exec(path);
                if(affectedGroup&&(method==='PUT'||affectedGroup[2]==='members')&&await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='group' AND entity_id=? AND status='disabled'").get(Number(affectedGroup[1])))fail(404,'This group is unavailable');
                if(method==='POST'&&path==='/api/v1/iap/notifications'){
                  reply(200,await commerce.notification((await body(request)).signedPayload));return true;
                }
                if(method==='POST'&&path==='/api/v1/auth/apple/challenge'){
                  await limit(request);apple.assertConfigured?.();const nonce=randomBytes(32).toString('hex'),id=randomUUID();
                  await db.prepare('DELETE FROM apple_challenges WHERE expires_at<?').run(Date.now());
                  await db.prepare('INSERT INTO apple_challenges(id,nonce_hash,user_id,expires_at) VALUES(?,?,?,?)').run(id,hashToken(nonce),user?.id||null,Date.now()+300000);
                  reply(200,{id,nonce});return true;
                }
                if(method==='POST'&&path==='/api/v1/auth/apple'){
                  await limit(request);const input=await body(request);
                  const challenge=await db.prepare('SELECT * FROM apple_challenges WHERE id=?').get(text(input.challengeId,'challenge',80));
                  if(!challenge||challenge.consumed_at||Number(challenge.expires_at)<Date.now()||challenge.user_id!=null&&challenge.user_id!==user?.id)fail(401,'Apple sign-in expired. Please try again.');
                  const identity=await apple.verify({code:text(input.code,'code',10000),identityToken:text(input.identityToken,'identity token',20000),nonce:challenge.nonce_hash});
                  user=await transaction(db,async()=>{
                    const consumed=await db.prepare('UPDATE apple_challenges SET consumed_at=? WHERE id=? AND consumed_at IS NULL AND expires_at>?').run(Date.now(),challenge.id,Date.now());
                    if(consumed.changes!==1)fail(401,'Apple authorization was already used');
                    const existing=await db.prepare("SELECT user_id FROM auth_identities WHERE provider='apple' AND subject=?").get(identity.subject);
                    if(existing){if(user&&existing.user_id!==user.id)fail(409,'Apple identity is linked to another account');return db.prepare('SELECT * FROM users WHERE id=?').get(existing.user_id);}
                    if(!user){
                      if(identity.email&&await db.prepare('SELECT id FROM users WHERE email=?').get(identity.email))fail(409,'Log in to the existing account before linking Apple');
                      const created=await db.prepare('INSERT INTO users(email,password_hash,profile_json,created_at) VALUES(?,?,?,?)').run(identity.email||null,'',JSON.stringify({name:text(input.name||'Numie member','name',80),city:'',bio:''}),new Date().toISOString());
                      user=await db.prepare('SELECT * FROM users WHERE id=?').get(created.lastInsertRowid);
                    }
                    await db.prepare("INSERT INTO auth_identities(provider,subject,user_id,email) VALUES('apple',?,?,?)").run(identity.subject,user.id,identity.email||null);
                    return user;
                  });
                  const token=await db.withTransaction(async()=>{const current=await lockActiveUser(db,user.id),appleAuthentication=await appleLifecycle.recordLogin(current,identity);return issueSession(db,user.id,appleAuthentication);});authentication={method:'apple',appleUser:identity.subject};const result=await snapshot(user);
                  if(request.headers['x-numie-client']==='ios')result.sessionToken=token;
                  reply(200,result,{'set-cookie':sessionCookie(token)});return true;
                }
                if (method === "POST" &&
                    ["/api/v1/auth/register", "/api/v1/auth/login"].includes(path)) {
                    await limit(request);
                    const input = await body(request);
                    const email = text(input.email, "email", 254).toLowerCase();
                    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))
                        fail(422, "Enter a valid email");
                    const password = input.password;
                    if (typeof password !== "string" ||
                        password.length < 8 ||
                        password.length > 128)
                        fail(422, "Password must be 8–128 characters");
                    if (path.endsWith("/register")) {
                        const details = requireCompleteProfile(profile(input.profile));
                        const hash = await hashPassword(password);
                        try {
                            const result = await db
                                .prepare("INSERT INTO users(email,password_hash,profile_json,created_at) VALUES(?,?,?,?)")
                                .run(email, hash, JSON.stringify(details), new Date().toISOString());
                            user = await db
                                .prepare("SELECT * FROM users WHERE id=?")
                                .get(result.lastInsertRowid);
                        }
                        catch (error) {
                            if ((error.code?.startsWith("ERR_SQLITE") || error.code === "ER_DUP_ENTRY") &&
                                (error.code === "ER_DUP_ENTRY" || String(error.message).includes("UNIQUE")))
                                fail(409, "This email is already registered");
                            throw error;
                        }
                    }
                    else {
                        user = await db.prepare("SELECT * FROM users WHERE email=?").get(email);
                        // Derive a key even for unknown accounts to reduce timing differences.
                        const fallback = "scrypt$00000000000000000000000000000000$" + "0".repeat(128);
                        if (!(await verifyPassword(password, user?.password_hash || fallback)) ||
                            !user)
                            fail(401, "Email or password is incorrect");
                    }
                    const token = await issueSession(db, user.id);authentication={method:'password'};
                    // Only native Bearer transport receives a token in JSON. Browsers use HttpOnly cookies.
                    const result = { ...await snapshot(user) };
                    if (request.headers["x-numie-client"] === "ios")
                        result.sessionToken = token;
                    reply(path.endsWith("/register") ? 201 : 200, result, {
                        "set-cookie": sessionCookie(token),
                    });
                    return true;
                }
                if (method === "POST" && path === "/api/v1/auth/logout") {
                    const token = readToken(request);
                    if (token)
                        await db.prepare("DELETE FROM sessions WHERE token_hash=?").run(hashToken(token));
                    reply(200, { ok: true }, { "set-cookie": sessionCookie(null) });
                    return true;
                }
                if (method === "GET" && path === "/api/v1/bootstrap") {
                    reply(200, await snapshot(user));
                    return true;
                }
                if (method === "GET" && path === "/api/v1/events") {
                    reply(200, { events: await events(user?.id) });
                    return true;
                }
                if(await liveComments({path,method,user,input:()=>body(request),reply,url}))return true;
                const liveRoomMatch=/^\/api\/v1\/live-rooms\/([1-9]\d{0,15})$/.exec(path);
                if((path==='/api/v1/live-rooms'||liveRoomMatch)&&method==='GET'){
                  const scope=url.searchParams.get('scope')||'For you',category=url.searchParams.get('category')||'All';
                  if(!['For you','Following','Nearby'].includes(scope)||!['All','Hangouts','Books','Creative','Outdoors','Music','Chat'].includes(category))fail(422,'Invalid live filter');
                  if(scope==='Following'&&!user)fail(401,'Please log in to continue');
                  const rows=await db.prepare("SELECT l.*,u.profile_json FROM live_rooms l JOIN users u ON u.id=l.host_id WHERE l.status IN ('live','scheduled','published') AND NOT EXISTS(SELECT 1 FROM moderation_states s WHERE s.entity_type='user' AND s.entity_id=u.id AND s.status IN ('banned','deleted')) "+(liveRoomMatch?' AND l.id=?':'')+" ORDER BY CASE WHEN l.status='live' THEN 0 ELSE 1 END,l.id LIMIT 100").all(...(liveRoomMatch?[Number(liveRoomMatch[1])]:[]));
                  const connections=user?await social.people(user.id,true):[],friends=new Set(connections.filter(p=>p.relationship==='friends').map(p=>p.id));
                  const blocks=user?await db.prepare('SELECT user_id,blocked_id FROM blocks WHERE user_id=? OR blocked_id=?').all(user.id,user.id):[],blocked=new Set(blocks.map(b=>Number(b.user_id===user.id?b.blocked_id:b.user_id)));
                  const city=(parseJson(user?.profile_json)?.city||'').trim().toLowerCase();
                  const catalog=await community.enrich('live',rows);
                  const rooms=catalog.map(r=>({...liveVideoFields(r,r.status),coverPath:r.portraitPreset?`numie/portrait-${String(r.portraitPreset).padStart(2,'0')}.webp`:'',id:r.id,hostId:r.host_id,title:r.title,category:r.category,cover:r.cover,status:r.status,name:parseJson(r.profile_json).name,city:parseJson(r.profile_json).city||'',avatar:parseJson(r.profile_json).avatar||'',avatarPreset:parseJson(r.profile_json).avatarPreset||0})).filter(r=>!blocked.has(Number(r.hostId))&&(category==='All'||r.category===category)&&(scope!=='Following'||friends.has(r.hostId))&&(scope!=='Nearby'||Boolean(city)&&r.city.trim().toLowerCase()===city));
                  if(liveRoomMatch){if(!rooms.length)fail(404,'This room is unavailable.');reply(200,{room:rooms[0]});}else reply(200,{rooms});return true;
                }
                if (!user)
                    fail(401, "Please log in to continue");
                if(path==='/api/v1/media/photos'&&method==='POST'){reply(200,await media.savePhoto(user.id,await readImageBody(request)));return true;}
                if(path==='/api/v1/media/covers'&&method==='POST'){reply(200,await media.saveCover(user.id,await readImageBody(request)));return true;}
                if(await community.handle({path,method,user,input:()=>body(request),reply,snapshot}))return true;
                if(path==='/api/v1/me/avatar'&&method==='POST'){reply(200,await media.saveAvatar(user.id,await readImageBody(request)));return true;}
                if(path==='/api/v1/me/avatar'&&method==='DELETE'){reply(200,await media.removeAvatar(user.id));return true;}
                if(await profileApi({path,method,user,input:()=>body(request),reply,request}))return true;
                if(await social.handle({path,method,user,input:()=>body(request),reply,url}))return true;
                if(path==='/api/v1/wallet'&&method==='GET'){reply(200,await commerce.context(user.id));return true;}
                if(path==='/api/v1/iap/complete'&&method==='POST'){reply(200,await commerce.completePurchase(await body(request),user.id));return true;}
                if(path==='/api/v1/wallet/consume'&&method==='POST'){reply(200,await commerce.consume(await body(request),user.id));return true;}
                if(path==='/api/v1/iap/verify'&&method==='POST'){reply(200,await commerce.verify((await body(request)).transactionId,user.id));return true;}
                if(path==='/api/v1/me/notification-preferences'&&['GET','PATCH'].includes(method)){const service=createNotificationPreferences(db);reply(200,method==='GET'?await service.view(user.id):await service.save(user.id,await body(request)));return true;}
                if(path==='/api/v1/me/settings'&&method==='PATCH'){
                  const input=await body(request);
                  const settings=await transaction(db,async()=>{
                   const current=await lockActiveUser(db,user.id),settings={...(parseJson(current.settings_json)||{})};
                   for(const key of [...notificationKeys,'calendarConnected','darkMode','privateProfile','allowFriendRequests','showGroupsOnProfile','showInterestsOnProfile'])if(key in input){if(typeof input[key]!=='boolean')fail(422,'Invalid setting');settings[key]=input[key];}
                   await db.prepare('UPDATE users SET settings_json=? WHERE id=?').run(JSON.stringify(settings),user.id);return settings;
                  });reply(200,{settings});return true;
                }
                if (path === "/api/v1/me" && method === "GET") {
                    const eligibility=profileEligibility(user.profile_json);
                    if(!eligibility.ready){reply(200,{id:user.id,...restrictedSnapshot(user)});return true;}
                    reply(200, {
                        id: user.id,userId:user.id,authenticated:true,hasPassword:Boolean(user.password_hash),eligibility,profileCompletionRequired:false,
                        email: user.email,
                        profile: parseJson(user.profile_json),
                    });
                    return true;
                }
                if (path === "/api/v1/me" && method === "PATCH") {
                    const input = await body(request);
                    const details = requireCompleteProfile(profile(input.profile));
                    const saved=await transaction(db,async()=>{
                      const current=await lockActiveUser(db,user.id),previous=parseJson(current.profile_json);
                      const result={...previous,...details,...(previous.avatar?{avatar:previous.avatar}:{})};
                      await db.prepare('UPDATE users SET profile_json=? WHERE id=?').run(JSON.stringify(result),user.id);return result;
                    });
                    reply(200, { profile:saved });
                    return true;
                }
                if (path === "/api/v1/me/draft" && method === "PUT") {
                    const input = await body(request);
                    if (input.draft !== null &&
                        (!input.draft ||
                            typeof input.draft !== "object" ||
                            Array.isArray(input.draft)))
                        fail(422, "Draft must be an object or null");
                    if (input.draft === null)
                        await db.prepare("DELETE FROM user_drafts WHERE user_id=?").run(user.id);
                    else {
                        const draft = {};
                        for (const field of [
                            "title",
                            "description",
                            "location",
                            "date",
                            "group",
                        ])
                            draft[field] = text(input.draft?.[field], field, field === "description" ? 10000 : 250, true);
                        for(const key of ['coverURL','startTime','endTime','endDate','timeZone','category','cover','capacity','publishRequestId'])if(input.draft[key]!=null)draft[key]=String(input.draft[key]).slice(0,120);
                        await db.prepare("INSERT INTO user_drafts(user_id,draft_json) VALUES(?,?) ON CONFLICT(user_id) DO UPDATE SET draft_json=excluded.draft_json").run(user.id, JSON.stringify(draft));
                    }
                    reply(200, await snapshot(user));
                    return true;
                }
                const favorite = /^\/api\/v1\/events\/(\d+)\/favorite$/.exec(path);
                if (favorite && ["PUT", "DELETE"].includes(method)) {
                    const id = Number(favorite[1]);
                    if (!await db.prepare("SELECT id FROM events WHERE id=?").get(id))
                        fail(404, "Event not found");
                    if (method === "PUT")
                        await db.prepare("INSERT OR IGNORE INTO favorites(event_id,user_id) VALUES(?,?)").run(id, user.id);
                    else
                        await db.prepare("DELETE FROM favorites WHERE event_id=? AND user_id=?").run(id, user.id);
                    reply(200, await snapshot(user));
                    return true;
                }
                const members=/^\/api\/v1\/groups\/(\d+)\/members$/.exec(path);
                if(members&&method==='GET'){
                  const id=Number(members[1]);if(!await db.prepare('SELECT id FROM groups WHERE id=?').get(id))fail(404,'Group not found');
                  const pageText=url.searchParams.get('page')||'1';if(!/^[1-9]\d{0,5}$/.test(pageText))fail(422,'Invalid member page');const page=Number(pageText);
                  const total=Number((await db.prepare('SELECT COUNT(*) AS n FROM group_members m JOIN users u ON u.id=m.user_id WHERE m.group_id=? AND '+visibleGroupMemberSQL).get(id,user.id,user.id)).n);
                  const rows=await db.prepare("SELECT u.id,u.profile_json,m.role FROM users u JOIN group_members m ON m.user_id=u.id WHERE m.group_id=? AND "+visibleGroupMemberSQL+" ORDER BY CASE WHEN m.role='owner' THEN 0 ELSE 1 END,u.id LIMIT 100 OFFSET ?").all(id,user.id,user.id,(page-1)*100);
                  reply(200,{people:rows.map(u=>({id:u.id,name:parseJson(u.profile_json).name,avatar:parseJson(u.profile_json).avatar,avatarPreset:parseJson(u.profile_json).avatarPreset,role:u.role})),total,page,hasMore:page*100<total});return true;
                }
                const attendees=/^\/api\/v1\/events\/(\d+)\/attendees$/.exec(path);
                if(attendees&&method==='GET'){
                  const people=(await db.prepare("SELECT u.id,u.profile_json,r.guests FROM users u JOIN registrations r ON r.user_id=u.id WHERE r.event_id=? AND NOT EXISTS(SELECT 1 FROM blocks b WHERE (b.user_id=? AND b.blocked_id=u.id) OR (b.user_id=u.id AND b.blocked_id=?)) AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=u.id AND m.status IN ('banned','deleted')) ORDER BY u.id LIMIT 100").all(Number(attendees[1]),user.id,user.id)).map(u=>({id:u.id,name:parseJson(u.profile_json).name,avatar:parseJson(u.profile_json).avatar,avatarPreset:parseJson(u.profile_json).avatarPreset,guests:u.guests}));reply(200,{people});return true;
                }
                fail(404, "Not found");
            }
            catch (error) {
                if (!(error instanceof ApiError) && !(error instanceof ServiceError))
                    console.error("Numie API error:", error.code || error.name);
                if(error.code==='ER_DUP_ENTRY'||String(error.message).includes('UNIQUE constraint failed')){reply(409,{error:'This name or account already exists'});return true;}
                reply(error.status || 500, {
                    error: error.status ? error.message : "Internal server error",
                });
            }
            return true;
        },
    };
}
