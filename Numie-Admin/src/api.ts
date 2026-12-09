export class ApiError extends Error {constructor(message:string,public status:number){super(message);}}
export async function api<T=any>(path:string,method='GET',body?:unknown,signal?:AbortSignal):Promise<T>{
  let response:Response;
  try{response=await fetch('/api/admin/v1'+path,{method,credentials:'same-origin',headers:{'Content-Type':'application/json','X-Numie-Admin':'1'},body:body===undefined?undefined:JSON.stringify(body),signal:signal||AbortSignal.timeout(20000)});}catch(error){if(signal?.aborted)throw error;throw new ApiError('无法连接后台，请稍后重试。',0);}
  const data=await response.json().catch(()=>({error:'后台响应格式错误'}));
  if(!response.ok)throw new ApiError(data.error||'请求失败，请稍后重试。',response.status);return data;
}
