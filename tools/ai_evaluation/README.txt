ABK explanation evaluation - Groq Free pilot

Scope
This is a server-side/developer-only evaluation tool, not a public endpoint or a
Flutter feature. It reads 20 synthetic incorrect-answer cases from the existing
Semester 2 bank. All seven editorial concepts are represented. No learner
profile, email, session, photo or real learning record is sent to Groq.
The existing app and Closed testing release remain independent of this tool.

From the repository root
  deno task --config tools/ai_evaluation/deno.json check
  deno task --config tools/ai_evaluation/deno.json test
  deno task --config tools/ai_evaluation/deno.json preview --limit=20

Preview has no network or environment access and makes zero API calls.

Live evaluation
Check in Groq Billing that Free is the Current Plan. Do not upgrade for this
pilot. The CLI cannot verify your billing plan through the inference API;
--confirm-free-plan records your acknowledgement, not a technical billing cap.
Keep GROQ_API_KEY in the server/developer environment only, never in Flutter,
source control, chat, screenshots, command-line arguments or evaluation output.
For a hidden-input PowerShell prompt, use:
  ./tools/ai_evaluation/run-live.ps1 -ConfirmFreePlan

If the environment is already provided securely:
  deno task --config tools/ai_evaluation/deno.json live --confirm-free-plan

The default is ONE request to openai/gpt-oss-20b. A run can explicitly select
--limit=1 through --limit=20 and --case=abk-eval-01 through abk-eval-20. Use
--model=120b only for an intentional comparison. No other provider/model can be
silently substituted. The current run is sequential, pauses 40 seconds between calls,
and stops on provider, timeout or rate-limit failure. Invalid final output is
recorded as rejected and the run continues to the next case without retrying it.
This includes known HTTP 400 json_validate_failed errors returned by Groq;
only a bounded error code is interpreted, with no raw failed generation retained.
Account rate limits still apply; there is no automatic retry or paid-plan upgrade. Failed calls consume
the local run allowance. This allowance is per invocation, not a durable
production quota service. Do not expose this tool as a public server.

Output
build/ai-evaluation/<timestamp-and-id>/report.json
build/ai-evaluation/<timestamp-and-id>/review.csv

The report includes the reference answer, final structured explanation, timing
and token counts. A rejected response may include bounded, redacted final fields
under rejectedCandidate for internal review only; these are never usable learner
explanations. Unknown fields and hidden reasoning are not retained. API keys and
raw provider errors are excluded.
Rows marked structured_output passed structural/anchor checks only. They are
NOT a claim of accurate pedagogy, good Malay or teacher approval. The CSV review
fields intentionally remain blank until a subject-matter reviewer scores them.

Review every output for:
- agreement with the supplied reference and decisive clue;
- a useful explanation of the specific selected wrong option;
- appropriate handling of alternative graph types and missing passage data;
- clear, respectful Malay without invented facts or student diagnoses;
- a short, relevant self-check.

No model output is published into the question bank or app automatically.
The first authorized live run on 27 October used ONE case with prompt v1:
821 input + 199 output tokens, 1120 ms, reference answer retained. Assistant
review flagged an inferred learner motive and an imperative self-check. Prompt
v2 asks for media-specific evidence without guessed motives; the output guard
requires a single question-form self-check and rejects the observed motive phrase.
It does not establish semantic correctness or detect every imperative phrasing.

The subsequent authorized v2 run on 27 October completed ALL 20 synthetic cases
across seven concepts on Groq Free using openai/gpt-oss-20b, with no retries or
paid fallback. All 20 passed the structural guard. It used 18,605 input + 5,254
completion tokens (23,859 total); median response latency was 957 ms, excluding
the 25-second pacing intervals. The temporary credential file was removed.

Assistant content review found 6 acceptable outputs and 14 needing revision,
including 6 with factual errors. Other issues include misleading contrasts,
incomplete/circular explanations, unsupported detail and repeated field labels.
This is a HOLD for learner-facing integration, not a quality pass. The answer
key was supplied and schema-fixed, so matching the answer is not independent
question-answering accuracy. One sample per case does not establish robustness.
Subject-matter teacher approval remains pending. The 32 source tests pass;
structural tests are not a claim of pedagogical quality.

