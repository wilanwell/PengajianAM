begin;

-- Add profile preferences without touching any learning records or counters.
alter table public.profiles
  add column avatar_id text not null default 'initials'
    constraint profiles_avatar_id_valid
    check (avatar_id in ('initials', 'book', 'graduation')),
  add column school text
    constraint profiles_school_valid
    check (school is null or char_length(trim(school)) between 1 and 120),
  add column stpm_year integer
    constraint profiles_stpm_year_valid
    check (stpm_year is null or stpm_year between 2000 and 2100);

-- Existing SELECT / UPDATE ownership policies continue to protect these fields.
-- No UPDATE/DELETE of user_progress, quiz_attempts, sessions or mistake records.

commit;
