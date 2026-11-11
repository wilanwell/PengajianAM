import { buildCase, loadCases } from "./reference.ts";
import type { Bank, Metadata } from "./reference.ts";
import {
  EvaluationFailure,
  GROQ_ENDPOINT,
  GroqEvaluator,
  makeRequest,
  reviewCandidate,
  validateExplanation,
} from "./groq.ts";
import { options } from "./run.ts";
import { regressionGate } from "./regression_gate.ts";

function assert(value: unknown, message = "Assertion failed"): asserts value {
  if (!value) throw new Error(message);
}
async function fails(fn: () => unknown, kind: string) {
  try {
    await fn();
  } catch (e) {
    assert(
      e instanceof EvaluationFailure && e.kind === kind,
      "Unexpected failure",
    );
    assert(!e.message.includes("test-secret"), "Credential leaked in error");
    return;
  }
  throw new Error("Expected failure");
}
const cases = await loadCases();
const c = cases[0];
const output = () => ({
  status: "explained",
  correct_answer: c.correctAnswer,
  selected_answer: c.selectedAnswer,
  why_selected:
    "Pilihan ini tidak sepadan dengan satu siri nilai dalam arahan.",
  why_correct: "Satu nilai dibandingkan bagi setiap kategori.",
  key_cues: ["Satu siri nilai.", "Kategori dibandingkan secara berasingan."],
  self_check: "Berapa siri nilai perlu dipaparkan?",
});
const envelope = (value: unknown = output(), changes = {}) => ({
  choices: [{
    finish_reason: "stop",
    message: { content: JSON.stringify(value), reasoning: "not-for-storage" },
  }],
  usage: { prompt_tokens: 100, completion_tokens: 60, total_tokens: 160 },
  ...changes,
});
const response = (value: unknown = envelope()) => Response.json(value);

const gateBaseline = [
  { caseId: "a", decision: "acceptable" as const },
  { caseId: "b", decision: "acceptable" as const },
  { caseId: "c", decision: "needs_revision" as const },
  { caseId: "d", decision: "needs_revision" as const },
];
const gateCandidate = () =>
  gateBaseline.map((r) => ({
    caseId: r.caseId,
    decision: "acceptable" as "acceptable" | "needs_revision",
    outcome: "structured_output",
  }));
Deno.test("regression gate blocks an improved total when a prior pass regresses", () => {
  const candidate = gateCandidate();
  candidate[1].decision = "needs_revision";
  const gate = regressionGate(gateBaseline, candidate);
  assert(
    gate.comparisonComplete && !gate.noRegression && !gate.evaluationPassed,
  );
  assert(gate.regressions.join() === "b" && gate.retainedPassCount === 1);
});
Deno.test("a complete all-pass evaluation still does not approve app release or teacher review", () => {
  const gate = regressionGate(gateBaseline, gateCandidate());
  assert(gate.evaluationPassed && gate.retainedPassCount === 2);
  assert(!gate.appReleaseApproved && gate.teacherApproval === "pending");
});
Deno.test("regression gate withholds approval for missing cases", () => {
  assert(
    !regressionGate(gateBaseline, gateCandidate().slice(0, 3)).evaluationPassed,
  );
});
Deno.test("regression gate withholds approval for duplicate cases", () => {
  const candidate = gateCandidate();
  candidate[3].caseId = "a";
  assert(!regressionGate(gateBaseline, candidate).comparisonComplete);
});
Deno.test("a rejected output cannot pass the regression gate despite an acceptable review label", () => {
  const candidate = gateCandidate();
  candidate[0].outcome = "rejected";
  const gate = regressionGate(gateBaseline, candidate);
  assert(!gate.evaluationPassed && gate.regressions.join() === "a");
});

Deno.test("20 synthetic wrong answers cover seven concepts and align with bundled keys", () => {
  assert(
    cases.length === 20 && new Set(cases.map((c) => c.conceptId)).size === 7,
  );
  assert(
    cases.every((c) =>
      c.options.includes(c.selectedAnswer) &&
      c.correctAnswer !== c.selectedAnswer
    ),
  );
  assert(new Set(cases.map((c) => c.questionId)).size === 20);
  for (const reference of cases) {
    const request = makeRequest(reference);
    assert(
      request.response_format.json_schema.schema.properties.correct_answer
        .enum[0] === reference.correctAnswer,
    );
  }
});

