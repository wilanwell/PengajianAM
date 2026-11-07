# Guest learning — 1.1.0 (3)

The Log Masuk page offers **Cuba tanpa akaun**. No Supabase anonymous user or
email is created. The source catalog now contains 13 topics and 340 questions:
seven Semester 1 topics/140 questions, one Semester 2 ABK topic/100 questions,
and five Semester 3 topics/100 questions.
Play version 1.1.1 (4) bundles only Semester 1; the expanded catalogue is now
packaged in 1.2.0 (5), submitted to Closed testing Alpha on 26 October 2026 and
pending Google quick checks/review. Semester 2 and 3 canonical IDs, option order
and answer keys match the banks imported to Supabase on 26 October 2026.

## Local learning

Guest repositories provide quizzes, results, history, analytics, progress and
Mistake Book on the device. A serialized SharedPreferences journal persists
completed attempts across app restarts. Incomplete quiz drafts remain local.
Ranking, account profile editing and profile photos require a signed-in account.
Learning reset deletes guest progress. Clearing app data or uninstalling before
transfer can lose it; the guest account screen and privacy policy disclose this.

The catalogue builder reads both legacy INSERT tuples and structured `$bank$`
JSON migration payloads. Previously it read only legacy tuples and asserted
seven topics/140 questions, so the new Semester 3 database seed could never
enter the offline asset. The fix only expands the bundled content; the existing
guest journal key/schema and account transfer protocol are unchanged.

Verification on 26 October: 55 guest/topics tests pass. Checks cover the S2 ABK
topic and all five S3 topics with 10/20 questions in both modes, 360 scored
responses across 24 sessions, restart, the transfer journal, and retention of
a pre-upgrade S1 attempt and draft. Production-widget tests select Semester 2
and Semester 3 and start 20-question quizzes. The earlier preview
`build/release-checks/guest-semester3-topics-ui.png` is a Flutter test render,
not a phone capture. The follow-up 1.2.0 (5) release passed all 508 Flutter tests
and clean analysis; real-phone testing awaits Play approval and update.

## Moving progress into an account

Registration binds the journal to the returned account ID while email confirmation
is pending. Authenticated session preparation also handles password login,
confirmation callbacks and restored sessions. It seals the journal against late
writes and transfers completed quizzes in batches of 50. The destination ID is
checked on both the client and server. A journal reserved to another account is
never imported into the current account.

The import RPC recalculates marks and lifetime XP from canonical server questions
and answers. Clients cannot supply trusted scores or XP. Durable private receipts
make retries idempotent, including after history deletion. Errors keep the local
journal and expose a retry action without blocking account access. Successful
transfer acknowledges the journal; the transferred archive is retained until the
next guest session. Account deletion clears the archive owned by that account.

Guest XP contributes to private lifetime progress. Imported attempts receive zero
competitive XP, so they do not increase weekly/monthly leaderboard scores.
Deleted history remains hidden while lifetime credit and Mistake Book behavior
are preserved, matching the existing account history policy.

## Backend and verification

Migration `20261021003948_guest_learning_import.sql` is deployed and recorded on
project `lsgthdkglziuzitkmcyn`. Its receipt table has RLS and no direct access for
anonymous/authenticated roles. Only confirmed authenticated users can invoke the
import RPC for their own account.

- All **497 Flutter tests** passed, including 23 guest store/repository, transfer
  and production-page UI tests; Flutter analysis reports no issues.
- SQL tests cover canonical scoring, duplicates, owner mismatch, anonymous denial,
  cross-account protection, prior progress, mastery, review XP, hidden history and
  atomic rollback. Synthetic SQL users were rolled back.
- Live Supabase SDK tests imported a completed two-question quiz, verified score,
  lifetime XP, zero competitive XP and an idempotent retry. One reproducible test
  fixture remains in the dedicated confirmation-test account.
