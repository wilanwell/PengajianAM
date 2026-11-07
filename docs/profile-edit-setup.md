# Edit Profil

The profile header opens `/profile/edit`. Users can save their display name,
avatar (`initials`, `book`, `graduation`), current semester, optional school and
optional STPM examination year. Names allow 2–30 characters, school names up to
120 characters, and examination years 2000–2100. Empty optional fields save as
SQL `NULL`. Email remains read-only.

## Database setup

Apply `supabase/migrations/20261016111125_editable_profile_details.sql` after the
existing migrations and before running the updated application. It adds
`avatar_id`, `school` and `stpm_year` to `public.profiles` with validation
constraints. Existing users default to the initials avatar; both optional fields
start as null. The existing ownership policies protect profile reads and writes.

The migration was applied to `lsgthdkglziuzitkmcyn` on 16 October 2026 through
the Supabase Dashboard under Wilan, and registered in
`supabase_migrations.schema_migrations` with version `20261016111125` and name
`editable_profile_details`. The three new columns and validation constraints
were verified on the remote database, with Row Level Security still enabled.
The CLI connection uses a different account and previously returned HTTP 403;
future CLI deployment requires a login with access to this project.

## Persistence and learning history

`SupabaseUserProgressRepository.updateProfile` issues one owner-filtered UPDATE
to `profiles` containing only editable profile fields. It never resets learning
data or writes statistics, quiz attempts, answers, active sessions or Mistake Book
records. Controller state is updated only after successful persistence and only
if the original session is still active. Applying the profile to the latest
state also retains quiz statistics refreshed while the request was pending.

The current semester is profile metadata only. Changing it never filters or
locks learning content, changes dashboard/profile progress, or resets quiz
history, XP, streaks, photos or achievements. Home and Profile summarize all
available topics. The Topik and Analytics semester selectors remain separate
view preferences, chosen by the user and preserved across profile refreshes.

## Verification

```powershell
flutter analyze --no-pub
flutter test --no-pub
node_modules/.bin/supabase db query --linked --file supabase/tests/profile_edit_preserves_learning_test.sql
```

The SQL regression test requires a migrated database with the existing question
seeds. It creates two test users and learning records in a transaction, checks
profile persistence, ownership, field constraints and an exact learning-record
comparison after changing semesters, then rolls back all fixtures.

This regression was also run successfully on the remote project on 16 October
2026 through the Dashboard SQL Editor. Profile persistence, clearing optional
fields, ownership enforcement and invalid-value rejection passed. Exact learning
records were unchanged after switching semesters and back, including XP,
streaks, quiz attempts, answers, Mistake Book records and an active quiz session.
After rollback, a separate query confirmed that neither test user remained.

The Dashboard Advisor Center was reviewed after deployment. It still lists
notices for existing Auth settings and existing `SECURITY DEFINER` functions,
including `public.rls_auto_enable()`. This profile migration creates no functions
or access grants; those separate notices were left unchanged.

Flutter tests cover saving and reopening, optional-field clearing, invalid
input, save failures and retries, unsaved-edit confirmation, duplicate-submit
prevention, narrow screens, concurrent quiz refreshes and session changes.


## Shared avatars across the app

`UserAvatar` renders the saved `initials`, `book` or `graduation` selection in
Home, Profile, Edit Profile, the navigation profile tab and every leaderboard
placement (podium, list and current-user summary). `CurrentUserAvatar` observes
the saved identity directly for navigation and the current leaderboard entry,
so stale ranking responses cannot restore a previous avatar. Home carries the
saved avatar through `HomeSummary` and its existing progress refresh flow.

Migration `20261016131848_leaderboard_selected_avatars.sql` adds only `avatarId`
to the existing `get_leaderboard_v2` response. Its production source was checked
against the preceding migration before replacement. Ranking calculations,
period boundaries, opt-in checks, pseudonyms and function access remain the
same. Other participants' real names, email addresses and user IDs are not
exposed. The leaderboard consent text now mentions the selected avatar.

The migration was deployed to the Wilan project on 16 October 2026 and recorded
in migration history. `supabase/tests/leaderboard_selected_avatars_test.sql`
passed both in isolated PostgreSQL and on the remote project: weekly/monthly
avatars, immediate profile updates, initials, pseudonyms, opt-out, profile RLS
and anonymous-call restrictions. All fixtures are rolled back. The existing
learning-history regression also passed against the full local migration chain.

Validation: `flutter analyze --no-pub` and 95 targeted Flutter tests covering
Home, Profile, Progress, Leaderboard and shared avatar rendering passed.

The updated debug APK was installed with adb install -r on the connected Android
phone, preserving app data. A cold launch completed Supabase initialization and
routed to /home without startup exceptions in the process log.

## Uploaded profile photos

In Edit Profil, tap **Tukar avatar → Muat naik foto**, choose an image from the
system gallery and tap **Simpan Perubahan**. The circular preview is local until
the save succeeds. **Buang foto**, or choosing an icon, switches back to an avatar
when saved. Cancelling the picker or discarding edits keeps the saved photo.

The pinned `image_picker` 1.2.4 plugin requests a gallery image at up to 1024×1024
with JPEG quality 85. The app validates the image format, size and decoding before
upload. Accepted formats are JPEG, PNG and WebP, up to 5 MiB. Android's system
photo picker needs no broad media-library permission. An Android selection lost
when the activity is recreated is recovered when Edit Profil is reopened.

