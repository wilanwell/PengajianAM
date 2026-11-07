// deno-lint-ignore-file require-await
// Async fetch mocks intentionally return Promise<Response> without real network I/O.
import {
  GEMINI_ENDPOINT,
  GEMINI_MODEL,
  GeminiEvaluator,
  type GeminiQuotaDiagnostic,
  makeGeminiRequest,
} from "./gemini.ts";
import {
  EvaluationFailure,
  type Explanation,
  makeRequest,
  MODELS,
  type RejectedCandidate,
} from "./groq.ts";
import { loadCases } from "./reference.ts";
import { reviewedSelfCheck } from "./reference_anchored.ts";
import { evidenceOptions, referenceBoundSources } from "./reference_bound.ts";

const cases = await loadCases(), c = cases[0];
const key = "AIza" + "x".repeat(35);
function assert(v: unknown): asserts v {
  if (!v) throw new Error("Assertion failed");
}
const example = (): Explanation => ({
  status: "explained",
  correct_answer: c.correctAnswer,
  selected_answer: c.selectedAnswer,
  why_selected: "Graf bar kompaun mempunyai beberapa siri bar berasingan.",
  why_correct:
    "Graf bar mudah memaparkan satu siri dengan satu bar bagi setiap kategori.",
  key_cues: [
    "Satu kadar bagi setiap daerah.",
    "Penyebut daerah masing-masing.",
  ],
  self_check: "Berapakah bilangan siri nilai bagi setiap daerah?",
});
function response(
  candidate: unknown = example(),
  changes: Record<string, unknown> = {},
) {
  return Response.json({
    status: "completed",
    model: GEMINI_MODEL,
    steps: [{
      type: "thought",
      signature: "not retained",
      summary: [{ text: "not retained", type: "text" }],
    }, {
      type: "model_output",
      content: [{ type: "text", text: JSON.stringify(candidate) }],
    }],
    usage: {
      total_input_tokens: 100,
      total_output_tokens: 120,
      total_thought_tokens: 50,
      total_tokens: 270,
    },
    ...changes,
  });
}
async function fails(work: () => unknown | Promise<unknown>, kind: string) {
  try {
    await work();
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === kind);
    return;
  }
  throw new Error("Expected bounded failure");
}
Deno.test("Gemini maps all twenty original prompts, inputs and schemas without editorial changes", () => {
  for (const v of cases) {
    const old = makeRequest(v, MODELS[1]), next = makeGeminiRequest(v);
    assert(
      next.system_instruction === old.messages[0].content &&
        next.input === old.messages[1].content,
    );
    assert(
      JSON.stringify(next.response_format.schema) ===
        JSON.stringify(old.response_format.json_schema.schema),
    );
    assert(
      next.model === GEMINI_MODEL && next.store === false &&
        next.stream === false,
    );
    assert(!("temperature" in next.generation_config) && !("tools" in next));
    assert(
      next.generation_config.max_output_tokens === 1200 &&
        next.generation_config.thinking_level === "low",
    );
  }
});
Deno.test("Gemini uses only fixed HTTPS endpoint and header authentication and drops thoughts", async () => {
  let requests = 0;
  const adapter = new GeminiEvaluator(key, 1, async (input, init) => {
    requests++;
    assert(input === GEMINI_ENDPOINT && !String(input).includes(key));
    const headers = new Headers(init?.headers);
    assert(
      headers.get("x-goog-api-key") === key &&
        !String(init?.body).includes(key),
    );
    assert(JSON.parse(init?.body as string).store === false);
    return response();
  });
  const output = await adapter.explain(c);
  assert(
    requests === 1 && adapter.calls === 1 && output.usage?.total_tokens === 270,
  );
  assert(
    !JSON.stringify(output).includes("not retained") &&
      !JSON.stringify(output).includes(key),
  );
  assert(JSON.stringify(output.explanation) === JSON.stringify(example()));
});
for (
  const [status, kind] of [[400, "unavailable"], [401, "unavailable"], [
    429,
    "rate_limit",
  ], [500, "unavailable"]] as const
) {
  Deno.test(`Gemini HTTP ${status} stops without retry, raw error or fallback`, async () => {
    let requests = 0;
    const adapter = new GeminiEvaluator(key, 1, async () => {
      requests++;
      return new Response(`private provider error ${key}`, { status });
    });
    await fails(() => adapter.explain(c), kind);
    await fails(() => adapter.explain(c), "budget");
    assert(requests === 1 && adapter.calls === 1);
  });
}
Deno.test("Gemini anchor mismatch is rejected using the unchanged output validator", async () => {
  let rejected: RejectedCandidate | undefined;
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => response({ ...example(), correct_answer: "Other" }),
    20000,
    (v) => {
      rejected = v;
    },
  );
  await fails(() => adapter.explain(c), "invalid_output");
  assert(rejected?.correct_answer === "Other" && adapter.calls === 1);
});
Deno.test("Gemini credential-looking final text is withheld and redacted for review", async () => {
  let rejected: RejectedCandidate | undefined;
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => response({ ...example(), why_selected: key }),
    20000,
    (v) => {
      rejected = v;
    },
  );
  await fails(() => adapter.explain(c), "invalid_output");
  assert(
    !JSON.stringify(rejected).includes(key) &&
      rejected?.why_selected === "[redacted]",
  );
});
Deno.test("Gemini incomplete output cannot become a passing explanation", async () => {
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => response(example(), { status: "incomplete" }),
  );
  await fails(() => adapter.explain(c), "invalid_output");
});
Deno.test("Gemini tool or nontext final output is rejected", async () => {
  for (
    const steps of [[{ type: "function_call", name: "unused" }], [{
      type: "model_output",
      content: [{ type: "image", data: "unused" }],
    }]]
  ) {
    const adapter = new GeminiEvaluator(
      key,
      1,
      async () => response(example(), { steps }),
    );
    await fails(() => adapter.explain(c), "invalid_output");
  }
});
Deno.test("Gemini malformed JSON is rejected without another request", async () => {
  let requests = 0;
  const adapter = new GeminiEvaluator(key, 1, async () => {
    requests++;
    return new Response("invalid JSON");
  });
  await fails(() => adapter.explain(c), "invalid_output");
  assert(requests === 1);
});
Deno.test("Gemini response byte bound cancels oversized streams", async () => {
  let cancelled = false;
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () =>
      new Response(
        new ReadableStream({
          start(controller) {
            controller.enqueue(new Uint8Array(32769));
          },
          cancel() {
            cancelled = true;
          },
        }),
      ),
  );
  await fails(() => adapter.explain(c), "invalid_output");
  assert(cancelled);
});
Deno.test("Gemini timeout cancels and retains the used request reservation", async () => {
  let aborted = false;
  const adapter = new GeminiEvaluator(
    key,
    1,
    (_input, init) =>
      new Promise((_resolve, reject) => {
        init?.signal?.addEventListener("abort", () => {
          aborted = true;
          reject(new Error("cancelled"));
        });
      }),
    10,
  );
  await fails(() => adapter.explain(c), "timeout");
  assert(aborted && adapter.calls === 1);
});
Deno.test("Invalid Gemini case never dispatches or consumes allowance", async () => {
  let requests = 0;
  const adapter = new GeminiEvaluator(key, 1, async () => {
    requests++;
    return response();
  });
  await fails(
    () => adapter.explain({ ...c, selectedAnswer: c.correctAnswer }),
    "configuration",
  );
  assert(requests === 0 && adapter.calls === 0);
});
Deno.test("Gemini adapter rejects empty key and allowances beyond twenty", () => {
  for (
    const [credential, limit] of [["", 1], [key, 0], [key, 21], [
      key,
      1.5,
    ]] as const
  ) {
    let failed = false;
    try {
      new GeminiEvaluator(credential, limit);
    } catch (e) {
      failed = e instanceof EvaluationFailure && e.kind === "configuration";
    }
    assert(failed);
  }
});
Deno.test("Gemini accepts auth-key formats without assuming a provider prefix", async () => {
  const authKey = "AQ." + "z".repeat(50);
  const adapter = new GeminiEvaluator(authKey, 1, async (_input, init) => {
    assert(new Headers(init?.headers).get("x-goog-api-key") === authKey);
    return response();
  });
  assert((await adapter.explain(c)).explanation.status === "explained");
});
Deno.test("Gemini abstention remains withheld instead of fabricated text", async () => {
  const candidate = {
    ...example(),
    status: "insufficient_reference",
    why_selected: "",
    why_correct: "",
    key_cues: [],
    self_check: "",
  };
  const adapter = new GeminiEvaluator(key, 1, async () => response(candidate));
  assert(
    (await adapter.explain(c)).explanation.status === "insufficient_reference",
  );
});

