import { loadCases } from "./ai_evaluation/reference.ts";
import {
  evidenceChoices,
  makeEvidenceRequest,
} from "./ai_evaluation/evidence_selection.ts";
const cases = await loadCases();
const baseline = JSON.parse(
  await Deno.readTextFile(
    "build/release-checks/gemini-abk-evidence-v1/cases.json",
  ),
);
const entries = cases.map((c) => {
  const tested = baseline.find((v: { id: string }) => v.id === c.id);
  if (
    !tested ||
    ["questionText", "correctAnswer", "selectedAnswer"].some((k) =>
      tested[k] !== c[k as keyof typeof c]
    )
  ) throw new Error("Untested content: " + c.id);
  const request = makeEvidenceRequest(c, "openai/gpt-oss-120b");
  return {
    questionId: c.questionId,
    selectedAnswer: c.selectedAnswer,
    questionText: c.questionText,
    correctAnswer: c.correctAnswer,
    system: request.system_instruction,
    input: request.input,
    choices: evidenceChoices(c),
    schema: request.response_format.schema,
  };
});
const catalog = { version: "abk-ai-evidence-2026-10-29-v1", entries };
await Deno.mkdir("supabase/functions/practice-ai", { recursive: true });
await Deno.writeTextFile(
  "supabase/functions/practice-ai/catalog.json",
  JSON.stringify(catalog, null, 2) + "\n",
);
await Deno.writeTextFile(
  "assets/personal_practice/abk_ai_catalog.json",
  JSON.stringify(
    {
      version: catalog.version,
      entries: entries.map((
        { questionId, selectedAnswer, questionText, correctAnswer },
      ) => ({ questionId, selectedAnswer, questionText, correctAnswer })),
    },
    null,
    2,
  ) + "\n",
);
console.log(
  `${entries.length} previously evaluated question/answer pairs packaged; no API calls.`,
);