- Nine website tests passed. Privacy policy 1.2 is published as Sites version 5.
- The signed AAB passes bundletool validation; packaged version is 1.1.0/code 3,
  catalog/config are present and all six 64-bit native libraries meet 16 KB ELF
  segment alignment. The upload certificate matches the existing Play release.

Evidence is generated under `build/release-checks/`, including the Flutter logs,
`guest-import-live-http.json`, `guest-import-deployed.png` and
`aab-1.1.0-3-verification.json`. Test-engine screenshots are not physical-phone
captures. Guided physical-device checks on the Play-signed 1.1.0 (3) now verify
guest entry, completed quizzes and restart persistence. One 2/10 quiz retained
40 XP after restart. After signup, email confirmation and password login, its
history and eight Mistake Book items transferred successfully; logging out and
in again kept one import receipt, one attempt, 40 lifetime XP and eight mistakes.
The first confirmation click was reported to reopen guest mode. That account
required password login to import its learning; the cause was not established.
A subsequent screen showed the expired/invalid link login fallback. A second
fresh signup/confirmation test then opened the correct Ujian Pautan dashboard
automatically (owner clicked the email, dashboard independently captured). That
new journal had no quizzes and correctly began at zero XP. The first account
still held one import receipt, one quiz, 40 XP and eight mistakes. Thus import
and automatic fresh confirmation were verified separately, not as one continuous
automatic import run. No production code was changed during these phone tests.
Evidence: `phone-guest-flow-verification.json`, `phone-guest-import-history.png`,
`phone-guest-import-mistakes.png` and `guest-phone-transfer-server-verified.png`.
Fresh-link/isolation evidence: `phone-guest-fresh-confirmation-account.png` and
`guest-phone-accounts-isolated.png`. One additional production-router UI test
checks that cold confirmation without an account session overrides restored guest
Home; all three guest UI tests pass (`guest-ui-phone-followup.log`). These are
follow-up tests, separate from the 497-test pre-build suite.
Do not uninstall or clear existing data during testing.

## Data safety across versions

Guest learning itself remains local until the user chooses an account. Existing
Data safety required/optional answers are retained while older distributed
versions still require sign-in. Google's form covers all distributed versions:
collection must remain required if any distributed version requires it. Review
optional classifications after replacing the older sign-in-only builds on every
distributed track, including Internal testing.

Source: https://support.google.com/googleplay/android-developer/answer/10787469

## Contextual account UI — 1.1.1 (4), 21 October 2026

The application shell no longer inserts a guest-status/signup banner above
learning pages. Home, Topics, Quiz, history and analytics retain their normal
layout. Guest Profile replaces the synthetic identity/edit header with a compact
account card, while preserving the local progress and learning tools underneath.
Registration and existing-account login are available there. Ranking, Edit Profile
and community controls explain the account requirement at the point of use.

Cards use the existing navy, action blue, typography, spacing and radius tokens.
They scroll on small screens with large text. Guest Settings hides account
deletion, and the guest exit confirmation accurately states that local progress
remains available. Pending transfer failures appear in Profile with a disabled-
while-busy retry action, including when loading the account profile fails.
Storage, account binding, import RPC and scoring rules are unchanged.

Previews generated from production Flutter widgets are under
`build/release-checks/`: `guest-home-ui.png`, `guest-profile-contextual-ui.png`,
and `guest-ranking-gate-ui.png`. Capture mode explicitly supplies Android Roboto
for widget-test rendering; these are not physical-phone screenshots. This UI
change is packaged in signed AAB 1.1.1 (4). Alpha now shows Available to selected
testers (21 Oct 13:05). Play Store version 1.1.1 (4) is installed on the
23090RA98G phone. Owner-guided taps and independent screenshots/UI hierarchy
confirmed Home without the banner, the contextual Profile card with local
progress, both Profile registration/login actions and the Ranking account card.
These native UI smoke checks passed; quiz/import regression was not rerun on
version 4. Evidence: `build/release-checks/phone-contextual-ui-1.1.1-4.json`.