Immutable live outputs:
  build/ai-evaluation/2026-10-27T10-33-43-188Z-13b46585/report.json
Per-case assistant review, original responses and separate editorial suggestions:
  build/release-checks/groq-abk-20-v2/report.html
  build/release-checks/groq-abk-20-v2/assistant-review.json
The suggested teaching text is a separate assistant draft, not a successful
model rerun or approved bank update. These artifacts are ignored local build
outputs and should be retained separately if shared for teacher review.
V2 raw output and review remain unchanged. Its source checkpoint is retained in
build/release-checks/groq-abk-20-v3/baseline-v2-source/. The current candidate is
v8 with the prospective follow-up described below; independent teacher and repeatability checks
remain necessary before learner-facing use.

Live integration needs a separate design for durable quotas, caching, access
control, privacy/disclosure, account boundaries, editorial fallback and a pilot
rollout. Those production features are not implemented by this evaluation CLI.

Telegram source review - 27 October 2026
The owner requested a review of STPM SOCIAL SCIENCES > Pengajian AM > SEM 2 >
GRAF. Related local materials were inventoried (21 PDFs, 190 pages, two DOCX);
the review focuses on relevant definitions, diagrams, tables and techniques,
not a claim that all pages or linked answer videos have been validated.
The editorial draft is reference_materials/abk-grounding-draft.json. It includes
16 media definitions, source/page references, seven regression groups covering
all 20 cases and explicit exclusions for misleading universal keyword rules.
An accessible report and file hashes are under
build/release-checks/telegram-abk-source-review/. At this source-review stage,
the draft had not been loaded into makeRequest or sent to Groq. Its preparation
metadata records that historical state. V3 now uses a whitelist of paraphrased
fields for internal evaluation only, as described below. No app deployment exists.
Teacher review is pending for naming overlap, age-class treatment and pyramid
orientation. Practice sheets with video-answer links still require verified
labels and overlap checks before use as an independent evaluation set.

The follow-up Past Year/trials review is in
reference_materials/abk-exam-evidence-draft.json. It records 20 Section B tasks
from 2013-2022 papers with MPM report references, and 16 tasks from eight selected
2022 trial sets found under Johor/Kedah/Kelantan/Pahang. This is a scoped review,
not a claim to have checked every paper in the bot or every numerical value.
Evidence is under build/release-checks/abk-past-year-trials-review/.
The Muar trial's first-quarter 2019-2020 change is printed as +25.49%; visual
inspection and recalculation establish -25.49%. That printed numerical answer
is quarantined; the original PDF remains unchanged. An item with a total row
may still accept independent compound series (Palong Timur), so a total row
must not be promoted to a universal stacked/component-graph rule.
The source-review activity made zero additional inference calls. Its preparation
metadata is retained as a historical source-review record. V3 below uses selected
reviewed definitions/examples; there are no changes to the app, bank or backend.

Prompt v3
groq.ts now uses abk-explanation-v3. grounding.ts imports the reviewed note and
exam records but sends only the selected/reference media definitions, source
IDs and paraphrased examples relevant to the concept. Complete papers, local
paths, raw numeric schemes, the quarantined Muar answer and real learner data
are not sent. Neither source-review JSON is being treated as a live answer key.
V3 asks for actual grouped/stacked/cumulative differences, appropriate treatment
of overlapping media families, concise Malay and no repeated field labels.
The same 20 cases, model, temperature, reasoning effort, completion allowance,
schema and output validator are retained. Request pacing is 40 seconds because
the grounding adds input tokens. All 34 source tests pass. Passing these tests
does not establish semantic or teaching quality.

