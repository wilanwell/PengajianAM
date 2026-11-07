import { EvaluationFailure, type Explanation } from "./groq.ts";
import { cleanTechnicalSpelling } from "./language_cleanup.ts";
import type { ReferenceCase } from "./reference.ts";
const c: ReferenceCase = {
  id: "abk-eval-01",
  questionId: "synthetic",
  selectedAnswer: "Kompaun",
  correctAnswer: "Komponen",
  questionText: "Jumlah dan pecahan.",
  options: ["Kompaun", "Komponen", "A", "B"],
  referenceExplanation: "Bertindan.",
  decisiveClue: "Jumlah bersama pecahan.",
  conceptId: "parts",
  conceptTitle: "Jumlah dan pecahan",
  reviewFocus: "Spelling only",
  cues: [],
  ambiguityPolicy: {},
};
const output = (): Explanation => ({
  status: "explained",
  selected_answer: "Kompaun",
  correct_answer: "Komponen",
  why_selected: "Bar berasingan bagi setiap siri.",
  why_correct: "Bar komponen menindakan bahagian dalam satu bar.",
  key_cues: ["Bahagian ditindakan.", "Jumlah bersama pecahan."],
  self_check: "Adakah bahagian ditindakan dalam satu bar?",
});
function assert(v: unknown): asserts v {
  if (!v) throw new Error("Assertion failed");
}
Deno.test("spelling cleanup fixes whole words without mutating original responses or answer anchors", () => {
  const raw = output();
  const frozen = JSON.stringify(raw);
  const fixed = cleanTechnicalSpelling(raw, c);
  assert(fixed.changes.length === 3);
  assert(fixed.explanation.why_correct.includes("menindankan"));
  assert(fixed.explanation.self_check.includes("ditindankan"));
  assert(
    fixed.explanation.correct_answer === raw.correct_answer &&
      fixed.explanation.selected_answer === raw.selected_answer,
  );
  assert(JSON.stringify(raw) === frozen);
});
Deno.test("spelling cleanup does not repair factual claims, remove labels or change numbers", () => {
  const raw = output();
  raw.why_selected =
    "reference_media: bar kompaun menggunakan satu bar bagi 2023.";
  const fixed = cleanTechnicalSpelling(raw, c);
  assert(fixed.explanation.why_selected === raw.why_selected);
});
Deno.test("spelling cleanup respects token boundaries and leaves valid graph terms unchanged", () => {
  const raw = output();
  raw.why_correct =
    "menindakannya _menindakan menindakan2 menindih bertindih bertindan";
  assert(
    cleanTechnicalSpelling(raw, c).explanation.why_correct === raw.why_correct,
  );
});
Deno.test("spelling cleanup preserves capitalisation", () => {
  const raw = output();
  raw.why_correct = "Menindakan MENINDAKAN Ditindakan DITINDAKAN";
  assert(
    cleanTechnicalSpelling(raw, c).explanation.why_correct ===
      "Menindankan MENINDANKAN Ditindankan DITINDANKAN",
  );
});

Deno.test("double-k technical spelling variants are corrected without changing valid tindak words", () => {
  const raw = output();
  raw.why_correct =
    "menindakkan ditindakkan menindak tindak menindakkannya _ditindakkan";
  assert(
    cleanTechnicalSpelling(raw, c).explanation.why_correct ===
      "menindankan ditindankan menindak tindak menindakkannya _ditindakkan",
  );
});

Deno.test("the graph-specific menindang typo is corrected only before pecahan, preserving negation", () => {
  const raw = output();
  raw.why_correct =
    "Tanpa menindang pecahan; menindang data kekal untuk semakan.";
  const result = cleanTechnicalSpelling(raw, c);
  assert(
    result.explanation.why_correct ===
      "Tanpa menindankan pecahan; menindang data kekal untuk semakan.",
  );
});
Deno.test("spelling cleanup revalidates and withholds an output that would exceed the existing limit", () => {
  const raw = output();
  raw.why_correct = "x".repeat(689) + " menindakan";
  assert(raw.why_correct.length === 700);
  try {
    cleanTechnicalSpelling(raw, c);
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === "invalid_output");
    return;
  }
  throw new Error(
    "Expected the unchanged output limit to reject expanded text",
  );
});

Deno.test("Malay relative-kepada spelling correction preserves meaning, negation and immutable raw cues", () => {
  const raw = output();
  raw.key_cues = [
    "Tidak relative kepada sifar pada 2024.",
    "Relative kepada sifar; RELATIVE KEPADA sifar.",
  ];
  const before = JSON.stringify(raw), result = cleanTechnicalSpelling(raw, c);
  assert(
    result.explanation.key_cues[0] === "Tidak relatif kepada sifar pada 2024.",
  );
  assert(
    result.explanation.key_cues[1] ===
      "Relatif kepada sifar; RELATIF KEPADA sifar.",
  );
  assert(JSON.stringify(raw) === before);
  assert(
    result.changes.filter((v) => v.from.toLowerCase() === "relative").length ===
      3,
  );
});

Deno.test("relative correction requires the exact Malay phrase and whole-token boundaries", () => {
  const raw = output();
  raw.why_selected =
    "relative to zero; a relative; relatives kepada; _relative kepada; relative2 kepada; relatif kepada";
  assert(
    cleanTechnicalSpelling(raw, c).explanation.why_selected ===
      raw.why_selected,
  );
});
