import { loadCases } from "./reference.ts";
import { loadProspectiveCases } from "./prospective.ts";
import {
  referenceAnchoredExplanation,
  reviewedSelfCheck,
} from "./reference_anchored.ts";
import { systemPromptFor } from "./prompt.ts";
import {
  EvaluationFailure,
  type Explanation,
  validateExplanation,
} from "./groq.ts";
const originals = await loadCases();
const prospective = await loadProspectiveCases();
const cases = [...originals, ...prospective];
function assert(v: unknown): asserts v {
  if (!v) throw new Error("Assertion failed");
}
const raw = (c: typeof cases[number]): Explanation => ({
  status: "explained",
  correct_answer: c.correctAnswer,
  selected_answer: c.selectedAnswer,
  why_selected: "Takrif pilihan.",
  why_correct: "Takrif rujukan.",
  key_cues: ["Petunjuk pertama.", "Petunjuk kedua."],
  self_check: "Adakah anda faham?",
});
Deno.test("all forty reviewed self-checks are structural, bounded, immutable and supported", () => {
  for (const c of cases) {
    const r = raw(c), before = JSON.stringify(r), q = reviewedSelfCheck(c);
    assert(
      q.length <= 240 && q.endsWith("?") && (q.match(/\?/g) ?? []).length === 1,
    );
    assert(!/anda faham|anda keliru|paksi [xy]|202\d|201\d/i.test(q));
    const result = referenceAnchoredExplanation(r, c);
    validateExplanation(result.explanation, c);
    assert(result.explanation.self_check === q && JSON.stringify(r) === before);
  }
});
Deno.test("count and rate series use neutral contrasts without inventing denominators", () => {
  for (const c of [originals[1], prospective[2]]) {
    const text =
      referenceAnchoredExplanation(raw(c), c).explanation.why_selected;
    assert(
      text.includes("satu siri nilai") &&
        !text.includes("berpenyebut kategori berasingan"),
    );
    assert(
      !systemPromptFor(c).includes(
        "Item memberikan satu kadar berpenyebut berasingan",
      ),
    );
  }
});
Deno.test("comparing pie prompts support same-year populations and three separate wholes", () => {
  for (const c of [prospective[17], prospective[19]]) {
    const prompt = systemPromptFor(c);
    assert(
      prompt.includes("kumpulan pada tahun yang sama atau beberapa tahun"),
    );
    assert(!prompt.includes("Bagi item dua tahun ini"));
    const text =
      referenceAnchoredExplanation(raw(c), c).explanation.why_selected;
    assert(
      text.includes("setiap keseluruhan") && !/dua pai|dua tahun/.test(text),
    );
  }
});
Deno.test("signed line self-check targets zero rather than horizontal-versus-vertical axes", () => {
  for (const c of [originals[11], prospective[15]]) {
    const q = reviewedSelfCheck(c);
    assert(
      q.includes("relatif kepada aras sifar") &&
        !/paksi|kompaun.*tidak boleh/.test(q),
    );
  }
});
Deno.test("reference rendering still rejects malformed self-checks before replacing them", () => {
  const c = originals[19];
  try {
    referenceAnchoredExplanation({
      ...raw(c),
      self_check: "Satu soalan? Diikuti arahan.",
    }, c);
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === "invalid_output");
    return;
  }
  throw new Error("Malformed raw output was salvaged");
});
