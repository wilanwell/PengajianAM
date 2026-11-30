# AI explanation evaluation (developer tool)

This records the internal evaluation of AI-generated ABK explanations. The
tool is **not connected to the Android app** and publishes no generated
content. Reports under `build/release-checks/` are local outputs and are not committed.

The separate internal [Groq explanation evaluator](../tools/ai_evaluation/README.txt)
now includes 20 new synthetic prospective scenarios and 20 freshly generated
regression cases. With the v8 prompt, reference renderer and spelling rules
frozen before inference, Groq Free/120B returns all 40 responses. Manual
review accepts 19/20 final explanations in each suite. One reference contrast
incorrectly describes counts as rates; an old signed-line case regresses when
AI supplies an irrelevant self-check. The no-regression gate fails: HOLD for
app integration. All 59 technical tests pass, separately from content quality.

The earlier 20/20 reference+AI development result remains preserved in
`build/release-checks/groq-abk-20-v8/report.html`. It was not raw-model accuracy
or independent validation. The prospective report is
`build/release-checks/groq-abk-prospective-v1/report.html`, with all 40 raw/final
responses, preregistered criteria, prior self-checks and per-case findings.
The same reviewer authored/reviewed the new cases; teacher approval and broader
repeated/new-case validation remain pending. This developer tool is not
connected to the Android app and does not publish generated content.

The first Gemini 3.8 Flash request returned HTTP 429 and stopped without retry;
its frozen source/result remain under `build/release-checks/gemini-abk-comparison-v1/`.
The developer then approved a separate Free Gemini 3.5 Flash-Lite batch.
All twenty original cases received HTTP 200. Review accepts 18/20 raw
and 19/20 final reference+AI explanations, versus 7/20 and 19/20 for the matching
Groq cases. Case 20 was rejected for a self-check containing a question plus an
instruction; the no-regression gate fails. All 80 technical tests pass. The
report is `build/release-checks/gemini-abk-flash-lite-v1/report.html`.

Only the original development cases were compared; Gemini has not yet been
evaluated on the twenty new scenarios, and the known count/rate reference
template error remains unfixed. Billing and app integration remain disabled.
API keys are supplied only at run time and are never committed.
