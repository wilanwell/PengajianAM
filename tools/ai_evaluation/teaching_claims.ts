import {
  EvaluationFailure,
  type Explanation,
  validateExplanation,
} from "./groq.ts";
import type { ReferenceCase } from "./reference.ts";
export const TEACHING_CLAIMS_VERSION = "abk-teaching-claims-v2";
/** A narrow rejection guard, not a proof of correctness or a text-repair layer. */
export function validateTeachingClaims(
  raw: Explanation,
  c: ReferenceCase,
): Explanation {
  validateExplanation(raw, c);
  if (raw.status !== "explained") return raw;
  const fields = [
    raw.why_selected,
    raw.why_correct,
    ...raw.key_cues,
    raw.self_check,
  ];
  for (const text of fields) {
    if (
      /\b(?:pelajar|anda|kamu)\b[^.!?\n]{0,100}\b(?:keliru|terkeliru|tersilap|menyangka|menganggap)\b/i
        .test(text) ||
      /\b(?:pelajar|anda|kamu)\b[^.!?\n]{0,80}\bmemilih\b[^.!?\n]{0,80}\b(?:kerana|sebab|disebabkan)\b/i
        .test(text)
    ) throw new EvaluationFailure("invalid_output");
    // These phrases assert moving zero or name an unrelated operation in a graph explanation.
    if (
      /\bturun[\s-]+naik\s+aras\s+sifar\b/i.test(text) ||
      (/\bpenindikan\b/i.test(text) &&
        !/\bpenindikan\b/i.test(c.questionText)) ||
      (/\bpenindasan\b/i.test(text) && !/\bpenindasan\b/i.test(c.questionText))
    ) throw new EvaluationFailure("invalid_output");
  }
  const entries = [[raw.why_selected, c.selectedAnswer], [
    raw.why_correct,
    c.correctAnswer,
  ]];
  for (const [text, media] of entries) {
    if (
      media.includes("komponen") && /\bsegmen\s+bertindih\b/i.test(text) &&
      !/(?:bukan|bukannya)\s+segmen\s+bertindih/i.test(text)
    ) throw new EvaluationFailure("invalid_output");
    if (
      media === "Carta pai bertingkat (tong/silinder)" &&
      /(?:menggunakan|menyusun|memaparkan)\s+(?:beberapa\s+)?(?:carta\s+)?pai\s+berasingan(?:\s+[\p{L}-]+){0,3}\s+(?:menegak|bertingkat)\b/iu
        .test(text)
    ) throw new EvaluationFailure("invalid_output");
    if (
      media === "Graf bar piramid kompaun" &&
      /(?:gagal|tidak\s+(?:boleh|dapat|mampu))\s+(?:menunjukkan|memaparkan)\s+(?:nilai\s+)?pecahan\b/i
        .test(text) &&
      !/dalam\s+(?:satu\s+bar|bar\s+yang\s+sama)|(?:bersama|serentak)\s+(?:dengan\s+)?jumlah|jumlah\s+(?:bersama|dan|serta)\s+pecahan/i
        .test(text)
    ) throw new EvaluationFailure("invalid_output");
  }
  return raw;
}
