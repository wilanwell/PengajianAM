# Google Play release preparation

## Confirmation resend link — 1.4.11 (18), 13 November 2026

The resend option only appeared after a correct password on an unconfirmed
account, so learners with an expired link or a mistyped password had no way
to get a new confirmation (one resend in a day of logs). The login page now
always shows "Tidak terima e-mel pengesahan?", which needs only the email, and
the expired-link message points to it. Server-side on 12 November: the Malay
"Confirm sign up" template went live and 26 unconfirmed accounts were sent a
new link.

640 Flutter tests passed; analysis clean. Signed AAB SHA-256
`e6b4c3cab279e87cc68393cbfa9e28eac321106fb0d807f7f07947b1abf24376`
(59,273,623 bytes); upload certificate matches 1.4.10 (17); versionCode 18;
manifest identical to 1.4.10 (17) apart from the version. Uploaded to Closed
testing - Alpha as "1.4.11 (18) - Pautan Pengesahan Baharu" (100%, ms-MY
notes, no supported devices lost, 1.21 MB update) and sent for review on
13 November 2026. Approved for Closed testing (available 13 Nov 08:21), then
promoted to Production (Malaysia, 100% of 110 installs, same name and notes,
no supported devices lost) and sent for review on 13 November 2026.

Play Console check, 13 November 2026: no policy issues. The 28-day ANR rate
(0.81%, above the 0.47% threshold) is a single event on 1.4.7 (14) on an
Itel A50 (Android 14), blocked inside the Flutter engine's
`SurfaceCreated`, not app code. Bundle 14 (1.4.7) still accounts for most
installs. Trader status must be declared by 1 February 2027.

## Update prompts — 1.4.10 (17), 12 November 2026

Learners now hear about new versions:
- Google Play flexible in-app update at start and on resume (at most every
  6 hours): "Versi baharu aplikasi tersedia" → background download →
  "Mulakan semula" installs it. Works only for Play installs.
- Server switch `public.app_release_policy` (migration
  `20261112115107_app_release_policy`, live; readable by guests, not
  writable by clients). A build below `min_supported_build` gets a blocking
  "Kemas kini diperlukan" screen that opens Google Play. Starts at 1 (nobody
  blocked); only builds 17+ read it. A missing table or network error never
  blocks.

636 Flutter tests passed; analysis clean. Signed AAB SHA-256
`7d1623691f4bbf03ee4795b44a88dd584504a060593cb782a0d01e06df822d5a`
(59,260,769 bytes); upload certificate matches 1.4.9 (16); versionCode 17;
SDK 24/36; permissions unchanged; manifest adds only the Play Core
`PlayCoreDialogWrapperActivity` (not exported) and the Play services version
meta-data. Uploaded to Closed testing - Alpha as "1.4.10 (17) - Notifikasi
Kemas Kini" (100%, ms-MY notes, no supported devices lost, 1.89 MB update)
and sent for review on 12 November 2026. Approved for Closed testing
(available 12 Nov 13:02), then released to Production by reusing the
untitled Production draft (the dropped AAB was rejected as a duplicate
version code, so bundle 17 was added from the library): Malaysia, 100% of
11 installs, same name and notes, no supported devices lost. Sent for review
on 12 November 2026; approved and available on Google Play (full roll-out)
at 12 Nov 15:43.

## Sign-in fixes — 1.4.9 (16), 12 November 2026

Auth logs showed 87 failed password sign-ins against 8 successful ones in a
day: 32 sent an empty email and 29 were for unconfirmed accounts. This build:
- signs in with the visible field text (autofill and some keyboards skipped
  onChanged, so an empty email was sent);
- offers "Hantar semula e-mel pengesahan" after an unconfirmed-email sign-in,
  and mentions the Spam/Junk folder after registration;
- requires 8-character passwords at sign-up (sign-in still accepts older
  6-7 character passwords).
The 12 November security fixes are server-side and already live.

626 Flutter tests passed; analysis clean. Signed AAB SHA-256
`2bdc3242aa02c36dfd37237adcc06e4c12d5352ebbe63c19d1c7b83b9ae81b93`
(59,092,032 bytes); upload certificate matches 1.4.8 (15); versionCode 16;
SDK 24/36; intent filters and permissions identical to 1.4.8 (15); all bundled
JSON assets match source (guest catalogue 13 topics, 541 questions, S1-01
held); single-account AI pilot define kept. Uploaded to Closed testing - Alpha
as "1.4.9 (16) - Pembaikan Log Masuk" (100%, ms-MY notes, no supported devices
lost, 1.42 MB update) and sent for review on 12 November 2026. Approved for
Closed testing (available 12 Nov 10:42), then promoted to Production
(Malaysia, 100% of 11 installs, same notes, no supported devices lost); the
owner sent it for review on 12 November 2026. Not verified on a physical
device before promotion.

## Exam-board-style content — 1.4.8 (15), 11 November 2026

Question bank revised to exam-board style and expanded from 381 to 541 active
questions (already live in Supabase for signed-in learners; this build brings
the same bank to guest mode). Semester 2 media items use the one-sentence
directive of real papers. Section C: 36 Semester 1 and 2 essay outlines
rewritten around syllabus themes, and the essay bank is now read from
`public.essays` (migration 20261111150000, applied) with a device copy and
the bundled essays as fallback, so later essay changes need no app build.
Personal practice ABK tags and reference notes cover the 140 new media items.
The AI evidence catalogue was re-evaluated live (20/20 selections) and
repackaged for the new bank.

619 Flutter tests passed; analysis clean; 29 Supabase function tests passed.
Signed AAB SHA-256
`b636df5dd9e11f26efbcb342edd759e9109cdf69f986ae9d16a3aa1123a598cf`
(59,067,611 bytes); upload certificate matches 1.4.7 (14); versionCode 15;
bundled guest catalogue, ABK metadata, reference notes and AI catalogue match
source; single-account AI pilot define kept. Verified on a physical phone
before release: topic counts and essays load from Supabase (a debug build).
Uploaded to Closed testing - Alpha as "1.4.8 (15) - Soalan Gaya Peperiksaan"
(100%, ms-MY notes below, no supported devices lost, 1.62 MB update) and sent
for review on 11 November 2026. Approved for Closed testing (available 11 Nov
17:06), then promoted to Production (100% of 11 installs, all targeted
countries, same ms-MY notes, no supported devices lost) and sent for review on
11 November 2026. Live in Production: "Available on Google Play", released
11 Nov 17:55.

After Production approval, `practice-ai` was redeployed from
build/release-checks/practice-ai-pilot/index.ts (catalogue
abk-ai-evidence-2026-11-11-v2; live source SHA-256
`3c41308f643e8bd9bb3776e9c9e27677706994ea08d5a8b3eb10a480de922e4c` equals the
bundle) on 11 November 2026. A new restricted OpenAI key (Chat completions
request only, 90-day expiry, owned by the developer account) was created and
saved by the owner as PRACTICE_AI_OPENAI_KEY (updated 11 Nov 12:21 UTC);
PRACTICE_AI_PROVIDER=openai and PRACTICE_AI_ENABLED=true are unchanged (digests
checked). Unauthenticated POST returns 401 `sign_in`. Verified on the phone with
the Play build 1.4.8 (15) and the pilot account: a Selang kelas umur personal
practice, wrong answer Graf bar piramid komponen on s2-01-q069-r2, consent,
then two AI-selected cues from the directive shown with the reference
explanation (screenshot kept outside the repository). Learners still on 1.4.7 no longer
receive AI evidence (they see the offline reference explanation). Renew the key
before it expires in February 2027.

Play release notes (ms-MY):
Soalan dikemas kini mengikut gaya peperiksaan sebenar dan ditambah kepada 541
soalan. Arahan ABK kini satu ayat seperti kertas STPM. Latihan Bahagian C
dengan tajuk esei baharu.

## Dashboard sign-in fix — 1.4.7 (14), 10 November 2026

Fixes the false "Dashboard tidak dapat dikemas kini" message that often appeared
right after sign-in or app start until the learner tapped Cuba semula: a
superseded progress load no longer leaves an empty profile, and Home retries
the learning data once after 1 s before showing an error. Also contains the
1.4.6 (13) AndroidX edge-to-edge change, which is still in Closed testing.

