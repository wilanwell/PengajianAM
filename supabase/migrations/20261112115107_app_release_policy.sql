-- Server switch for required app updates.
--
-- The app reads this row at start. When its build number is below
-- min_supported_build it shows a blocking "Kemas kini diperlukan" screen with
-- a link to Google Play. Raise the number only when older builds must stop
-- working (for example after a breaking server change); routine updates are
-- offered by the Play in-app update prompt instead.
--
--   update public.app_release_policy
--   set min_supported_build = 16, message = 'Kemas kini untuk log masuk yang lebih lancar.'
--   where platform = 'android';
--
-- Readable by everyone, including guests; clients can never write it.
create table if not exists public.app_release_policy (
  platform text primary key check (platform in ('android')),
  min_supported_build integer not null default 1 check (min_supported_build >= 1),
  message text check (message is null or char_length(message) <= 300),
  updated_at timestamptz not null default now()
);

alter table public.app_release_policy enable row level security;

drop policy if exists app_release_policy_read on public.app_release_policy;
create policy app_release_policy_read
on public.app_release_policy
for select
to anon, authenticated
using (true);

revoke all on public.app_release_policy from anon, authenticated;
grant select on public.app_release_policy to anon, authenticated;

insert into public.app_release_policy (platform, min_supported_build)
values ('android', 1)
on conflict (platform) do nothing;