Validation: all **501 Flutter tests** pass; analysis of `lib`, `test` and `tools`
reports no issues. Coverage includes credential-free learning without a signup
banner, contextual registration/login navigation, restored guest sessions,
320-pixel layouts at 200% text scale, and transfer retry retaining the journal,
preventing duplicate taps and clearing after success even when Profile fails to
load. Logs: `guest-contextual-ui-full-suite.log` and
`guest-contextual-ui-analyze.log` under `build/release-checks/`.

## Personal Practice prototype

The Latihan Peribadi feature is entered from Buku Kesilapan, its ABK
topic page, or an ABK quiz result. It supports guests and signed-in users. It
uses the 100 bundled ABK questions and seven editorial skill groups: separate
series, additive parts, combined units, paired groups, age classes, signed
changes and pie compositions. Tags are in
`assets/personal_practice/abk_metadata.json`, generated by
`tools/build_personal_practice_metadata.py`. Original questions/keys remain in
the existing catalogue. The metadata generator does not rewrite deployed SQL.

Analysis matches saved question text, option texts and the canonical correct
answer. It does not compare indices across different shuffles. Archived,
mastered or changed snapshots do not create fresh error claims. More recent
personal responses can resolve older errors; older personal success cannot
erase a newer recorded mistake. Repeated answer-pair text is reported only
when observed on at least two distinct questions. Fewer than three distinct
error questions produce an explicitly initial suggestion. Missing network data
is shown separately from an empty mistake record; offline exercises remain
available. No psychological diagnosis or calibrated exam-readiness claim is made.

Each set has five unique approved-bank items, focused on the suggested or
selected skill. It includes at most two familiar error questions and prefers
other, less-seen questions. Empty evidence yields varied baseline practice.
Option permutations, answers and question position persist before navigation.
Submission uses the canonical key after option shuffling and is idempotent.
Completed sessions cannot be changed or discarded as drafts. Discarding a draft
requires a UI confirmation; prior completed results remain.

Practice sessions are stored under `personal_practice_v1_guest:<journal-id>` or
`personal_practice_v1_account:<user-id>` in SharedPreferences. One provider-owned
store serializes writes across owners. Scope is resolved from the current guest
journal or Auth session and checked again before committing; account switches
invalidate the providers. Failed preference writes reload the cache and do not
report success. These local results do not award XP, modify Ranking, replace
ordinary quiz history, or mark server Mistake Book entries as mastered.

Registration/password-login/confirmation use the existing guest binding and
transfer path. After server import succeeds, the personal journal is reserved
to that same account, copied to its local account scope, and archived before
acknowledging the guest transfer. Drafts move with completed records. Retry
deduplicates by session ID and preserves destination edits. A partial copy stays
reserved to its original account. This also works when the guest has no normal
quiz attempts. Learning reset and account deletion clear only the matching
owner's personal records and assigned archives. Deletion cleanup uses the account
captured before the request and does not sign out a different account opened
while the request completes. No backend schema or RPC changed.

Personal practice is explicitly device-local, including for signed-in accounts;
it does not currently sync to another phone. No generative AI provider, API key,
external AI processing or runtime question generation is connected. Connecting
AI later requires a backend-only integration, evaluation against editorial
reference cases, cost controls and appropriate privacy disclosure. The current
prototype uses rule-based analysis and existing questions without an API bill.

Flutter-rendered previews and verification logs are under
`build/release-checks/personal-practice-*`. These are not physical-phone captures.
The initial source checkpoint retained the phone's Play installation and the
active 1.2.0 (5) closed release. A signed AAB 1.3.0 (6) has since been built with
this feature for the existing Alpha track. No local build was installed on the
phone. See [release preparation](google-play-release.md) for submission status.

Validation on 27 October 2026: the full suite passed **538 Flutter tests** and
analysis of `lib`, `test` and `tools` found no issues. Coverage includes scoring
after shuffling, draft resume/discard, owner changes, interrupted transfer retries,
failed local writes and cleanup after reset/deletion. Visual QA also checks the
real rendered labels stay inside their selection buttons at 320 pixels and 200%
text scale. The four UI tests were rerun with preview capture after that layout
correction. Metadata regeneration is deterministic and the existing guest
catalogue matches the catalogue packaged in release 1.2.0 (5). Evidence is recorded
in `build/release-checks/personal-practice-verification.json`.

