import {
  referenceAnchoredExplanation,
  reviewedSelfCheck,
} from "./reference_anchored.ts";
import { loadCases } from "./reference.ts";
import type { ReferenceCase } from "./reference.ts";
import { EvaluationFailure, type Explanation, makeRequest } from "./groq.ts";
const cases = await loadCases();
const output = (c: ReferenceCase): Explanation => ({
  status: "explained",
  selected_answer: c.selectedAnswer,
  correct_answer: c.correctAnswer,
  why_selected:
    "reference_media: Semua bar hanya mempunyai nilai tidak bertanda.",
  why_correct: "Semua graf lain mustahil melintasi sifar.",
  key_cues: ["Semak unit soalan.", "Semak hubungan data."],
  self_check: "Apakah struktur data yang diminta?",
});
function assert(v: unknown): asserts v {
  if (!v) throw new Error("Assertion failed");
}
Deno.test("all twenty comparisons render reviewed definitions, preserve model cues and discard untrusted fact claims", () => {
  for (const c of cases) {
    const raw = output(c),
      before = JSON.stringify(raw),
      r = referenceAnchoredExplanation(raw, c);
    const facts = JSON.parse(makeRequest(c).messages[1].content).facts;
    assert(r.explanation.why_selected.includes(facts[0].definition));
    assert(r.explanation.why_correct.includes(facts[1].definition));
    assert(
      !r.explanation.why_selected.includes("reference_media") &&
        !r.explanation.why_selected.includes("tidak bertanda"),
    );
    assert(!r.explanation.why_correct.includes("mustahil"));
    assert(
      JSON.stringify(r.explanation.key_cues) === JSON.stringify(raw.key_cues) &&
        r.explanation.self_check === reviewedSelfCheck(c) &&
        r.provenance.self_check === "reviewed_structural_question",
    );
    assert(
      r.explanation.correct_answer === c.correctAnswer &&
        r.explanation.selected_answer === c.selectedAnswer,
    );
    assert(JSON.stringify(raw) === before);
  }
});
Deno.test("unreviewed comparison pairs fail closed instead of displaying raw generated facts", () => {
  const c = { ...cases[2], selectedAnswer: "Graf bar mudah (tunggal)" };
  try {
    referenceAnchoredExplanation(output(c), c);
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === "configuration");
    return;
  }
  throw new Error("Expected unsupported pair to be withheld");
});
Deno.test("model abstention remains withheld instead of being turned into fabricated useful content", () => {
  const raw = {
    ...output(cases[0]),
    status: "insufficient_reference" as const,
    why_selected: "",
    why_correct: "",
    key_cues: [],
    self_check: "",
  };
  assert(referenceAnchoredExplanation(raw, cases[0]).explanation === raw);
});
Deno.test("reference rendering does not repair mismatched answer anchors", () => {
  const raw = { ...output(cases[0]), correct_answer: "Other" };
  try {
    referenceAnchoredExplanation(raw, cases[0]);
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === "invalid_output");
    return;
  }
  throw new Error("Expected anchor mismatch to be rejected");
});
Deno.test("line crossing zero stays technically possible and signed bars are not redefined as unsigned", () => {
  const line = cases.find((c) => c.id === "abk-eval-12")!,
    bar = cases.find((c) => c.id === "abk-eval-19")!;
  assert(
    /boleh.*sifar/.test(
      referenceAnchoredExplanation(output(line), line).explanation.why_selected,
    ),
  );
  const text =
    referenceAnchoredExplanation(output(bar), bar).explanation.why_selected;
  assert(
    !text.includes("tidak bertanda") &&
      text.includes("tidak membentuk pecahan satu jumlah"),
  );
});