The authorized 20-case Groq Free v3 batch completed with one attempt per case,
no retries, quota/provider failures or paid fallback. Eighteen responses passed
the unchanged output validator; cases 09 and 20 were rejected because self_check
ended with two question marks. Their bounded candidates are internal evidence,
not successful responses. The temporary credential file was removed and Billing
still showed Free / Current Plan ($0).
Assistant review found 12 acceptable and 8 needing revision, versus 6/14 in v2.
Eight cases improved, four retained acceptable status, six still need revision
and two regressed (10: factual error; 20: output format). Remaining issues include
pyramid distinctions, signed values in grouped bars and self-check precision.
The decision remains HOLD for learner-facing integration. These are judgments
on one sample per case, not independent answer-selection accuracy or teacher
approval. The fixed answer enum does not establish independent classification.
Provider usage was retained for 18/20 responses only: 34,504 input and 3,857
completion tokens (38,361 recorded total). Rejected responses consumed additional
unrecorded tokens; do not treat this partial sum as the complete batch cost.
Median recorded provider latency was 848 ms, excluding the 40-second intervals.
Comparison, per-case review and frozen evidence are under
build/release-checks/groq-abk-20-v3/ (report.html, comparison.json/.csv,
review-notes.json, source-manifest.json, verification.json). Raw output is in
build/ai-evaluation/2026-10-27T12-13-22-671Z-ee416a16/. V2 raw output/review and
all case anchors were verified unchanged. No app/backend deployment was made.

Prompts v4 and v5 - follow-up on 27 October 2026
The longer v4 prompt did not improve overall quality: assistant review found
11/20 acceptable and 9 needing revision. All original outputs and failures are
retained under build/release-checks/groq-abk-20-v4/. During that phase, the adapter
was corrected to recognize known HTTP 400 json_validate_failed as rejected
output instead of stopping as unavailable. Bounded parsing excludes raw failed
generation and no retry occurs. Four meaningful tests were added for known,
unknown, malformed and oversized HTTP 400 responses; all 38 tests pass.

V5 uses prompt.ts with a shorter shared instruction and one focus per editorial
concept. User payloads, reviewed grounding, case anchors, model, temperature,
reasoning, token allowance, schema and successful-output validator match v3.
The v5 batch tested all 20 cases in one run with no automatic retry or fallback.
Nineteen passed structural validation; case 14 was rejected by the provider
with HTTP 400 json_validate_failed. Assistant review found 13 acceptable and
7 needing revision, compared with v3's 12/8. Five original problem cases
(07,08,09,10,18) improved; 11,13,20 still need revision. Cases 01,04,14,15 regressed.
The remaining issues include a technical field name in learner text, incorrect
bar definitions, misleading signed-value contrasts and wrong/ambiguous pie counts.

V5 retained 31,137 input + 4,022 completion tokens (35,159 total) for 19/20
responses only; rejected usage is unrecorded. Median recorded latency was
967 ms, excluding the 40-second intervals. V4 retained usage for 16/20 and v3
for 18/20; do not present these partial sums as complete cost/speed comparisons.
This follow-up task made 41 inference dispatch attempts: one initial failed
dispatch with no retained model text, 20 v4 cases across two segments, and
20 v5 cases. No failed/rejected output was silently removed from denominators.
Free was verified before/after both rounds and temporary key files were removed.

The decision is HOLD. These are unblinded assistant regression judgments on
reused cases, not teacher approval or independent answer-selection accuracy.
No app, bank, Supabase or Closed testing deployment was made.
build/release-checks/groq-abk-20-v5/report.html compares original v3/v4/v5 text
for every case, with comparison.json/.csv and verification.json. It also includes
eight separately labelled assistant editorial drafts for teacher review; those
are not model outputs, approved schemes or counted passes. The raw v5 run is
build/ai-evaluation/2026-10-27T13-32-38-287Z-722b2ea7/.
Before another integration attempt, establish teacher-approved wording for
critical definitions/contrasts, evaluate unseen/repeated cases, and compare a
bounded alternative model or a design that renders verified facts directly.
Prompt wording alone has not established reliable learner-facing explanations.

V6/v7 follow-up: seven remaining cases and strict no-regression gate
The owner requested repairs to the seven v5 failures while preserving all
thirteen prior passes. V5 source, raw report, review and comparison are frozen
under build/release-checks/groq-abk-20-v7/baseline-manifest.json and
baseline-v5-source/. An intentional model comparison uses --model=120b on the
verified Free plan. Default CLI launches still select 20B; no model is silently
substituted or used as paid fallback.