Release 1.3.0 (6) is now approved in Alpha. Physical-phone guest checks passed
for five-question scoring/review, cold-start draft resume, saved history,
evidence-based initial suggestions and unchanged ordinary XP/history. A fresh
registration/transfer run was not repeated on the phone. See the release log and
`build/release-checks/phone-personal-practice-1.3.0-6/verification.json` for scope.

## Internal AI explanation evaluation — 27 October 2026

The shipped guest/Personal Practice feature remains independent of generative
AI. A separate developer-only Groq evaluator is under `tools/ai_evaluation/`.
It prepares 20 synthetic wrong-answer cases across the seven editorial concepts,
uses the existing reference key/explanation and validates structured output.
There is no public endpoint, app button, production quota service or automatic
publication of model text. No live Supabase deployment or new AAB was made.

The owner completed Groq registration and Billing was verified as Free/Current
Plan ($0). The owner created the named evaluation key from the prepared form
with a seven-day expiry and authorized copying it into a temporary user-folder
file for ONE synthetic inference request, then deleting that file. The key was
not displayed, added to the repository or stored in evaluation reports. The
temporary credential file was removed after the run. No paid-plan upgrade or
additional inference request was made.

The one GPT-OSS-20B request returned structured text in 1120 ms using 821 input
and 199 completion tokens. Its reference answer remained correct, but assistant
review flagged an inferred learner motive and an imperative self-check. The
result is held for revision and subject-matter review. Prompt v2 strengthens
those instructions and rejects the observed phrase/non-question form. All 30
source tests, type checks and lint pass. The 20-case v2 preview is offline;
v2 has NOT been tested through a second live call. Structural validation does
not certify semantic accuracy or Malay teaching quality.

Instructions and commands are in `tools/ai_evaluation/README.txt`. Evidence:
`build/release-checks/groq-prototype/verification.json` and
`assistant-review.json`; the original live run is retained under
`build/ai-evaluation/2026-10-27T10-18-46-639Z-8267c2c1/`.

### Follow-up: live 20-case v2 evaluation — 27 October 2026

The owner subsequently authorized all 20 synthetic ABK scenarios on Groq Free.
The sequential GPT-OSS-20B run completed 20/20 requests with no retry, quota
failure or paid fallback. Billing still showed Free / Current Plan ($0) after
the run. It used 18,605 prompt and 5,254 completion tokens (23,859 total), with a
median response latency of 957 ms excluding the 25-second request intervals.
The temporary credential file was removed. Source hashes confirm the same v2
prompt/runner/reference/cases were used throughout. All 32 evaluator tests pass.

All 20 responses passed structural validation, but assistant review of every
explanation found only 6 acceptable for internal pilot review and 14 needing
revision. Six contain factual errors; further issues include misleading
comparisons, incomplete/circular teaching, unsupported detail and repetition.
The supplied, schema-fixed answer key makes answer matching unsuitable as an
independent accuracy metric. This is one sample per case, not a robustness study.

The integration decision is HOLD. The v2 baseline and raw outputs are retained;
teacher review remains pending. Curated media definitions and explicit
grouped-versus-stacked/cumulative comparisons are required before a new prompt
version is retested on regression and unseen cases. Separate assistant editorial
suggestions have been recorded; they are not successful model reruns and were
not inserted into the bank or learner app.

Evidence: `build/ai-evaluation/2026-10-27T10-33-43-188Z-13b46585/report.json`
and `build/release-checks/groq-abk-20-v2/assistant-review.json`, `report.html`
and Free-plan screenshots. The existing Personal Practice feature, Supabase
deployment and Closed testing release remain independent of this evaluation.

### Follow-up: grounded v3 comparison — 27 October 2026

