import { handlePhotoUpload } from './index.ts'
const owner='11111111-1111-4111-8111-111111111177'
const path='a'.repeat(32)+'.jpg'
function assert(ok: unknown, message: string) { if (!ok) throw new Error(message) }
async function scenario(mode:string) {
  const original=globalThis.fetch
  const names=['SUPABASE_URL','SUPABASE_SECRET_KEY','SUPABASE_SECRET_KEYS']
  const previous=names.map(n=>Deno.env.get(n))
  Deno.env.set('SUPABASE_URL','http://localhost:65432'); Deno.env.set('SUPABASE_SECRET_KEY','test-secret'); Deno.env.delete('SUPABASE_SECRET_KEYS')
  const calls:string[]=[]
  globalThis.fetch=(async(input,options)=>{
    const request=new Request(input,options); const route=new URL(request.url).pathname; calls.push(route)
    let data:unknown=null; let status=200
    if(route==='/auth/v1/user') {data={id:owner,aud:'authenticated',created_at:'2026-01-01'};if(mode==='bad-token'){status=401;data={message:'bad token'}}}
    else if(route==='/rest/v1/rpc/reserve_profile_photo') {
      const body=await request.json();assert(body.p_user_id===owner && body.p_extension==='jpg','Untrusted reservation identity/type')
      data=path;if(mode==='quota'){status=400;data={message:'PROFILE_PHOTO_QUOTA'}}
    } else if(route==='/storage/v1/object/profile-photos-v2/'+path) {
      assert(request.headers.get('authorization')==='Bearer test-secret','Client key used for trusted upload')
      assert(request.headers.get('x-upsert')==='false','Overwrite enabled')
      assert((await request.arrayBuffer()).byteLength===4,'Photo bytes changed')
      data={Key:'profile-photos-v2/'+path};if(mode==='storage-error'){status=500;data={message:'failed',statusCode:'500',error:'failed'}}
    } else if(route==='/rest/v1/rpc/finish_profile_photo_upload') {
      const body=await request.json();assert(body.p_user_id===owner && body.p_name===path,'Wrong finalization identity')
    } else throw new Error('Unexpected operation '+route)
    return new Response(JSON.stringify(data),{status,headers:{'Content-Type':'application/json'}})
  }) as typeof fetch
  try {
    const request=new Request('http://localhost/upload',{method:'POST',headers:{Authorization:'Bearer caller', 'Content-Type': mode==='bad-type'?'image/png':'image/jpeg',...(mode==='large'?{'Content-Length':'5242881'}:{})},body:new Uint8Array([255,216,255,1])})
    return {response:await handlePhotoUpload(request),calls}
  } finally {globalThis.fetch=original;names.forEach((n,i)=>previous[i]===undefined?Deno.env.delete(n):Deno.env.set(n,previous[i]!))}
}
Deno.test('upload verifies identity, reserves capacity, writes bytes and finalizes in order',async()=>{
  const {response,calls}=await scenario('success');assert(response.status===200,'Upload failed')
  assert((await response.json()).path===path,'Missing path')
  assert(calls.join('|')===['/auth/v1/user','/rest/v1/rpc/reserve_profile_photo','/storage/v1/object/profile-photos-v2/'+path,'/rest/v1/rpc/finish_profile_photo_upload'].join('|'),'Wrong operation order')
})
for(const mode of ['bad-token','quota','bad-type','large','storage-error']) Deno.test('upload fails closed for '+mode,async()=>{
  const {response,calls}=await scenario(mode); assert(response.status>=400,'Unexpected success')
  if(mode!=='storage-error')assert(!calls.some(c=>c.startsWith('/storage/')),'Uploaded after failed validation')
  assert(!calls.includes('/rest/v1/rpc/finish_profile_photo_upload'),'Finalized failed upload')
})
Deno.test('upload rejects anonymous callers and unsupported methods',async()=>{
  assert((await handlePhotoUpload(new Request('http://localhost'))).status===405,'GET accepted')
  assert((await handlePhotoUpload(new Request('http://localhost',{method:'POST'}))).status===401,'Anonymous upload accepted')
})