V6 was stopped after six responses because early regressions included leaked
technical field names. Its original report stays status running because the
process was deliberately terminated; aborted-evaluation.json records why and
seals its raw hash. The wrapper removed the temporary key. These six attempts
are not excluded from the task's 26-dispatch audit and are not a completed
twenty-case result. A review addendum corrects earlier assistant criticism:
case 03 explicitly includes penumpang in the actual question; that word was
not an invented measure. Historical baseline reviews are retained unchanged.

V7 projects only the complete current question, options, selected/reference
answer, task clue and the two reviewed media definitions into the provider
request. Unrelated source examples, numerical schemes, routing metadata and
editorial comments are excluded. The age definition is paraphrased to remove
internal test wording. All question text/options/keys are unchanged. Model,
prompt and input projection changed jointly; improvements cannot be attributed
to prompt wording alone. Temperature, reasoning, completion allowance, schema,
successful-output validator and 40-second intervals are unchanged.

The final v7/120B run completed 20/20 calls with HTTP 200, no retry or fallback.
Assistant review found 13 raw acceptable responses and 7 needing revision.
A separately versioned language_cleanup.ts corrects spelling only, without
rewriting facts, numbers, labels, answers, negation or metadata. Whole-word
menindakan/ditindakan become menindankan/ditindankan; menindang is corrected
only directly before pecahan. PRPM DBP supplies the target term. The original
raw report stays unchanged, and every one of the seven word edits is recorded.
The same output validator is applied before and after correction.

After these seven edits across five cases, 18/20 are acceptable. All seven
original v5 failures improve in that postprocessed phase; raw-model repair is
5/7. Cases 09 and 12 still regress from v5. The histogram wording menumpuk bar
can confuse class adjacency with stacked components, and the compound-line
argument incorrectly treats crossing zero as a structural mismatch. The
spelling layer does not attempt to fix these semantic issues. It is not a
raw-model 18/20 score and not a replacement for teacher review.

regression_gate.ts requires every case to pass and every baseline pass to be
retained. It blocks improved aggregate scores that hide a regression, missing
or duplicated cases, and rejected output labelled acceptable. It is an internal
evaluation gate, not a Play Console deployment control. Even an all-pass result
does not mark teacher review or app release approved. The current gate is HOLD:
8/13 old passes survive in raw output, 11/13 after spelling. Nothing is deployed.

44 evaluator/regression/input-isolation tests and six spelling tests pass:
  deno task --config tools/ai_evaluation/deno.json check
  deno task --config tools/ai_evaluation/deno.json test
  deno check tools/ai_evaluation/language_cleanup.ts tools/ai_evaluation/language_cleanup_test.ts
  deno test tools/ai_evaluation/language_cleanup_test.ts
The spelling tests cover immutability, answer anchors, case preservation,
token/context boundaries, unchanged factual claims and rejection when expansion
would breach the existing output length limit. All nine source files lint/format.

Complete final-batch usage: 18,259 input + 6,642 completion = 24,901 tokens,
median provider response 1,482.5 ms excluding pacing. The aborted six-call run
is separate. V5 usage covers only 19/20, so its partial total is not a complete
cost comparison. Free was checked before/after; both temporary key files were
removed. No learner data, app, bank, Supabase or release change was made.

Evidence is under build/release-checks/groq-abk-20-v7/: report.html,
comparison.json/.csv, review-notes.json (raw), pipeline-review-notes.json,
pipeline-results.json, regression-gate.json, review-addendum.json and
verification.json. All are local ignored build artifacts. Raw final run:
build/ai-evaluation/2026-10-27T14-14-16-841Z-85be8464/.
This is unblinded assistant review of reused development cases, not an
independent holdout, teacher approval or guarantee of future AI accuracy.

V8 follow-up: reference facts with AI context, evaluated separately
The next complete batch tested all 20 cases on GPT-OSS-120B with the account
still on Free. V8 changes the focused histogram/zero-crossing instructions in
cases 09, 10, 12 and 18 relative to v7. The current question, options, anchors,
two input definitions, model, temperature, schema and validator stay unchanged
relative to v7. CLI defaults still select 20B; 120B was selected explicitly.
All twenty calls returned HTTP 200 with structured output, without retry.

