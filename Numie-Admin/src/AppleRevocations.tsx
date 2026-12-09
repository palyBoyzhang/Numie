import React,{useEffect,useState} from 'react';
import {api} from './api';
type Job={id:string;status:string;attempts:number;updatedAt:string};
type Identity={linked:boolean;status:string;emailForwarding:string;events:{type:string;eventAt:number;applied:boolean}[]};
export function AppleRevocations({userId}:{userId:number}){
 const [jobs,setJobs]=useState<Job[]>([]),[identity,setIdentity]=useState<Identity|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState('');
 useEffect(()=>{const c=new AbortController();api(`/users/${userId}/apple-revocations`,'GET',undefined,c.signal).then(r=>{setJobs(r.jobs);setIdentity(r.identity)}).catch(e=>{if(!c.signal.aborted)setError(e.message)});return()=>c.abort()},[userId]);
 async function retry(){setBusy(true);setError('');try{const r=await api(`/users/${userId}/apple-revocations/retry`,'POST',{});setJobs(r.jobs);setIdentity(r.identity)}catch(e){setError((e as Error).message)}finally{setBusy(false)}}
 const labels:Record<string,string>={pending:'待重试',processing:'处理中',revoked:'已撤销',authorization_required:'缺少 Apple 授权令牌，需协助处理'};
 const states:Record<string,string>={authorized:'已授权','consent-revoked':'用户已撤销授权','account-deleted':'Apple 账户已删除',unknown:'尚无状态通知'};
 const forwarding:Record<string,string>={enabled:'已开启',disabled:'已关闭',unknown:'未知'};
 const types:Record<string,string>={'consent-revoked':'撤销授权','account-deleted':'删除 Apple 账户','email-enabled':'开启邮件转发','email-disabled':'关闭邮件转发'};
 if(!jobs.length&&!error&&!identity?.linked&&!identity?.events.length)return null;
 return <section className="reason-note">{identity&&(identity.linked||identity.events.length>0)&&<><strong>Apple 账号状态</strong><p>{identity.linked?'已关联':'当前未关联'} · {states[identity.status]||'未知状态'} · 邮件转发：{forwarding[identity.emailForwarding]||'未知'}</p>{identity.events.map((e,i)=><p key={i}>{types[e.type]||'其他 Apple 通知'} · {new Date(e.eventAt*1000).toLocaleString('zh-CN')}{!e.applied?'（未更新当前状态）':''}</p>)}</>}<strong>Apple 授权撤销</strong>{error&&<p role="alert">{error}</p>}{jobs.map(j=><p key={j.id}>{labels[j.status]||'未知状态'} · 已尝试 {j.attempts} 次 · {new Date(j.updatedAt).toLocaleString('zh-CN')}</p>)}{jobs.some(j=>j.status==='authorization_required')&&<p>本地账号已注销。用户可在 Apple 账户设置中移除 Numie 授权；缺少令牌的记录不能通过重试自动撤销。</p>}{jobs.some(j=>j.status==='pending'||j.status==='processing')&&<button disabled={busy} onClick={retry}>{busy?'正在处理…':'重试撤销'}</button>}</section>;
}
