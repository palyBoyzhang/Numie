import {createGroupPolicy} from './group-policy.js';
import {lockActiveUser,sessionUser} from './auth.js';
import sharp from 'sharp';
import {randomUUID} from 'node:crypto';
import {mkdir,writeFile,readFile,unlink,copyFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {hashToken} from './auth.js';
export const MAX_IMAGE_BYTES=5*1024*1024;
export const MAX_UPLOAD_BODY=7*1024*1024;
const fail=(status,message,messageZh)=>{throw Object.assign(new Error(message),{status,messageZh});};
const parse=value=>typeof value==='string'?JSON.parse(value):value;
const pattern=/^\/media\/avatars\/([a-f0-9-]{36})\.webp$/;
export async function readImageBody(request){
 let size=0;const chunks=[];
 for await(const chunk of request){size+=chunk.length;if(size>MAX_UPLOAD_BODY)fail(413,'Please choose an image smaller than 5 MB.','请选择小于 5 MB 的图片');chunks.push(chunk);}
 let input;try{input=JSON.parse(Buffer.concat(chunks).toString());}catch{fail(400,'Invalid image request.','图片请求格式不正确');}
 return input?.image;
}
export function createMediaStore(db,{directory}={}){
 const policy=createGroupPolicy(db);
 const root=resolve(directory||process.env.NUMIE_UPLOAD_DIR||fileURLToPath(new URL('../../data/uploads',import.meta.url)));
 async function limit(userId){
  await db.withTransaction(async()=>{
   if(!await lockActiveUser(db,userId))fail(404,'User not found.','用户不存在');
   const key=hashToken('avatar:'+userId),now=Date.now();
   const previous=await db.prepare('SELECT count,expires_at FROM rate_limits WHERE key_hash=?').get(key);
   if(previous&&Number(previous.expires_at)>now){if(Number(previous.count)>=30)fail(429,'Too many photo uploads. Please try again later.','头像上传次数过多，请稍后重试');await db.prepare('UPDATE rate_limits SET count=count+1 WHERE key_hash=?').run(key);}
   else await db.prepare('INSERT INTO rate_limits(key_hash,count,expires_at) VALUES(?,1,?) ON CONFLICT(key_hash) DO UPDATE SET count=excluded.count,expires_at=excluded.expires_at').run(key,now+3600000);
  });
 }
 async function removeFile(row){if(!row)return;try{await unlink(resolve(root,row.filename));}catch(error){if(error.code!=='ENOENT')console.error('Avatar file cleanup deferred:',error.code);}}
 async function priorFile(profile,userId){const match=pattern.exec(profile.avatar||'');return match?db.prepare('SELECT id,filename FROM media_files WHERE id=? AND user_id=?').get(match[1],userId):null;}
 return {
  async copyForExport(row,destination){
   if(!/^[a-f0-9-]{36}\.webp$/i.test(row.filename))return null;
   try{await copyFile(resolve(root,row.filename),resolve(destination,row.filename));return row.filename;}catch(e){if(e.code==='ENOENT')return null;throw e;}
  },
  async cloneGroupCover(userId,url){
   const match=/^\/media\/covers\/([a-f0-9-]{36})\.webp$/.exec(url);if(!match)return {coverURL:url};
   const source=await db.prepare('SELECT filename,mime,bytes FROM media_files WHERE id=?').get(match[1]);if(!source)fail(409,'The cover image is unavailable. Replace it before transferring.','封面已不可用，请先更换封面后再转让。');
   const id=randomUUID(),filename=id+'.webp';
   try{await writeFile(resolve(root,filename),await readFile(resolve(root,source.filename)),{flag:'wx',mode:0o640});await db.prepare('INSERT INTO media_files(id,user_id,filename,mime,bytes,created_at) VALUES(?,?,?,?,?,?)').run(id,userId,filename,source.mime,source.bytes,new Date().toISOString());await db.prepare("INSERT INTO media_kinds(file_id,kind) VALUES(?,'cover')").run(id);return {coverURL:'/media/covers/'+filename,filename};}
   catch(error){await removeFile({filename});if(error.code==='ENOENT')fail(409,'The cover image is unavailable. Replace it before transferring.','封面已不可用，请先更换封面后再转让。');throw error;}
  },
  async detachAccountFiles(userId){const files=await db.prepare('SELECT filename FROM media_files WHERE user_id=?').all(userId);await db.prepare('DELETE FROM media_files WHERE user_id=?').run(userId);return files;},
  async removeDetachedFiles(files){await Promise.all(files.map(removeFile));},
  async saveAvatar(userId,image,onSaved,{preset,cover=false,photo=false}={}){
   await limit(userId);
   if(typeof image!=='string'||!image.length)fail(422,'Choose an image to upload.','请选择要上传的图片');
   if(image.length>Math.ceil(MAX_IMAGE_BYTES/3)*4)fail(413,'Please choose an image smaller than 5 MB.','请选择小于 5 MB 的图片');
   if(image.length%4!==0||!/^[A-Za-z0-9+/]*={0,2}$/.test(image))fail(422,'Invalid image data.','图片数据无效');
   const input=Buffer.from(image,'base64');
   if(!input.length||input.length>MAX_IMAGE_BYTES||input.toString('base64')!==image)fail(422,'Invalid image data.','图片数据无效');
   let output;
   try{
    const decoder=sharp(input,{limitInputPixels:16000000,failOn:'error'}),metadata=await decoder.metadata();
    if(!['jpeg','png','webp'].includes(metadata.format)||!metadata.width||!metadata.height||(metadata.pages||1)>1)fail(422,'Use a still JPEG, PNG or WebP image.','仅支持静态 JPEG、PNG 或 WebP 图片');
    output=await decoder.rotate().resize(photo?1600:cover?960:512,photo?1600:cover?540:512,{fit:photo?'inside':'cover',withoutEnlargement:true}).webp({quality:85}).toBuffer();
   }catch(error){if(error.status)throw error;fail(422,'Unable to read this image. Use JPEG, PNG or WebP up to 16 megapixels.','图片无法解码，请使用不超过 1600 万像素的 JPEG、PNG 或 WebP 图片');}
   const id=randomUUID(),filename=id+'.webp',avatar=(photo?'/media/photos/':cover?'/media/covers/':'/media/avatars/')+filename;
   try{await mkdir(root,{recursive:true,mode:0o750});await writeFile(resolve(root,filename),output,{flag:'wx',mode:0o640});}
   catch{fail(503,'Image storage is unavailable. Please try again later.','图片存储暂不可用，请稍后重试');}
   if(cover){try{await db.withTransaction(async()=>{await lockActiveUser(db,userId);await db.prepare('INSERT INTO media_files(id,user_id,filename,mime,bytes,created_at) VALUES(?,?,?,?,?,?)').run(id,userId,filename,'image/webp',output.length,new Date().toISOString());await db.prepare('INSERT INTO media_kinds(file_id,kind) VALUES(?,?)').run(id,photo?'photo':'cover');});return photo?{photoURL:avatar}:{coverURL:avatar};}catch(error){await removeFile({filename});throw error;}}
   let old;
   try{
    const profile=await db.withTransaction(async()=>{
     const user=await lockActiveUser(db,userId);if(!user)fail(404,'User not found.','用户不存在');
     const previous=parse(user.profile_json);old=await priorFile(previous,userId);const next={...previous,avatar};delete next.avatarPreset;if(preset)next.avatarPreset=preset;
     await db.prepare('INSERT INTO media_files(id,user_id,filename,mime,bytes,created_at) VALUES(?,?,?,?,?,?)').run(id,userId,filename,'image/webp',output.length,new Date().toISOString());
     await db.prepare("INSERT INTO media_kinds(file_id,kind) VALUES(?,'avatar')").run(id);
     await db.prepare('UPDATE users SET profile_json=? WHERE id=?').run(JSON.stringify(next),userId);
     if(old)await db.prepare('DELETE FROM media_files WHERE id=?').run(old.id);
     await onSaved?.({id,bytes:output.length});return next;
    });
    await removeFile(old);return {profile};
   }catch(error){await removeFile({filename});throw error;}
  },
  async savePhoto(userId,image){return this.saveAvatar(userId,image,undefined,{cover:true,photo:true});},
  async detachPhoto(userId,url){const match=/^\/media\/photos\/([a-f0-9-]{36})\.webp$/.exec(url);if(!match||await db.prepare('SELECT id FROM event_photos WHERE url=?').get(url)||await db.prepare('SELECT id FROM group_entries WHERE url=?').get(url))return [];const row=await db.prepare('SELECT filename FROM media_files WHERE id=? AND user_id=?').get(match[1],userId);if(row)await db.prepare('DELETE FROM media_files WHERE id=? AND user_id=?').run(match[1],userId);return row?[row]:[];},
  async saveCover(userId,image){return this.saveAvatar(userId,image,undefined,{cover:true});},
  async savePreset(userId,preset){
   if(!Number.isInteger(preset)||preset<1||preset>18)fail(422,'Choose a valid profile photo.','请选择有效的头像');
   const bytes=await readFile(new URL('../../assets/profile-photos/portrait-'+String(preset).padStart(2,'0')+'.webp',import.meta.url));
   return this.saveAvatar(userId,bytes.toString('base64'),undefined,{preset});
  },
  async removeAvatar(userId,onSaved){
   let old;
   const profile=await db.withTransaction(async()=>{
    const user=await lockActiveUser(db,userId);if(!user)fail(404,'User not found.','用户不存在');
    const previous=parse(user.profile_json);old=await priorFile(previous,userId);const next={...previous};delete next.avatar;delete next.avatarPreset;
    await db.prepare('UPDATE users SET profile_json=? WHERE id=?').run(JSON.stringify(next),userId);
    if(old)await db.prepare('DELETE FROM media_files WHERE id=?').run(old.id);
    await onSaved?.();return next;
   });await removeFile(old);return {profile};
  },
  async serve(request,response,url){
   const adminPath=url.pathname.startsWith('/api/admin/v1/media/');const mediaPath=adminPath?url.pathname.slice('/api/admin/v1'.length):url.pathname;
   if(!mediaPath.startsWith('/media/'))return false;
   const adminToken=/(?:^|;\s*)numie_admin=([a-f0-9]{64})(?:;|$)/i.exec(request.headers.cookie||'')?.[1];const admin=Boolean(adminToken&&await db.prepare('SELECT admin_id FROM admin_sessions WHERE token_hash=? AND expires_at>?').get(hashToken(adminToken),Date.now()));
   const match=pattern.exec(mediaPath.replace('/media/covers/','/media/avatars/').replace('/media/photos/','/media/avatars/'));
   if(adminPath&&!match)return false;
   let file=match&&['GET','HEAD'].includes(request.method)?await db.prepare("SELECT filename,user_id FROM media_files f WHERE id=?"+(admin?"":" AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='user' AND m.entity_id=f.user_id AND m.status IN ('banned','deleted'))")).get(match[1]):null;
   const photoPath=match?'/media/photos/'+match[1]+'.webp':'';
   const mediaKind=file?await db.prepare('SELECT kind FROM media_kinds WHERE file_id=?').get(match[1]):null;
   const photoKind=file&&(mediaKind?mediaKind.kind==='photo':await db.prepare('SELECT id FROM event_photos WHERE url=? LIMIT 1').get(photoPath));
   if(file&&photoKind&&!admin&&await db.prepare("SELECT p.id FROM event_photos p JOIN moderation_states m ON m.entity_type='photo' AND m.entity_id=p.id AND m.status='hidden' WHERE p.url=?").get(photoPath)&&!await db.prepare("SELECT p.id FROM event_photos p WHERE p.url=? AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='photo' AND m.entity_id=p.id AND m.status='hidden')").get(photoPath))file=null;

   if(adminPath&&!admin)file=null;
   if(file&&photoKind&&!admin){
    const user=await sessionUser(db,request);
    if(user?.id!==Number(file.user_id)){
     const posts=await db.prepare("SELECT p.event_id,e.group_id FROM event_photos p JOIN events e ON e.id=p.event_id WHERE p.url=? AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE (m.entity_type='photo' AND m.entity_id=p.id AND m.status='hidden') OR (m.entity_type='event' AND m.entity_id=e.id AND m.status='hidden') OR (m.entity_type='group' AND m.entity_id=e.group_id AND m.status='disabled'))").all(photoPath);
     const groupPhotos=await db.prepare("SELECT p.group_id FROM group_entries p WHERE p.url=? AND p.kind='photo' AND p.status='active' AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE m.entity_type='group' AND m.entity_id=p.group_id AND m.status='disabled')").all(photoPath);
     const c=await policy.context(user?.id||0);if(!posts.some(p=>c.canGroup(p.group_id))&&!groupPhotos.some(p=>c.canGroup(p.group_id)&&c.meta.get(Number(p.group_id))?.features?.photoAlbums!==false))file=null;
    }
   }
   if(!file){response.writeHead(404,{'content-type':'text/plain','cache-control':'private, no-store','x-content-type-options':'nosniff'});response.end('Not found');return true;}
   try{const bytes=await readFile(resolve(root,file.filename));response.writeHead(200,{'content-type':'image/webp','content-length':bytes.length,'cache-control':photoKind||adminPath?'private, no-store':'public, max-age=86400','x-content-type-options':'nosniff','content-security-policy':"default-src 'none'",'content-disposition':'inline'});response.end(request.method==='HEAD'?undefined:bytes);}
   catch(error){if(error.code!=='ENOENT')throw error;response.writeHead(404);response.end('Not found');}return true;
  }
 };
}
