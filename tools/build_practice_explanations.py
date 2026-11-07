"""Package reviewed reference notes for offline review. No model/API calls."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
read = lambda name: json.loads((ROOT / name).read_text(encoding="utf-8"))
bank = read("content/semester2/question-bank.json")
catalog = read("assets/guest/catalog.json")
metadata = read("assets/personal_practice/abk_metadata.json")
notes = read("tools/ai_evaluation/reference_materials/abk-grounding-draft.json")
definitions = {m["label"]: m["definition"].replace(
    "Bagi kes ujian semasa yang menggunakan kelas berurutan sama lebar, bar kelas bersebelahan dirapatkan.",
    "Bagi kelas umur berurutan sama lebar, bar kelas dirapatkan pada setiap sisi.",
) for m in notes["media"]}
checks = {
    "series": "Adakah setiap kategori mempunyai satu siri atau beberapa siri nilai? Adakah arahan meminta perbandingan kategori atau aliran mengikut masa?",
    "parts": "Adakah bahagian saling melengkapi untuk membina jumlah, atau perlu dibandingkan secara berasingan?",
    "units": "Apakah ukuran yang diwakili bar dan garis? Adakah bar perlu menunjukkan siri berasingan atau jumlah bersama pecahan?",
    "pairs": "Apakah dua kumpulan pada kedua-dua sisi? Adakah bar pada setiap sisi dibandingkan berasingan atau ditindankan menjadi jumlah?",
    "age": "Adakah kategori ialah kelas umur berurutan yang sama lebar? Apakah dua kumpulan yang dibandingkan dalam kelas tersebut?",
    "change": "Apakah makna nilai positif, sifar dan negatif? Adakah data dibandingkan mengikut kategori atau mengikut siri masa?",
    "composition": "Berapa keseluruhan yang dibandingkan? Adakah data menunjukkan satu pengelasan atau dua pengelasan bagi populasi yang sama?",
}
local = {q["id"]: q for q in catalog["questions"] if q["topicId"] == "topic-s2-01"}
result = {}
for q in bank["questions"]:
    # Refuse stale content rather than silently attaching notes to changed questions.
    for field in ("questionText", "options", "correctOptionIndex", "explanation"):
        assert q[field] == local[q["id"]][field], (q["id"], field)
    assert len(q["options"]) == len(set(q["options"])) == 4
    assert all(option in definitions for option in q["options"])
    assert q["decisiveClue"].strip()
    concept = metadata["questions"][q["id"]]["conceptId"]
    result[q["id"]] = {
        "questionText": q["questionText"],
        "options": q["options"],
        "correctAnswer": q["options"][q["correctOptionIndex"]],
        "explanation": q["explanation"],
        "clue": q["decisiveClue"],
        "selfCheck": checks[concept],
    }
assert len(result) == 100
output = {
    "schemaVersion": 1,
    "contentVersion": "abk-reference-review-2026-10-28-v1",
    "provenance": {
        "method": "Bundled editorial definitions and question-specific reference notes; no AI at runtime",
        "definitions": "tools/ai_evaluation/reference_materials/abk-grounding-draft.json",
        "questionNotes": "content/semester2/question-bank.json",
        "sourcesByMedia": {m["label"]: m["sources"] for m in notes["media"]},
    },
    "definitions": definitions,
    "questions": result,
}
destination = ROOT / "assets/personal_practice/abk_explanations.json"
destination.write_text(json.dumps(output, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"Packaged {len(result)} questions, 300 incorrect choices and 100 correct choices; zero API calls.")