`profiles.photo_path` stores a random object name, never a local file path or an
expiring URL. It travels through UserProgress, StudentProfile, HomeSummary and
LeaderboardEntry. The shared UserAvatar gives a saved photo priority over icon
avatars at every placement. CurrentUserAvatar observes the latest saved photo
directly, so cached leaderboard entries cannot restore the old image.

Migration `20261016134753_profile_photo_uploads.sql` was deployed to the Wilan
project on 16 October 2026 through the Supabase connector. Its CLI-created local
filename was aligned with the version assigned by the remote migration tool.
The original bucket is superseded by the release safety, moderation and isolated
bucket migrations. `profile-photos-v2` is private with the same MIME/size limits.
All client Storage writes are denied. Verified Edge Functions reserve at most
three slots per user, upload through Storage API and maintain a private ownership
ledger. Profile validation rejects missing, foreign, cleanup-claimed or moderated
photos. Cleanup claims only inactive files and uses Storage API before releasing
capacity. Replacements always use fresh names. See `google-play-release.md` for
the verified legacy-bucket cutover, ES256 Auth checks and deployment order.

Signed-in users may read the active photo of an opted-in leaderboard participant
without reading that participant's private profile row. The lookup helper lives
in the private schema with an explicit authentication check and restricted
execution. Opting out prevents new signed URLs for other viewers. Signed URLs
expire after five minutes and renew after four minutes while displayed. Account
changes invalidate the signing provider. Filenames do not expose account IDs.
The app falls back to the selected icon if a photo cannot be loaded.

Network images decode at the avatar's rendered width and device pixel ratio,
capped at 512 pixels, so a long ranking list does not retain full-resolution
decoded photos for every participant.

A staged upload is reused after a failed profile save. Failed uploads preserve
the old profile; successful replacements clean up the previous unused object.
Cleanup failures cannot undo a saved profile. Learning tables are never written
by photo uploads or profile edits.

`profile_photo_uploads_test.sql` passed on isolated PostgreSQL and the live
project, using synthetic metadata inside a rolled-back transaction. It verifies
photo replacement, ownership, invalid references, private storage, opt-out and
weekly/monthly ranking photos. Local policy tests additionally verify that
active and other-owner photos cannot be deleted, while unused own photos can.
The existing learning-history regression also passed on the live project after
the migration. Follow-up queries confirmed zero fixture users or metadata left.
The security-advisor results were unchanged from before deployment.

105 targeted Flutter tests passed across shared avatars, Home, Profile, Progress
and Leaderboard. The real-image rendering tests were rerun successfully after
adding bounded decode widths. They verify actual decoded pixels, private-photo
fallbacks and immediate replacement of a current-user photo despite cached
ranking entries. The debug APK includes the native gallery picker.



## Profile semester is informational

Home no longer derives a topic filter from the profile semester. Its learning
card is labelled "Pembelajaran Anda", while the saved semester remains visible
as profile information in the greeting/header. Profile progress and the topic
master achievement use the full available topic catalogue, with neutral wording.
An empty catalogue displays zero progress, and no zero-target achievement is
created. Actual network failures are still reported.

The regression tests save Semester 1, 2 and 3 and switch back, reload both Home
and Profile, preserve all learning/identity fields, and preserve independently
chosen Topik and Analytics views. They also reproduce a Semester 2 profile with
only Semester 1 content and verify successful loading after a fresh start.
This correction requires no schema migration or changes to stored learning data.

Validation: `flutter analyze --no-pub` reported no issues, and 121 targeted tests
across Home, Profile, Progress, Topik and shared avatars passed. Tests include
fresh Semester 2 startup with only Semester 1 content, a semester round trip,
an empty topic catalogue, actual fetch failures, unchanged learning/identity
values and independent Topik/Analytics view selections.

The corrected debug APK was installed on the connected phone with `adb install
-r`, retaining application data. Its cold launch completed Supabase initialization
and routed to `/home` without startup exceptions in the process log.

## Avatar and photo editor presentation

The identity card keeps the avatar on the left and expands only through the
"Tukar avatar" text action. Its surface, borders, typography, spacing, corner
radii and blue/gold selection styling use the existing application theme.
Labelled avatar tiles expose their selected and disabled states to assistive
technology and wrap into fewer columns for narrow screens or enlarged text.

The photo control shows supported formats and the 5 MB limit, a remove action
when applicable, and recoverable gallery errors beside the selection action.
Selections remain a local draft until "Simpan Perubahan". Saving distinguishes
photo upload from profile persistence, disables duplicate actions, and retains
the existing retry, staged-upload cleanup and learning-data protections.

Validation: 135 targeted tests passed across Home, Profile, Progress, Topik,
Leaderboard and shared avatars. The final editor tests and Flutter-rendered
layout capture also passed after the last presentation adjustment. Coverage
includes 320-pixel screens at 200% text size, labelled selections, gallery
errors/retry, upload/save stages and unchanged learning history. Static analysis
reported no issues. The layout capture uses Android's Roboto in place of the
widget-test Ahem font; application colours, spacing and components are unchanged.

The updated debug APK built successfully and was installed on the connected
Android phone using `adb install -r`. Cold launch completed Supabase startup
and reached Home/Profile without startup exceptions in the application log.
