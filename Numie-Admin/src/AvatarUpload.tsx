import {useRef,useState} from 'react';
import {api} from './api';
export function AvatarBadge({avatar,name}:{avatar?:string;name:string}){
 const [failed,setFailed]=useState('');
 return avatar&&/^\/media\/avatars\/[a-f0-9-]{36}\.webp$/.test(avatar)&&failed!==avatar?<img className="avatar" src={avatar} alt={`${name}的头像`} onError={()=>setFailed(avatar)}/>:<span className="avatar">{name.slice(0,1).toUpperCase()||'?'}</span>;
}
export function AvatarUpload({userId,initial,onBusy,onSaved}:{userId:number;initial?:string;onBusy:(busy:boolean)=>void;onSaved?:()=>void}){
 const [avatar,setAvatar]=useState(initial),[busy,setBusy]=useState(false),[error,setError]=useState('');const input=useRef<HTMLInputElement>(null);
 async function upload(file:File){
  setError('');if(file.size>5*1024*1024){setError('请选择小于 5 MB 的图片');return;}
  setBusy(true);onBusy(true);
  try{const image=await new Promise<string>((resolve,reject)=>{const reader=new FileReader();reader.onerror=()=>reject(new Error('无法读取图片'));reader.onload=()=>resolve(String(reader.result).split(',')[1]||'');reader.readAsDataURL(file);});const result=await api(`/users/${userId}/avatar`,'POST',{image});setAvatar(result.profile.avatar);onSaved?.();}
  catch(e){setError((e as Error).message);}finally{setBusy(false);onBusy(false);}
 }
 return <div className="avatar-upload"><div className="avatar-upload-row"><AvatarBadge avatar={avatar} name="用户"/><div><button type="button" disabled={busy} onClick={()=>input.current?.click()}>{busy?'正在上传…':'上传头像'}</button>{avatar&&<button type="button" disabled={busy} onClick={async()=>{setBusy(true);onBusy(true);setError('');try{await api(`/users/${userId}/avatar`,'DELETE');setAvatar(undefined);onSaved?.();}catch(e){setError((e as Error).message);}finally{setBusy(false);onBusy(false);}}}>移除头像</button>}</div></div><input ref={input} hidden type="file" aria-label="选择用户头像" accept="image/jpeg,image/png,image/webp" onChange={event=>{const file=event.target.files?.[0];event.target.value='';if(file)void upload(file);}}/><small>支持 JPG、PNG、WebP，最大 5 MB。头像上传后立即保存，其余资料需点击“保存修改”。</small>{error&&<p className="error" role="alert">{error}</p>}</div>;
}
