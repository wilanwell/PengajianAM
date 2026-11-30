import {
  EvaluationFailure,
  type Explanation,
  validateExplanation,
} from "./groq.ts";
import { groundingFor } from "./grounding.ts";
import type { ReferenceCase } from "./reference.ts";

export const REFERENCE_MODE = "reviewed-facts-and-self-check-with-ai-cues-v2";

/** Supported editorial comparison families only. No case-ID rules or model-written capability claims. */
function contrast(c: ReferenceCase): string {
  const right = c.correctAnswer, picked = c.selectedAnswer;
  if (c.conceptId === "series" && right === "Graf bar mudah (tunggal)") {
    if (picked === "Graf bar kompaun") {
      return "Tugasan ini hanya mempunyai satu siri bagi setiap kategori, jadi beberapa siri kompaun tidak diperlukan.";
    }
    if (picked === "Carta pai berbanding") {
      return "Tugasan meminta perbandingan satu siri nilai antara kategori, bukan paparan komposisi bagi beberapa keseluruhan.";
    }
    // Added 2026-11-11 for the one-sentence media bank; teacher review pending.
    if (picked === "Graf bar komponen") {
      return "Tugasan meminta satu nilai bagi setiap kategori, bukan bahagian yang ditindan untuk membina satu jumlah.";
    }
  }
  if (
    c.conceptId === "parts" &&
    ((right === "Graf bar komponen" && picked === "Graf bar kompaun") ||
      (right === "Graf garis komponen" && picked === "Graf garis kompaun"))
  ) {
    return "Arahan meminta jumlah dan bahagian yang membinanya dipaparkan bersama, berbanding siri berasingan.";
  }
  if (c.conceptId === "units") {
    if (
      right === "Graf gabungan bar kompaun dan garis" &&
      ["Graf gabungan bar komponen dan garis", "Graf bar mudah (tunggal)"]
        .includes(picked)
    ) {
      return "Arahan meminta siri bagi ukuran pertama dibandingkan berasingan, bersama ukuran lain yang diwakili garis.";
    }
    if (
      right === "Graf gabungan bar komponen dan garis" &&
      picked === "Graf gabungan bar kompaun dan garis"
    ) {
      return "Arahan meminta jumlah serta pecahan ukuran pertama bersama, dengan ukuran lain dipaparkan sebagai garis.";
    }
  }
  if (c.conceptId === "pairs") {
    if (
      right === "Graf bar piramid komponen" &&
      picked === "Graf bar piramid kompaun"
    ) {
      return "Arahan meminta jumlah dan pecahan pada setiap sisi dipaparkan bersama.";
    }
    if (
      right === "Graf bar piramid kompaun" &&
      picked === "Graf bar piramid komponen"
    ) {
      return "Arahan meminta siri bar pada setiap sisi dibandingkan berasingan, bukannya ditindankan menjadi jumlah.";
    }
  }
  if (
    c.conceptId === "age" && right === "Graf histogram piramid" &&
    picked === "Graf bar piramid komponen"
  ) {
    return "Arahan meminta bilangan mengikut kelas umur berurutan sama lebar, bukan pecahan tambahan yang membina jumlah dalam setiap kelas.";
  }
  if (c.conceptId === "change") {
    if (right === "Graf garis memesong" && picked === "Graf garis kompaun") {
      return "Garis kompaun juga boleh melintasi sifar; pilihan rujukan menekankan aras sifar bagi nilai bertanda dalam tugasan ini.";
    }
    if (right === "Graf bar memesong" && picked === "Graf bar kompaun") {
      return "Tugasan meminta satu kadar perubahan bagi setiap kategori dan tempoh perbandingan, bukannya memplot dua nilai asal.";
    }
    if (right === "Graf bar memesong" && picked === "Graf bar komponen") {
      return "Kadar perubahan dalam tugasan ini tidak membentuk pecahan satu jumlah dan perlu dinilai mengikut arah terhadap sifar.";
    }
  }
  if (c.conceptId === "composition") {
    if (right === "Carta pai mudah" && picked === "Carta pai berbanding") {
      return "Arahan hanya mempunyai satu keseluruhan pada satu masa, maka satu pai mencukupi.";
    }
    if (
      right === "Carta pai berbanding" &&
      picked === "Carta pai bertingkat (tong/silinder)"
    ) {
      return "Arahan membandingkan keseluruhan berasingan, maka satu pai diperlukan bagi setiap keseluruhan.";
    }
    if (
      right === "Carta pai bertingkat (tong/silinder)" &&
      picked === "Carta pai berbanding"
    ) {
      return "Arahan mengelaskan populasi dan keseluruhan yang sama dalam dua cara, bukan membandingkan keseluruhan berasingan.";
    }
  }
  throw new EvaluationFailure("configuration");
}