Raw assistant review accepts 13/20, with seven needing revision. Spelling-only
v3 produces 19/20, but case 19 still makes a false claim about component bars;
the raw model and spelling-only candidates therefore fail no-regression gates.
The raw report is immutable. V2 spelling code was frozen before inference;
v3 adds two double-k spelling variants after observing the batch, so this is
post-hoc development validation, not independent evidence of robustness.

A separate reference_anchored.ts prototype renders why_selected/why_correct
from the reviewed media definitions and curated structural comparison rules.
It applies this design consistently to all twenty cases, not only failures.
Rules use supported concept/media pairs, not case IDs or cached old responses.
AI supplies key_cues and self_check, with the spelling layer applied separately.
Unreviewed pairs fail closed; mismatched anchors remain rejected, and model
abstention stays withheld. This renderer is not wired into the app or live CLI.

Offline replay of the same twenty final provider responses through that flow
passes internal review for 20/20. All thirteen v5 passes and all eighteen v7
pipeline passes remain acceptable, with no regression in the final flow.
The forty rendered explanation fields are reference text, not AI-authored
facts. This result must not be reported as raw-model 20/20 accuracy. The
renderer was designed on these reused development cases; independent teacher,
unseen-case and repeated-run review remain pending before integration.

Technical verification passes 44 evaluator/regression tests, seven spelling
tests and five reference-renderer tests (56 total), plus formatting/type/lint
checks. To run all tests from the repository root, use this single command:
  deno test --config tools/ai_evaluation/deno.json --allow-read=content/semester2/question-bank.json,assets/personal_practice/abk_metadata.json,tools/ai_evaluation/cases.json tools/ai_evaluation/evaluation_test.ts tools/ai_evaluation/language_cleanup_test.ts tools/ai_evaluation/reference_anchored_test.ts
The existing deno task test runs the original 44 tests only.

The task audit includes 46 inference dispatches: six stopped v6 requests,
twenty v7 requests and twenty v8 requests. Offline rendering makes no API
requests. Free plan was checked before/after, and temporary key files removed.
No learner data, question bank, Flutter, Supabase, AAB or testing-track change
was made by these evaluation rounds.

Final evidence: build/release-checks/groq-abk-20-v8/report.html,
comparison.json/.csv, review-notes.json (raw), pipeline-review-notes.json
(spelling only), reference-review-notes.json, pipeline-results.json,
reference-results.json, regression-gate.json and verification.json.
source-manifest.json/evaluated-source freeze the pre-inference request code;
pipeline-manifest.json separately hashes post-inference rendering code.
Raw final run: build/ai-evaluation/2026-10-27T14-41-41-912Z-8b54b42d/.
The earlier failed candidates and their original source/results are retained.

Prospective follow-up - 28 October 2026
The owner authorized new scenarios and checking that existing passes do not
regress. holdout_oct2026.json contains twenty original synthetic instructions
covering all seven reviewed concepts. All are absent from the existing bank
and old evaluation set by normalized-text comparison. This is an internal
prospective set using familiar comparison families, not a teacher-authored,
blinded or training-data-independent holdout. The author knows the renderer.

Before inference, questions/options, selected/reference answers, task clues,
per-case mustPreserve/mustNotClaim criteria, requests and complete execution
source were frozen with hashes. The unchanged v8 prompt, reference renderer
v1 and spelling v3 were tested with GPT-OSS-120B on verified Groq Free.
Twenty new cases and twenty fresh old-case responses were interleaved. Each
suite uses the unchanged adapter's twenty-request cap; exactly forty requests
were dispatched, with forty-second pacing, no retries or fallback. No prompt,
reference, renderer, spelling, rubric, question or key changed during the run.

The final reference+AI flow passes assistant content review for 19/20 new and
19/20 regression cases. HOLD: the all-pass/no-regression requirement fails.
- abk-unseen-03: the reference contrast falsely calls library counts rates
  with separate denominators. The raw model response was correct; the fixed
  reference template introduced this error.
- abk-eval-12: fresh AI self_check asks vaguely about X/Y axes instead of
  signed values relative to zero. The earlier accepted self-check explicitly
  asked about the zero baseline. Correct rendered facts do not protect this
  remaining model-authored field.

