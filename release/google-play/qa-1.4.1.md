# Internal testing 1.4.1 (8)

Fixes a false unavailable-analysis warning in Latihan Peribadi when an account
has no ABK mistake-book entries. The topic detail endpoint only returns topics
with tracked mistakes. The client now reads the overview first and skips the
ABK detail request when that topic is absent. Real network/detail errors still
show unavailable analysis; locally saved practice remains usable.

Regression coverage includes empty records, other-semester-only records,
tracked ABK evidence and detail failures. Existing ownership, offline,
persistence, AI-consent and account-switch tests are retained.

Build uses production signing, config/supabase.json and the existing single
pilot UUID via PRACTICE_AI_PILOT_USER_IDS. The server remains the authorization
boundary; no API key is bundled. No database migration or provider change.

Release checks and publication evidence: build/release-checks/release-1.4.1-8/.

Pre-publication validation, 30 October 2026: all 558 Flutter tests passed;
analysis of lib/test/tools reported no issues. Release build succeeded.
Bundletool validation, signature and upload-certificate match, SDK 24/36,
unchanged auth links and permissions, 340-question catalog, reference/AI assets
and all six 64-bit native libraries' 16 KB alignment passed.
Artifact: build/release-checks/app-release-1.4.1-8.aab, 58,011,420 bytes.
SHA-256: E8B6771A955D27B6B10DF3D8D66BE873DAFB3F8BF906A5765EBACB3020059D27.

Device acceptance after updating through Google Play:

1. Confirm installed version 1.4.1 (8), preserving the existing installation.
2. Main pilot account: Latihan Peribadi loads without the false warning; the
   saved Selang kelas umur 4/5 result remains present.
3. Log out, enter guest mode and verify prior-account AI output and private
   practice history are not shown. Guest reference review remains available.
4. Sign into a non-pilot account to verify AI controls remain hidden, then
   return to the pilot account and verify its saved record is preserved.

The real provider and offline fallback were verified on 1.4.0 (7); repeat a
paid call only if a new failure or change justifies consuming the daily quota.
Physical account-switch checks require user sign-in without sharing passwords.
Do not claim these device checks passed until observed on build 8.

Observed follow-up on build 8: Google Play installation verified; main pilot
account retains 22 quizzes, 1330 XP, 76 mistake-book entries and three local
practice results. Latihan Peribadi has no false warning, and the 30 October
Selang kelas umur 4/5 result reopens successfully. After logout and entering
guest mode, the guest has zero mistake-book entries and no pilot practice
records. No new provider call was made. Waiting for user sign-in to a non-pilot
account to verify AI controls there, then return to pilot and recheck persistence.
Evidence: release-1.4.1-8/phone-verification.json and phone screenshots.

Non-pilot signed-in follow-up: Ujian Pautan had no pilot practice records.
Completed a separate age-class practice (4/5), deliberately choosing Graf bar
piramid komponen for s2-01-q041, which is a verified pilot-catalog pair. Its
expanded reference and self-check render, followed directly by the next answer;
no AI panel/button/quotes are shown. No provider request was initiated. User is
now asked to sign back into the pilot account for final persistence isolation.

Separate observation: Ujian Pautan's Home weekly-ranking summary reports
unavailable, while the full leaderboard opens and displays the account as not
participating, with 0 weekly XP. Cause and any fix remain unverified; this is
not counted as a complete application-wide pass or a verified network outage.

Final pilot return: Welljoel again shows 22 quizzes, 1330 XP and 76 mistakes.
All three original practice records remain, with no extra non-pilot record.
The original age session retains its q013 wrong answer; q041 remains correct,
unlike the separate Ujian Pautan session. Pilot AI controls reappear on q013
without restoring another account's output or initiating a provider request.
All scoped build-8 warning-fix and account-isolation device checks are complete.
The separate Home-ranking observation remains open; no Closed promotion made.