The owner authorized a new 20-case Groq Free batch using the reviewed notes,
Past Year tasks and trial schemes. Prompt v3 receives whitelisted media
definitions and paraphrased examples, excluding full documents, local paths,
raw numeric schemes (including the quarantined Muar error) and real learner data.
The supplied case anchors and key, model GPT-OSS-20B, temperature, completion
allowance and output validator remain unchanged. Pacing increased to 40 seconds.
All 34 evaluator tests, type checks and lint pass.

All 20 requests completed without retries, quota failures or paid fallback.
Eighteen passed output validation; cases 09 and 20 were rejected for repeated
question marks. Assistant review found 12 acceptable and 8 needing revision,
compared with 6/14 in v2: eight improved, four retained acceptable status, six
still need revision and two regressed. Case 10 regressed on the definition of
component pyramids; case 20's explanation is sound but its format was rejected.
Other remaining issues include pyramid contrasts, the treatment of signed
values in compound bars, and ambiguous self-check wording.

The retained usage is 38,361 tokens for 18/20 responses only; usage for the two
rejected responses was not retained. It is not a complete batch consumption
figure. Median recorded provider latency is 848 ms, excluding request intervals.
Billing remained Free / Current Plan ($0), and the temporary key file was removed.
Frozen source hashes and the v2 baseline raw/review hashes were verified.

This is one unblinded assistant review per case, after using these same cases
to inform prompt development. It is regression evidence, not an independent
accuracy estimate. Teacher review, unseen cases and repeated runs remain
pending. The integration decision is still HOLD; the Android app, question bank,
Supabase and Closed testing release were not changed by this work.

Evidence: `build/release-checks/groq-abk-20-v3/report.html`, `comparison.json`,
`comparison.csv`, `review-notes.json`, `verification.json` and the raw run under
`build/ai-evaluation/2026-10-27T12-13-22-671Z-ee416a16/`.

### Follow-up: v4 regression and provider JSON handling — 27 October 2026

The v4 prompt retained the reviewed grounding, all case anchors, model,
generation controls and validator while expanding instructions. It did not
improve the overall assistant review: 11/20 acceptable and 9 needing revision,
versus 12/8 in v3. Four prior problem cases improved, but five previously
acceptable cases regressed. The full rejected trial is retained under
`build/release-checks/groq-abk-20-v4/`; no responses were edited into passes.

One initial dispatch failed with unavailable and no retained model text; its
precise HTTP status/cause was not captured. An authenticated GET models later
succeeded. The subsequent 20 cases were completed in two raw segments. Case 02
returned known HTTP 400 json_validate_failed and the original runner stopped.
The adapter now recognizes that bounded error code as rejected output, then
continues to the next case without retry. Unknown/malformed/oversized HTTP 400
errors remain unavailable. All 38 evaluator tests pass, including four tests
for these error forms. Successful output validation remains byte-for-byte
unchanged from v3, and the inference requests were not altered by this fix.

V4 has 16 structured responses and four unusable responses (three provider JSON
failures and one local output rejection). Its retained usage is 43,587 tokens
for 16/20 responses only, excluding unrecorded rejected/failed usage. Free was
verified before/after and temporary credential files were deleted. This task's
v4 phase made 21 inference dispatch attempts, including the initial failure.
The decision remains HOLD. A shorter v5 prompt focused on the editorial concept
is the next internal candidate; no app or backend deployment was performed.

### Follow-up: focused v5 evaluation — 27 October 2026

Prompt v5 keeps the same reviewed grounding/user payload, cases, model and
generation controls as v3. A shorter shared prompt and one concept-specific
focus live in `tools/ai_evaluation/prompt.ts`. The successful-response validator
is unchanged. All 38 tests, type checks, lint and formatting checks pass.

