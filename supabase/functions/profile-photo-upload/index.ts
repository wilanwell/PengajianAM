import { createClient } from 'npm:@supabase/supabase-js@2.118.0'
import { readProjectKey } from '../_shared/project-key.ts'
import { stripImageMetadata } from '../_shared/strip-image-metadata.ts'

const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json',
}
const reply = (status: number, data: Record<string, unknown> = {}) =>
  new Response(JSON.stringify({ success: status === 200, ...data }), { status, headers })

export async function handlePhotoUpload(request: Request): Promise<Response> {
  if (request.method === 'OPTIONS') return new Response('ok', { headers })
  if (request.method !== 'POST') return reply(405)
  const token = request.headers.get('authorization')?.match(/^Bearer (\S+)$/)?.[1]
  if (!token) return reply(401)
  const url = Deno.env.get('SUPABASE_URL')
  const key = readProjectKey('SUPABASE_SECRET_KEYS', ['SUPABASE_SECRET_KEY', 'SUPABASE_SERVICE_ROLE_KEY'])
  if (!url || !key) return reply(500)
  const admin = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } })
  const { data, error } = await admin.auth.getUser(token)
  if (error || !data.user) return reply(401)
  const contentType = request.headers.get('content-type')?.split(';')[0].trim()
  if (!['image/jpeg', 'image/png', 'image/webp'].includes(contentType ?? '')) return reply(415)
  if (Number(request.headers.get('content-length')) > 5242880) return reply(413)
  const reader = request.body?.getReader()
  if (!reader) return reply(400)
  const chunks: Uint8Array[] = []
  let size = 0
  try {
    while (true) {
      const part = await reader.read()
      if (part.done) break
      size += part.value.length
      if (size > 5242880) { await reader.cancel(); return reply(413) }
      chunks.push(part.value)
    }
  } catch { return reply(400) }
  const bytes = new Uint8Array(size)
  let offset = 0
  for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.length }
  const jpg = size >= 3 && bytes[0] === 255 && bytes[1] === 216 && bytes[2] === 255
  const png = size >= 8 && [137,80,78,71,13,10,26,10].every((n,i) => bytes[i] === n)
  const webp = size >= 12 && new TextDecoder().decode(bytes.slice(0,4)) === 'RIFF'
    && new TextDecoder().decode(bytes.slice(8,12)) === 'WEBP'
  const extension = jpg ? 'jpg' : png ? 'png' : webp ? 'webp' : null
  if (!extension || contentType !== ({jpg:'image/jpeg',png:'image/png',webp:'image/webp'}[extension])) return reply(415)
  // Leaderboard viewers can download this photo: never store GPS location or
  // device metadata. Unparseable files are rejected rather than stored as is.
  let clean: Uint8Array
  try { clean = stripImageMetadata(bytes, extension) } catch { return reply(415) }
  try {
    const reservation = await admin.rpc('reserve_profile_photo', {p_user_id:data.user.id,p_extension:extension})
    if (reservation.error || typeof reservation.data !== 'string') return reply(409)
    const path = reservation.data
    const upload = await admin.storage.from('profile-photos-v2').upload(path, clean, {contentType,cacheControl:'300',upsert:false})
    if (upload.error) return reply(503)
    const finish = await admin.rpc('finish_profile_photo_upload', {p_user_id:data.user.id,p_name:path})
    if (finish.error) return reply(503)
    return reply(200, {path})
  } catch {
    // An ambiguous upload keeps its reservation until safe stale cleanup.
    // Never free a slot while an HTTP upload might still complete.
    console.error('Profile photo upload failed.')
    return reply(503)
  }
}
if (import.meta.main) Deno.serve(handlePhotoUpload)
