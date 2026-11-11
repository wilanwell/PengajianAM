export type ConceptId =
  | "series"
  | "parts"
  | "units"
  | "pairs"
  | "age"
  | "change"
  | "composition";
export interface CaseDefinition {
  id: string;
  questionId: string;
  selectedAnswer: string;
  reviewFocus: string;
}
export interface ReferenceCase extends CaseDefinition {
  questionText: string;
  options: string[];
  correctAnswer: string;
  referenceExplanation: string;
  decisiveClue: string;
  ambiguityPolicy: unknown;
  conceptId: ConceptId;
  conceptTitle: string;
  cues: string[];
}
export interface Bank {
  ambiguityPolicy: unknown;
  questions: Array<{
    id: string;
    questionText: string;
    options: string[];
    correctOptionIndex: number;
    explanation: string;
    decisiveClue: string;
  }>;
}
export interface Metadata {
  concepts: Array<{ id: ConceptId; title: string; cues: string[] }>;
  questions: Record<string, { conceptId: ConceptId }>;
}

export function buildCase(
  bank: Bank,
  metadata: Metadata,
  definition: CaseDefinition,
): ReferenceCase {
  const q = bank.questions.find((q) => q.id === definition.questionId);
  const tag = metadata.questions[definition.questionId];
  const concept = metadata.concepts.find((c) => c.id === tag?.conceptId);
  if (
    !q || !concept || !/^abk-eval-\d{2}$/.test(definition.id) ||
    q.options.length !== 4 || new Set(q.options).size !== 4 ||
    !Number.isInteger(q.correctOptionIndex) || q.correctOptionIndex < 0 ||
    q.correctOptionIndex > 3 ||
    !q.options.includes(definition.selectedAnswer) ||
    q.options[q.correctOptionIndex] === definition.selectedAnswer ||
    !q.explanation || !q.decisiveClue || !definition.reviewFocus
  ) {
    throw new Error("Invalid editorial evaluation case.");
  }
  return {
    ...definition,
    questionText: q.questionText,
    options: [...q.options],
    correctAnswer: q.options[q.correctOptionIndex],
    referenceExplanation: q.explanation,
    decisiveClue: q.decisiveClue,
    ambiguityPolicy: bank.ambiguityPolicy,
    conceptId: concept.id,
    conceptTitle: concept.title,
    cues: [...concept.cues],
  };
}

/**
 * The live Semester 2 media bank, as the app ships it: questions from the
 * guest catalogue, decisive clues from the bundled reference notes, and the
 * editorial ambiguity policy from the original bank.
 */
export async function loadBank(): Promise<Bank> {
  const read = async (path: string) =>
    JSON.parse(await Deno.readTextFile(new URL(path, import.meta.url)));
  const catalog = await read("../../assets/guest/catalog.json");
  const notes = await read(
    "../../assets/personal_practice/abk_explanations.json",
  );
  const original = await read("../../content/semester2/question-bank.json");
  const byId = new Map(
    (catalog.questions as Array<Bank["questions"][number]>).map((
      q,
    ) => [q.id, q]),
  );
  const questions = Object.entries(
    notes.questions as Record<string, { clue: string }>,
  ).map(([id, note]) => {
    const q = byId.get(id);
    if (!q) throw new Error("Reference note without a live question: " + id);
    return {
      id,
      questionText: q.questionText,
      options: [...q.options],
      correctOptionIndex: q.correctOptionIndex,
      explanation: q.explanation,
      decisiveClue: note.clue,
    };
  });
  return { ambiguityPolicy: original.ambiguityPolicy, questions };
}

export async function loadCases(): Promise<ReferenceCase[]> {
  const bank = await loadBank();
  const metadata = JSON.parse(
    await Deno.readTextFile(
      new URL(
        "../../assets/personal_practice/abk_metadata.json",
        import.meta.url,
      ),
    ),
  ) as Metadata;
  const definitions = JSON.parse(
    await Deno.readTextFile(new URL("./cases.json", import.meta.url)),
  ) as CaseDefinition[];
  if (
    definitions.length !== 20 ||
    new Set(definitions.map((d) => d.id)).size !== 20 ||
    new Set(definitions.map((d) => d.questionId)).size !== 20
  ) throw new Error("Expected 20 unique editorial cases.");
  const cases = definitions.map((d) => buildCase(bank, metadata, d));
  if (new Set(cases.map((c) => c.conceptId)).size !== 7) {
    throw new Error("All seven concepts must be covered.");
  }
  return cases;
}
