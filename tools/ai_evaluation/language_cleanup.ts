import { type Explanation, validateExplanation } from "./groq.ts";
import type { ReferenceCase } from "./reference.ts";

export const CLEANUP_VERSION = "abk-technical-spelling-v4";
const replacements: Record<string, string> = {
  menindakan: "menindankan",
  ditindakan: "ditindankan",
  menindakkan: "menindankan",
  ditindakkan: "ditindankan",
  menindang: "menindankan",
  relative: "relatif",
};

/** Spelling only: no case-ID rules, factual rewrites, metadata removal or answer changes. */
export function cleanTechnicalSpelling(raw: Explanation, c: ReferenceCase) {
  validateExplanation(raw, c);
  const changes: Array<{ field: string; from: string; to: string }> = [];
  const clean = (value: string, field: string) =>
    value.replace(
      /(?<![\p{L}\p{N}_])(menindakan|ditindakan|menindakkan|ditindakkan|menindang(?=\s+pecahan\b)|relative(?=\s+kepada\b))(?![\p{L}\p{N}_])/giu,
      (word) => {
        let replacement = replacements[word.toLowerCase()];
        if (word === word.toUpperCase()) {
          replacement = replacement.toUpperCase();
        } else if (word[0] === word[0].toUpperCase()) {
          replacement = replacement[0].toUpperCase() + replacement.slice(1);
        }
        changes.push({ field, from: word, to: replacement });
        return replacement;
      },
    );
  const explanation: Explanation = {
    ...raw,
    why_selected: clean(raw.why_selected, "why_selected"),
    why_correct: clean(raw.why_correct, "why_correct"),
    key_cues: raw.key_cues.map((v, i) => clean(v, `key_cues.${i}`)),
    self_check: clean(raw.self_check, "self_check"),
  };
  // The same limits and anchors apply after spelling correction.
  validateExplanation(explanation, c);
  return { version: CLEANUP_VERSION, explanation, changes };
}
