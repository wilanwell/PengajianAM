import { handleDeleteAccount } from './index.ts'
import { handlePhotoCleanup } from '../profile-photo-cleanup/index.ts'

const owner = '11111111-1111-4111-8111-111111111177'
const photo = `${'a'.repeat(32)}.jpg`
function assert(value: unknown, message: string) {
  if (!value) throw new Error(message)
}

async function scenario(mode: string, cleanupOnly = false, modernKeys = false) {
  const originalFetch = globalThis.fetch
  const environment = [
    'SUPABASE_URL',
    'SUPABASE_ANON_KEY',
    'SUPABASE_SERVICE_ROLE_KEY',
    'SUPABASE_PUBLISHABLE_KEYS',
    'SUPABASE_SECRET_KEYS',
    'SUPABASE_SECRET_KEY',
  ]
  const previous = environment.map((name) => Deno.env.get(name))
  Deno.env.set('SUPABASE_URL', 'http://localhost:65432')
  Deno.env.set('SUPABASE_ANON_KEY', 'test-public')
  Deno.env.set('SUPABASE_SERVICE_ROLE_KEY', 'test-secret')
  Deno.env.delete('SUPABASE_PUBLISHABLE_KEYS')
  Deno.env.delete('SUPABASE_SECRET_KEYS')
  Deno.env.delete('SUPABASE_SECRET_KEY')
  if (modernKeys) {
    Deno.env.delete('SUPABASE_SERVICE_ROLE_KEY')
    Deno.env.set(
      'SUPABASE_SECRET_KEYS',
      JSON.stringify({ default: 'test-modern-secret' }),
    )
  }
  const calls: string[] = []
  globalThis.fetch = (async (input, options) => {
    const request = new Request(input, options)
    const path = new URL(request.url).pathname
    calls.push(`${request.method} ${path}`)
    let body: unknown = {}
    let status = 200
    const user = {
      id: owner,
      email: 'test@example.com',
      aud: 'authenticated',
      created_at: '2026-01-01',
    }
    if (path === '/auth/v1/user') {
      body = mode === 'bad-token' ? { message: 'Invalid JWT' } : user
      status = mode === 'bad-token' ? 401 : 200
    } else if (path === '/auth/v1/token') {
      body = mode === 'bad-password'
        ? {
          error: 'invalid_grant',
          error_description: 'Invalid login credentials',
        }
        : {
          access_token: 'test-access-token',
          refresh_token: 'test-refresh',
          token_type: 'bearer',
          expires_in: 3600,
          user: {
            ...user,
            id: mode === 'wrong-user' ? 'another-owner' : owner,
          },
        }
      status = mode === 'bad-password' ? 400 : 200
    } else if (path === '/rest/v1/rpc/claim_profile_photo_cleanup') {
      const args = await request.json()
      assert(
        args.p_user_id === owner && args.p_delete_account === !cleanupOnly,
        'Untrusted caller identity used',
      )
      body = [{ name: photo }]
    } else if (path === '/rest/v1/rpc/finish_profile_photo_cleanup') {
      const args = await request.json()
      assert(args.p_user_id === owner && JSON.stringify(args.p_names) === JSON.stringify([photo]), 'Wrong finalized allocation')
      body = null
    } else if (path === '/rest/v1/rpc/claim_unused_profile_photo') {
      assert((await request.json()).p_user_id === owner, 'Wrong unused photo owner')
      body = null
    } else if (path === '/rest/v1/rpc/get_profile_photo_capacity') {
      assert((await request.json()).p_user_id === owner, 'Wrong capacity owner')
      body = { remainingSlots: 2, deletingAccount: false }
    } else if (path === '/storage/v1/object/profile-photos-v2') {
      assert(request.method === 'DELETE', 'Wrong storage action')
      assert(
        JSON.stringify((await request.json()).prefixes) ===
          JSON.stringify([photo]),
        'Wrong photos removed',
      )
      status = mode === 'storage-error' ? 500 : 200
      body = status === 500
        ? {
          message: 'Storage temporarily unavailable',
          statusCode: '500',
          error: 'error',
        }
        : []
    } else if (path === `/auth/v1/admin/users/${owner}`) {
      body = user
    } else throw new Error(`Unexpected HTTP operation: ${path}`)
    return new Response(JSON.stringify(body), {
      status,
      headers: { 'Content-Type': 'application/json' },
    })
  }) as typeof fetch
  try {
    const request = new Request('http://localhost/function', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer caller-token',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        currentPassword: 'correct-password',
        userId: 'victim',
      }),
    })
    const response = await (cleanupOnly
      ? handlePhotoCleanup(request)
      : handleDeleteAccount(request))
    return { response, calls }
  } finally {
    globalThis.fetch = originalFetch
    environment.forEach((name, i) =>
      previous[i] === undefined
        ? Deno.env.delete(name)
        : Deno.env.set(name, previous[i]!)
    )
  }
}

Deno.test('account deletion verifies password, cleans owned photos, then deletes Auth', async () => {
  const { response, calls } = await scenario('success')
  assert(response.status === 200, `Deletion failed: ${await response.text()}`)
  const storage = calls.indexOf('DELETE /storage/v1/object/profile-photos-v2')
  const deletion = calls.indexOf(`DELETE /auth/v1/admin/users/${owner}`)
  assert(
    storage >= 0 && deletion > storage,
    'Auth deleted before Storage cleanup',
  )
})
for (
  const mode of ['bad-token', 'bad-password', 'wrong-user', 'storage-error']
) {
  Deno.test(`account deletion stops safely for ${mode}`, async () => {
    const { response, calls } = await scenario(mode)
    assert(response.status >= 400, 'Expected failure')
    assert(
      !calls.some((c) => c.startsWith('DELETE /auth/v1/admin/')),
      'Auth deletion must not run',
    )
    if (mode !== 'storage-error') {
      assert(
        !calls.some((c) => c.includes('claim_profile')),
        'Cleanup before identity verification',
      )
    }
  })
}
Deno.test('maintenance uses token identity and cannot request account deletion through JSON', async () => {
  const { response, calls } = await scenario('success', true)
  assert(response.status === 200, 'Maintenance failed')
  assert(
    !calls.some((c) => c.includes('/auth/v1/admin/')),
    'Maintenance deleted an account',
  )
})
Deno.test('maintenance supports modern JSON server keys without the legacy variable', async () => {
  const { response } = await scenario('success', true, true)
  assert(response.status === 200, 'Modern-only configuration rejected')
  const body = await response.json()
  assert(body.remainingSlots === 2, 'Authoritative capacity missing')
})
Deno.test('maintenance and deletion reject unauthenticated or non-POST callers', async () => {
  for (const handler of [handleDeleteAccount, handlePhotoCleanup]) {
    assert(
      (await handler(new Request('http://localhost', { method: 'POST' })))
        .status === 401,
      'Missing token accepted',
    )
    assert(
      (await handler(new Request('http://localhost'))).status === 405,
      'GET accepted',
    )
  }
})
