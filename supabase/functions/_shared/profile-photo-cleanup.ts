import type { SupabaseClient } from 'npm:@supabase/supabase-js@2.118.0'

/** Only pass an identity obtained from Auth; never a user id from request JSON. */
export async function removeClaimedProfilePhotos(
  admin: SupabaseClient,
  userId: string,
  deleteAccount: boolean,
): Promise<void> {
  const { data, error } = await admin.rpc('claim_profile_photo_cleanup', {
    p_user_id: userId,
    p_delete_account: deleteAccount,
  })
  if (error) throw new Error('Cannot claim profile photo cleanup.')
  if (
    !Array.isArray(data) || data.some((row) =>
      typeof row?.name !== 'string' ||
      !/^[a-f0-9]{32}\.(jpg|png|webp)$/.test(row.name)
    )
  ) throw new Error('Invalid profile photo cleanup response.')
  const paths = data.map((row: { name: string }) => row.name)
  for (let offset = 0; offset < paths.length; offset += 100) {
    const { error: removalError } = await admin.storage.from('profile-photos-v2')
      .remove(paths.slice(offset, offset + 100))
    if (removalError) throw new Error('Cannot remove profile photos.')
    const { error: finishError } = await admin.rpc('finish_profile_photo_cleanup', {
      p_user_id: userId, p_names: paths.slice(offset, offset + 100),
    })
    if (finishError) throw new Error('Cannot finalize profile photo cleanup.')
  }
}