606 Flutter tests passed; analysis clean. Signed AAB SHA-256
`4faff22205f81f825e8720d364f2d2c0799042805e2a2e8a3d05cd6a12f5967f`
(59,021,105 bytes); upload certificate matches, SDK 24/36, intent filters and
permissions identical to 1.4.6 (13), bundled assets match source, AI pilot
define kept. Uploaded to Closed testing - Alpha as "1.4.7 (14) - Pembaikan
Dashboard" (100%, ms-MY notes, no supported devices lost, 1.02 MB update),
replacing 1.4.6 (13) while that was still in review, and sent for review on
10 November 2026. Approved for Closed testing (available 10 Nov 09:45), then
promoted to Production (Malaysia, 100% of 11 installs, same ms-MY notes, no
supported devices lost) and sent for review on 10 November 2026. Not verified
on a physical device before promotion. Live in Production on 10 November
2026. Play Console then showed two recommendations: the original "Edge-to-edge
may not display for all users" and "Your app uses deprecated APIs or
parameters for edge-to-edge" (setStatusBarColor, setNavigationBarColor,
LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES). The mapping shows every flagged
location is inside AndroidX itself (androidx.activity.EdgeToEdgeApi23/26/28/
29/35, called by enableEdgeToEdge()), not app code. Policy status: no issues.

## AndroidX edge-to-edge build — 1.4.6 (13), 10 November 2026

1.4.5 (12) went live in Production (Malaysia) on 10 November 2026, but Play
Console still showed "Edge-to-edge may not display for all users". The dex
showed no `androidx.activity.EdgeToEdge` call (Flutter's SystemUiMode.edgeToEdge
uses WindowCompat instead), and the deprecated `Window.setStatusBarColor` /
`setNavigationBarColor` references come from the Flutter embedding itself
(`FlutterActivity.onCreate`, `PlatformPlugin`), not app code.
MainActivity now extends FlutterFragmentActivity and calls `enableEdgeToEdge()`
(androidx.activity 1.10.1). The Flutter-engine references remain until Flutter
removes them, so the recommendation may not clear completely.

602 Flutter tests passed; analysis clean. Signed AAB SHA-256
`ef97fa8e862e4a4a2af658c0b116b4db54de55fbed02fbae36a88f07d6252502`
(59,016,120 bytes); upload certificate matches, SDK 24/36, intent filters and
permissions identical to 1.4.5 (12), bundled assets match source, AI pilot
define kept. Uploaded to Closed testing - Alpha as "1.4.6 (13) - Skrin Penuh
AndroidX" (100%, ms-MY notes, no supported devices lost, 338 KB update) and
sent for review on 10 November 2026. Not yet verified on a physical device;
Production still serves 1.4.5 (12).

## Edge-to-edge build — 1.4.5 (12), 9 November 2026

Addresses the Play Console recommendation "Edge-to-edge may not display for all
users" on production 1.4.4 (11): edge-to-edge on every Android version, both
system bars transparent, status icons light over the primary app bar/splash and
dark on login, callback and startup screens. 602 Flutter tests passed; analysis
clean. Signed AAB SHA-256
`786097c706a2b0e69232f498faf44db1fbc1b6771780dd9c94cd640dd0498493`
(58,812,829 bytes); upload certificate matches 1.4.4 (11), SDK 24/36, bundled
question and ABK assets match source, single-account AI pilot define kept.
1.4.4 (11) went live in Production (Malaysia) on 9 November 2026.
Uploaded to Closed testing - Alpha as "1.4.5 (12) - Paparan Skrin Penuh"
(100%, ms-MY notes, no supported devices lost) and sent for review.
Approved for Closed testing (available 10 Nov 01:11). Promoted to Production
(Malaysia, 100% of 11 installs, same ms-MY notes, no supported devices lost)
and sent for review on 10 November 2026. Not verified on a physical device
before promotion.

Build note: the first attempts failed when Windows ran out of memory (an 8 GB
Gradle heap on an 8 GB machine, plus a separate Kotlin daemon). Gradle now uses
a 3 GB heap and compiles Kotlin in-process; the build took 145 s.

## Production submission — 1.4.4 (11), 7 November 2026

1.4.4 (11) was approved for Closed testing (available 7 Nov 22:13). Production
countries set to Malaysia only; the closed testing release was promoted to
Production (full rollout, same ms-MY notes) and sent for Google review together
with the country change. Status: "Changes in review". Not yet live on Play.

## Label build — 1.4.4 (11), 7 November 2026

Adds clearer Ringkasan Latihan labels ("Jawapan betul: ..." for wrong answers,
"Jawapan anda betul." for correct ones; "Jawapan rujukan" removed). 598 Flutter
tests passed on this code; analysis clean. Signed AAB SHA-256
`8153a5cae2d0716e14ff8657d8bb61d86b68c87bf0d6d57384203169542035b3`
(58,810,932 bytes); upload certificate matches 1.4.3 (10), SDK 24/36, bundled
question and ABK assets match source, single-account AI pilot define kept.
1.4.3 (10) was approved and published to Closed testing on 7 November 2026.
Uploaded to Closed testing - Alpha as "1.4.4 (11) - Label Ringkasan Latihan"
(100%, ms-MY notes, no supported devices lost) and sent for review on
7 November 2026. Not yet verified on a physical device.

## Hardening build — 1.4.3 (10), 7 November 2026

