import { randomBytes, scrypt, timingSafeEqual, createHash } from "node:crypto";
import { promisify } from "node:util";
const derive = promisify(scrypt);
export const hashToken = (token) => createHash("sha256").update(token).digest("hex");
export async function hashPassword(password) {
    const salt = randomBytes(16).toString("hex");
    const key = await derive(password, salt, 64);
    return `scrypt$${salt}$${key.toString("hex")}`;
}
export async function verifyPassword(password, encoded) {
    if (!/^scrypt\$[a-f0-9]{32}\$[a-f0-9]{128}$/.test(encoded || "")) return false;
    const [, salt, expected] = encoded.split("$");
    const key = await derive(password, salt, 64);
    return timingSafeEqual(key, Buffer.from(expected, "hex"));
}
export async function issueSession(db, userId, authentication={method:"password"}) {
    return db.withTransaction(async()=>{
    await db.lockRow('users',userId);
    if(await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='user' AND entity_id=? AND status IN ('banned','deleted')").get(userId))throw Object.assign(new Error('This account has been suspended'),{status:403});
    const token = randomBytes(32).toString("hex");
    await db.prepare("DELETE FROM sessions WHERE expires_at < ?").run(Date.now());
    await db.prepare("INSERT INTO sessions(token_hash,user_id,expires_at) VALUES(?,?,?)").run(hashToken(token), userId, Date.now() + 30 * 86400000);
    const method=authentication.method==='apple'?'apple':'password';
    if(method==='apple'&&(typeof authentication.appleUser!=='string'||!authentication.appleUser.length))throw new Error('Missing Apple identity');
    await db.prepare('INSERT INTO session_auth(token_hash,method,apple_subject,authenticated_at) VALUES(?,?,?,?)').run(hashToken(token),method,method==='apple'?authentication.appleUser:null,authentication.authenticatedAt||Math.floor(Date.now()/1000));
    return token;
    });
}
export function readToken(request) {
    const bearer = /^Bearer ([a-f0-9]{64})$/i.exec(request.headers.authorization || "");
    if (bearer)
        return bearer[1];
    return /(?:^|;\s*)numie_session=([a-f0-9]{64})(?:;|$)/i.exec(request.headers.cookie || "")?.[1];
}
export async function sessionUser(db, request) {
    const token = readToken(request);
    return token
        ? await db
            .prepare("SELECT u.*,a.method AS session_method,a.apple_subject AS apple_user FROM users u JOIN sessions s ON u.id=s.user_id LEFT JOIN session_auth a ON a.token_hash=s.token_hash WHERE s.token_hash=? AND s.expires_at>? AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=u.id AND m.status IN ('banned','deleted'))")
            .get(hashToken(token), Date.now()) : undefined;
}
export function sessionCookie(token) {
    return `numie_session=${token || ""}; HttpOnly; SameSite=Strict; Path=/; Max-Age=${token ? 30 * 86400 : 0}${process.env.NODE_ENV === "production" ? "; Secure" : ""}`;
}

export async function lockActiveUser(db,id) {
 const user=await db.lockRow('users',id);
 if(!user||await db.prepare("SELECT entity_id FROM moderation_states WHERE entity_type='user' AND entity_id=? AND status IN ('banned','deleted')").get(id))throw Object.assign(new Error('This account is unavailable'),{status:403});
 return user;
}

export function sessionAuthentication(user){
 if(!user)return {method:'guest'};
 if(user.session_method==='apple'&&user.apple_user)return {method:'apple',appleUser:user.apple_user};
 return {method:user.session_method==='password'?'password':'legacy'};
}
