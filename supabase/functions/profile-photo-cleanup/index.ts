import { createClient } from 'npm:@supabase/supabase-js@2.118.0'
import { removeClaimedProfilePhotos } from '../_shared/profile-photo-cleanup.ts'
import { readProjectKey } from '../_shared/project-key.ts'

const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json',
}
const reply = (status: number, data: Record<string, unknown> = {}) =>
  new Response(JSON.stringify({ success: status === 200, ...data }), {
    status,
    headers,
  })

export async function handlePhotoCleanup(request: Request): Promise<Response> {
  if (request.method === 'OPTIONS') return new Response('ok', { headers })
  if (request.method !== 'POST') return reply(405)
  const token = request.headers.get('authorization')?.match(/^Bearer (\S+)$/)
    ?.[1]
  if (!token) return reply(401)
  const url = Deno.env.get('SUPABASE_URL')
  const key = readProjectKey('SUPABASE_SECRET_KEYS', [
    'SUPABASE_SECRET_KEY',
    'SUPABASE_SERVICE_ROLE_KEY',
  ])
  if (!url || !key) return reply(500)
  const admin = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data, error } = await admin.auth.getUser(token)
  if (error || !data.user) return reply(401)
  try {
    const readiness = await admin.rpc('get_profile_photo_capacity', {p_user_id:data.user.id})
    if (readiness.error) return reply(503)
    if (readiness.data?.photosReady === false) return reply(200, readiness.data)
    const body = await request.json().catch(() => ({}))
    if (!body || typeof body !== 'object' || Array.isArray(body)) return reply(400)
    if (body.unusedPhotoPath !== undefined) {
      if (typeof body.unusedPhotoPath !== 'string' || !/^[a-f0-9]{32}\.(jpg|png|webp)$/.test(body.unusedPhotoPath)) return reply(400)
      const claim = await admin.rpc('claim_unused_profile_photo', {p_user_id:data.user.id,p_name:body.unusedPhotoPath})
      if (claim.error) return reply(409)
    }
    // Only stale unused objects are claimed; the request body cannot select an owner.
    await removeClaimedProfilePhotos(admin, data.user.id, false)
    const capacity = await admin.rpc('get_profile_photo_capacity', {
      p_user_id: data.user.id,
    })
    if (
      capacity.error || !capacity.data ||
      typeof capacity.data.remainingSlots !== 'number'
    ) return reply(503)
    return reply(200, capacity.data)
  } catch {
    console.error('Profile photo cleanup failed.')
    return reply(503)
  }
}

if (import.meta.main) Deno.serve(handlePhotoCleanup)
