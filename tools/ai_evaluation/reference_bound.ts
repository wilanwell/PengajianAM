import { groundingFor } from "./grounding.ts";
import { EvaluationFailure, type Explanation } from "./groq.ts";
import { type ReferenceCase } from "./reference.ts";
import { validateTeachingClaims } from "./teaching_claims.ts";
export const REFERENCE_BOUND_VERSION = "abk-reference-bound-completion-v2";
const normalize = (s: string) =>
  s.normalize("NFC").replace(/\s+/g, " ").trim().toLocaleLowerCase("ms");
/** Extractive options only: no case-ID rules, generated facts or review-rubric input. */
export function evidenceOptions(c: ReferenceCase): string[] {
  const candidates: string[] = [];
  const add = (s: string) => {
    s = s.trim().replace(/^[“”"\s]+|[“”"\s]+$/g, "");
    while (
      /\s(?:dan|serta|yang|di|pada|bagi|kepada|daripada|dengan|dalam|untuk|mengikut|antara|bersama|bukan|tidak|tanpa)$/i
        .test(s)
    ) s = s.replace(/\s+\S+$/u, "");
    if (
      s.length >= 18 && s.length <= 150 &&
      !/^(?:Baca arahan|Berdasarkan maklumat|Antara pilihan|Apakah jenis)/i
        .test(s) &&
      normalize(c.questionText).includes(normalize(s)) &&
      !candidates.some((v) => normalize(v) === normalize(s))
    ) candidates.push(s);
  };
  for (const fragment of c.questionText.split(/;|\n|,\s+|\.(?!\d)/u)) {
    if (fragment.trim().length <= 150) add(fragment);
    else {
      const words = [...fragment.matchAll(/\S+/gu)];
      for (let i = 0; i < words.length; i += 10) {
        const start = words[i].index!;
        let end = start;
        for (
          let j = i;
          j < words.length &&
          words[j].index! + words[j][0].length - start <= 150;
          j++
        ) end = words[j].index! + words[j][0].length;
        if (end > start) add(fragment.slice(start, end));
      }
    }
  }
  if (candidates.length < 2) {
    const words = [...c.questionText.matchAll(/\S+/gu)];
    for (let i = 0; i < words.length - 3; i += 4) {
      const end = words[Math.min(i + 9, words.length - 1)];
      add(c.questionText.slice(words[i].index!, end.index! + end[0].length));
    }
  }
  const score = (s: string) =>
    (s.match(
      /jumlah|pecahan|setiap|berasingan|siri|keseluruhan|selang|kelas|umur|sifar|kadar|peratus|bilangan|unit|tahun|bulan|minggu|hari|dua|tiga|empat|RM|kilogram|hektar|minit|menegak|pengelasan/gi,
    ) ?? []).length;
  const options = candidates.map((s, i) => ({ s, i, score: score(s) })).sort((
    a,
    b,
  ) => b.score - a.score || a.i - b.i).slice(0, 8).sort((a, b) => a.i - b.i)
    .map((x) => x.s);
  if (options.length < 2) throw new EvaluationFailure("configuration");
  return options;
}
export function referenceBoundSources(c: ReferenceCase) {
  const facts = groundingFor(c);
  const definition = (s: string) =>
    s.replace(
      "Bagi kes ujian semasa yang menggunakan kelas berurutan sama lebar, bar kelas bersebelahan dirapatkan.",
      "Bagi kelas umur berurutan sama lebar, bar kelas dirapatkan pada setiap sisi.",
    );
  return {
    why_selected: {
      media: c.selectedAnswer,
      required_prefix: `${c.selectedAnswer}: ${
        definition(facts.selected_media.structure)
      }`,
    },
    why_correct: {
      media: c.correctAnswer,
      required_prefix: `${c.correctAnswer}: ${
        definition(facts.reference_media.structure)
      }`,
    },
  };
}
/** Reject incomplete/wrong binding and unquoted cues; never prepend or repair generated content. */
export function validateReferenceBound(
  raw: Explanation,
  c: ReferenceCase,
): Explanation {
  validateTeachingClaims(raw, c);
  if (raw.status !== "explained") return raw;
  const sources = referenceBoundSources(c);
  for (const field of ["why_selected", "why_correct"] as const) {
    const prefix = sources[field].required_prefix + " ";
    if (
      !raw[field].startsWith(prefix) ||
      raw[field].slice(prefix.length).trim().length < 12
    ) throw new EvaluationFailure("invalid_output");
  }
  const options = evidenceOptions(c);
  if (
    raw.key_cues.length !== 2 || raw.key_cues.some((v) => !options.includes(v))
  ) throw new EvaluationFailure("invalid_output");
  if (
    /\b(?:pemilihan|pilihan)\s+ini\s+(?:adalah\s+)?(?:tepat|betul|sesuai)\b/i
      .test(raw.why_selected)
  ) throw new EvaluationFailure("invalid_output");
  return raw;
}

/** Definition and generated context are separate model fields; composition is a declared presentation step. */
export function flattenStructuredExplanation(
  value: unknown,
  c: ReferenceCase,
): Explanation {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    throw new EvaluationFailure("invalid_output");
  }
  const v = value as Record<string, unknown>,
    sources = referenceBoundSources(c),
    strings: Record<string, string> = {};
  for (const field of ["why_selected", "why_correct"] as const) {
    const part = v[field] as Record<string, unknown> | null;
    if (
      !part || typeof part !== "object" || Array.isArray(part) ||
      Object.keys(part).length !== 2 || typeof part.definition !== "string" ||
      typeof part.task_context !== "string"
    ) throw new EvaluationFailure("invalid_output");
    if (v.status === "insufficient_reference") {
      if (part.definition !== "" || part.task_context !== "") {
        throw new EvaluationFailure("invalid_output");
      }
      strings[field] = "";
    } else {
      if (
        part.definition !== sources[field].required_prefix ||
        part.task_context.trim().length < 12
      ) throw new EvaluationFailure("invalid_output");
      strings[field] = part.definition + " " + part.task_context;
    }
  }
  return validateReferenceBound(
    { ...v, ...strings } as unknown as Explanation,
    c,
  );
}

/** A bounded, known-field review projection; malformed/extra fields are never retained. */
export function structuredReviewProjection(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) return value;
  const v = value as Record<string, unknown>, result = { ...v };
  for (const field of ["why_selected", "why_correct"]) {
    const p = v[field] as Record<string, unknown> | null;
    result[field] =
      p && typeof p === "object" && typeof p.definition === "string" &&
        typeof p.task_context === "string"
        ? p.definition + " " + p.task_context
        : "[invalid structured field]";
  }
  return result;
}
