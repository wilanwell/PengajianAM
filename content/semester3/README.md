<a id="pengajian-am-semester-3-original-objective-practice"></a>

# Pengajian Am Semester 3: original multiple-choice practice

The requested bank contains 100 original Malay questions, grouped into five app
topics with 20 questions each. These app groupings support the existing 10- and
20-question quiz choices. They are editorial groupings, not official MPM chapter
titles.

| Code | App topic | Questions |
| --- | --- | ---: |
| S3-01 | Dasar dan Hubungan Luar Malaysia | 20 |
| S3-02 | Kerjasama Serantau dan Global | 20 |
| S3-03 | Ekonomi dan Daya Saing Antarabangsa | 20 |
| S3-04 | Sosial, Budaya, Sains dan Teknologi | 20 |
| S3-05 | Alam Sekitar dan Keselamatan Rentas Sempadan | 20 |

The scope follows Malaysia and foreign relations in the
[MPM syllabus for the 2026 cohort](https://www.mpm.edu.my/stpm/sukatan-pelajaran-peperiksaan-stpm-yang-dimurnikan/category/900-pengajian-am-2).
This is a practice bank, not an official MPM examination or complete coverage of
coursework and written communication assessment. Factual foundations are linked
to official sources in each item; scenarios, options and explanations are newly
written. Difficulty labels are editorial estimates, not calibrated exam grades.

`question-bank.json` is the consolidated content artifact. `question-bank.txt`
provides a readable copy with answer letters, explanations and source links.
`draft_a.json`, `draft_b.json`, `extra_a.json` and `extra_b.json` retain the source
drafts for traceability. `sourceDraftId` maps final IDs to those drafts.

Run `python tools/prepare_semester3_bank.py` after editorial changes. It validates
the bank and regenerates the review copy and the CLI-created migration
`20261026131450_seed_semester_3_original_question_bank.sql`. The SQL inserts only
topics, questions and private answer keys. It aborts on conflicting existing
content rather than replacing it, and verifies hashes of other content rows.

Database verification artifacts are in `supabase/verification/semester3/`.
`supabase/tests/semester_3_question_bank_test.sql` covers each topic with 10/20
questions in practice/exam modes, server scoring after option shuffling, result
explanations, history writes and private answer access. Its synthetic account and
all learning activity are rolled back; a separate read verifies that nothing
remains. The earlier 60-question trial is archived with `-60` filenames.

This content update does not modify the installed app binary. Signed-in online
users read the Supabase bank. Play version 1.1.1's guest mode uses a bundled
Semester 1 catalogue; enabling the new bank for offline guests requires a
separate app update. No new AAB or Play rollout is part of this data import.
The source guest catalogue has since been expanded to include these 100 items
by `tools/build_guest_catalog.py`; the installed Play build still requires an
update before guests can see them. Existing Semester 1 IDs/options/keys are
preserved. Follow-up release 1.2.0 (5) now bundles Semester 1/2/3 and has been
submitted to Closed testing Alpha on 26 October 2026. Google quick checks and review
were pending at the time of submission; see `docs/google-play-release.md` for the current submission record.