Deno.test("request includes editorial evidence but no learner identity or free text entry", () => {
  const request = makeRequest(c);
  assert(request.model === "openai/gpt-oss-20b" && request.stream === false);
  assert(
    request.max_completion_tokens === 1200 &&
      request.reasoning_effort === "low",
  );
  assert(request.response_format.json_schema.strict);
  const input = JSON.parse(request.messages[1].content);
  assert(
    input.task_clue === c.decisiveClue && input.question === c.questionText,
  );
  assert(input.facts.length === 2);
  assert(!("userId" in input) && !("email" in input) && !("caseId" in input));
  assert(
    request.response_format.json_schema.schema.properties.correct_answer
      .enum[0] === c.correctAnswer,
  );
});

Deno.test("all 20 requests ground both media in reviewed definitions without transmitting raw schemes or source paths", () => {
  for (const reference of cases) {
    const request = makeRequest(reference);
    const input = JSON.parse(request.messages[1].content);
    assert(input.facts[0].media === reference.selectedAnswer);
    assert(input.facts[1].media === reference.correctAnswer);
    assert(
      input.facts.every((m: { definition: string }) =>
        m.definition.length > 20
      ),
    );
    const serialized = JSON.stringify(input);
    assert(
      !/C:|Downloads|Telegram Desktop|143036|106582|25\.49|@gmail|gsk_/.test(
        serialized,
      ),
    );
    assert(new TextEncoder().encode(JSON.stringify(request)).length <= 20000);
    assert(
      !("curated_media_grounding" in input) && !("editorial_cues" in input),
    );
    assert(
      !serialized.includes("source_examples") &&
        !serialized.includes("source_refs"),
    );
  }
});

Deno.test("generation input preserves the current question while excluding routing labels and unrelated source examples", () => {
  const trips = cases.find((v) => v.id === "abk-eval-03");
  assert(trips);
  const request = makeRequest(trips);
  const serialized = JSON.stringify(request);
  const input = JSON.parse(request.messages[1].content);
  assert(input.question === trips.questionText);
  // Media items use the one-sentence directive of real papers.
  assert(
    /^Sediakan (graf|carta) yang sesuai untuk menunjukkan /.test(
      trips.questionText,
    ),
  );
  assert(
    !serialized.includes("source_examples") &&
      !serialized.includes("palong-timur"),
  );
  assert(
    !serialized.includes("reference_media") &&
      !serialized.includes("selected_media"),
  );
  assert(
    !serialized.includes("pengganggu") &&
      !serialized.includes("tidak disenaraikan"),
  );
});

Deno.test("an unmapped selected media fails closed before any provider request", async () => {
  let calls = 0;
  const provider = new GroqEvaluator(
    "test-secret",
    1,
    (() => {
      calls++;
      return Promise.resolve(response());
    }) as typeof fetch,
  );
  await fails(
    () =>
      provider.explain({
        ...c,
        selectedAnswer: "Unreviewed media",
        options: c.options.map((o) =>
          o === c.selectedAnswer ? "Unreviewed media" : o
        ),
      }),
    "configuration",
  );
  assert(calls === 0 && provider.calls === 0);
});

for (
  const [name, change] of Object.entries({
    "changed correct answer": { correct_answer: "Other answer" },
    "changed selected answer": { selected_answer: c.correctAnswer },
    "extra grading field": { score: 100 },
    "missing useful explanation": { why_correct: "" },
    "oversized explanation": { why_selected: "a".repeat(701) },
    "too few cues": { key_cues: ["One cue"] },
    "duplicate cues": { key_cues: ["One cue", "One cue"] },
    "non-string cue": { key_cues: ["One cue", 42] },
    "invented external link": { why_correct: "Rujuk https://example.com" },
    "personal contact data": { why_selected: "E-mel pupil@example.com" },
    "unexpected status": { status: "approved" },
    "imperative instead of a self-check question": {
      self_check: "Pastikan anda memilih graf yang sesuai.",
    },
    "multiple self-check questions": {
      self_check: "Berapa siri? Apakah unit?",
    },
    "invented selection motive": {
      why_selected:
        "Pilihan ini dipilih kerana ia kelihatan sesuai untuk beberapa nilai.",
    },
  })
) {
  Deno.test(`output is withheld for ${name}`, async () => {
    await fails(
      () => validateExplanation({ ...output(), ...change }, c),
      "invalid_output",
    );
  });
}

