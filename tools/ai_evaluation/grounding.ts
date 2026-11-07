import notes from "./reference_materials/abk-grounding-draft.json" with {
  type: "json",
};
import exams from "./reference_materials/abk-exam-evidence-draft.json" with {
  type: "json",
};
import type { ConceptId, ReferenceCase } from "./reference.ts";

export const GROUNDING_VERSION = "reviewed-abk-notes-and-exams-2026-10-27";

const exampleIds: Record<ConceptId, string[]> = {
  series: ["palong-timur-2022-q5"],
  parts: ["past-2019-q5", "palong-timur-2022-q5"],
  units: ["past-2020-q6", "past-2021-q5"],
  pairs: ["past-2015-q5", "past-2020-q5"],
  age: [],
  change: ["past-2018-q6", "kelantan-menu-2022-q5"],
  composition: ["past-2015-q6", "palong-timur-2022-q6"],
};

const definitions = new Map(notes.media.map((m) => [m.label, m]));
const examples = [...exams.pastYearCases, ...exams.trialCases];

/** Only reviewed paraphrases are sent: never complete papers, paths or raw numeric schemes. */
export function groundingFor(c: ReferenceCase) {
  const selected = definitions.get(c.selectedAnswer);
  const correct = definitions.get(c.correctAnswer);
  if (!selected || !correct || !(c.conceptId in exampleIds)) {
    throw new Error("Missing curated media grounding.");
  }
  const describe = (m: typeof selected) => ({
    media: m.label,
    structure: m.definition,
    distinction: m.contrast,
    source_refs: m.sources,
  });
  const sourceExamples = exampleIds[c.conceptId].map((id) => {
    const e = examples.find((v) => v.id === id);
    if (!e || ("numericStatus" in e && e.numericStatus)) {
      throw new Error("Unusable source example.");
    }
    return {
      source_case: e.id,
      task_summary: e.summary,
      accepted_media_for_that_example: e.acceptedMediaLabels,
      teaching_point: e.lesson,
    };
  });
  return {
    version: GROUNDING_VERSION,
    selected_media: describe(selected),
    reference_media: describe(correct),
    source_examples: sourceExamples,
    example_scope:
      "Contoh sumber membantu memahami struktur sahaja. Jawapan/alternatif contoh bukan semestinya jawapan item semasa. Tiada petikan penuh atau skema angka untuk disalin.",
    editorial_constraints: [
      "Kata kunci, bilangan tahun, jantina dan baris jumlah bukan penentu tunggal media.",
      "Tentukan siri bebas atau bahagian yang saling melengkapi; siri bertindih tidak boleh ditambah sewenang-wenangnya.",
      "Dua jumlah yang kebetulan sama tidak semestinya satu populasi. Pai tong memerlukan dua pengelasan keseluruhan sama.",
      "Kedua-dua jenis piramid mempunyai dua sisi; kedua-dua pilihan gabungan mempunyai garis. Jelaskan perbezaan struktur sebenar.",
      "Garis kompaun boleh merentas sifar. Bezakan penamaan memesong dalam item daripada dakwaan teknikal yang mustahil.",
      "Bagi item kelas umur sama lebar ini, terangkan selang dan dua kumpulan; jangan mereka syarat jantina atau keperluan ketumpatan.",
      "Rujukan sumber boleh mempunyai ralat angka. Tiada nombor baharu diperlukan untuk tugas penerangan ini.",
    ],
  };
}
