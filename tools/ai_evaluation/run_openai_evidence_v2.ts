// Evidence-selection evaluation for the 20 cases on the one-sentence ABK bank.
//
// Preflight (default) makes no network call. With --live it sends at most one
// request per case to OpenAI, no retries or fallback, and stops at the first
// failure. The key is read from OPENAI_API_KEY in this process only; it is
// never written to disk or output. Use run-openai-evidence-v2.ps1, which asks
// for the key with hidden input.
import { selectWithOpenAi } from "../../supabase/functions/practice-ai/provider.ts";
import {
  evidenceChoices,
  makeEvidenceRequest,
  renderEvidenceSelection,
} from "./evidence_selection.ts";
import { loadCases } from "./reference.ts";

const MODEL = "gpt-6-luna";
const OUT = "build/release-checks/openai-abk-evidence-v2";
const MAX_REQUESTS = 20;
const RESERVED_USD_PER_REQUEST = 0.01;
const BUDGET_USD = 1;

const digest = async (text: string) =>
  Array.from(
    new Uint8Array(
      await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)),
    ),
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");

const cases = await loadCases();
const entries = cases.map((c) => {
  const req = makeEvidenceRequest(c, MODEL);
  const entry = {
    questionId: c.questionId,
    selectedAnswer: c.selectedAnswer,
    questionText: c.questionText,
    correctAnswer: c.correctAnswer,
    system: req.system_instruction,
    input: req.input,
    choices: evidenceChoices(c),
    schema: req.response_format.schema,
  };
  if (new TextEncoder().encode(JSON.stringify(entry)).length > 20000) {
    throw new Error("Oversized request: " + c.id);
  }
  // Every allowed ordered pair must render a complete reference explanation.
  for (const a of entry.choices) {
    for (const b of entry.choices) {
      if (a.id === b.id) continue;
      const shown = renderEvidenceSelection(
        { status: "selected", cue_ids: [a.id, b.id] },
        c,
      ).explanation;
      if (shown.correct_answer !== c.correctAnswer || !shown.why_correct) {
        throw new Error("Reference rendering failed: " + c.id);
      }
    }
  }
  return entry;
});
const casesSha256 = await digest(JSON.stringify(entries));

if (!Deno.args.includes("--live")) {
  console.log(
    `${entries.length}-case preflight passed (sha256 ${
      casesSha256.slice(0, 12)
    }); every allowed pair renders; no API calls.`,
  );
  Deno.exit(0);
}

await Deno.mkdir(OUT, { recursive: true });
const save = (name: string, data: unknown) =>
  Deno.writeTextFile(
    `${OUT}/${name}.json`,
    JSON.stringify(data, null, 2) + "\n",
    { createNew: true }, // refuses to overwrite an earlier run
  );
await save("preregistration", {
  at: new Date().toISOString(),
  model: MODEL,
  casesSha256,
  maximumRequests: MAX_REQUESTS,
  automaticRetries: 0,
  reservedUsdPerRequest: RESERVED_USD_PER_REQUEST,
  budgetUsd: BUDGET_USD,
  limitation:
    "Twenty cases on the November 2026 bank. Schema validity is not a semantic pass; review each selection.",
});
await save("entries", entries);

const key = (Deno.env.get("OPENAI_API_KEY") ?? "").trim();
if (!key) throw new Error("OPENAI_API_KEY is not set for this process.");
let dispatches = 0;
const records: Record<string, unknown>[] = [];
for (const [i, c] of cases.entries()) {
  let meta: Record<string, unknown> = {};
  const fetcher: typeof fetch = async (input, init) => {
    if (
      String(input) !== "https://api.openai.com/v1/chat/completions" ||
      dispatches >= MAX_REQUESTS ||
      (dispatches + 1) * RESERVED_USD_PER_REQUEST > BUDGET_USD
    ) throw new Error("Dispatch budget guard");
    const body = JSON.parse(String(init?.body));
    if (body.model !== MODEL || body.store !== false || body.tools) {
      throw new Error("Request guard");
    }
    dispatches++;
    const response = await fetch(input, init);
    meta.httpStatus = response.status;
    const text = await response.text();
    if (text.length > 32768) throw new Error("Oversized response");
    if (response.ok) {
      const data = JSON.parse(text);
      meta = {
        ...meta,
        model: data.model,
        usage: data.usage,
        finishReason: data.choices?.[0]?.finish_reason,
      };
    }
    return new Response(response.ok ? text : null, {
      status: response.status,
      headers: { "content-type": "application/json" },
    });
  };
  const started = Date.now();
  let record: Record<string, unknown>;
  try {
    const selection = await selectWithOpenAi(entries[i], key, fetcher);
    const rendered = renderEvidenceSelection(selection, c);
    record = {
      caseId: c.id,
      questionId: c.questionId,
      outcome: rendered.nativeSelection.status,
      nativeSelection: selection,
      explanation: rendered.explanation,
      ...meta,
      latencyMs: Date.now() - started,
    };
  } catch {
    // No raw error text, credential or header is persisted.
    record = {
      caseId: c.id,
      questionId: c.questionId,
      outcome: "failed",
      ...meta,
    };
  }
  records.push(record);
  console.log(`${c.id}: ${record.outcome}`);
  if (record.outcome === "failed") break;
}
const usage = records.reduce<{ input: number; output: number }>(
  (sum, r) => {
    const u = r.usage as { prompt_tokens?: number; completion_tokens?: number };
    return {
      input: sum.input + (u?.prompt_tokens ?? 0),
      output: sum.output + (u?.completion_tokens ?? 0),
    };
  },
  { input: 0, output: 0 },
);
await save("results", { casesSha256, dispatches, usage, records });
console.log(
  `${dispatches} requests, ${
    records.filter((r) => r.outcome === "selected").length
  } selected; usage ${usage.input} input + ${usage.output} output tokens.`,
);
