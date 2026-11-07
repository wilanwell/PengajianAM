-- Clients may only edit the profile fields the app exposes. Leaderboard
-- consent must go through set_my_leaderboard_participation(), which records
-- the audit event; id/created_at/updated_at are managed by the database.
-- Profiles are created by the handle_new_user() trigger, so clients never
-- insert them directly.
revoke insert, update on public.profiles from authenticated;
grant update (display_name, avatar_id, photo_path, semester_label, school, stpm_year)
  on public.profiles to authenticated;

-- Event-trigger helper; never meant to be callable through the REST API.
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
