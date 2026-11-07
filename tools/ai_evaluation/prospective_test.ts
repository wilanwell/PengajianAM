import { loadProspectiveCases } from "./prospective.ts";
import { type Bank, loadCases } from "./reference.ts";
import { type Explanation, makeRequest, MODELS } from "./groq.ts";
import { referenceAnchoredExplanation } from "./reference_anchored.ts";

const cases = await loadProspectiveCases();
function assert(v: unknown): asserts v {
  if (!v) throw new Error("Assertion failed");
}
Deno.test("prospective set has twenty unique new cases across all seven concepts", async () => {
  const old = await loadCases();
  const bank = JSON.parse(
    await Deno.readTextFile(
      new URL("../../content/semester2/question-bank.json", import.meta.url),
    ),
  ) as Bank;
  const normalise = (s: string) =>
    s.toLocaleLowerCase().replace(/[^\p{L}\p{N}]/gu, "");
  const bankTexts = new Set(
    bank.questions.map((c) => normalise(c.questionText)),
  );
  assert(cases.length === 20 && new Set(cases.map((c) => c.id)).size === 20);
  assert(new Set(cases.map((c) => c.conceptId)).size === 7);
  assert(cases.every((c) => !bankTexts.has(normalise(c.questionText))));
  assert(
    cases.every((c) =>
      !old.some((o) => o.id === c.id || o.questionId === c.questionId)
    ),
  );
});
Deno.test("prospective review rubric is not sent to the provider", () => {
  for (const c of cases) {
    const payload = JSON.parse(makeRequest(c, MODELS[1]).messages[1].content);
    assert(
      payload.question === c.questionText &&
        payload.correct_answer === c.correctAnswer,
    );
    assert(!("mustPreserve" in payload) && !("mustNotClaim" in payload));
    assert(!("referenceExplanation" in payload) && !("reviewFocus" in payload));
    assert(payload.facts.length === 2);
  }
});
Deno.test("twenty prospective media pairs are supported without changing the frozen renderer", () => {
  for (const c of cases) {
    const raw: Explanation = {
      status: "explained",
      correct_answer: c.correctAnswer,
      selected_answer: c.selectedAnswer,
      why_selected: "Takrif contoh untuk prapemeriksaan struktur.",
      why_correct: "Takrif contoh untuk prapemeriksaan struktur.",
      key_cues: ["Petunjuk pertama.", "Petunjuk kedua."],
      self_check: "Apakah struktur data?",
    };
    const flow = referenceAnchoredExplanation(raw, c);
    assert(flow.explanation.status === "explained");
    // Support/schema is not a claim that the rendered assertions fit the new case.
    assert(flow.explanation.correct_answer === c.correctAnswer);
  }
});
