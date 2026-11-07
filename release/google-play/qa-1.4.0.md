# AI pilot 1.4.0 (7)

Build with the existing production signing configuration and explicit
`--build-name=1.4.0 --build-number=7`, `--dart-define-from-file=config/supabase.json`
and the approved single UUID as `PRACTICE_AI_PILOT_USER_IDS`.
This define is a UI gate, not authorization. The server independently checks
Supabase Auth.getUser, its allowlist, the catalog pair, and daily quotas.
Provider keys exist only in Supabase secrets.

Distribute to the existing one-person Internal testing list for device checks.
Do not sideload over the Play-signed installation or uninstall to resolve a
signature conflict. Closed testing promotion follows the authenticated test.

Device checks:

1. Update through Google Play and confirm version 1.4.0 (7).
2. Guest and non-pilot accounts: no AI panel; reference review remains usable.
3. Sign in to the approved pilot account without sharing passwords/tokens.
4. Open an eligible incorrect ABK answer in Latihan Peribadi, then its reference
   explanation. Only 20 evaluated question/wrong-answer pairs support the pilot.
5. Tap Bantu kenal pasti petunjuk. Confirm the disclosure names OpenAI. Cancel
   once and confirm no quota/provider call. Reopen and consent to one live call.
6. Verify two returned passages occur verbatim in the original question and
   the reference explanation remains visible. Record result, latency and quota
   delta without capturing auth tokens or personal history.
7. Disconnect internet: reference text still opens and a failed AI call falls
   back without blocking review. Restore internet afterwards.
8. Switch/logout: prior AI results must not appear for another account.

Key expiry displayed by OpenAI: 5 November 2026. Daily quota resets at UTC
midnight (08:00 Malaysia). Request caps are not a dollar spending limit.
Observed on 30 October 2026 (Malaysia), Play-installed 1.4.0 (7), 23090RA98G:

- Main pilot account signed in successfully. Completed Selang kelas umur,
  4/5 correct, with one deliberate wrong answer (s2-01-q013, Graf bar piramid
  komponen). Result survives leaving and reopening; no Ranking XP is awarded.
- OpenAI disclosure displayed. Cancel left server quota at zero.
- Two real authenticated requests returned two exact passages from q013;
  server per-user/project counters advanced from 0 to 1, then 2.
- The first attempted offline check still had mobile data connectivity and is
  counted as the second online request, not an offline pass.
- With BOTH Wi-Fi and mobile data confirmed off, reference text and self-check
  stayed visible. AI returned the unavailable fallback without blocking review.
  Both network settings were restored to their immediately preceding on state.
  Counters remained 2 for UTC 2026-10-29 (Malaysia early 30 October).
- Physical account-switch isolation is not yet checked; automated tests cover
  account changes and hiding the pilot panel for unauthorized accounts.
- Found a false loading warning: the main account has 76 Semester 1 mistakes
  and no ABK mistake-book topic. The topic-detail RPC rejects absent topics.
  Fixed locally by checking the overview before requesting ABK details.
  Empty/other-semester records now remain a valid baseline; actual overview or
  detail failures still show unavailable analysis. All 50 personal-practice
  tests and scoped static analysis pass. This fix is NOT in installed build 7.

Evidence: build/release-checks/practice-ai-pilot/phone-verification.json,
phone-ai-success.png, phone-ai-offline.png, device-followup-tests.log and
device-followup-analysis.log. A new version code/build and device check are
needed to ship and verify the warning fix before broader distribution.