Raw-model diagnostic review accepts 12/20 new and 7/20 old responses. These
are different measures from final-flow scores; neither is independent model
classification accuracy. Answer keys, curated clues and two media definitions
are supplied. The review rubric is not sent. All forty raw generations remain
unchanged; earlier reports and the v8 development result are preserved.

All 59 source tests pass (the existing 56 plus three prospective-loader/input
tests), along with type/lint/format checks. These tests establish technical
behavior, not teaching quality. Run all tests from the repository root with:
  deno test --config tools/ai_evaluation/deno.json --allow-read=content/semester2/question-bank.json,assets/personal_practice/abk_metadata.json,tools/ai_evaluation/cases.json,tools/ai_evaluation/holdout_oct2026.json tools/ai_evaluation/evaluation_test.ts tools/ai_evaluation/language_cleanup_test.ts tools/ai_evaluation/reference_anchored_test.ts tools/ai_evaluation/prospective_test.ts

All forty provider calls returned HTTP 200; complete usage is 36,847 input +
13,160 completion = 50,007 tokens. Median provider latency is 1,232 ms excluding
pacing. Free was verified before/after, and the temporary key file removed.
The existing one-request/20B CLI defaults remain unchanged. No app, bank,
Supabase, AAB or testing-track update was made.

Evidence: build/release-checks/groq-abk-prospective-v1/report.html,
comparison.json/.csv, raw-report.json, flow-report.json, review-notes.json,
preregistration.json, request-snapshot.json, frozen-source/, verification.json
and follow-up-actions.json. The action plan is not an implemented repair.
Fix context applicability and self-check relevance before a separately labeled
development retest, then evaluate genuinely new cases and obtain subject-teacher
review. Do not relabel this now-exposed set as an unseen holdout after tuning.

Gemini Free comparison setup - 28 October 2026
The owner requested Google AI Studio registration/access and a free comparison
using the same ABK scenarios, without app integration. Their existing Google
account and Default Gemini Project were already accessible. The project was
verified as Free tier; no new legal agreement or billing activation was done.

A dedicated API auth key was created after explicit confirmation. The first
key was exposed by a prefix-specific UI redaction error and revoked before any
inference. A replacement v2 key was created with fresh user confirmation. Its
value was read from the visible key field directly into a temporary file outside
the project, without printing it. The temporary file was removed by the wrapper
when the process stopped. The replacement key remains available in AI Studio;
no key is compiled into Flutter or saved in source/evaluation output.

gemini.ts is a separate developer-only adapter; original Groq CLI defaults are
unchanged. It uses Google's documented Interactions REST API with a fixed host,
Gemini 3.8 Flash, header authentication, low thinking, no thought summaries,
1200 output-token allowance, store=false and no tools. It projects the same
system instructions, current-question JSON and output schema as the latest
Groq regression subset. The existing local validator, reference renderer and
spelling rules are unchanged. Gemini 3.8 ignores custom temperature, so that
parameter is omitted; identical sampling/compute is not claimed. Tokenizers
and provider token budgets also differ.

The dashboard displayed 5 RPM, 250K input TPM and 20 RPD for this model, so the
prepared batch contains all twenty original cases, not the twenty new cases.
Requests and source were frozen before dispatch. The first request returned
HTTP 429 and the runner stopped immediately, with no retry or model switch.
No answer, teaching explanation or model quality comparison is available.
Do not report this as 0/20 quality or twenty completed tests. The dashboard's
displayed limits do not identify the quota that rejected this request.

All 76 technical tests pass: the prior 59 and seventeen Gemini adapter tests.
Tests cover exact input mapping, credential handling for current auth formats,
fixed endpoint, request caps, errors, timeouts, bounds, anchor validation and
withholding. They are not evidence of a live successful Gemini integration.
The stopped raw result and source are sealed in abort-record.json and
frozen-source/. First-run evidence: build/release-checks/gemini-abk-comparison-v1/
including report.html, comparison.json, verification.json, request-snapshot.json,
preregistration.json, raw-report.json and flow-report.json. Old Groq results
remain unchanged. No real learner data, bank, Supabase, app or release was changed.