Deno.test("insufficient reference is a withheld result, not fabricated useful content", async () => {
  const withheld = {
    ...output(),
    status: "insufficient_reference",
    why_selected: "",
    why_correct: "",
    key_cues: [],
    self_check: "",
  };
  assert(validateExplanation(withheld, c).status === "insufficient_reference");
  await fails(
    () =>
      validateExplanation({ ...withheld, why_correct: "A guessed answer" }, c),
    "invalid_output",
  );
});

Deno.test("source guards reject a correct selected answer, unknown question and oversized reference", async () => {
  await fails(
    () => makeRequest({ ...c, selectedAnswer: c.correctAnswer }),
    "configuration",
  );
  await fails(
    () => makeRequest({ ...c, questionText: "x".repeat(21000) }),
    "configuration",
  );
  const bank: Bank = { ambiguityPolicy: "test", questions: [] };
  const metadata: Metadata = { concepts: [], questions: {} };
  let rejected = false;
  try {
    buildCase(bank, metadata, {
      id: "abk-eval-01",
      questionId: "unknown",
      selectedAnswer: "other",
      reviewFocus: "test",
    });
  } catch {
    rejected = true;
  }
  assert(rejected);
});

Deno.test("adapter pins endpoint, protects credentials and drops raw reasoning", async () => {
  const provider = new GroqEvaluator(
    "test-secret",
    1,
    ((url, init) => {
      assert(url === GROQ_ENDPOINT);
      assert(
        new Headers(init?.headers).get("authorization") ===
          "Bearer test-secret",
      );
      assert(!String(init?.body).includes("test-secret"));
      return Promise.resolve(response());
    }) as typeof fetch,
  );
  const result = await provider.explain(c);
  assert(
    result.explanation.correct_answer === c.correctAnswer &&
      result.usage?.total_tokens === 160,
  );
  assert(
    !JSON.stringify(result).includes("not-for-storage") && provider.calls === 1,
  );
  await fails(() => provider.explain(c), "budget");
});

Deno.test("provider-side JSON validation is rejected without retry or retaining failed generation", async () => {
  let calls = 0;
  let captured = false;
  const provider = new GroqEvaluator(
    "test-secret",
    1,
    (() => {
      calls++;
      return Promise.resolve(Response.json({
        error: {
          code: "json_validate_failed",
          message: "test-secret raw error",
          failed_generation: "private reasoning and malformed output",
        },
      }, { status: 400 }));
    }) as typeof fetch,
    20000,
    () => {
      captured = true;
    },
  );
  await fails(() => provider.explain(c), "invalid_output");
  assert(calls === 1 && provider.calls === 1 && !captured);
  await fails(() => provider.explain(c), "budget");
});

for (
  const [name, body] of [
    [
      "unknown error",
      JSON.stringify({ error: { code: "other", message: "test-secret" } }),
    ],
    ["non-JSON error", "test-secret raw error"],
    ["oversized error", "x".repeat(32769)],
  ]
) {
  Deno.test(`HTTP 400 ${name} remains unavailable with no raw error`, async () => {
    const provider = new GroqEvaluator(
      "test-secret",
      1,
      (() =>
        Promise.resolve(new Response(body, { status: 400 }))) as typeof fetch,
    );
    await fails(() => provider.explain(c), "unavailable");
    assert(provider.calls === 1);
  });
}

for (const status of [401, 429, 500]) {
  Deno.test(`HTTP ${status} has no retry, raw error or paid-provider fallback`, async () => {
    let calls = 0;
    const provider = new GroqEvaluator(
      "test-secret",
      1,
      (() => {
        calls++;
        return Promise.resolve(
          new Response("test-secret raw provider error", { status }),
        );
      }) as typeof fetch,
    );
    await fails(
      () => provider.explain(c),
      status === 429 ? "rate_limit" : "unavailable",
    );
    assert(calls === 1 && provider.calls === 1);
    await fails(() => provider.explain(c), "budget");
  });
}

