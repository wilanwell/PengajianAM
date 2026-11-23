# Engineering decisions and critical thinking

Pengajian AM STPM Objektif combines revision workflows with concerns about result integrity, interrupted work, account ownership and content quality. This note explains the reasoning behind the design and links it to source files, regression tests and dated reviews.

The aim is to make decisions assessable: identify the failure mode, explain the response, examine its cost and state what the evidence supports.

## 1. Separate a saved answer from a trusted result

A phone can record a student's selected answer, but a client-supplied score or elapsed time is not a reliable authority for a shared result. Local state can be stale, modified or inconsistent with the server's session.

The signed-in quiz repository sends the session ID and selected option indices to the submission RPC. It deliberately omits the client-side elapsed-time and auto-submit values from that request. It also checks returned session metadata, including topic, mode, source and deadlines.

This keeps the server responsible for the quiz contract while the client manages interaction. The trade-off is that a server-backed result depends on a valid session and a successful request. Local persistence preserves work; it does not independently validate a server result.

Evidence: [quiz repository](../lib/features/quiz/data/repositories/supabase_quiz_repository.dart) and [server exam-deadline migration](../supabase/migrations/202607220001_server_exam_deadline.sql).

## 2. Treat recovery as an ordering and ownership problem

Saving a draft after each interaction introduces a subtle failure mode: an earlier write can finish after a later action. Deleting a draft while a save is pending can also recreate work the student intended to discard.

The persistence coordinator serializes queued saves, captures the owner and draft before queuing, and waits for pending saves before deleting. A failed queued write is reported without preventing later queued operations. During recovery, the saved draft is checked against the server session. A network or validation-request failure preserves the draft; incompatible session metadata causes it to be discarded.

These choices balance continuity with session correctness. Recovery still depends on local storage, and a retained draft is not a cross-device backup. A failed write also means the latest interaction may not have reached persistent storage.

Evidence: [persistence coordinator](../lib/features/quiz/presentation/coordinators/quiz_draft_persistence_coordinator.dart), [recovery coordinator](../lib/features/quiz/presentation/coordinators/quiz_draft_recovery_coordinator.dart), [owner-scoped draft storage](../lib/features/quiz/data/repositories/shared_preferences_quiz_draft_repository.dart) and [controlled asynchronous-write tests](../test/features/quiz/presentation/controllers/quiz_session_draft_queue_test.dart).

## 3. Preserve guest progress while protecting account boundaries

A transfer can succeed on the server even when the response never reaches the phone. Retrying that transfer must not award the same learning credit twice. Switching accounts during a request must also not move one person's reserved journal into another account.

The guest workflow binds the journal to its destination account and retains local progress until the intended account receives an acknowledgement. The import migration recalculates results from canonical questions and answer keys. Durable receipt IDs survive history deletion, allowing a retry to be recognized without awarding credit again.

Guest learning contributes to personal lifetime progress while receiving zero competitive XP. This preserves recognition of local practice without treating locally completed attempts as equivalent to competitive server sessions. It adds transfer and ownership logic that requires explicit failure-path tests.

Evidence: [guest workflow and dated verification](guest-mode.md#moving-progress-into-an-account), [guest import migration](../supabase/migrations/20261021003948_guest_learning_import.sql) and [transfer regression tests](../test/features/guest/guest_transfer_test.dart). The tests include a lost response after commit, account switching, missing acknowledgement and bounded retry-safe batches.

## 4. Examine whether questions require reasoning

A balanced distribution of A, B, C and D answers can conceal a predictable question pattern. The recorded Semester 3 review found that, in 19 of the original 20 statement-combination items, only one option contained both I and II. That offered a shortcut around evaluating the remaining statements.

The review therefore examined statement truth and competing combinations, as well as answer letters. It also checked syllabus alignment, units and whether options could be valid under an alternative interpretation. For ABK practice, a reference to an economic or education topic does not itself establish that the item assesses that syllabus topic; the student's actual task matters.

This reasoning also defines the learning scope. Selecting a graph type practises media selection, but does not establish that a student can construct a complete graph. Essay-outline practice does not establish the quality of a full essay. The review records revisions and remaining gaps instead of equating question count with coverage.

Evidence: [Semester 2 and 3 editorial review](../content/semakan-mpm-semester-2-dan-3.md), including the original findings and follow-up revisions. This is a project review; subject-teacher approval and measured learning outcomes are not established by it.

## 5. Evaluate AI assistance at the level of individual failures

Valid JSON and a higher aggregate acceptance score do not establish that every explanation is suitable for a learner. The internal evaluation notes record a reference template that confused counts with rates and a generated self-check that lost the relevant zero-baseline concept.

The regression gate requires complete case matching, retention of previously accepted cases and acceptance of every compared case. Its output keeps teacher approval pending and does not approve an app release. This prevents an improved total score from hiding a specific regression.

The separate app pilot narrows the model's task to selecting verbatim question fragments while retaining reference-based review. That reduces the amount of model-authored teaching content, but does not establish accuracy on arbitrary new questions. Ordinary builds omit pilot controls unless explicitly configured; the server separately authorizes requests.

Evidence: [regression-gate implementation](../tools/ai_evaluation/regression_gate.ts), [dated evaluation notes](../tools/ai_evaluation/README.txt) and [restricted pilot scope](../supabase/functions/practice-ai/README.txt).

## Reading the evidence

Source links show the implemented approach. Test links show the cases encoded in the repository. Dated verification notes record observations for particular builds and scenarios. Local reports under `build/release-checks/` are ignored artifacts and may not be available in a fresh clone.

These forms of evidence answer different questions. Repository tests do not establish current production deployment, cross-device behavior or educational effectiveness. This documentation update reviewed the cited source and existing records; it did not rerun application, device or live-backend tests.
