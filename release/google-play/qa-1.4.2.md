# Internal testing 1.4.2 (9)

Observed on build 8: Ujian Pautan's Home weekly-ranking summary remained in
failure even after the full weekly leaderboard loaded successfully and showed
the account had not opted in. The initial request failure's cause is not
established. The reproducible client bug is that Home did not consume a later
successful weekly refresh, so its retry guidance left the old error visible.

Home now listens to completed weekly leaderboard results. A valid opt-out
result clears a prior rank and shows the existing Sertai state. Real failures
remain failures and preserve learning data. Monthly results do not replace
Home's weekly rank. A newer weekly completion wins over an older in-flight
dashboard request. Session invalidation clears the retained ranking state.

Regression evidence: home-ranking-recovery/before.log reproduces two failures
with the old implementation (stale failure and stale response overwrite).
home-ranking-recovery/after.log has 107 passing targeted tests. An additional
test covers clearing the old rank on opt-out followed by a real refresh failure.
Full release checks are under build/release-checks/release-1.4.2-9/.

Full Flutter suite: 562 passed. `flutter analyze --no-pub lib test tools`:
no issues. The signed AAB passed bundletool validation, signature/certificate
comparison, manifest/auth-link/permission checks, unchanged bundled question
catalog checks and 16 KB alignment checks for its 64-bit native libraries.

Published to Internal testing on 30 October 2026 at 02:45 Malaysia time:
release 4, status Available to internal testers. No device support reduction.
Artifact SHA-256: 8F85CFD811154CE9D3897B41A553D466EBF21069EB13A040433C23C37F6C435F.
Phone was still Play-installed 1.4.1 (8) at publication; build 9 device checks
remain pending. Closed testing has not been promoted.

Update: build 9 physical-phone acceptance is now complete for the ranking fix.
Ujian Pautan initially showed Sertai with zero quizzes/XP. With Wi-Fi and mobile
data disabled, a forced weekly leaderboard refresh failed and Home correctly
showed the ranking failure without losing its learning summary. Both network
settings were restored to their original enabled state. Retrying only on the
Ranking page succeeded; returning Home showed Sertai without refreshing Home.
The account was not joined to the leaderboard. Evidence XML and screenshots are
under release-1.4.2-9, with final results in phone-verification.json. The app is
left on Ujian Pautan's Home. This verifies failure recovery, not the unknown
cause of the initial build 8 request failure. Closed testing remains unchanged.

No schema, provider-key, AI allowlist or question-bank change. The original
pilot and budget limits remain in effect. Build uses production signing and
the existing single-account PRACTICE_AI_PILOT_USER_IDS define.

Device acceptance after Google Play update:

Phone results: Play installer and versionCode 9/versionName 1.4.2
verified. Welljoel has weekly rank #2 and monthly rank #1. Returning Home after
viewing monthly correctly retains weekly #2. The original 22 quizzes, 1330 XP,
76 mistakes and three practice records (4/5, 2/5, 4/5) remain. No AI request was
made. Non-participating-account and failure-recovery checks subsequently passed
as recorded above.

1. Verify Play-installed 1.4.2 (9), preserving app data.
2. For a non-participating account, successful weekly load shows Sertai in Home.
3. If Home has a ranking failure, open Ranking and refresh successfully; return
   to Home and verify that failure has cleared without a full dashboard reload.
4. Monthly leaderboard navigation must not replace the weekly Home rank.
5. Preserve pilot practice records and the previously verified account gating.

Do not claim real-device verification or resolution of the initial network/API
failure until observed. Closed testing promotion follows device acceptance.

## Closed testing submission

Following completed device acceptance, the same code 9 AAB was promoted from
Internal testing to Closed testing - Alpha, release 7, on 30 October 2026 at
07:45 Malaysia time. The review screen showed no device support reduction and
a 100% rollout within the existing Alpha audience. One change only was sent.
Publishing overview shows Changes in review, with quick checks still running;
Google review follows successful checks. This is submission, not approval or
verified availability to closed testers. Managed publishing remains off.
Testers, countries, backend and AI pilot access were not changed. The cumulative
notes from closed 1.3.0 are in ms-MY/release-notes-1.4.2-closed.txt. Evidence is
release-1.4.2-9/closed-submitted.png and closed-release-status.json.

## Closed testing approval

Verified on 30 October 2026: submission 7 is Published at 07:59 Malaysia time.
The Alpha track is Active, latest release 1.4.2 (9), Available to selected
testers across the existing 178 countries/regions. Evidence: closed-approved.png
and updated closed-release-status.json. The owner's already-tested Internal
installation is the identical versionCode 9 artifact; no reinstall is required.