Deno.test("Flash-Lite explicitly pins its model and preserves the 0.2 sampling parameter", async () => {
  const model = "gemini-3.5-flash-lite";
  const request = makeGeminiRequest(c, model),
    original = makeRequest(c, MODELS[1]);
  assert(
    request.model === model && request.generation_config.temperature === 0.2,
  );
  assert(
    request.input === original.messages[1].content &&
      request.system_instruction === original.messages[0].content,
  );
  const adapter = new GeminiEvaluator(
    key,
    1,
    async (_input, init) => {
      assert(JSON.parse(init?.body as string).model === model);
      return response(example(), { model });
    },
    20000,
    undefined,
    model,
  );
  assert(
    (await adapter.explain(c)).explanation.correct_answer === c.correctAnswer,
  );
});
Deno.test("Unknown Gemini model cannot dispatch", async () => {
  await fails(() => makeGeminiRequest(c, "other" as never), "configuration");
  await fails(
    () =>
      new GeminiEvaluator(key, 1, fetch, 20000, undefined, "other" as never),
    "configuration",
  );
});
Deno.test("Quota diagnostics retain only bounded identifiers and limits, never provider messages or keys", async () => {
  let diagnostic: GeminiQuotaDiagnostic | undefined;
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () =>
      Response.json({
        error: {
          status: "RESOURCE_EXHAUSTED",
          message: `private ${key}`,
          details: [null, {
            violations: [null, {
              quotaMetric:
                "generativelanguage.googleapis.com/generate_content_free_tier_requests",
              quotaId: "GenerateRequestsPerDay",
              quotaValue: "0",
              quotaDimensions: { model: GEMINI_MODEL, location: "global" },
              private: key,
            }, {
              quotaMetric: `generativelanguage.googleapis.com/${key}`,
              quotaValue: "99",
            }],
          }],
        },
      }, { status: 429, headers: { "retry-after": "60" } }),
    20000,
    undefined,
    GEMINI_MODEL,
    (v) => {
      diagnostic = v;
    },
  );
  await fails(() => adapter.explain(c), "rate_limit");
  assert(
    diagnostic?.status === "RESOURCE_EXHAUSTED" &&
      diagnostic.retryAfterSeconds === 60,
  );
  assert(
    diagnostic.violations.length === 1 &&
      diagnostic.violations[0].value === "0",
  );
  assert(
    !JSON.stringify(diagnostic).includes(key) &&
      !JSON.stringify(diagnostic).includes("private"),
  );
});
Deno.test("Malformed or oversized quota errors still stop without raw diagnostics", async () => {
  let diagnostic: GeminiQuotaDiagnostic | undefined;
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => new Response("X".repeat(32769), { status: 429 }),
    20000,
    undefined,
    GEMINI_MODEL,
    (v) => {
      diagnostic = v;
    },
  );
  await fails(() => adapter.explain(c), "rate_limit");
  assert(
    diagnostic?.status === "unknown" && diagnostic.violations.length === 0 &&
      adapter.calls === 1,
  );
});
Deno.test("reviewed self-check is preset before generation and leaves legacy schema untouched", () => {
  const legacy = makeGeminiRequest(c),
    next = makeGeminiRequest(c, GEMINI_MODEL, "reviewed_self_check");
  const schema = next.response_format.schema.properties.self_check as {
    enum?: string[];
  };
  assert(
    JSON.stringify(schema.enum) === JSON.stringify(["", reviewedSelfCheck(c)]),
  );
  assert(!("enum" in legacy.response_format.schema.properties.self_check));
  assert(
    next.system_instruction.includes(JSON.stringify(reviewedSelfCheck(c))),
  );
  assert(next.input === legacy.input);
});
Deno.test("reviewed policy accepts exact self-check and keeps abstention empty", async () => {
  for (const status of ["explained", "insufficient_reference"] as const) {
    const candidate = status === "explained"
      ? { ...example(), self_check: reviewedSelfCheck(c) }
      : {
        ...example(),
        status,
        why_selected: "",
        why_correct: "",
        key_cues: [],
        self_check: "",
      };
    const adapter = new GeminiEvaluator(
      key,
      1,
      async () => response(candidate),
      20000,
      undefined,
      GEMINI_MODEL,
      undefined,
      "reviewed_self_check",
    );
    assert(
      (await adapter.explain(c)).explanation.self_check ===
        candidate.self_check,
    );
  }
});
Deno.test("reviewed policy rejects structurally valid but unreviewed self-check without repair", async () => {
  let rejected = false;
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => response(example()),
    20000,
    () => {
      rejected = true;
    },
    GEMINI_MODEL,
    undefined,
    "reviewed_self_check",
  );
  await fails(() => adapter.explain(c), "invalid_output");
  assert(rejected && adapter.calls === 1);
});
Deno.test("reviewed policy fails before dispatch for unsupported comparisons", async () => {
  const unsupported = { ...c, selectedAnswer: "Unreviewed media" };
  let calls = 0;
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => {
      calls++;
      return response();
    },
    20000,
    undefined,
    GEMINI_MODEL,
    undefined,
    "reviewed_self_check",
  );
  await fails(() => adapter.explain(unsupported), "configuration");
  assert(calls === 0 && adapter.calls === 0);
});

