import { validateTeachingClaims } from "./teaching_claims.ts";
import { EvaluationFailure, type Explanation } from "./groq.ts";
import { loadCases } from "./reference.ts";
const cases = await loadCases(),
  parts = cases[3],
  pairs = cases[6],
  line = cases[11],
  pie = cases[12];
const output = (c = parts): Explanation => ({
  status: "explained",
  selected_answer: c.selectedAnswer,
  correct_answer: c.correctAnswer,
  why_selected: "Bar siri berasingan dibandingkan.",
  why_correct: "Segmen bertindan membina jumlah dalam satu bar.",
  key_cues: ["Jumlah dan pecahan.", "Tugasan semasa."],
  self_check: "Apakah struktur data yang diminta?",
});
function assert(v: unknown): asserts v {
  if (!v) throw new Error("Assertion failed");
}
function rejected(raw: Explanation, c = parts) {
  try {
    validateTeachingClaims(raw, c);
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === "invalid_output");
    return;
  }
  throw new Error("Expected rejection.");
}
Deno.test("learner-state guesses are rejected in explanations and contextual cues", () => {
  for (
    const sentence of [
      "Pelajar mungkin keliru kerana lima zon lalu memilih pai berbanding.",
      "Anda menganggap semua bahagian memerlukan pai sendiri.",
      "Pelajar mungkin memilih pai kerana lima zon.",
    ]
  ) {
    rejected({ ...output(), why_selected: sentence });
    rejected({ ...output(), key_cues: [sentence, "Jumlah keseluruhan."] });
  }
});
Deno.test("task-based comparison is allowed without guessing why a learner chose an answer", () => {
  const raw = {
    ...output(),
    why_selected:
      "Pilihan ini tidak tepat kerana tugasan meminta jumlah dan pecahan dalam satu bar.",
  };
  assert(validateTeachingClaims(raw, parts) === raw);
});
Deno.test("zero is fixed while series values may move relative to it", () => {
  rejected({
    ...output(line),
    why_selected: "Penekanan terhadap turun naik aras sifar.",
  }, line);
  assert(
    validateTeachingClaims({
      ...output(line),
      why_selected:
        "Nilai siri turun naik relatif kepada aras sifar yang tetap.",
    }, line),
  );
});
Deno.test("stacked component segments use bertindan and preserve explicit terminology correction", () => {
  rejected({
    ...output(),
    why_correct: "Komponen menggunakan segmen bertindih dalam satu bar.",
  });
  assert(
    validateTeachingClaims({
      ...output(),
      why_correct: "Segmen bertindan, bukan segmen bertindih, membina jumlah.",
    }, parts),
  );
});
Deno.test("overlapping observations remain a valid concept rather than a spelling rewrite", () => {
  const raw = {
    ...output(),
    key_cues: [
      "Siri pemerhatian bertindih tidak membina jumlah unik.",
      "Dua kumpulan data berasingan.",
    ],
  };
  assert(validateTeachingClaims(raw, parts) === raw);
});
Deno.test("an unrelated penindikan substitution is rejected without rewriting the original", () => {
  const raw = {
      ...output(pairs),
      why_correct: "Bar berasingan tanpa penindikan.",
    },
    before = JSON.stringify(raw);
  rejected(raw, pairs);
  assert(JSON.stringify(raw) === before);
});
Deno.test("a word actually present as question data is not globally banned", () => {
  const c = {
    ...parts,
    questionText: "Bilangan perkhidmatan penindikan mengikut kategori.",
  };
  assert(
    validateTeachingClaims({
      ...output(c),
      key_cues: [
        "Bilangan perkhidmatan penindikan.",
        "Satu tahun pemerhatian.",
      ],
    }, c),
  );
});
Deno.test("penindasan is rejected as a graph operation without silently repairing output", () => {
  const raw = {
    ...output(pairs),
    why_selected:
      "Tugasan tidak memerlukan penindasan dua suku menjadi satu jumlah.",
  };
  const before = JSON.stringify(raw);
  rejected(raw, pairs);
  assert(JSON.stringify(raw) === before);
  assert(
    validateTeachingClaims({
      ...raw,
      why_selected:
        "Dua suku dibandingkan berasingan, bukan ditindankan menjadi satu jumlah.",
    }, pairs),
  );
});
Deno.test("penindasan remains permitted when it is the actual subject of the question", () => {
  const c = {
    ...parts,
    questionText: "Bilangan aduan penindasan mengikut kategori dan tahun.",
  };
  assert(
    validateTeachingClaims({
      ...output(c),
      key_cues: ["Bilangan aduan penindasan", "Kategori dan tahun"],
    }, c),
  );
});
Deno.test("tong is not several separate pies stacked on a vertical axis", () => {
  for (
    const text of [
      "Tong menggunakan pai berasingan secara menegak.",
      "Tong menggunakan pai berasingan pada paksi menegak.",
      "Tong menyusun beberapa pai berasingan bertingkat.",
    ]
  ) rejected({ ...output(pie), why_selected: text }, pie);
  assert(
    validateTeachingClaims({
      ...output(pie),
      why_selected:
        "Permukaan pai menunjukkan satu pengelasan; bahagian menegak menunjukkan pengelasan lain bagi keseluruhan sama.",
    }, pie),
  );
});
Deno.test("separate pies stay valid when describing comparing-pie media", () => {
  const c = cases[19];
  assert(
    validateTeachingClaims({
      ...output(c),
      why_selected:
        "Carta pai berbanding menggunakan pai berasingan bagi setiap keseluruhan.",
    }, c),
  );
});
Deno.test("pyramid compound may compare part values but does not combine them in one total bar", () => {
  rejected({
    ...output(pairs),
    why_selected: "Kompaun gagal menunjukkan pecahan bidang pada setiap sisi.",
  }, pairs);
  assert(
    validateTeachingClaims({
      ...output(pairs),
      why_selected:
        "Kompaun tidak dapat menunjukkan pecahan dalam satu bar; nilai setiap bidang dibandingkan sebagai bar berasingan.",
    }, pairs),
  );
});
Deno.test("teaching guard preserves abstention and the existing anchor/schema rejection", () => {
  const raw = {
    ...output(),
    status: "insufficient_reference" as const,
    why_selected: "",
    why_correct: "",
    key_cues: [],
    self_check: "",
  };
  assert(validateTeachingClaims(raw, parts) === raw);
  rejected({ ...output(), correct_answer: "Other" });
});
