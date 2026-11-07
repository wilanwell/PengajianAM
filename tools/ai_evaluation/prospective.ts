import { loadCases, type ReferenceCase } from "./reference.ts";

export interface ProspectiveCase extends ReferenceCase {
  mustPreserve: string[];
  mustNotClaim: string[];
}

/** Separate synthetic prospective set. Does not replace the original CLI cases. */
export async function loadProspectiveCases(): Promise<ProspectiveCase[]> {
  const source = JSON.parse(
    await Deno.readTextFile(
      new URL("./holdout_oct2026.json", import.meta.url),
    ),
  );
  const previous = await loadCases();
  const concepts = new Map(previous.map((c) => [c.conceptId, c]));
  if (
    source.version !== "abk-prospective-2026-10-28-v1" ||
    source.teacherApproval !== "pending" ||
    !Array.isArray(source.cases) || source.cases.length !== 20
  ) throw new Error("Invalid prospective case set.");
  const seen = new Set<string>();
  const cases = source.cases.map((v: Record<string, unknown>) => {
    const concept = concepts.get(v.conceptId as ReferenceCase["conceptId"]);
    if (
      !concept || typeof v.id !== "string" ||
      !/^abk-unseen-(0[1-9]|1\d|20)$/.test(v.id) || seen.has(v.id) ||
      ![
        "questionText",
        "correctAnswer",
        "selectedAnswer",
        "decisiveClue",
        "referenceExplanation",
      ].every((k) =>
        typeof v[k] === "string" && (v[k] as string).trim().length > 0
      ) ||
      typeof v.correctAnswer !== "string" ||
      typeof v.selectedAnswer !== "string" ||
      !Array.isArray(v.options) || v.options.length !== 4 ||
      !v.options.every((s) => typeof s === "string") ||
      new Set(v.options).size !== 4 ||
      !v.options.includes(v.correctAnswer) ||
      !v.options.includes(v.selectedAnswer) ||
      v.correctAnswer === v.selectedAnswer ||
      !["mustPreserve", "mustNotClaim"].every((k) =>
        Array.isArray(v[k]) && (v[k] as unknown[]).length >= 2 &&
        (v[k] as unknown[]).every((s) => typeof s === "string" && s.length > 0)
      )
    ) throw new Error("Invalid prospective case.");
    seen.add(v.id);
    return {
      ...v,
      questionId: `synthetic-${v.id}`,
      reviewFocus: [
        ...v.mustPreserve as string[],
        ...v.mustNotClaim as string[],
      ].join("; "),
      conceptTitle: concept.conceptTitle,
      cues: [...concept.cues],
      ambiguityPolicy: concept.ambiguityPolicy,
    } as unknown as ProspectiveCase;
  });
  if (new Set(cases.map((c: ProspectiveCase) => c.conceptId)).size !== 7) {
    throw new Error("All seven concepts must be represented.");
  }
  return cases;
}