Gemini 3.5 Flash-Lite follow-up - 28 October 2026
After the 3.8 rate-limit stop, the owner explicitly approved up to twenty
additional requests on Gemini 3.5 Flash-Lite in the same Free project. This is
a separate model experiment, not an automatic fallback/retry. The dashboard
showed 15 RPM, 250K input TPM and 500 RPD. Twenty requests were paced fifteen
seconds apart (four RPM or less before response time), all returned HTTP 200.

The generic Gemini adapter now has an explicit two-model allowlist. The default
remains 3.8 Flash; the new runner pins 3.5 Flash-Lite, temperature 0.2 and low
thinking. The version is abk-gemini-comparison-v2. Safe quota diagnostics retain
only bounded quota identifiers/limits and never raw provider messages/keys.
The stopped v1 source remains frozen and its abort seal unchanged; the model
and diagnostic additions were made after that stop and before the new batch.

All twenty original questions, selected/reference answers, clues, definitions,
system/user text, schema, output validator, reference renderer, spelling and
review criteria were frozen before dispatch and matched to the latest Groq
regression subset. Provider/tokenizer/internal compute differences remain;
identical reasoning or model sampling behavior is not claimed.

Assistant review accepts 18/20 raw and 19/20 final Flash-Lite explanations.
Matching Groq counts are 7/20 raw and 19/20 final. Case 07 raw overstates that
pyramid compound bars cannot show sector components; the reference rendering
uses the correct distinction (separate bars versus parts building a total).
Case 20 is rejected by the unchanged validator because self_check contains
a question followed by an instruction and ends as a statement. It is never
rendered as learner content, cut at the question mark, or silently retried.

The latest Groq flow's nineteen passes retain eighteen, with case 20 regressing;
the older v8 all-pass flow retains nineteen of twenty. Therefore HOLD. Case 12,
which regressed on Groq, has a relevant signed-values self-check on this run.
Higher aggregate raw scores do not override the no-regression requirement.

All 80 technical tests pass (59 prior + 21 Gemini), and type/lint/format checks
pass. Complete source/requests and prior report hashes are checked. Partial
Gemini usage is 13,124 input + 4,449 output = 17,573 reported tokens across the
nineteen validated responses only, with zero reported thought tokens. The
rejected response's usage/latency is not retained by the adapter. Median
latency of those nineteen responses is 1,544 ms excluding pacing; do not treat
partial native-token totals as a full cost/speed comparison. Free was verified
before/after, the temporary secret removed, and no app/bank/release was changed.

Evidence: build/release-checks/gemini-abk-flash-lite-v1/report.html,
comparison.json/.csv, raw-report.json, flow-report.json, review-notes.json,
preregistration.json, request-snapshot.json, frozen-source/, regression-gate.json
and verification.json. The twenty new prospective cases were NOT evaluated on
Gemini. The known reference-template defect on abk-unseen-03 remains unfixed.
This is one sample per known development case and unblinded assistant review;
subject-teacher, new-case and repeatability checks remain pending. No app
integration is approved by these results. Total Gemini attempts are 21: one
blocked 3.8 request plus twenty approved additional Flash-Lite requests.

Run all eighty technical tests from the repository root with:
  deno test --config tools/ai_evaluation/deno.json --allow-read=content/semester2/question-bank.json,assets/personal_practice/abk_metadata.json,tools/ai_evaluation/cases.json,tools/ai_evaluation/holdout_oct2026.json tools/ai_evaluation/evaluation_test.ts tools/ai_evaluation/language_cleanup_test.ts tools/ai_evaluation/reference_anchored_test.ts tools/ai_evaluation/prospective_test.ts tools/ai_evaluation/gemini_test.ts

Official Gemini documentation checked 28 October 2026:
https://ai.google.dev/gemini-api/docs/api-key
https://ai.google.dev/gemini-api/docs/pricing
https://ai.google.dev/gemini-api/docs/rate-limits
https://ai.google.dev/gemini-api/docs/text-generation
https://ai.google.dev/gemini-api/docs/structured-output
https://ai.google.dev/api/interactions-api

References checked 27 October 2026
https://console.groq.com/docs/structured-outputs
https://console.groq.com/docs/model/openai/gpt-oss-20b
https://console.groq.com/docs/rate-limits
https://console.groq.com/docs/billing-faqs
https://prpm.dbp.gov.my/cari1?keyword=menindankan