Built from `chore/project-hardening` (PR #1): Latihan Peribadi catalog fix,
5/10/15-question practice, Bahagian C selection count, installed-version label,
route guard and error reporting. 598 Flutter tests passed; analysis clean.
Signed AAB SHA-256
`d88073ab77719a54f80ed865720d1a1db723e09ed1ed13f096ddc1fe651e08c7`; upload
certificate matches 1.4.2 (9), SDK 24/36, 410 bundled questions and ABK assets
match source, and the single-account `PRACTICE_AI_PILOT_USER_IDS` define is kept.

Uploaded to Closed testing - Alpha as "1.4.3 (10) - Pengukuhan Aplikasi" (100%,
ms-MY notes) and sent for Google review the same day; no supported devices lost.
Not yet verified on a physical device. Production release not yet created.

## Pilot follow-up — 1.4.1 (8), 30 October 2026

Fixes the false unavailable-analysis warning when an account has no ABK
mistake-book topic, while retaining real failure handling and local practice.
558 Flutter tests and scoped lib/test/tools analysis passed. Signed bundle
validation and content checks passed; see release/google-play/qa-1.4.1.md.

Published to the existing Internal testing track at 02:02 Malaysia time.
Play Console displays "Available to internal testers" for
"1.4.1 (8) - Pembaikan Latihan Peribadi", with zero lost supported devices.
Artifact SHA-256:
E8B6771A955D27B6B10DF3D8D66BE873DAFB3F8BF906A5765EBACB3020059D27.
Evidence: build/release-checks/release-1.4.1-8/internal-published.png and
internal-release-status.json. The phone initially still showed Open for 1.4.0
(7) immediately after publication. Follow-up verified Play version 1.4.1 (8),
the warning fix, pilot-to-guest/non-pilot data isolation and the return to pilot:
three original practice records remain and pilot-only AI controls reappear.
The non-pilot Home ranking summary reports unavailable although its full
leaderboard loads. This separate issue remains open; do not interpret scoped
device passes as an application-wide pass.
Closed testing has not been promoted, and the AI allowlist is unchanged.

## AI pilot build — 1.4.0 (7), 30 October 2026

Adds offline ABK reference explanations and an opt-in OpenAI evidence-selection
pilot for one approved account. Other accounts and guest mode do not display
AI controls. The build uses `PRACTICE_AI_PILOT_USER_IDS` for presentation only;
the deployed server independently enforces authenticated identity, its allowlist,
20 evaluated question/wrong-answer pairs and 5 calls per user per UTC day.
No provider key is present in the Flutter configuration or application bundle.

555 Flutter tests passed, including account-switch consent/response handling and
320px/200% text. Analysis of lib, test and tools is clean. An unscoped analysis
also reported three pre-existing dependency lints in temporary scripts under
build/release-checks; these are not included in the release app.

The signed AAB is 57,995,862 bytes, SHA-256
`40592008625FB0906FB7C97B09D24A3EA7A3EF608E1203B64B14A8888EB5F689`.
Bundle validation, upload certificate match, SDK 24/36, authentication links,
permissions, all 340 existing questions and six 64-bit ELF alignments passed.
Both reference and AI catalog assets match source. Evidence is in
`build/release-checks/aab-1.4.0-7-verification.json` and `practice-ai-pilot/`.

Published to the existing one-person Internal testing list on 30 October 2026
at 01:20 Malaysia time. Play Console displays "Available to internal testers"
for "1.4.0 (7) - Pilot Bantuan AI"; no supported-device reduction was reported.
The selected tester list still contains only the approved owner's email.
Phone was connected with Play version 1.3.0 (6); no uninstall or sideload was
performed. Its store page still showed Open immediately after publication.
Follow-up: Play update to 1.4.0 (7), two authenticated AI selections, consent
cancel, saved practice result and offline reference/failure fallback were
verified on the phone. Daily counters ended at 2/5; offline added no call.
A false missing-ABK warning was found and fixed locally (50 focused tests and
analysis passed). The fix is not in build 7. Ship a new build and verify it
before wider distribution; physical account-switch isolation remains pending.
See release/google-play/qa-1.4.0.md for evidence and limitations.
Proof: `build/release-checks/practice-ai-pilot/internal-testing-published.png`.

Local checks and hosted/device checks must both pass before production release.

## Verified status — 17 October 2026

Flutter analysis is clean; 457 Flutter tests and 19 Deno tests pass. The full
migration chain, six SQL suites, concurrent quota commit/rollback and bucket
cutover checks pass on native PostgreSQL 18.4 with Auth/Storage fixtures.
Signed release APK/AAB builds pass signature checks; APK ZIP and six native
64-bit ELF libraries pass 16 KB alignment checks. Runtime device testing remains.

All four release migrations and three Edge Functions are deployed to the Wilan
project. Hosted readiness checks pass for ownership, counters, RLS, service-only
RPCs, moderator boundaries and bucket retirement. The existing photo was copied
to private `profile-photos-v2`, verified byte-for-byte with SHA-256, and its old
duplicate and bucket were deleted with owner approval. Learning history remains.
Install the new APK: older builds still reference the retired bucket.

All three hosted functions return 401 for missing or invalid bearer tokens and
200 for OPTIONS. This proves the rejection boundary, not a successful authenticated
upload/deletion workflow. The designated app account has moderator access;
other accounts are denied the report queue. No real account was deleted.

After rerunning advisors, Performance has zero errors/warnings and 28 unused-index
suggestions; all four missing foreign-key index suggestions are resolved. Keep
the indexes required by future moderation/cleanup traffic. Security has zero
errors, 28 warnings and 12 suggestions. Of the warnings, 26 concern intentionally
authenticated SECURITY DEFINER RPCs with internal authorization; one concerns the
`rls_auto_enable()` event-trigger function, whose return type prevents ordinary
RPC invocation. These counts do not certify the whole backend as vulnerability-free.
The remaining warning is disabled leaked-password protection. Supabase currently
requires Pro or above for that feature; this Free project has not been upgraded.
See [Supabase password security](https://supabase.com/docs/guides/auth/password-security).

Release approval remains blocked pending the production gates below, especially
real-device and authenticated hosted end-to-end tests and Play Console
setup/testing. Public legal hosting is now deployed, as recorded below.
Two older pgTAP suites were not run because the
native harness lacks that extension. Evidence is in `build/release-checks/`.

## Production signing

Release signing reads `android/key.properties` and refuses a debug-key fallback.
`tools/setup-upload-key.ps1` creates the first key only when none exists. The
private key is outside the repository in
`%USERPROFILE%/.android/pengajianam-signing/upload-keystore.jks`. Back up that file
and `android/key.properties` securely together; never commit or disclose them.
Debug-signed installations cannot update directly with the production key.
Preserve local quiz drafts before any manual reinstall.

```powershell
flutter analyze --no-pub
flutter test --no-pub --concurrency=2
deno task --config supabase/functions/deno.json check
deno task --config supabase/functions/deno.json test
flutter build appbundle --release --no-pub --dart-define-from-file=config/supabase.json
```

Verify the actual certificate, APK alignment and 64-bit ELF page alignment.
Keep private signing files out of logs and shared artifacts.

## Backend deployment

Confirm project `lsgthdkglziuzitkmcyn` in Wilan and the migration history first.
Apply `20261016174556_release_data_and_photo_safety.sql`, then
`20261016211316_content_reporting_and_moderation.sql`, then
`20261016214037_isolate_profile_photo_uploads.sql`. Deploy `delete-account`,
`profile-photo-cleanup` and `profile-photo-upload` with handler-level verification
before distributing this app. The CLI's `--use-api` option bundles shared imports
without Docker; `tools/prepare-supabase-dashboard.ps1` inlines the shared helpers.
The project exposes ES256 signing keys. Gateway `verify_jwt=false` is intentional:
every protected handler requires a bearer token and verifies it with Auth.getUser
before privileged work. The gateway's legacy-secret-only switch cannot verify
ES256. Account deletion also requires password verification and matching identity.
Apply `20261016220047_release_foreign_key_indexes.sql` for the four missing
foreign-key indexes identified by the hosted advisor.

The photo limit is three allocated objects per account, each at most 5 MiB
(15 MiB total). Existing excess objects are preserved but cannot grow. Client
Storage writes are denied, including copies, overwrites and signed-upload
creation. The upload Edge Function verifies Auth, validates bytes/type/size,
atomically reserves an application-owned slot, uploads via Storage API and
finalizes ownership in a private ledger. No custom triggers or indexes are
created on managed Storage tables. Server keys never enter the Flutter client.

Ambiguous uploads retain their slots. Inactive allocations older than 24 hours
are cleaned when the owner next attempts upload, beyond the bounded Edge worker
lifetime. This is not a scheduled 24-hour expiry job. A cleanup claim prevents
activation until removal completes. Capacity is released only after Storage API
removal and metadata absence are verified. Account deletion rejects recent
in-flight uploads and must be retried after they finish; a deletion fence then
prevents new reservations. The private `profile-photos-v2` namespace replaces
the old bucket. Copy existing photos through Storage API, compare checksums,
retire the old objects and bucket through Storage API, then call
`activate_profile_photo_bucket`. This gate refuses activation while the old
bucket exists or copied files and ledger differ. Old signed capabilities target
the deleted namespace; its bucket foreign key also rejects a privileged late
insert. Never recreate the retired bucket. Waiting for expiry alone is insufficient.

Use isolated SQL fixtures for schema/RLS/concurrency tests. Their synthetic
Storage metadata deletes are never production cleanup commands. The two older
pgTAP suites require that extension. Run database advisors after deployment.
Load `supabase/tests/helpers/profile_photo_fixture.sql` in the same isolated
database session before the photo SQL suites; never install this temporary test
helper on the hosted project. `supabase/verification/release_photo_readiness.sql`
checks the deployed ledger, cutover and role boundary without deleting user data.
Use disposable accounts for real Storage upload/replacement, fourth-upload
rejection, cleanup and account deletion, verifying that no blobs remain.

Learning reset includes Mistake Book and its caches. Semester, school, STPM
year, avatar/photo and privacy choices are preserved. Changing the profile
semester does not gate topics or erase learning history.

## Moderation operations

Photos remain in rankings with explicit owner consent. The podium and participant
list expose report/block menus. Blocks persist across ranking periods and can be
removed under Ranking or Tetapan, shield icon, Keselamatan komuniti. Rankings
retain their global numbers after blocked entries are hidden.

Only a trusted project administrator can add a verified app user's UUID to
`private.content_moderators`; never derive this from signup metadata. The app
shows the review queue after a role check, and every review RPC checks again.
Ordinary users cannot read reports or perform moderation actions.

Establish daily review coverage before public launch. Inspect the full uncropped
photo, report reason and context. Dismiss reports without violations, remove a
specific photo, or restrict uploads for serious/repeated abuse. Notes are mandatory
and appended to the audit log. Removal clears the active reference and prevents
reactivation; learning history remains intact. Appeals go to the support email.
Use reviewed history to restore uploads after an approved appeal. A missing photo
is not proof of a violation. Stale unused photos can be cleaned after 24 hours.
Previously issued read URLs may work for five minutes after moderation/blocking.

Reports about a deleted target and their audit actions cascade away. Deleting a
reporter's account removes the reporter identity link while preserving the report
about the remaining target. Block and policy acceptance records cascade with
their owning account. Avoid unnecessary personal information in report details.

## Consent and legal hosting

Privacy policy and leaderboard consent are version 1.1, effective 17 October 2026;
the disclosure explicitly covers the selected avatar/photo, ranking and XP.
Existing participants require renewed opt-in without loss of learning history.
The photo content policy requires explicit acceptance before uploading.

`.github/workflows/legal-pages.yml` is manual and publishes `index.html`,
`privacy-policy.html`, `delete-account.html`, `styles.css` and public assets. Enable GitHub Pages
with Actions and run it only after review. Repository plan/visibility must support
Pages. Never make the source repository public merely to enable hosting.
### Live public hosting

Published on 17 October 2026 using Sites hosting, without purchasing a domain or
enabling a paid hosting plan. Access is public; no visitor login is required.

- Home: https://pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site/
- Privacy policy: https://pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site/privacy-policy
- Account deletion: https://pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site/delete-account

Use the final two URLs in the corresponding Play Console fields. Both pages and
the stylesheet returned HTTP 200 to a fresh HTTP client without cookies or
authorization. Their content matched the source after normalizing line endings
and excluding the hosting-injected Cloudflare script. Mobile layout, navigation
and the email request link were checked in the browser. This checks the request
link; no email was sent and no account was deleted.

The public files are index.html, privacy-policy.html, delete-account.html,
styles.css and assets/app-logo.png. The logo is the official app icon copied
unchanged from assets/icons/app_icon.png and used in all headers and favicons.
The separate source checkout is
`sites/pengajianam-legal`; `.openai/hosting.json` retains the Site identity
`appgprj_6ad2d36dfa308191a06bdb6201d846e9`. Reuse it for updates rather than
creating another Site. Version 1 uses source commit
`cb6f6239544b71e36e0cdd7fc801e7b2d8fce02c` and successful deployment
`appgdep_6ad2d49cb5d48191b0d7d3739082a734`.

Version 2 replaces the placeholder PA badge with the official blue/gold app logo
in all three page headers and browser favicons. Source commit:
`f66c4dcb369975f9f1dfd1f5a7a66c386834ddc2`; successful deployment:
`appgdep_6ad2f2a5376481918dccd737458bfa1b`. The live PNG matches the app icon
byte-for-byte. The public URLs and audience remain the same.

For future edits, update the canonical pages, stylesheet and assets in docs/,
copy them into the Site's dist/ directory, then use the Sites source helper to push/package and
deploy a new saved version. On this Windows machine, add Git's bin and usr/bin
directories to the command-local PATH and set TAR_OPTIONS=--force-local before
running that helper. Keep its short-lived repository credential in memory/stdin;
never commit it. The GitHub Pages workflow is an unused alternative.

Verification output and screenshots are under `build/release-checks/`:
legal-hosting-public.json, privacy-policy-live.png and delete-account-live.png.
Web account deletion uses an email request route; verify ownership and never
request passwords by email. The developer must monitor and process these
requests; hosting does not automate deletion.

## Data Safety draft

The draft below was reconciled with the release source/dependencies, merged
release manifest and the current Google form on 19 October 2026. The completed
Console answers are recorded in `release/google-play/data-safety.json` and the
App content completion record below. They are saved for review, not approved
by Google.

Reconcile these with actual SDK behavior and the current Google form:

| Data | Purpose |
|---|---|
| Email, account ID, display name | Authentication, recovery and profile |
| Optional school, semester, STPM year | User-provided profile information |
| Optional profile photo | Private Storage; selected image only, no broad gallery access |
| Quiz answers/results, XP, progress, history, Mistake Book | Learning, analytics and ranking |
| Consent, blocks, reports and moderation decisions | Privacy choices and community safety |
| Local session, settings and drafts | Sign-in, preferences and quiz recovery |

Signed-in ranking viewers see opted-in pseudonyms, XP, ranks and avatar/photos.
Photos can identify their owners. Do not describe every profile as anonymous or
automatically declare no sharing; apply Google's processor and user-initiated
sharing definitions to the actual release.

## Play Console submission materials

Malay text is prepared under `release/google-play/ms-MY/`:

- title.txt: 26/30 characters.
- short-description.txt: 76/80 characters.
- full-description.txt: 1537/4000 characters.
- release-notes.txt: 298/500 characters.

`release/google-play/submission-draft.json` collects the public legal URLs,
support email, package/version, AAB digest, text counts and six production-UI
screenshot renders with demonstration data. The current record includes free
pricing, the active internal release and saved App content answers. Production
has not been submitted; release countries and final account verification still
need owner input. Screenshot provenance and Console completion are recorded below.
Descriptions cover implemented features without claiming complete syllabus
coverage, official exam materials or fully offline operation.

Graphics are prepared in `release/google-play/graphics/`:

- app-icon-512.png: official app icon exported at 512x512, 32-bit RGBA PNG,
  249,319 bytes (under 1024 KB), preserving the official design.
- feature-graphic-1024x500.png: 1024x500, 24-bit RGB PNG without alpha;
  a navy/gold study illustration with deterministic Malay typography.
- screenshots/: six 1080x1920, 24-bit RGB PNGs, ordered Home, Topics, Quiz,
  Results, Mistake Book and Analytics.

`release/google-play/play-store-assets.zip` contains the eight upload PNGs,
listing text, draft submission metadata, format-validation JSON, upload notes
and a preview sheet. `preview-sheet.png` is for review, not an additional Play
screenshot. The screenshot order and alt text are in submission-draft.json.

The screenshots render production Flutter pages, the real navigation shell and
theme using the Flutter test engine with in-memory demonstration state. They
are not captures from an Android phone. No backend requests or real user data
were used; sample progress/question counts do not promise current content totals.
The Android Roboto/Material Icons fonts are loaded from the local Flutter SDK;
no fake status bars or device frames were added. Recheck visual parity on the
release APK and regenerate whenever the shipped UI changes.

Regenerate with `flutter test tools/render_store_assets_test.dart --no-pub
--reporter expanded`. This export utility is outside lib/ and does not add a
demo mode to the shipped app. It passed all six rendering checks without layout
exceptions; scoped Flutter analysis is clean. PNG dimensions, color types, file
sizes, hashes and ZIP integrity were checked. Full app tests/builds were not
rerun for this graphics-only task.

The decorative artwork used built-in imagegen; the official icon and screenshots
were not AI-generated. Source artwork and the final prompt are in
`release/google-play/source/`; typography, technical exports and screenshot
fixtures are reproducible from the Dart utility.

Google requires at least two screenshots; this set provides six 1080x1920
captures. Current specifications: [preview assets](https://support.google.com/googleplay/android-developer/answer/9866151),
[text fields](https://support.google.com/googleplay/android-developer/answer/9859152).

On 19 October 2026, the user confirmed Play Console registration. The signed-in
console identifies account 6008052015819104497 as Personal. Registration/payment
were completed by the owner, not the agent; identity-verification completion
has not been independently checked.

Public details were saved successfully with the official icon, a 4096x2304 JPEG
header, the public website and an 86-character English promotional description.
The icon is 512x512 RGB PNG, 221,148 bytes; the header is 780,233 bytes. Source
exports and the saved values are in `release/google-play/developer-profile/`.
The utility `tools/render_developer_profile_test.dart` passes its export check
and scoped analysis. The UI displayed "Your changes have been saved". This
does not verify that the public developer page is already visible; Google notes
that a published app is needed for a developer profile page:
https://support.google.com/googleplay/android-developer/answer/9873827.

The owner confirmed free download. The app was created on 19 October 2026 with
Pengajian AM STPM Objektif, Malay (Malaysia) ms-MY, App, Free and package
com.welljoel.pengajian_am_stpm_objektif. Package availability passed. The owner
explicitly confirmed the developer-policy and export-law declarations and
accepted the Play App Signing Terms at action time; all three were checked
before Create app was submitted. The resulting app dashboard was verified:
https://play.google.com/console/u/0/developers/6008052015819104497/app/4975818251421002556/app-dashboard.
The app ID is 4975818251421002556. This is an unpublished app draft; no release
was uploaded or published during this setup. Screenshot evidence is saved at
`build/release-checks/play-app-created.png`.

The Malay (Malaysia) default store listing was saved on 19 October 2026 and
the console displayed "Ready to send for review". It contains the prepared
26-character title, 76-character short description, 1,537-character full
description, official 512x512 icon, 1024x500 feature graphic and six phone
screenshots in this order: Utama, Topik, Kuiz, Keputusan, Buku Kesilapan,
Analitik. Only the feature graphic was labelled as generated or edited with AI;
its decorative illustration was generated with imagegen. The official logo
and production Flutter UI screenshot renders were not labelled as AI assets.
Education was saved as the category, with the support email and HTTPS legal
website from `release/google-play/submission-draft.json`. No phone number was
added. These saved listing changes have not been sent for review or published.

The signed AAB with SHA-256
`A61D056288EBB209DF3D0EB3A71577FA5B3060677DF570F94B712AD45FC89A99`
was uploaded and accepted by Play on 19 October 2026. Play identified version
1 (1.0.0), minimum API 24 and target SDK 36, with ReTrace mapping and native
debug symbols attached. The Malay release notes were saved. Initial validation
only warned that no testers were selected. The owner explicitly selected
joelwelljoelwaltervia@gmail.com; the one-user list `Penguji dalaman awal` was
created and saved on the internal testing track. Final validation displayed
"Ready to release" with no warnings. The internal release was activated and
the console displayed "Active" and "Available to internal testers".

- Track ID: 4700323820518707383; release ID: 1.
- Release: `1.0.0 (1) - Internal testing`.
- Join URL: https://play.google.com/apps/internaltest/4700323820518707383.
- Evidence: `build/release-checks/play-internal-release-active.png` and
  `build/release-checks/play-listing-assets-saved.png`.

This distribution is limited to the selected internal tester. Production has
not been published, and Play marks the app as not reviewed with a temporary
package-based app name. On 19 October 2026 the owner reported successful
installation on their Android phone, followed by "Semua lulus" for the five
requested smoke checks: startup/login/dashboard, quiz/results/XP/Mistake Book,
profile/photo persistence, semester changes preserving history, and logout/login.
These checks are recorded as owner-reported passes, not agent-observed device
tests. Recovery links, account switching, upload failures/quotas, moderation,
deletion and the other production gates below still need their own evidence.
No application source or AAB was changed during this
Console setup, so app tests/builds were not rerun; the AAB hash, persisted store
assets and Play's release validation were checked instead.

### App content completion — 19 October 2026

Play Console now displays "10 actioned declarations" and "You've caught up with
everything" on Need attention. All ten declarations were saved: privacy policy,
Ads, Advertising ID, Government apps, Financial features, Health apps, Sign-in
details, Content ratings, Target audience and content, and Data safety. These
changes are ready in Publishing overview; they were not sent to Google for
review during this task, and no production release was published.

The owner selected target ages 16–17 and 18+, confirmed no sensitive material
or references in the learning content, and explicitly accepted the IARC Terms
of Use at action time. The IARC questionnaire records online learning content
and user photo sharing with report/block controls. UGC is not the primary
content, and there is no chat. Generated ratings include IARC Generic 3+, ESRB
Everyone and PEGI 3, with "Users interact". These content ratings do not change
the owner's chosen target audience.

The owner requested a dedicated ordinary reviewer account at
`joelwelljoelwaltervia+playreview@gmail.com` and confirmed its email. It was
created through the normal Supabase Auth signup flow. Fresh password login,
own profile read and seven available topics were checked successfully; the
moderator RPC returned false. Password and English login instructions were
saved in Play Console. The password is kept outside the repository in a local
file restricted to the current Windows user; it is not printed in this record.
Optional use of credentials on trusted partner test devices was switched off.
This verifies the hosted login/read path, not an Android UI review session.

Data Safety lists four personal-info types, optional photos, and three
app-activity types. All are collected and stored, rather than ephemeral. Only
photos, user-provided other profile information and report text are optional.
The service-provider exemption applies to Supabase; explicit ranking consent
was assessed under Google's user-initiated sharing/prominent disclosure and
consent exemption. No non-exempt third-party sharing, ad use or advertising ID
was identified. HTTPS and the public account-deletion URL were declared. No
independent security-review or UPI badge was claimed. The optional separate
partial-deletion URL answer was omitted: learning reset exists in-app, but a
standalone public partial-deletion request page has not been prepared.

Evidence: `build/release-checks/play-content-all-complete.png`,
`play-content-actioned-10.png` and the individual `play-content-*-saved.png`
files in that directory. Submission metadata and Data Safety JSON parse cleanly.
No app code or release binary changed; app tests/builds were not rerun.

Complete any outstanding identity/device verification and closed testing before
applying for production access. Console setup being complete does not replace
the remaining runtime, moderation and release gates below.

### Closed testing preparation — 19 October 2026

The existing Alpha track (4697646455660049538) now has a saved draft release,
`1.0.0 (1) - Closed testing Alpha`, release ID 1. The already accepted version 1
AAB was selected from Play's library, with the existing Malay release notes.
No application code or binary changed. The owner allowed any country; all
currently available countries/regions were selected and saved. Play displays
178 countries/regions for this closed track. Production targeting was not
separately configured during this task.

The feedback email `joelwelljoelwaltervia@gmail.com` was saved. Email lists
remain the selection mechanism, but no list was selected because the owner
reported that the tester list is not ready. The internal-only list was not
reused. Preview validation reported one warning: no testers specified. The
release remains a draft; it has not been sent for review or published, and no
14-day test period has started. Console shows two of four setup tasks complete.

The owner needs to provide Google-account emails used in Play Store, one per
line. Recruit 15–20 real, willing testers as a practical buffer for the current
minimum of 12 continuously opted-in testers for 14 days. No passwords or phone
numbers are needed. Internal participants must leave Internal testing before
joining Closed testing. Count from actual continuous opt-in participation,
not draft creation, invitation or an internal test. Keep feedback, fixes and
retest evidence for the later production-access application.

Instructions: `release/google-play/closed-testing/tester-guide-ms.txt`.
Evidence: `build/release-checks/play-closed-draft-prepared.png` and
`play-closed-validation-awaiting-testers.png` in the same directory.
No app tests/builds were rerun because this task only configured Console and
documentation. Play's preview validated the existing artifact; this does not
replace the runtime release gates below.

### Testers Community free route — 19 October 2026

The owner selected the free Testers Community route and reported that its
Android app is installed and signed in. The provider's current setup guide
identifies `testers-community@googlegroups.com`; that address was saved under
Google Groups on Alpha, replacing the empty email-list selection. The existing
178-country targeting and feedback email were retained. Play's release preview
then displayed "Ready to release" with no warnings.

The release was saved and 15 pending changes were submitted for review,
including Alpha, targeting, tester group, the prepared store listing and
relevant App content declarations. After reload, Publishing overview retained
"Changes in review" with automated quick checks still running. This confirms
the submission request. A final check subsequently displayed "Your changes
are now in review", with the quick-check meter removed. This confirms entry
into review, not approval, publication or tester access. A transient Console
error notification appeared after submission;
reload confirmed the submitted state persisted. Managed publishing remains
off, so approved changes are configured to publish automatically. No production
release was submitted. No test-period start or real opted-in count is claimed.

Free-community preparation files are in `release/google-play/closed-testing/`:
English listing copy, English tester instructions/Malay glossary, the updated
Malay guide, official 512px logo and an empty feedback log. The ZIP includes
these public materials only; no reviewer credentials or signing files.
The provider currently describes credit-based Quick Apps and a reciprocal
16-developer/16-day Pack. The owner must earn credits and complete genuine
testing tasks in the phone app. We did not earn credits, post a community
listing, join a Pack, contact testers or claim completed testing.

Only post the opt-in link after approval and verified live availability:
https://play.google.com/apps/testing/com.welljoel.pengajian_am_stpm_objektif.
Community membership replaces manual email collection for this route; it does
not itself opt anyone in or satisfy Google's testing requirement. Evidence:
`build/release-checks/play-community-group-saved.png` and
`build/release-checks/play-community-review-submitted.png`.

Provider references: https://www.testerscommunity.com/google-play-setup-guide
and https://www.testerscommunity.com/testers-community-app. App instructions
were cross-checked against the existing registration/login labels. No app
code, backend configuration or release binary changed, so runtime tests and
builds were not rerun for this Console/documentation task.

### Closed release active — 19 October 2026

Play Console now shows Alpha as Active, with version 1.0.0 (1) "Available to
selected testers" and "Released on 19 Oct 18:06". The dashboard checks off
"Publish a closed testing release" and displays 0 opted-in testers. Thus the
release is live but the 12-tester/14-day eligibility window is not yet established.
The Testers tab retains `testers-community@googlegroups.com`, the feedback
email, and enabled Android/web join-link controls. Console availability is
confirmed; installation by an eligible community member has not been observed.
Evidence: `build/release-checks/play-closed-active.png`.

The owner authorized adding the app through the free community option. Phone
screens can be read, but Android rejects automated touch with INJECT_EVENTS
even after the owner enabled USB debugging (Security settings), rebooted and
the ADB connection was refreshed. The enabled switch was observed directly.
No security protection was disabled to bypass this restriction. Community
submission is being guided through the owner; it is not yet recorded as sent.
The prepared public submission copy and Malay guide now reflect the active
release. Production remains unpublished.

### Community App Library saved — 19 October 2026

The owner completed the Testers Community Add to Library form on the phone.
The resulting App Library screen was inspected and shows the official icon,
`Pengajian AM STPM Objektif` and `Welljoel Ali @ Walter`. The official 512px
icon was copied to the phone's Download folder and its SHA-256 was verified
against the local store asset. The earlier form inspection confirmed the
package-specific Play Store URL. The owner supplied the prepared English
testing instructions; their persisted detail text has not yet been re-opened.

The owner explicitly authorized listing the saved app in Quick Apps using
existing Moons. This public community listing is still pending: App Library
storage is separate from listing on Home/Quick Apps. Phone input restrictions
persist, so the owner is navigating to the listing screen for the next check.
No Moons deduction, live Quick Apps placement or Pack membership is claimed.
Evidence: `build/release-checks/testers-community-library-saved.png`.

### Quick Apps listing live — 19 October 2026

The owner authorized using existing Moons for Quick Apps. The actual plan
selector displayed Community Testing at 60 credits and initially selected a
paid Private Testing plan. The owner was guided to select Community Testing;
the selected green card and Add App button were verified before proceeding.
No paid testing plan or cash purchase was selected.

After the owner pressed Add App, the app's detail page showed the Community
Testing badge, "Posted on Oct 19, 2026", the exact prepared English testing
instructions, zero testers and a 20-Moon reward for testers. Returning to
Home confirmed the app appears in the Quick Apps feed with its official logo,
name and developer name. The observed account balance changed from 145 to
85 Moons, confirming the 60-Moon listing cost. The 20 Moons on the app card
are the tester reward, not the owner's balance.

Evidence: `build/release-checks/testers-community-listing-posted.png` and
`build/release-checks/testers-community-quick-apps-live.png`. This completes
the Quick Apps listing. No Pack was joined, no 12-tester count or 14-day
continuous participation is claimed, and actual download/access by another
eligible tester remains to be observed. No reviewer credentials were shared.

### Boneclaw XI Pack joined — 19 October 2026

The owner explicitly confirmed willingness to test daily for 16 days and
authorized joining Boneclaw XI with 100 Moons for the existing app. The entry
screen displayed the correct saved app/package, 125 Moons available, and a
100-Moon stake. The owner selected the app and personally accepted all five
pledges; each was observed as Agreed. The pledges cover the configured Google
Group, free download, Android 10+ support, full participation and respectful
communication. The existing release has minimum SDK 24; this is a platform
compatibility check, not runtime testing on every Android model.

After the owner pressed Join the Pack, the result displayed You're In!,
14/16 participants and Waiting for 2 more wolves. The mission checks off
Joined the pack, with pre-install progress 0/13 and 13 available install
tasks. Home then displayed a balance of 25 Moons, confirming the 100-Moon
deduction from 125. No cash purchase or paid testing upgrade was made.

The Pack is in Gathering; its 16-day active period has not started. No end
date, completed installation/test task, or Google 12-tester/14-day eligibility
is claimed. The owner can pre-install the 13 available peer apps while waiting
for the final two participants. Keep watching the Pack for its actual install
deadline and later daily tasks. Agent phone touch input remained blocked;
the owner performed the guided UI actions, and the resulting states were
independently inspected.

Evidence: `build/release-checks/testers-community-pack-join-result.png` and
`build/release-checks/testers-community-after-pack-balance.png`.

### Email confirmation app links — 20 October 2026

Built and uploaded signed release **1.0.1 (2)** to the existing Closed testing
Alpha track `4697646455660049538`. Release name:
`1.0.1 (2) - Pengesahan e-mel`. Google accepted the new bundle and displayed
Ready to release without errors or warnings. The release retains minimum SDK
24, target SDK 36, three ABIs and the same supported-device counts.

The owner authorized uploading the update and it was saved for a full rollout
to this Closed testing track. One change was submitted through Publishing
overview. The resulting Console state is **Changes in review**, with quick
checks still running; the Console explains that Google review starts after
those checks complete successfully. The update is not yet available to testers.
The previously active 1.0.0 (1), tester Google Group, countries and existing
community/Pack membership were retained. No Production release was submitted.

AAB: `build/app/outputs/bundle/release/app-release.aab`.
SHA-256: `FF07AD6A02547629B3757E290BA8EC6F5694AD7D2AE0B62D359E3E431D306EF5`.
The prior 1.0.0 (1) artifact is preserved in generated release checks.

After email confirmation, verified HTTPS app links open Utama when the SDK
obtains a confirmed session, otherwise Log Masuk. A public Buka aplikasi
fallback handles browsers that do not open the verified link directly. The
app handles cold/warm links once, without router/log credential exposure,
and preserves password recovery routing. Missing PKCE verifiers on another
device fall back to login. See `docs/email-confirmation-redirect.md`.

Validation: 474 Flutter tests and 9 web-page tests passed; source analysis
reported no issues. Jarsigner confirmed the expected upload signature and
bundletool validated the packaged AAB. All six 64-bit native libraries have
16 KB-compatible ELF load-segment alignment (runtime testing on a 16 KB device
remains separate). The live assetlinks document returns HTTP 200 JSON and
Google Digital Asset Links returned linked true for the Play signing certificate.
No new-version real-phone link result is claimed: install the Play update and
check both cold-start and already-open app confirmation links when available.

Brevo SMTP was rotated to the owner-generated Standard v2 key. The old key
is Deactivated, v2 is Active, and a normal SDK recovery email request succeeded
after old-key deactivation. No SMTP secret is stored in the source tree.

Evidence: `build/release-checks/play-closed-1.0.1-2-submitted.png`,
`aab-1.0.1-2-signature.txt`, `aab-1.0.1-2-manifest.xml`,
`aab-1.0.1-2-validation.txt`, `aab-1.0.1-2-elf-alignment.json`,
`android-app-links-verification.json`, `email-confirmation-app-link-live.png`
and `smtp-v2-active-old-inactive.png` under the same generated directory.

## Remaining production gates

- Real-device startup, login/logout, recovery links, account switching and caches.
- Semester metadata changes, save/reopen and preserved history.
- Photo pick/cancel/replace/remove, upload failure/retry/quota recovery, consent,
  cross-period blocking/unblocking, reporting and moderator review/actions.
- Real Storage cleanup and full account deletion, including abandoned photos.
- Offline quiz drafts/submission/retry, Mistake Book and learning reset.
- Small screens, large text, supported Android versions and 16 KB runtime device.
- Hosted SMTP/redirects, backup/recovery, monitoring and quota alerts.
- Academic accuracy and rights to all questions, images and content.
- Play Console verification, listing assets, audience, rating, Data Safety,
  public legal URLs, reviewer login, daily moderation coverage and closed testing.

For a new personal Play account, check the current 12 testers/14 continuous days
requirement and apply for production access afterwards. It does not guarantee
automatic approval.

Sources: [Flutter signing](https://docs.flutter.dev/deployment/android),
[Google User Data](https://support.google.com/googleplay/android-developer/answer/10144311),
[deletion](https://support.google.com/googleplay/android-developer/answer/13327111),
[UGC](https://support.google.com/googleplay/android-developer/answer/9876937),
[testing](https://support.google.com/googleplay/android-developer/answer/14151465),
[Storage schema](https://supabase.com/docs/guides/storage/schema/design),
[Pages workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).

## Closed testing update approved — 20 October 2026

A fresh Play Console check shows Alpha Active, latest release 1.0.1 (2) -
Pengesahan e-mel, Available to selected testers, released on 20 Oct 22:15.
Publishing overview also reports the update was published. The automatic
checks/review wait described above has ended. No production rollout was made.

Phone confirmation-flow verification is pending: adb devices returned no
connected devices at this check. The owner was asked to connect/unlock the
phone, allow debugging and update via Play Store before testing. Do not
uninstall the existing app, clear its data, or sideload an upload-signed APK
over the Play-signed install. Evidence: build/release-checks/
play-closed-1.0.1-2-active.png.

### Guided phone confirmation checks completed — 20 October 2026

The owner completed the Play update to 1.0.1 (2); Android inspection confirms
the version, Play installer/signing certificate and verified HTTPS domain.
Actual signup in the app sent the confirmation email. The owner clicked it
and reported direct app opening and automatic login. Authenticated main
navigation was independently observed afterwards. After logout, the owner
used the public confirmation page Buka aplikasi button and reported Log Masuk,
confirming no-session fallback. No-session UI and separate cold/warm launches
were not independently captured. These are guided real-phone results, distinct
from the 474 Flutter and 9 web automated tests.

Evidence: build/release-checks/phone-auth-app-links-verification.json and
phone-email-confirmation-authenticated.png under the same directory.

## Guest learning update — 21 October 2026

Version **1.1.0 (3)** adds Cuba tanpa akaun with durable local learning and an
authenticated, idempotent transfer of completed quizzes into the chosen account.
See [guest-mode.md](guest-mode.md) for storage, account binding, scoring, privacy
and failure/retry behavior. Imported XP contributes to private lifetime progress;
weekly/monthly competitive XP is not increased by guest imports.

All 497 Flutter tests pass, including 23 new guest tests; analysis reports no
issues. Nine web tests pass. Transactional SQL tests and live Supabase SDK import
and retry checks pass. The migration is deployed and recorded, with private
receipts protected by RLS and anonymous RPC execution denied. Public privacy
policy 1.2 is deployed as Sites version 5 (commit
0491329e35d0f60e93f25768d24014ab29f75835).

The signed 57,561,440-byte AAB has SHA-256
`BBBECE44382E1560B6FBCC18BB8E6479F3271956997E393002E258B2262529E1`.
Bundletool validates it, the manifest reports versionCode 3/versionName 1.1.0,
the upload certificate is unchanged, and all six 64-bit native libraries pass
16 KB ELF segment alignment. Google Play accepted the bundle and displayed
Ready to release without warnings; supported-device counts did not decrease.

Physical-phone verification of the new guest flow is pending the Play update.
The prior v2 real-email callback checks are not evidence of v3 guest-device QA.
Do not uninstall or clear data when updating the Play-signed installation.

The Alpha update was saved at 100% of the existing closed track and sent for
review on 21 October 2026. Publishing overview displays **Changes in review**
for `1.1.0 (3) - Cuba tanpa akaun`, with automated quick checks still running.
Google review follows successful quick checks. The v3 update is not yet available
to testers; active v2, tester groups and countries are retained. No Production
submission was made. Evidence: `build/release-checks/play-closed-1.1.0-3-submitted.png`.

### Alpha 1.1.0 (3) approved — 21 October 2026

The current Console now shows Available to selected testers, released on
21 Oct 10:34. Android package inspection confirms versionName 1.1.0/code 3 and
the Play Store installer on the connected phone. Guest Home and its local-progress
banner were independently captured. Guided completed-quiz/registration transfer
testing is in progress; phone touches still require the owner because Android
denies automated INJECT_EVENTS. Evidence: `play-closed-1.1.0-3-active.png` and
`phone-guest-home.png` under `build/release-checks/`.

### Guided guest phone checks completed

The owner entered guest mode and completed Negara Berdaulat: 2/10 correct,
20%, 40 XP, eight mistakes. Stopping and relaunching the app restored the guest
and the same statistics. Signup/email confirmation followed by password login
transferred one quiz, its history and eight Mistake Book items. The phone and
server agree; a further logout/login retained one receipt and one attempt, with
40 lifetime XP and eight mistakes. No duplicate credit was observed.

The first email click was reported to open guest Home, and its cause is not
established. A later expired/invalid link correctly displayed Login. A second
fresh account confirmation then opened Ujian Pautan automatically; this account
had no guest quizzes and correctly started at zero XP. Both accounts were checked
on the server to confirm isolation. Automatic confirmation with progress import
was not observed as a single continuous run. No production fix is claimed.

Evidence and limitations are in `build/release-checks/phone-guest-flow-verification.json`.
Phone touches, signup, email clicks and password entry were owner-guided because
Android denies INJECT_EVENTS. Automatic review rejected opening the plain test
URL through ADB without giving a reason; the owner opened it in Chrome instead.

## Contextual account UI release — 1.1.1 (4), 21 October 2026

This update removes the global guest/signup banner. Registration/login appears
in Profile and at account-required features such as Ranking and Edit Profile.
Profile retains local learning access and a retry for pending transfers, including
when the account profile fails to load. See [guest-mode.md](guest-mode.md).

The UI change passed all 501 Flutter tests and clean analysis of lib/test/tools.
This includes small-screen/200% text layouts and journal-preserving transfer
retry. The version constants and packaged manifest are updated to 1.1.1/code 4.
No backend, storage or dependency changes are included in this UI release.

The signed AAB is 57,572,311 bytes, SHA-256
`77BF18D14B0CDB423F4E979CEF2FF047AB2E920A2FB7B798179C06CE89611E8C`.
Bundletool validation, upload signature/certificate, six 64-bit libraries with
16 KB ELF alignment, bundled catalog/project config, minSdk 24/targetSdk 36 and
confirmation/recovery links are verified. Evidence:
`build/release-checks/aab-1.1.1-4-verification.json`.

Play accepted the bundle and displayed Ready to release with no warnings or
reduced device support. The Alpha rollout is 100% of the existing closed track;
tester groups and countries are unchanged. The single Alpha change was sent for
review. Alpha now shows Available to selected testers, released 21 Oct 13:05.
Play-installed version 1.1.1 (4) passed owner-guided native UI smoke checks on
23090RA98G: guest Home/Profile/Ranking and Profile registration/login navigation.
Evidence: `build/release-checks/phone-contextual-ui-1.1.1-4.json`. Quiz/import
regression was not rerun on this version. No Production submission was made.
Approval evidence:
`build/release-checks/play-closed-1.1.1-4-approved.png`.

## Semester 2/3 offline content update — 1.2.0 (5), 26 October 2026

This release bundles the expanded guest catalogue: 13 topics and 340 questions,
comprising 140 Semester 1, 100 Semester 2 ABK media-identification and 100
Semester 3 questions. Signed-in users already read the new banks from Supabase.
The offline catalogue builder now reads structured JSON seed payloads as well
as legacy INSERT tuples. Existing journal schema, account binding, transfer
protocol and contextual registration UI are retained.

All 508 Flutter tests pass; analysis of lib/test/tools reports no issues. The
separate hosted bank checks cover scoring after shuffled choices, private
answer keys, idempotency and rollback of synthetic learning activity. The new
AAB's guest catalogue matches source, and all questions/topics from the prior
Play AAB retain their IDs, text, options and canonical answers.

The signed AAB is 57,603,114 bytes, SHA-256
`4D571797D93634C908D7C012EEDBE0B9B4207E775DB8A8D62A36852D92F4310E`.
Bundletool validation, expected upload certificate, manifest versionCode 5 /
versionName 1.2.0, minSdk 24 / targetSdk 36, project configuration, unchanged
permissions and confirmation/recovery intent filters all pass. All six 64-bit
native libraries pass 16 KB ELF segment alignment checks. This does not claim
testing on a physical 16 KB device.

Evidence: `build/release-checks/aab-1.2.0-5-verification.json`,
`1.2.0-5-tests.log`, `1.2.0-5-analyze.log`, `1.2.0-5-build.log` and
`release/google-play/ms-MY/release-notes-1.2.0.txt`.

Google Play accepted the AAB and displayed Ready to release without warnings.
All supported-device counts are unchanged. The single Alpha release change
was saved at 100% of the existing closed track and submitted for review.
Publishing overview now displays Changes in review for
`1.2.0 (5) - Soalan Semester 2 dan 3`; automated quick checks are running and
Google review follows successful completion. Tester groups and countries were
not edited. The update is not yet available to testers, and no new-version
phone test or Production submission is claimed. Submission evidence:
`build/release-checks/play-closed-1.2.0-5-submitted.png`.

### Play update installation conflict — 26 October 2026

Submission activity now records release 5 as Published. The connected phone's
update failure was traced to a different installed application: version 1.1.1
(4), debuggable, installed by `com.android.shell` on 26 October at 21:46.
Its APK is signed by Android Debug, SHA-256
`9D:9E:49:A1:95:D1:83:D5:A1:57:A7:28:D7:2E:B9:5A:89:76:3A:A2:B8:81:25:E2:74:56:01:B3:F5:94:53:26`.
The established Play signing certificate is
`CF:F6:4C:0D:5D:DB:1A:73:B3:E5:C8:47:F2:4A:E9:A6:70:A7:75:07:74:1F:9D:E5:63:F7:A0:D0:4C:AA:D7:58`.
Android requires matching update certificates; an upload key or debug key is
not a substitute for the Play signing key. Phone /data had 62 GB available.

Before removal, a local read-only learning backup was made, excluding all Auth
credentials. The current guest journal contained no completed quizzes or
sessions. One unexpired Semester 2 draft had one answer out of ten. The owner
explicitly authorized uninstalling the debug app and losing that local draft
and session. The guarded uninstall succeeded; Play now shows Install. Account
data on Supabase was not modified. The owner then installed/opened the app
through Google Play. Independent Android inspection confirms versionName 1.2.0,
versionCode 5, installer/initiator `com.android.vending`, no debuggable flag and
the expected Play certificate. The delivered APK contains the exact source
guest catalogue: 13 topics and 340 questions (140/100/100 for S1/S2/S3).
Guest Home was observed with 13 topics and zero completed quizzes. The install
failure is resolved; a full phone quiz/transfer regression has not been rerun.
Recovery evidence is in
`build/release-checks/phone-play-install-recovery/`.

For development on the same phone, use an emulator or a deliberately separate
debug application ID so running a local build does not replace the Play-signed
installation. The production package/signing key must remain stable. A
separate debug ID would also require checking its callback routing before use.
No production signing changes or replacement AAB were needed for this conflict.

Reference: [Android signing considerations](https://developer.android.com/studio/publish/app-signing#considerations).

## Personal Practice update — 1.3.0 (6), 27 October 2026

This update adds Latihan Peribadi from Buku Kesilapan, its Semester 2 ABK topic,
and ABK quiz results. Editorial rules analyze recorded mistake patterns across
seven concepts and select five questions from the existing 100-item ABK bank.
Drafts, shuffled answers and completed reviews persist per local owner. Guest
practice transfers to the same account on the same device through the existing
registration/import path. No generative AI provider is connected, and no new
questions are generated at runtime. Personal results are device-local and do not
award Ranking XP. See [guest-mode.md](guest-mode.md#personal-practice-prototype).

The full source validation passed 538 Flutter tests and clean analysis of lib,
test and tools. After the final multiline selection-button correction, all four
UI tests passed again, including rendered-label containment at 320 pixels and
200% text scale, and scoped analysis remained clean. Interrupted transfers,
failed local writes, owner changes, reset/deletion cleanup and shuffled scoring
are covered. No new physical-phone test is claimed before the Play update.

The signed AAB is 57,885,299 bytes with SHA-256
`BABB8A4656581BC671E2C856A3EDE1FDFFD7C64B9FE6C89AE5562CA9581A8C17`.
Bundletool validation and signature checks pass; the upload certificate matches
release 5. The manifest reports versionCode 6, versionName 1.3.0, minSdk 24 and
targetSdk 36. Permissions and authentication intent filters are unchanged. The
existing 13-topic/340-question catalogue matches release 5, and all 100 ABK skill
tags/seven concepts match source. All six native 64-bit libraries pass 16 KB ELF
load-segment alignment checks; this is not a physical 16 KB-device test.

Evidence: `build/release-checks/aab-1.3.0-6-verification.json`,
`1.3.0-6-build.log`, `personal-practice-verification.json` and
`release/google-play/ms-MY/release-notes-1.3.0.txt`.

Google Play accepted the bundle and displayed Ready to release without warnings.
Supported-device counts did not decrease. The release was saved at 100% of the
existing Closed testing - Alpha track; countries and tester settings were not
edited. Publishing overview now shows **Changes in review** for the single
`1.3.0 (6) - Latihan Peribadi` change. Automated quick checks are running; Google
review follows their successful completion. This records submission, not approval
or availability to testers. Release 5 remains the current delivered version.
No Production release was submitted, and the phone installation was not changed.

Submission evidence: `build/release-checks/play-closed-1.3.0-6-submitted.jpg`,
`play-closed-1.3.0-6-submitted.txt` and `release-1.3.0-6-status.json`.
Post-delivery phone checks are in `release/google-play/qa-1.3.0.md`.

### Alpha 1.3.0 (6) approved and guest phone checks — 27 October 2026

The Alpha track now shows **Available to selected testers**, released on
27 October at 14:07, with 1.3.0 (6) as its latest release. Evidence:
`build/release-checks/play-closed-1.3.0-6-approved.jpg` and the matching DOM snapshot.
The connected 23090RA98G phone already had versionName 1.3.0/versionCode 6,
installed and initiated by `com.android.vending`, with no debuggable flag.
No local APK, uninstall, clear-data operation or further update was needed.

Owner-authorized ADB taps now work. Native screenshots and UI hierarchy checks
verified entry from guest Home via Buku Kesilapan, an honest baseline suggestion
with no errors recorded, and one complete five-question set. One deliberately
incorrect answer produced the expected 4/5 score. All five editorial explanations
were displayed and matched the bundled question bank. Leaving after one answer,
force-stopping/relaunching, and resuming restored question 2, the saved first
answer and its option order. The completed 4/5 result was saved and reopened.
The next suggestion changed to Gabungan ukuran based on the single error, clearly
labelled as an initial suggestion from limited evidence. Normal quiz count and
XP stayed at zero; the ordinary Mistake Book stayed unchanged. The phone was
left on Latihan Peribadi with the test result retained and no unfinished draft.

These physical-phone checks cover the guest flow. A second focused five-question
set, a new registration/transfer run and a full signed-in regression were not
performed on this version; automated source tests cover those code paths. System
text settings were not changed. No generative AI integration is claimed.
Evidence and a bank-versus-UI verification script are in
`build/release-checks/phone-personal-practice-1.3.0-6/verification.json`.

### Testers Community instructions updated — 27 October 2026

The saved Pengajian AM STPM Objektif App Library entry now has six numbered
English instructions for version 1.3.0 (6). They cover the Play Store update,
Cuba tanpa akaun without registration, the Utama > Buku Kesilapan > Latihan
Peribadi path, five-question scoring/explanations, resume after reopening, other
learning/account checks and bug reports without requiring a public rating.
Include instructions remains enabled; app name, developer and Play URL are
retained. Save Changes returned to App Library, and opening Edit App twice
verified the complete persisted text against the prepared copy.

This changes the saved application instructions. Home search did not return
the owner's app for a public preview; Pack details did not expose a separate
instruction editor. Visibility of the revised text from another tester's account
was not verified. No Pack chat message or task was sent/created, no listing was
repurchased, and the observed Moons balance stayed at 100.

The canonical numbered copy, English/Malay guides, community submission copy
and public ZIP are synchronized under `release/google-play/closed-testing/`.
Evidence: `build/release-checks/phone-testers-community-1.3.0-6/verification.json`
and `final-saved-instructions.png`. No app code/backend change or new release
was made for this instruction update.

### Internal 1.4.2 (9) — 30 October 2026

Published to the existing single-tester Internal track at 02:45 Malaysia time,
release 4: Available to internal testers. Home now consumes later completed
weekly leaderboard refreshes and prevents an older request overwriting a newer
result. Monthly results are excluded; valid opt-out shows Sertai. The initial
network/API failure observed on build 8 is not diagnosed by this client fix.

All 562 Flutter tests passed and analysis reported no issues. The signed AAB
passed manifest, signing, catalog and native alignment checks, with no supported
device reduction in Play Console. Evidence and release status are in
`build/release-checks/release-1.4.2-9/`; device acceptance steps are in
`release/google-play/qa-1.4.2.md`. Phone update and build 9 acceptance remain
pending. No Closed testing promotion, new AI access or provider-key change.

Build 9 device acceptance subsequently passed: Play-installed 1.4.2 was verified,
weekly #2 stayed intact after viewing monthly #1, and Welljoel's learning and
three practice records remained. Ujian Pautan showed Sertai; after a deliberate
offline weekly refresh failure, retrying Ranking online recovered Home to
Sertai without refreshing Home. Wi-Fi and mobile data were restored. The initial
build 8 request failure's root cause is still unknown; stale recovery is fixed.
Closed testing remains unchanged; this is scoped ranking acceptance, not an
application-wide audit or a new AI-provider evaluation.

### Alpha 1.4.2 (9) submitted — 30 October 2026

After physical-phone ranking acceptance, the same Internal AAB was promoted to
the existing Closed testing - Alpha track as release 7 (100% of that track).
Google Play showed zero devices losing support. Cumulative release notes cover
offline ABK references, practice account isolation, Home ranking recovery and
AI remaining restricted to approved pilot accounts. No tester/country or backend
settings were changed. One change was submitted at 07:45 Malaysia time.

Publishing overview shows Changes in review with automated quick checks running;
review follows their successful completion. Approval and closed-tester delivery
are not yet verified. Managed publishing is off. No Production submission.
Evidence: build/release-checks/release-1.4.2-9/closed-release-status.json and
closed-submitted.png. Phone already has the identical Internal code 9 artifact.

### Alpha 1.4.2 (9) approved — 30 October 2026

Submission activity confirms submission 7 Published at 07:59 Malaysia time.
The Alpha track now shows Active, latest 1.4.2 (9), Available to selected testers
in the existing 178 countries/regions. Verified at approximately 08:25 local.
Evidence: build/release-checks/release-1.4.2-9/closed-approved.png and the updated
closed-release-status.json. No reinstall is required on the owner's phone,
which already has the same code 9 AAB delivered through Internal testing.

### Production access application submitted — 3 November 2026

The Dashboard marked all closed-test eligibility criteria complete and enabled
Apply for production. The three-part application was completed, reviewed by the
owner and explicitly authorized for submission. Apply was pressed once. The
Dashboard confirms: We have your application for production access; applied
today at 14:18 Malaysia time. Google is reviewing the form and will email the
account owner, usually within seven days or less, occasionally longer.

Recruitment was disclosed as Testers Community's free listing and Boneclaw XI
pack using earned credits, with difficulty Neither difficult nor easy. The
application distinguishes the verified 12+ continuous opt-ins for 14 days from
unverified community feature coverage/repeat use. Four all-time private Play
feedback entries were observed, all five-star with brief positive comments;
developer-led functional checks and fixes were described separately. First-year
installs were marked I don't know. Audience, app value, release fixes and scoped
test evidence were provided within the 300-character fields. The owner approved
these answers before submission.

Production access is not yet approved and no public Production release was
submitted. Evidence and exact submitted answers are under
build/release-checks/production-access-2026-11-03/ (draft.json, status.json,
google-play-feedback-evidence.json and submitted.png).
