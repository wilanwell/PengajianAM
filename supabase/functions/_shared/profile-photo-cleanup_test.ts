import { removeClaimedProfilePhotos } from './profile-photo-cleanup.ts'
import type { SupabaseClient } from 'npm:@supabase/supabase-js@2.118.0'

function assert(value: unknown, message: string) {
  if (!value) throw new Error(message)
}

Deno.test('cleanup claims the verified owner and removes all photos in bounded API batches', async () => {
  const names = Array.from(
    { length: 205 },
    (_, i) => `${i.toString(16).padStart(32, '0')}.jpg`,
  )
  const batches: string[][] = []
  const admin = {
    rpc: (name: string, args: Record<string, unknown>) => {
      if (name === 'finish_profile_photo_cleanup') {
        assert(args.p_user_id === 'verified-owner' && Array.isArray(args.p_names), 'Wrong finalized owner or paths')
        return {data:null,error:null}
      }
      assert(name === 'claim_profile_photo_cleanup', 'Wrong RPC')
      assert(
        args.p_user_id === 'verified-owner' && args.p_delete_account === true,
        'Wrong identity',
      )
      return { data: names.map((name) => ({ name })), error: null }
    },
    storage: {
      from: (bucket: string) => {
        assert(bucket === 'profile-photos-v2', 'Wrong bucket')
        return {
          remove: (paths: string[]) => {
            batches.push(paths)
            return { error: null }
          },
        }
      },
    },
  } as unknown as SupabaseClient
  await removeClaimedProfilePhotos(admin, 'verified-owner', true)
  assert(
    JSON.stringify(batches.flat()) === JSON.stringify(names),
    'Not all photos removed',
  )
  assert(
    batches.length === 3 && batches.every((b) => b.length <= 100),
    'Unbounded batches',
  )
})

for (const mode of ['rpc-error', 'bad-path', 'remove-error']) {
  Deno.test(`cleanup fails closed on ${mode}`, async () => {
    let failed = false
    const admin = {
      rpc: () => ({
        data: [{
          name: mode === 'bad-path'
            ? '../other-bucket/a.jpg'
            : `${'a'.repeat(32)}.jpg`,
        }],
        error: mode === 'rpc-error' ? {} : null,
      }),
      storage: { from: () => ({ remove: () => ({ error: {} }) }) },
    } as unknown as SupabaseClient
    try {
      await removeClaimedProfilePhotos(admin, 'verified-owner', false)
    } catch {
      failed = true
    }
    assert(failed, 'Cleanup failure was hidden')
  })
}
