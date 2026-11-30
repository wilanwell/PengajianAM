import { selectWithOpenAi } from "../../supabase/functions/practice-ai/provider.ts";
import {
  evidenceChoices,
  makeEvidenceRequest,
  renderEvidenceSelection,
} from "./evidence_selection.ts";
import type { ReferenceCase } from "./reference.ts";

const OUT = "build/release-checks/openai-abk-evidence-v1";
const BASE = "build/release-checks/gemini-abk-evidence-v1";
const KEY = Deno.env.get("ABK_EVAL_KEY_FILE") ?? "";
if (!KEY) throw new Error("Set ABK_EVAL_KEY_FILE to a key file outside the repository.");
const digest = async (text: string) =>
  Array.from(
    new Uint8Array(
      await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)),
    ),
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");
const save = (name: string, data: unknown) =>
  Deno.writeTextFile(
    `${OUT}/${name}.json`,
    JSON.stringify(data, null, 2) + "\n",
    { createNew: true },
  );
const casesText = await Deno.readTextFile(`${BASE}/cases.json`);
const cases = JSON.parse(casesText) as Array<ReferenceCase & { suite: string }>;
const old = JSON.parse(await Deno.readTextFile(`${BASE}/flow-report.json`));
const prepared = JSON.parse(
  await Deno.readTextFile(
    "build/release-checks/openai-abk-evidence-v1-preparation/plan.json",
  ),
);
if (
  await digest(casesText) !== prepared.baselineSha256 || cases.length !== 60 ||
  new Set(cases.map((c) => c.id)).size !== 60
) throw new Error("Baseline changed");
const entries = cases.map((c) => {
  const req = makeEvidenceRequest(c, "gpt-6-luna");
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
    throw new Error("Oversized request");
  }
  // Check every valid ordered pair, not just the model's eventual selection.
  const before = old.results.find((r: { caseId: string }) =>
    r.caseId === c.id
  ).explanation;
  for (const a of entry.choices) {
    for (const b of entry.choices) {
      if (a.id !== b.id) {
        const result = renderEvidenceSelection(
          { status: "selected", cue_ids: [a.id, b.id] },
          c,
        ).explanation;
        for (
          const f of [
            "correct_answer",
            "selected_answer",
            "why_correct",
            "why_selected",
            "self_check",
          ] as const
        ) if (result[f] !== before[f]) throw new Error("Reference drift");
      }
    }
  }
  return entry;
});
if (Deno.args.join(" ") !== "--live") {
  console.log(
    "60-case preflight passed; all factual fields unchanged for every allowed pair; no API calls.",
  );
  Deno.exit(0);
}
await Deno.mkdir(`${OUT}/journal`, { recursive: true });
// Exclusive creation refuses any repeat run, including after a partial failure.
await save("preregistration", {
  at: new Date().toISOString(),
  model: "gpt-6-luna",
  casesSha256: await digest(casesText),
  maximumRequests: 60,
  automaticRetries: 0,
  approvedBudgetUsd: 5,
  reservationUsdPerRequest: 0.01,
  maximumReservedUsd: 0.60,
  costBasis:
    "At verified Standard prices, <=20KB serialized prompt and 1200 completion-token cap. US$0.01 reservation per request exceeds the conservative input-byte bound plus framing allowance; no tools or premium tier requested.",
  priceUrl: "https://developers.openai.com/api/docs/models/gpt-6-luna",
  rubric:
    "Two relevant, complementary exact-source cues; compare with the full question and reviewed contrast. Schema validity alone is not a semantic pass.",
  limitation:
    "Same 60 previously exposed development cases; not an independent holdout or free explanation generation test.",
  appActivation: false,
  teacherReview: "not_required_by_user",
});
await save("cases", cases);
await save("entries", entries);
const records: unknown[] = [];
let dispatches = 0, stopped = false, key = "";
try {
  key = (await Deno.readTextFile(KEY)).trim();
  if (!key.startsWith("sk-")) throw new Error("Missing API credential");
  for (const [i, c] of cases.entries()) {
    let responseMeta: Record<string, unknown> = {};
    const fetcher: typeof fetch = async (input, init) => {
      if (
        String(input) !== "https://api.openai.com/v1/chat/completions" ||
        dispatches >= 60 || (dispatches + 1) * 0.01 > 5
      ) throw new Error("Dispatch budget guard");
      const body = JSON.parse(String(init?.body));
      if (
        body.model !== "gpt-6-luna" || body.max_completion_tokens !== 1200 ||
        body.store !== false || body.tools || body.service_tier ||
        new TextEncoder().encode(String(init?.body)).length > 20000
      ) throw new Error("Request guard");
      await save(`journal/dispatch-${String(i + 1).padStart(2, "0")}`, {
        caseId: c.id,
        at: new Date().toISOString(),
        reservedUsd: 0.01,
      });
      dispatches++;
      const response = await fetch(input, init);
      responseMeta.httpStatus = response.status;
      if (!response.ok) {
        await response.body?.cancel();
        return new Response(null, { status: response.status });
      }
      const reader = response.body?.getReader();
      if (!reader) throw new Error("Empty response");
      let size = 0;
      const chunks: Uint8Array[] = [];
      try {
        while (true) {
          const { done, value } = await reader.read();
          if (done) break;
          size += value.length;
          if (size > 32768) {
            await reader.cancel();
            throw new Error("Oversized response");
          }
          chunks.push(value);
        }
      } finally {
        reader.releaseLock();
      }
      const bytes = new Uint8Array(size);
      let offset = 0;
      for (const part of chunks) {
        bytes.set(part, offset);
        offset += part.length;
      }
      const data = JSON.parse(new TextDecoder().decode(bytes));
      responseMeta = {
        ...responseMeta,
        model: data.model,
        usage: data.usage,
        finishReason: data.choices?.[0]?.finish_reason,
      };
      return new Response(bytes, {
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
        suite: c.suite,
        outcome: rendered.nativeSelection.status,
        nativeSelection: selection,
        explanation: rendered.explanation,
        provenance: rendered.provenance,
        ...responseMeta,
        latencyMs: Date.now() - started,
      };
    } catch {
      // No raw error, credential, authorization header, or provider error text is persisted.
      record = {
        caseId: c.id,
        suite: c.suite,
        outcome: "failed",
        ...responseMeta,
        latencyMs: Date.now() - started,
      };
      stopped = true;
    }
    records.push(record);
    await save(`journal/result-${String(i + 1).padStart(2, "0")}`, record);
    console.log(
      `${i + 1}/60 ${c.id}: ${record.outcome}; HTTP ${
        responseMeta.httpStatus ?? "none"
      }; no retry`,
    );
    if (stopped) break;
    if (i < 59) await new Promise((resolve) => setTimeout(resolve, 500));
  }
} finally {
  key = "";
  let credentialFileRemoved = true;
  try {
    await Deno.remove(KEY);
  } catch (e) {
    if (!(e instanceof Deno.errors.NotFound)) {
      credentialFileRemoved = false;
      Deno.exitCode = 1;
    }
  }
  await save("results", { dispatches, results: records });
  await save("completion", {
    dispatches,
    stopped,
    completedCases: records.length,
    at: new Date().toISOString(),
    credentialFileRemoved,
    automaticRetries: 0,
    semanticReview: "pending",
    appActivated: false,
  });
}
if (stopped) Deno.exitCode = 1;