Deno.test("candidate teaching policy rejects a structurally valid learner-motive guess without repair or retry", async () => {
  const candidate = {
    ...example(),
    self_check: reviewedSelfCheck(c),
    why_selected:
      "Pelajar mungkin keliru kerana banyak kategori lalu memilih kompaun.",
  };
  let captured: RejectedCandidate | undefined;
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => response(candidate),
    20000,
    (v) => {
      captured = v;
    },
    GEMINI_MODEL,
    undefined,
    "reviewed_self_check",
    "teaching_claims_v1",
  );
  await fails(() => adapter.explain(c), "invalid_output");
  assert(
    adapter.calls === 1 && captured?.why_selected === candidate.why_selected,
  );
});

Deno.test("candidate teaching policy keeps a valid comparison and exact reviewed question", async () => {
  const candidate = { ...example(), self_check: reviewedSelfCheck(c) };
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => response(candidate),
    20000,
    undefined,
    GEMINI_MODEL,
    undefined,
    "reviewed_self_check",
    "teaching_claims_v1",
  );
  assert(
    JSON.stringify((await adapter.explain(c)).explanation) ===
      JSON.stringify(candidate),
  );
});

Deno.test("reference-bound request keys definitions by output role and constrains cues to question spans", () => {
  const r = makeGeminiRequest(
      c,
      GEMINI_MODEL,
      "reviewed_self_check",
      "reference_bound_v2",
    ),
    input = JSON.parse(r.input);
  assert(
    !("facts" in input) &&
      input.response_sources.why_selected.media === c.selectedAnswer &&
      input.response_sources.why_correct.media === c.correctAnswer,
  );
  assert(
    JSON.stringify(input.evidence_options) ===
      JSON.stringify(evidenceOptions(c)),
  );
  assert(
    JSON.stringify(
      (r.response_format.schema.properties.key_cues.items as {
        enum?: string[];
      }).enum,
    ) === JSON.stringify(evidenceOptions(c)),
  );
});