for (
  const [name, payload] of Object.entries({
    "truncated completion": envelope(output(), {
      choices: [{ finish_reason: "length", message: { content: "{}" } }],
    }),
    "refusal": envelope(output(), {
      choices: [{
        finish_reason: "stop",
        message: { refusal: "test-secret", content: "{}" },
      }],
    }),
    "missing choices": {},
    "non-JSON content": envelope(output(), {
      choices: [{
        finish_reason: "stop",
        message: { content: "test-secret malformed" },
      }],
    }),
  })
) {
  Deno.test(`provider ${name} is rejected`, async () => {
    const provider = new GroqEvaluator(
      "test-secret",
      1,
      (() => Promise.resolve(response(payload))) as typeof fetch,
    );
    await fails(() => provider.explain(c), "invalid_output");
  });
}

Deno.test("oversized streamed response is bounded and rejected", async () => {
  let cancelled = false;
  const stream = new ReadableStream({
    start(controller) {
      controller.enqueue(new Uint8Array(32769));
    },
    cancel() {
      cancelled = true;
    },
  });
  const provider = new GroqEvaluator(
    "test-secret",
    1,
    (() => Promise.resolve(new Response(stream))) as typeof fetch,
  );
  await fails(() => provider.explain(c), "invalid_output");
  assert(cancelled);
});

Deno.test("timeout cancels the request and does not refund its request reservation", async () => {
  const provider = new GroqEvaluator(
    "test-secret",
    1,
    ((_url, init) =>
      new Promise((_resolve, reject) => {
        init?.signal?.addEventListener(
          "abort",
          () => reject(new Error("test-secret aborted")),
          { once: true },
        );
      })) as typeof fetch,
    5,
  );
  await fails(() => provider.explain(c), "timeout");
  assert(provider.calls === 1);
});

Deno.test("invalid cases never dispatch or consume a request", async () => {
  let calls = 0;
  const provider = new GroqEvaluator(
    "test-secret",
    1,
    (() => {
      calls++;
      return Promise.resolve(response());
    }) as typeof fetch,
  );
  await fails(
    () => provider.explain({ ...c, selectedAnswer: c.correctAnswer }),
    "configuration",
  );
  assert(calls === 0 && provider.calls === 0);
});

Deno.test("CLI defaults to an offline preview of one request and rejects unknown models/oversized batches", async () => {
  const config = options([]);
  assert(!config.live && !config.freePlanConfirmed && config.limit === 1);
  assert(options(["--model=120b"]).model === "openai/gpt-oss-120b");
  for (
    const args of [["--limit=21"], ["--model=other"], [
      "--limit=1",
      "--limit=2",
    ], ["--unknown"]]
  ) {
    await fails(() => options(args), "configuration");
  }
});

Deno.test("rejected final fields are bounded and redacted without retaining reasoning or unknown fields", () => {
  const candidate = reviewCandidate({
    ...output(),
    why_selected: "test-secret gsk_fakevalueABC123 person@example.com",
    why_correct: "x".repeat(3000),
    reasoning: "private chain",
    score: 100,
    key_cues: Array(20).fill("x".repeat(700)),
  }, "test-secret");
  const serialized = JSON.stringify(candidate);
  assert(
    !serialized.includes("test-secret") && !serialized.includes("gsk_fake") &&
      !serialized.includes("@example.com"),
  );
  assert(!("reasoning" in candidate) && !("score" in candidate));
  assert((candidate.why_correct as string).length === 2000);
  assert(
    (candidate.key_cues as string[]).length === 8 &&
      (candidate.key_cues as string[])[0].length === 512,
  );
});

Deno.test("internal candidate capture does not turn a rejected response into a successful explanation", async () => {
  let captured: unknown;
  const provider = new GroqEvaluator(
    "test-secret",
    1,
    (() =>
      Promise.resolve(
        response(
          envelope({
            ...output(),
            self_check: "Pastikan pilihan anda sesuai.",
          }),
        ),
      )) as typeof fetch,
    20000,
    (value) => {
      captured = value;
    },
  );
  await fails(() => provider.explain(c), "invalid_output");
  assert(captured !== undefined && provider.calls === 1);
});
