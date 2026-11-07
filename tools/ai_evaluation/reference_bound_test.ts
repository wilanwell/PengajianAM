import {
  evidenceOptions,
  flattenStructuredExplanation,
  referenceBoundSources,
  validateReferenceBound,
} from "./reference_bound.ts";
import { loadCases } from "./reference.ts";
import { loadProspectiveCases } from "./prospective.ts";
import { reviewedSelfCheck } from "./reference_anchored.ts";
import { EvaluationFailure, type Explanation } from "./groq.ts";
const cases = [...await loadCases(), ...await loadProspectiveCases()],
  c = cases[0];
function assert(v: unknown): asserts v {
  if (!v) throw new Error("Assertion failed");
}
const normalize = (s: string) => s.replace(/\s+/g, " ").trim().toLowerCase();
const output = (v = c): Explanation => {
  const s = referenceBoundSources(v);
  return {
    status: "explained",
    selected_answer: v.selectedAnswer,
    correct_answer: v.correctAnswer,
    why_selected: s.why_selected.required_prefix +
      " Tugasan ini meminta struktur lain.",
    why_correct: s.why_correct.required_prefix +
      " Struktur ini sepadan dengan tugasan.",
    key_cues: evidenceOptions(v).slice(0, 2),
    self_check: reviewedSelfCheck(v),
  };
};
function fails(raw: Explanation) {
  try {
    validateReferenceBound(raw, c);
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === "invalid_output");
    return;
  }
  throw new Error("Expected rejection");
}
Deno.test("bound evidence options are exact source spans across forty reference scenarios", () => {
  for (const v of cases) {
    const choices = evidenceOptions(v);
    assert(
      choices.length >= 2 && choices.length <= 8 &&
        new Set(choices).size === choices.length,
    );
    assert(
      choices.every((s) =>
        s.length <= 150 && normalize(v.questionText).includes(normalize(s))
      ),
    );
  }
});
Deno.test("bound explanation keeps exact role-specific definitions, anchors and raw object immutable", () => {
  for (const v of cases) {
    const raw = output(v), before = JSON.stringify(raw);
    assert(
      validateReferenceBound(raw, v) === raw && JSON.stringify(raw) === before,
    );
  }
});
Deno.test("definition prefixes cannot be swapped between selected and reference roles", () => {
  const raw = output();
  fails({
    ...raw,
    why_selected: raw.why_correct,
    why_correct: raw.why_selected,
  });
});
Deno.test("a supplied definition alone cannot pass without a generated task-context sentence", () => {
  const raw = output();
  fails({
    ...raw,
    why_selected: referenceBoundSources(c).why_selected.required_prefix,
  });
});
Deno.test("extractive cue contract rejects paraphrases or added punctuation instead of silently fixing them", () => {
  const raw = output();
  fails({ ...raw, key_cues: [raw.key_cues[0] + " invented", raw.key_cues[1]] });
});
Deno.test("bound contract does not claim the wrong selection is correct", () => {
  const raw = output();
  fails({
    ...raw,
    why_selected: referenceBoundSources(c).why_selected.required_prefix +
      " Pemilihan ini tepat untuk tugasan.",
  });
});
Deno.test("bound contract preserves model abstention rather than manufacturing an explanation", () => {
  const raw = {
    ...output(),
    status: "insufficient_reference" as const,
    why_selected: "",
    why_correct: "",
    key_cues: [],
    self_check: "",
  };
  assert(validateReferenceBound(raw, c) === raw);
});
Deno.test("structured definition/context slots compose without editing model content", () => {
  const s = referenceBoundSources(c),
    flat = output(),
    native = {
      ...flat,
      why_selected: {
        definition: s.why_selected.required_prefix,
        task_context: "Tugasan ini meminta struktur lain.",
      },
      why_correct: {
        definition: s.why_correct.required_prefix,
        task_context: "Struktur ini sepadan dengan tugasan.",
      },
    };
  const before = JSON.stringify(native),
    result = flattenStructuredExplanation(native, c);
  assert(
    result.why_selected ===
      native.why_selected.definition + " " + native.why_selected.task_context,
  );
  assert(JSON.stringify(native) === before);
});
Deno.test("structured slots reject changed definition punctuation rather than repairing it", () => {
  const s = referenceBoundSources(c),
    flat = output(),
    native = {
      ...flat,
      why_selected: {
        definition: s.why_selected.required_prefix.slice(0, -1) + ",",
        task_context: "Tugasan ini meminta struktur lain.",
      },
      why_correct: {
        definition: s.why_correct.required_prefix,
        task_context: "Struktur ini sepadan dengan tugasan.",
      },
    };
  try {
    flattenStructuredExplanation(native, c);
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === "invalid_output");
    return;
  }
  throw new Error("Expected rejection");
});
Deno.test("structured slots reject additional unreviewed fields", () => {
  const s = referenceBoundSources(c),
    flat = output(),
    native = {
      ...flat,
      why_selected: {
        definition: s.why_selected.required_prefix,
        task_context: "Tugasan ini meminta struktur lain.",
        extra: "new claim",
      },
      why_correct: {
        definition: s.why_correct.required_prefix,
        task_context: "Struktur ini sepadan dengan tugasan.",
      },
    };
  try {
    flattenStructuredExplanation(native, c);
  } catch (e) {
    assert(e instanceof EvaluationFailure && e.kind === "invalid_output");
    return;
  }
  throw new Error("Expected rejection");
});