/** Reviewed structural questions: no case IDs, guessed measures, years or learner motives. */
export function reviewedSelfCheck(c: ReferenceCase): string {
  contrast(c); // Unsupported comparison families must fail closed.
  switch (c.conceptId) {
    case "series":
      return c.selectedAnswer === "Carta pai berbanding"
        ? "Adakah tugasan meminta perbandingan satu nilai bagi setiap kategori atau komposisi bagi beberapa keseluruhan?"
        : "Adakah setiap kategori mempunyai satu nilai untuk dibandingkan atau beberapa siri nilai berasingan?";
    case "parts":
      return c.correctAnswer.includes("garis")
        ? "Adakah sempadan garis menunjukkan nilai siri sendiri atau jumlah kumulatif bahagian?"
        : "Adakah bahagian data perlu membina satu jumlah yang dipaparkan bersama, atau dibandingkan sebagai siri berasingan?";
    case "units":
      return c.correctAnswer === "Graf gabungan bar komponen dan garis"
        ? "Adakah bar perlu menunjukkan jumlah bersama pecahan, sementara garis menunjukkan ukuran kedua?"
        : "Adakah ukuran pertama perlu dibandingkan sebagai siri bar berasingan, dan apakah ukuran yang diwakili garis?";
    case "pairs":
      return "Adakah bar pada setiap sisi dibandingkan secara berasingan atau ditindankan untuk membina jumlah kumpulan?";
    case "age":
      return "Adakah bar kelas umur berurutan dirapatkan pada setiap sisi, atau segmen bahagian ditindankan dalam satu bar?";
    case "change":
      return c.correctAnswer.includes("garis")
        ? "Bagaimanakah setiap siri menunjukkan nilai positif dan negatif relatif kepada aras sifar?"
        : c.selectedAnswer === "Graf bar kompaun"
        ? "Adakah tugasan memerlukan satu kadar perubahan terbitan bagi setiap kategori, atau dua nilai asal yang dibandingkan?"
        : "Adakah kadar perubahan itu bahagian yang boleh ditambah menjadi satu jumlah, atau nilai bertanda relatif sifar?";
    case "composition":
      return c.correctAnswer === "Carta pai mudah"
        ? "Adakah data memberikan satu keseluruhan sahaja atau beberapa keseluruhan untuk dibandingkan?"
        : c.correctAnswer === "Carta pai berbanding"
        ? "Adakah data mewakili beberapa keseluruhan berasingan atau dua pengelasan bagi populasi yang sama?"
        : "Adakah kedua-dua pengelasan merujuk populasi dan keseluruhan yang sama pada masa yang sama?";
  }
}

/** Internal prototype: reviewed definitions, contrasts and self-check; AI supplies contextual cues only. */
export function referenceAnchoredExplanation(
  raw: Explanation,
  c: ReferenceCase,
) {
  validateExplanation(raw, c);
  if (raw.status !== "explained") {
    return {
      mode: REFERENCE_MODE,
      explanation: raw,
      provenance: { status: "model_withheld" },
    };
  }
  const facts = groundingFor(c);
  const definition = (s: string) =>
    s.replace(
      "Bagi kes ujian semasa yang menggunakan kelas berurutan sama lebar, bar kelas bersebelahan dirapatkan.",
      "Bagi kelas umur berurutan sama lebar, bar kelas dirapatkan pada setiap sisi.",
    );
  const explanation: Explanation = {
    ...raw,
    why_selected: `${c.selectedAnswer}: ${
      definition(facts.selected_media.structure)
    } ${contrast(c)}`,
    why_correct: `${c.correctAnswer}: ${
      definition(facts.reference_media.structure)
    }`,
    key_cues: [...raw.key_cues],
    self_check: reviewedSelfCheck(c),
  };
  validateExplanation(explanation, c);
  return {
    mode: REFERENCE_MODE,
    explanation,
    provenance: {
      why_selected: "reviewed_media_definition_and_curated_structural_contrast",
      why_correct: "reviewed_media_definition",
      key_cues: "model",
      self_check: "reviewed_structural_question",
      selected_sources: facts.selected_media.source_refs,
      reference_sources: facts.reference_media.source_refs,
    },
  };
}