Deno.test("reference-bound adapter accepts copied definitions plus generated context without modifying them", async () => {
  const s = referenceBoundSources(c),
    candidate = {
      ...example(),
      why_selected: s.why_selected.required_prefix +
        " Tugasan meminta satu nilai bagi setiap kategori.",
      why_correct: s.why_correct.required_prefix +
        " Struktur ini sepadan dengan satu nilai bagi setiap kategori.",
      key_cues: evidenceOptions(c).slice(0, 2),
      self_check: reviewedSelfCheck(c),
    };
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => response(candidate),
    45000,
    undefined,
    GEMINI_MODEL,
    undefined,
    "reviewed_self_check",
    "reference_bound_v2",
  );
  assert(
    JSON.stringify((await adapter.explain(c)).explanation) ===
      JSON.stringify(candidate),
  );
});
Deno.test("native structured reference response preserves model fields and exposes declared presentation composition", async () => {
  const s = referenceBoundSources(c),
    native = {
      ...example(),
      why_selected: {
        definition: s.why_selected.required_prefix,
        task_context: "Tugasan meminta satu nilai bagi setiap kategori.",
      },
      why_correct: {
        definition: s.why_correct.required_prefix,
        task_context:
          "Struktur ini sepadan dengan satu nilai bagi setiap kategori.",
      },
      key_cues: evidenceOptions(c).slice(0, 2),
      self_check: reviewedSelfCheck(c),
    };
  const request = makeGeminiRequest(
    c,
    GEMINI_MODEL,
    "reviewed_self_check",
    "structured_reference_v3",
  );
  assert(
    request.response_format.schema.properties.why_selected.type === "object",
  );
  const adapter = new GeminiEvaluator(
    key,
    1,
    async () => response(native),
    45000,
    undefined,
    GEMINI_MODEL,
    undefined,
    "reviewed_self_check",
    "structured_reference_v3",
  );
  const completion = await adapter.explain(c);
  assert(
    JSON.stringify(completion.nativeExplanation) === JSON.stringify(native),
  );
  assert(
    completion.explanation.why_selected ===
      native.why_selected.definition + " " + native.why_selected.task_context,
  );
});
