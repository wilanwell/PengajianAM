// deno-lint-ignore-file require-await
import {
  evidenceChoices,
  renderEvidenceSelection,
  validateEvidenceSelection,
} from "./evidence_selection.ts";
import {
  GEMINI_ENDPOINT,
  GeminiEvaluator,
  makeGeminiEvidenceRequest,
} from "./gemini.ts";
import { loadCases } from "./reference.ts";
import { EvaluationFailure } from "./groq.ts";
const cases = await loadCases(),
  c = cases[0],
  key = "synthetic-evaluation-key-not-real";
const selected = { status: "selected", cue_ids: ["q1", "q2"] };
function assert(v: unknown): asserts v {
  if (!v) throw new Error("Assertion failed");
}
async function fails(
  work: () => unknown | Promise<unknown>,
  kind = "invalid_output",
) {
  try {
    await work();
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === kind);
    return;
  }
  throw new Error("Expected bounded failure");
}
function response(value: unknown = selected) {
  return Response.json({
    status: "completed",
    model: "gemini-3.5-flash-lite",
    steps: [
      { type: "thought", summary: [{ type: "text", text: "not retained" }] },
      {
        type: "model_output",
        content: [{ type: "text", text: JSON.stringify(value) }],
      },
    ],
  });
}
function adapter(fetcher: typeof fetch, max = 1, timeout = 1000) {
  return new GeminiEvaluator(
    key,
    max,
    fetcher,
    timeout,
    undefined,
    "gemini-3.5-flash-lite",
    undefined,
    "reviewed_self_check",
    "evidence_selection_v1",
  );
}
Deno.test("evidence request schema exposes only status and source IDs, no generated rationale fields", () => {
  const req = makeGeminiEvidenceRequest(c), input = JSON.parse(req.input);
  assert(
    JSON.stringify(req.response_format.schema.required) ===
      JSON.stringify(["status", "cue_ids"]),
  );
  assert(Object.keys(req.response_format.schema.properties).length === 2);
  assert(
    !("caseId" in input) && !("reviewFocus" in input) &&
      !("mustNotClaim" in input),
  );
  assert(
    input.question === c.questionText &&
      input.correct_answer === c.correctAnswer,
  );
  assert(req.store === false && req.stream === false && !("tools" in req));
});
Deno.test("all original cases render facts from the reference and exact quotes from selected IDs", () => {
  for (const item of cases) {
    const choices = evidenceChoices(item),
      native = {
        status: "selected",
        cue_ids: choices.slice(0, 2).map((x) => x.id),
      };
    const before = JSON.stringify(native),
      r = renderEvidenceSelection(native, item);
    assert(
      r.explanation.status === "explained" &&
        r.explanation.correct_answer === item.correctAnswer,
    );
    assert(r.nativeSelection === native && JSON.stringify(native) === before);
    assert(
      JSON.stringify(r.explanation.key_cues) ===
        JSON.stringify(choices.slice(0, 2).map((x) => x.quote)),
    );
    assert(r.provenance.free_generated_explanation === false);
  }
});
Deno.test("changing selected evidence cannot alter factual explanation or self check", () => {
  const choices = evidenceChoices(c), a = renderEvidenceSelection(selected, c);
  const b = renderEvidenceSelection({
    status: "selected",
    cue_ids: choices.slice(-2).map((x) => x.id),
  }, c);
  for (
    const field of [
      "why_selected",
      "why_correct",
      "self_check",
      "correct_answer",
      "selected_answer",
    ] as const
  ) assert(a.explanation[field] === b.explanation[field]);
});
Deno.test("unknown, repeated, missing, excessive or non-string evidence IDs are rejected", async () => {
  for (
    const ids of [["q1", "q99"], ["q1", "q1"], ["q1"], [], ["q1", "q2", "q3"], [
      1,
      "q2",
    ], "q1,q2"]
  ) {
    await fails(() =>
      validateEvidenceSelection({ status: "selected", cue_ids: ids }, c)
    );
  }
});
Deno.test("free text, legacy explanations, answer changes and additional fields cannot enter the pipeline", async () => {
  for (
    const v of [
      { ...selected, why_correct: "invented" },
      { ...selected, correct_answer: "Other" },
      { status: "explained", cue_ids: ["q1", "q2"] },
      { key_cues: ["text"], status: "selected" },
      null,
      [],
    ]
  ) await fails(() => renderEvidenceSelection(v, c));
});
Deno.test("abstention remains empty and never manufactures a successful explanation", async () => {
  const r = renderEvidenceSelection({
    status: "insufficient_reference",
    cue_ids: [],
  }, c);
  assert(
    r.explanation.status === "insufficient_reference" &&
      r.explanation.why_correct === "" && r.explanation.key_cues.length === 0,
  );
  await fails(() =>
    renderEvidenceSelection({
      status: "insufficient_reference",
      cue_ids: ["q1"],
    }, c)
  );
});
Deno.test("unsupported reference pairs fail before network dispatch", async () => {
  let calls = 0;
  const a = adapter(async () => {
    calls++;
    return response();
  });
  await fails(() => a.explain({ ...c, conceptId: "age" }), "configuration");
  assert(calls === 0 && a.calls === 0);
});
Deno.test("evidence adapter uses fixed endpoint, header credential and preserves only native selection", async () => {
  let calls = 0;
  const a = adapter(async (url, init) => {
    calls++;
    assert(
      url === GEMINI_ENDPOINT &&
        new Headers(init?.headers).get("x-goog-api-key") === key,
    );
    assert(!String(init?.body).includes(key));
    const body = JSON.parse(String(init?.body));
    assert(Object.keys(body.response_format.schema.properties).length === 2);
    return response();
  });
  const r = await a.explain(c);
  assert(
    calls === 1 && r.nativeSelection?.status === "selected" &&
      !("nativeExplanation" in r),
  );
  assert(!JSON.stringify(r).includes("not retained"));
});
Deno.test("malformed model response is rejected without repair, retries or final reference fallback", async () => {
  let calls = 0;
  const a = adapter(async () => {
    calls++;
    return response({ ...selected, why_correct: "unsafe prose" });
  });
  await fails(() => a.explain(c));
  assert(calls === 1 && a.calls === 1);
});
Deno.test("HTTP quota failure makes one dispatch and never falls back to a paid model", async () => {
  let calls = 0;
  const a = adapter(async () => {
    calls++;
    return Response.json({ error: { status: "RESOURCE_EXHAUSTED" } }, {
      status: 429,
    });
  });
  await fails(() => a.explain(c), "rate_limit");
  assert(calls === 1);
});
Deno.test("timeout consumes a reservation without retry", async () => {
  const a = adapter(
    async (_url, init) =>
      await new Promise((_resolve, reject) =>
        init?.signal?.addEventListener(
          "abort",
          () => reject(new Error("aborted")),
        )
      ),
    1,
    5,
  );
  await fails(() => a.explain(c), "timeout");
  assert(a.calls === 1);
});
Deno.test("invalid evidence counts as a dispatched call and cannot be resampled beyond budget", async () => {
  let calls = 0;
  const a = adapter(async () => {
    calls++;
    return response({ status: "selected", cue_ids: ["q9", "q8"] });
  });
  await fails(() => a.explain(c));
  await fails(() => a.explain(c), "budget");
  assert(calls === 1);
});
Deno.test("foreign model or uncompleted response cannot be rendered", async () => {
  for (
    const body of [{ status: "completed", model: "other", steps: [] }, {
      status: "in_progress",
      model: "gemini-3.5-flash-lite",
      steps: [],
    }]
  ) {
    const a = adapter(async () => Response.json(body));
    await fails(() => a.explain(c));
  }
});