All 20 v5 cases were tested on Groq Free. Nineteen passed output validation;
case 14 returned provider HTTP 400 json_validate_failed and remained rejected.
Assistant review found 13/20 acceptable and 7 needing revision, compared with
12/20 in v3 and 11/20 in v4. Five original problem cases (07,08,09,10,18) improved;
11,13,20 still need revision. Previously acceptable cases 01,04,14,15 regressed.
The remaining issues are substantive: field-name leakage, incorrect compound
bar definitions, misleading signed-value contrasts and ambiguous/wrong pie counts.

Retained usage is 35,159 tokens for 19/20 responses only, with 967 ms median
provider latency excluding the 40-second intervals. The task made 41 inference
dispatch attempts across v4/v5 including the initial failed dispatch. No
automatic retry, paid fallback or model switch occurred. Free was checked
before/after; temporary credential files were removed. Original reports,
reviews, case anchors and frozen source/request hashes were verified.

The integration decision remains HOLD. This is assistant regression review on
reused cases, not teacher approval, independent accuracy or demonstrated
repeatability. Eight assistant editorial drafts for the original problem cases
are provided separately and excluded from model pass counts. No app, bank,
Supabase, account data or Closed testing release was changed.

Evidence: `build/release-checks/groq-abk-20-v5/report.html`, `comparison.json`,
`comparison.csv`, `review-notes.json`, `editorial-draft.json`, `verification.json`
and raw run `build/ai-evaluation/2026-10-27T13-32-38-287Z-722b2ea7/`.

### Follow-up: seven-case repair and strict regression gate — 27 October 2026

The v5 baseline (13 acceptable, seven needing revision) is frozen. GPT-OSS-120B
was intentionally evaluated on the verified Groq Free plan, with the default
CLI model left as 20B. V6 was stopped after six responses because of early
regressions; its raw record is preserved separately as deliberately aborted.
V7 then completed all 20 unchanged cases. The task made 26 inference dispatches,
without automatic retry, paid fallback, model substitution or old-response cache.

V7 sends the current question/options/anchors, clue and two reviewed definitions,
excluding unrelated source examples and routing/editorial metadata. A review
addendum corrects an earlier assistant note: question 03 itself contains
penumpang, so that word was not invented by the model. Historical reports,
reviews and keys were not rewritten. The source wording about journeys versus
passengers remains for teacher alignment, outside this comparison.

All 20 final responses passed the unchanged output validator. Assistant review
accepted 13/20 raw responses. A separate deterministic spelling-only layer,
with every change traced and the same validator reapplied, raises acceptance to
18/20. It corrects seven words across five responses and does not rewrite facts,
numbers, answers or the two remaining conceptual explanations. The 18/20 score
is explicitly postprocessing, not raw-model performance or independent accuracy.

All seven original failures improve after spelling correction, but cases 09
and 12 regress from v5: histogram class adjacency is described as stacking, and
the compound-line explanation misstates the significance of crossing zero.
Only 11/13 old passes remain after spelling, so the no-regression gate fails.
The gate checks completeness and rejected outputs as well as total pass count;
even an all-pass evaluation would not automatically approve teacher review or
an app release. Current decision: HOLD, no AI integration or AAB deployment.

44 evaluator/regression tests and six spelling tests pass, along with type,
lint and formatting checks. The final batch records 24,901 tokens for all 20
responses and a 1,482.5 ms median provider latency excluding pacing. V5 usage
is partial and the six aborted calls are separate. Free was checked before/after
and temporary credential files were removed. All source/request/baseline hashes
were verified. The existing Personal Practice and guest features remain intact.

Evidence: `build/release-checks/groq-abk-20-v7/report.html`, `comparison.json`,
`regression-gate.json`, raw and pipeline review files, spelling-change traces,
`review-addendum.json`, `verification.json` and raw run
`build/ai-evaluation/2026-10-27T14-14-16-841Z-85be8464/`.

### V8: separate reference explanations and AI context

The next Groq Free/120B batch completed all twenty scenarios without retry.
The raw model still passes assistant review for 13/20; spelling correction
raises that to 19/20, leaving a false claim in case 19. Neither result passes
the strict no-regression requirement. Prompt changes alone are insufficient.

