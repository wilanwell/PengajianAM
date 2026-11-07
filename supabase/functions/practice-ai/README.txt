Personal Practice AI evidence pilot

Status (2026-10-30 Asia/Kuala_Lumpur): deployed to lsgthdkglziuzitkmcyn,
enabled ONLY for the approved pilot account through the server allowlist.
PRACTICE_AI_PROVIDER=openai and PRACTICE_AI_ENABLED=true are saved.
The approved 7-day Restricted Chat Completions Request key was transferred
directly into PRACTICE_AI_OPENAI_KEY; never saved to source, APK or a local file.
OpenAI displays expiration 2026-11-05. No new payment or auto-reload was enabled.
Legacy JWT gateway verification is OFF, saved and verified after reload.
The handler still verifies every bearer token using Supabase Auth.getUser.
Live negative checks pass: missing/invalid bearer 401 sign_in, OPTIONS 200,
unsupported GET 405. Authenticated end-to-end and phone checks remain pending;
this configuration is not evidence of a successful live app/provider request.
Live OpenAI GPT-6 Luna evidence-selection evaluation completed on 2026-10-29:
60/60 selections and reference-based flows accepted, no detected regression
against the same Gemini evidence-selection baseline; 60 calls, no retries.
This was one run on previously used development fixtures, reviewed by the same
assistant. It does not validate free-form explanations or new-question generation.
Report: build/release-checks/openai-abk-evidence-v1/report.html
Estimated token charge: USD 0.0059673, not a billing invoice. The one-day test
credential was removed from its temporary local file and was not deployed.

This endpoint selects two verbatim question fragments using a real model call.
It does not generate factual explanations, questions, diagnoses or free chat.
The Flutter review keeps the offline reference explanation visible.
Only 20 question/wrong-answer pairs from the evaluated catalog are eligible.
The OpenAI run covers these 20 pairs plus 40 synthetic comparison scenarios.
It does not validate Groq model quality or future arbitrary question pairs.

Security and limits
- Verify bearer token through Supabase Auth.getUser, reject anonymous users.
- Require PRACTICE_AI_ENABLED=true and a non-empty PRACTICE_AI_USER_IDS allowlist.
- Read the canonical prompt and question on the server; reject client prompts,
  model names, foreign fields, stale versions and unsupported answer pairs.
- Reserve in Postgres before provider dispatch: 5 requests/user/day, 50/project/day,
  UTC, failures consume the reservation. This is a request cap, not a monthly
  dollar billing limit; configure a monthly budget before enabling paid use.
- No automatic retries, alternate-model fallback, tool use or free-form output.
- 12-second provider timeout, 1200 generated-token ceiling, 32 KiB response cap.
- No names, emails, profile photos, authentication tokens or learner histories
  go to the provider. The selected answer is included without user identity.
- Retain quota counters for up to 8 UTC dates; user deletion cascades user counters.
- Do not log raw provider errors or keys.

Activation prerequisites
1. OpenAI selected; initial usage budget USD 5 authorized, including the approved
   single-account 7-day pilot using remaining credit. Broader production access
   and long-lived credentials are not authorized by this pilot approval.
   OpenAI has specific under-18 API guidance. Do not assume Groq permits minors
   without clarifying its terms. Gemini is not wired into this app endpoint.
2. GPT-6 Luna completed the same 60 fixtures successfully. Preserve the checked
   prompt and reference catalog; reevaluate material changes. Continue to reject
   malformed selections and retain offline reference content on provider failure.
3. Migrations 20261029132022_practice_ai_daily_limits.sql and
   20261029154620_practice_ai_quota_auth_permissions.sql were applied to
   PengajianAM project lsgthdkglziuzitkmcyn through dashboard SQL Editor.
   The repair uses the user foreign key rather than granting service_role
   SELECT on auth.users. The remote service-role quota test passed and rolled
   back all counters (both tables empty afterwards).
   IMPORTANT: dashboard SQL execution did not reconcile CLI migration history.
   Inspect and reconcile the history before any future db push; do not blindly
   reapply the original migration over the repaired function.
   The currently connected MCP account listed HerbaSabah only: do not deploy there.
4. Configure server secrets securely (never Flutter, source control or chat):
   PRACTICE_AI_PROVIDER=openai OR groq
   PRACTICE_AI_OPENAI_KEY or PRACTICE_AI_GROQ_KEY
   PRACTICE_AI_USER_IDS=comma-separated approved pilot user UUIDs
   PRACTICE_AI_ENABLED=false initially; enable only after prerequisites pass.
   Model: gpt-6-luna for OpenAI; openai/gpt-oss-120b for Groq.
5. Deploy practice-ai with the checked-in verify_jwt=false config; the function
   validates Auth.getUser itself, matching the project's ES256 auth setup.
6. Run signed-in, signed-out, quota, provider-failure and phone checks, update
   published privacy disclosures before broad activation, then build the AAB.
7. Disable instantly by setting PRACTICE_AI_ENABLED=false. Offline review remains.

Deployment evidence and remaining checks
- Dashboard bundle: tools/bundle_practice_ai.py; output and source hashes under
  build/release-checks/practice-ai-pilot. Bundle typecheck and 10 handler tests pass.
- Isolated PostgreSQL test reproduces the original auth.users permission error,
  then verifies the repaired quota without broadening auth schema access.
- Remote verification: supabase/verification/practice_ai_pilot.sql.
- Enabled endpoint checks: OPTIONS 200, missing/invalid bearer POST 401 sign_in
  from the handler, GET 405 method. See enabled-auth-checks.json.
  These are not an authenticated end-to-end provider test.
- Authenticated phone/provider check passed on 30 October 2026; see
  release/google-play/qa-1.4.0.md for exact scope and remaining device checks.
  The Flutter UI now also requires PRACTICE_AI_PILOT_USER_IDS at build time;
  ordinary builds default to no pilot UI, and guests/non-pilot accounts see
  only offline reference review. This presentation gate does not replace
  independent server authorization. Consent names OpenAI explicitly.
  555 Flutter tests and scoped lib/test/tools analysis passed on 2026-10-30.
  The 1.4.0 (7) pilot bundle is available to one-person Internal testing,
  published 2026-10-30 at 01:20 Malaysia time. Play update and two real AI
  responses verified on 23090RA98G. Offline fallback and reference review pass.
  A separate empty-ABK false-warning fix is tested locally but not in build 7.

Reproducible checks from repository root
  deno run --allow-read --allow-write=assets/personal_practice,supabase/functions/practice-ai tools/build_practice_ai_catalog.ts
  deno test --allow-read supabase/functions/practice-ai/handler_test.ts
  deno check supabase/functions/practice-ai/index.ts
  deno lint supabase/functions/practice-ai tools/build_practice_ai_catalog.ts
  flutter test --no-pub test/features/personal_practice
  flutter analyze --no-pub lib/features/personal_practice test/features/personal_practice

Isolated SQL check: install @electric-sql/pglite@0.5.13 outside the app project,
set PGLITE_MODULE to its dist/index.js path, then run:
  node supabase/tests/practice_ai_limits_test.mjs
This tests PostgreSQL semantics, permissions, quota limits and deletion locally.
Queued reservations in PGlite are not a distributed load/concurrency test.

Sources checked 2026-10-29
https://developers.openai.com/api/docs/guides/safety-checks/under-18-api-guidance
https://developers.openai.com/api/docs/models/gpt-6-luna
https://console.groq.com/docs/legal/services-agreement
https://supabase.com/docs/reference/javascript/auth-getuser
