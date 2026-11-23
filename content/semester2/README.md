<a id="semester-2--alih-bentuk-komunikasi-kenal-pasti-graf"></a>

# Semester 2 — Alih Bentuk Komunikasi: identifying graphs

100 original multiple-choice questions, prepared on 26 October 2026. Each item includes instructions in the style of Section B, four options, an answer and an explanation. This is practice in identifying visual media, rather than official MPM questions, copied examination papers or a substitute for constructing complete graphs. The practice scenarios, dates and figures are not presented as official statistics.

- `question-bank.txt`: all questions and answer guidance for human review.
- `question-bank.json`: content, answer keys and pattern references for each item.
- `validation.json`: checks of structure, coverage and answer balance.
- `research-notes.md`: research methods, references and limitations of media selection.

The instructions state all necessary structural information; students do not need to infer an omitted passage. The phrase “Antara pilihan berikut” is used because some instructions may allow alternative media. Valid equivalent options are not used as distractors.

<a id="liputan"></a>

## Coverage

| Media type | Questions |
|---|---:|
| Simple bar / single line | 2 / 2 |
| Grouped bar / multiple line | 8 / 8 |
| Stacked bar / stacked line | 10 / 10 |
| Combined grouped bar and line | 10 |
| Combined stacked bar and line | 10 |
| Grouped / stacked pyramid bar | 10 / 5 |
| Pyramid histogram | 5 |
| Diverging bar / diverging line | 5 / 5 |
| Simple / comparative / nested pie | 4 / 3 / 3 |
| **Total** | **100** |

The original answers A–D each occur 25 times; the app shuffles options where appropriate. Reference metadata is stored with the source content. Answer keys for registered accounts are loaded into the `private` schema under the existing quiz contract.

The current semester in a profile remains user information. Adding this topic does not change profiles, history, XP or progress in other semesters. The guest catalogue is an offline asset; phones require a new app build to receive this content addition.

<a id="status-penyepaduan"></a>

## Integration status

Imported into Supabase project `lsgthdkglziuzitkmcyn` on 26 October 2026: 1 topic, 100 active questions and 100 private answer keys. Repeated imports do not create duplicates. Semester 1/3 content hashes and the existing counts of 28 quiz history records and 270 responses remained unchanged after import. This manual SQL Editor import did not register an entry in the CLI migration history.

Server transaction tests covered 4 combinations of 10/20 questions × practice/exam modes, 60 responses, scoring with shuffled options, explanations and history writes. All synthetic activity was rolled back, and its absence was checked again. A further 55 Flutter guest/topic tests passed, including catalogue compatibility, quizzes, transfer journals and Semester 2/3 navigation. These were automated tests, rather than tests of the new version on a phone.

The source catalogue now contains 13 topics/340 questions. All 12 topics/240 questions from the previous catalogue were preserved with identical IDs and content. Import evidence and server results are in `supabase/verification/semester2/`; Flutter logs are in `build/release-checks/semester2-guest-tests.log`.

Follow-up: AAB **1.2.0 (5)** was built, its content and signature verified, and it was submitted to Closed testing Alpha on 26 October 2026. All 508 Flutter tests passed. Google Play displayed **Changes in review**, with quick checks still running. The update was not yet available on phones at the time of this check. See `docs/google-play-release.md` and `build/release-checks/release-1.2.0-5-status.json`.
