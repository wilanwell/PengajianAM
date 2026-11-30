// Packages the AI evidence catalogue from a completed live evaluation.
// Only pairs that the run tested, unchanged, and that returned a valid
// selection are packaged. No API calls.
//
// Run: deno run --allow-read --allow-write=supabase/functions/practice-ai,assets/personal_practice tools/build_practice_ai_catalog.ts
import { loadCases } from "./ai_evaluation/reference.ts";
import {
  evidenceChoices,
  makeEvidenceRequest,
} from "./ai_evaluation/evidence_selection.ts";

const RUN = "build/release-checks/openai-abk-evidence-v2";
const VERSION = "abk-ai-evidence-2026-11-11-v2";
const read = async (name: string) =>
  JSON.parse(await Deno.readTextFile(`${RUN}/${name}.json`));
const tested = await read("entries") as Array<Record<string, unknown>>;
const { records } = await read("results") as {
  records: Array<{ questionId: string; outcome: string }>;
};
const passed = new Set(
  records.filter((r) => r.outcome === "selected").map((r) => r.questionId),
);
const entries = (await loadCases()).flatMap((c) => {
  const request = makeEvidenceRequest(c, "gpt-6-luna");
  const entry = {
    questionId: c.questionId,
    selectedAnswer: c.selectedAnswer,
    questionText: c.questionText,
    correctAnswer: c.correctAnswer,
    system: request.system_instruction,
    input: request.input,
    choices: evidenceChoices(c),
    schema: request.response_format.schema,
  };
  const run = tested.find((t) => t.questionId === c.questionId);
  if (!run || JSON.stringify(run) !== JSON.stringify(entry)) {
    throw new Error("Untested or changed content: " + c.id);
  }
  return passed.has(c.questionId) ? [entry] : [];
});
if (entries.length === 0) throw new Error("No case passed the live run.");
const catalog = { version: VERSION, entries };
await Deno.writeTextFile(
  "supabase/functions/practice-ai/catalog.json",
  JSON.stringify(catalog, null, 2) + "\n",
);
await Deno.writeTextFile(
  "assets/personal_practice/abk_ai_catalog.json",
  JSON.stringify(
    {
      version: VERSION,
      entries: entries.map((
        { questionId, selectedAnswer, questionText, correctAnswer },
      ) => ({ questionId, selectedAnswer, questionText, correctAnswer })),
    },
    null,
    2,
  ) + "\n",
);
console.log(
  `${entries.length} of ${tested.length} live-tested pairs packaged; no API calls.`,
);