A separate developer prototype now renders both factual explanation fields
from reviewed definitions and curated media contrasts for every supported
comparison. AI supplies contextual cues and a self-check; all field provenance
and spelling edits are recorded. Unsupported pairs fail closed and abstention
remains withheld. Replaying the same twenty responses gives 20/20 acceptable
final explanations, retaining all thirteen original passes and all eighteen
v7 pipeline passes. This is a reference+AI flow result, not model accuracy.

All 56 technical tests pass: 44 evaluator/regression, seven spelling and five
reference-renderer tests. Hash verification preserves prior source/results;
Free-plan checks and temporary-key removal are recorded. There were 46 API
dispatches across the six stopped v6 requests and two full twenty-case runs;
the offline renderer adds no API requests.

The renderer and spelling extension were developed using these same cases.
Independent teacher review, unseen scenarios and repeated runs are still
pending. No AI integration, app, guest transfer, question-bank, Supabase or
release change was deployed. Evidence is under
`build/release-checks/groq-abk-20-v8/`, especially `report.html`,
`reference-results.json`, `regression-gate.json` and `verification.json`.

### Prospective follow-up: 28 October 2026

Twenty original synthetic cases and twenty fresh regression generations were
tested through Groq Free/120B. Questions, keys, criteria, requests and execution
source were frozen before inference. The v8 prompt, reference renderer v1 and
spelling v3 stayed unchanged, with no retries. All forty requests returned
HTTP 200. This internal set uses known comparison families; its author and
reviewer are the same assistant, and teacher approval remains pending.

The final flow accepts 19/20 new and 19/20 old cases. The reference template
misstates library counts as rates in `abk-unseen-03`; AI supplies an irrelevant
X/Y-axis self-check in `abk-eval-12`, replacing the earlier relevant zero-baseline
question. The strict no-regression gate fails. The old 20/20 development result
is preserved and is not evidence that new generations remain correct.

All 59 technical tests pass, separately from the failed content gate. Complete
usage is 50,007 tokens; Free checks, source/baseline hashes and temporary-key
removal were verified. No app, guest data/transfer, bank, Supabase or release
change was deployed. Evidence and unimplemented repair actions are under
`build/release-checks/groq-abk-prospective-v1/`. App integration remains on HOLD.

### Gemini comparison setup: 28 October 2026

Google AI Studio access and an existing Free project were verified. With owner
confirmation, a dedicated replacement auth key was prepared after the first
key was exposed in tool output and revoked before inference. No replacement
key value was printed or stored in app/source artifacts. Its temporary local
file was removed when the test process stopped.

The twenty original cases were prepared with the same prompt/input, reference
renderer, spelling rules and quality criteria as the latest Groq regression
subset. The first Gemini 3.8 Flash call returned HTTP 429; no explanation was
received and the run stopped without retry. There is no Gemini quality score.
All 76 technical tests pass, including seventeen new adapter tests. No billing,
guest behavior, app integration or release change was made. Evidence is under
`build/release-checks/gemini-abk-comparison-v1/`.

### Gemini Flash-Lite follow-up: 28 October 2026

The owner explicitly approved twenty additional requests on Free Gemini 3.5
Flash-Lite after the blocked 3.8 attempt. All twenty original cases received
HTTP 200 with the same frozen editorial prompt/input, schema, validator,
reference renderer and rubric. Assistant review accepts 18/20 raw and 19/20
final explanations, versus 7/20 and 19/20 for matching Groq cases. Case 20 is
rejected for a self-check with a question plus an instruction. The no-regression
gate fails; a higher raw score does not approve integration.

All 80 technical tests pass. Free checks, source/baseline hashes and temporary
secret removal are recorded under `build/release-checks/gemini-abk-flash-lite-v1/`.
Only the original cases were evaluated on Gemini; the twenty prospective cases,
known count/rate template repair, repeatability and teacher review are pending.
No guest behavior, app, backend, billing or release change was deployed.
