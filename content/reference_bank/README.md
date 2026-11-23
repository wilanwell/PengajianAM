> Telegram collection now prioritises academic PDFs and excludes news-portal material. Previously saved photos are retained. The active record is `private/telegram-batch-2026-11-02-selective.json`.

<a id="bank-rujukan-pengajian-am-stpm"></a>

# Pengajian Am STPM reference bank

To find selected PDFs from Telegram Web, use the `private/reviewed-web-pdfs.jsonl` index. Each record links the original message, selection rationale, file path in the bank and SHA-256. Reposts verified through Telegram links may refer to the same original file. A count summary is available in the `reviewed_web_pdf_bank` section of `private/catalog.json`. These records cover selected PDFs only.

Initial cohort: **2026**, starting with **Semester 2 / ABK**, followed by Semesters 1 and 3. This work order was agreed with the user; it does not define the official examination sequence. Settings and verification limits are in `profile.json`.

The personal skill is installed at `C:/Users/acera/.codex/skills/stpm-pengajian-am/SKILL.md`. Example instruction: `Use $stpm-pengajian-am to analyse Semester 2 reference materials and prepare draft questions with proposed answer guidance.`

<a id="menggubal-soalan-berpandukan-mpm"></a>

## Developing questions using MPM guidance

For the 2026 cohort, use the [official 900 Pengajian Am syllabus and MPM sample papers](https://portal.mpm.edu.my/stpm/sukatan-pelajaran-peperiksaan-stpm-yang-dimurnikan/category/900-pengajian-am-2) as the primary reference. Before developing or revising an item, record the **paper code, topic number, learning outcome being assessed and printed page**. Check the question format against the assessment scheme (pp. 4–6 for 900/1–900/3) and the relevant sample paper. Semester 2 multiple-choice exercises must be labelled as reinforcement practice.

Example mapping: **900/1 → §2.3, MA63 → p. 11 (PDF page 21)**. Distinguish questions assessing understanding of the agreement's content **(a)** from questions asking students to identify why a provision matters **(b)**. Memorising article numbers alone does not demonstrate understanding of their significance. Check answer facts against the agreement text where necessary and record article references separately.

Trial papers and Telegram materials can provide ideas or highlight common misconceptions. If they conflict on scope or format, follow MPM. If the learning-outcome mapping or answer key cannot yet be supported, retain the item as a draft for review. Project-created questions are practice materials; do not label them as official MPM questions.

<a id="sumber-yang-sudah-ada"></a>

## Existing sources

`existing-summary.json` reports file-existence and SHA-256 checks against the earlier research manifest. The detailed register is in `private/existing-sources.json`. Matching hashes establish only that a copy matches the earlier record; they do not establish the authenticity of a paper, the accuracy of an answer scheme or suitability for the new syllabus.

Existing references:

- `../semester2/` and `../semester3/`: the project's original practice banks.
- `../../tools/ai_evaluation/reference_materials/abk-exam-evidence-draft.json`: the earlier ABK summary, for which teacher approval has not been obtained.
- `../../build/release-checks/abk-past-year-trials-review/`: manifests, page pointers and earlier research reports. Original files are registered at their existing locations; this setup does not move them.

<a id="menyediakan-eksport-telegram"></a>

## Preparing a Telegram export

User preference from 2 November 2026: exclude **Videos**, **Video messages** and **Voice messages**. Include chats, photos and documents. Previously downloaded videos and voice messages are retained; media omitted under this preference are recorded as exclusions, rather than attachment retrieval failures. This preference is stored in `profile.json` and batch records.

In Telegram Desktop, open the selected group/channel → `…` menu → `Export chat history`. Choose **Machine-readable JSON**, include the required question/answer-scheme files and photos, and check the size limit so that attachments are not omitted. Save the entire export folder with `result.json` and its media subfolders. Choose Pengajian Am material you are entitled to use; separate unrelated private conversations.

Suggested location: `C:/Users/acera/Documents/PengajianAm/content/reference_bank/private/telegram/`. You handle Telegram login yourself. Exporting does not require sharing passwords, OTPs or session files with the assistant.

Use a separate source folder for each chat. Telegram can write directly into the selected folder; ensure that it does not contain another chat export. The import tool inventories the entire folder, including subfolders. If `private/telegram/` already contains one export, use a sibling folder such as `private/telegram-cnm/` for the next export.

References: [Telegram's official chat export guide](https://telegram.org/blog/export-and-more). Examination-format support starts with the [MPM syllabus](https://www.mpm.edu.my/stpm/sukatan-pelajaran-peperiksaan-stpm-yang-dimurnikan/category/900-pengajian-am-2), rather than polls of chat participants.

<a id="mengimport"></a>

## Importing

If an export in progress uses HTML only, let it continue. After Telegram's screen confirms completion, use `tools/convert_telegram_html_reference.py` with `--expected-messages`, `--metadata-from` and `--completion-verified`. `--copy-to` copies the complete archive into an empty bank folder before creating `derived-from-html.json`. Import that derived JSON with the normal import tool. The original HTML pages remain the source; the derived JSON is clearly labelled, retains page/message-ID pointers and does not reconstruct account IDs absent from the HTML. Message-count and complete-page checks prevent imports of partial archives.

Run from the project folder with Python 3.10 or later; no additional packages are required:

```powershell
py -3.13 tools/import_telegram_reference.py 'C:\lokasi\ChatExport\result.json'
```

The tool accepts a single-chat export or an account export containing `chats.list`. It reads local files and writes one new batch to `private/imports/tg-<cap>/`. The output folder must be outside the export folder. It makes no API calls and does not access the Telegram account.

If an export is still running, the following tool can wait for complete JSON and a stable archive before importing once:

```powershell
py -3.13 tools/watch_telegram_reference.py content/reference_bank/private/telegram/result.json --status content/reference_bank/private/telegram-import-status.json
```

The watcher runs locally, checks every 30 seconds and stops after import, failure or 24 hours. It does not open Telegram, continue downloads after Telegram closes or start exports of other groups. Status is saved in the specified file; `indexed` means that complete JSON has been indexed, rather than that its academic content has been verified. If the computer shuts down, the watcher must be restarted.

Each batch produces:

- `manifest.json`: archive hash, message/file counts, missing attachments, duplicate content and unreviewed status.
- `messages.jsonl`: searchable text, `chat_key`, message IDs, reply-message IDs, attachments and original message records.
- `files.jsonl`: an inventory of paths, sizes, SHA-256 hashes and duplicate files.

Reimporting the same archive does not add a batch. Changes to archive content or attachments produce a different batch. Duplicates are flagged, rather than deleted. Attachment paths outside the export folder are not read. Keep the original folder because the tool stores location pointers instead of copying the entire archive.

Example search after import:

```powershell
rg -n -i 'graf|peratus|skema|pembetulan' content/reference_bank/private/imports -g messages.jsonl
```

Use `chat_key` and `reply_to_message_id` to trace reply context. Importing does not OCR, read or verify images/PDFs; missing files must be exported again. Do not assume every record is already a valid question-and-answer pair.

<a id="selepas-import"></a>

## After import

The combined catalogue is in `private/catalog.json`: each source has a batch ID, message date range, record counts and a list of unavailable attachments. `private/cross-source-duplicates.jsonl` matches media with identical SHA-256 hashes across batches without deleting original copies or message relationships. Update both after a new import with `py -3.13 tools/catalog_telegram_reference.py`.

The status of additional exports started on 2 November 2026 is recorded in `private/telegram-batch-2026-11-02.json`. Each group's raw export is in a sibling `private/telegram-<nama>/` folder, and each watcher uses its own status file. Duplicate detection identifies identical file content; it has not assessed question similarity or answer accuracy.

Select one batch for analysis, match papers to answer schemes and chat corrections, then map them to the target cohort's syllabus. Save review notes in `private/reviewed/` and new question drafts in `private/drafts/`.

For each finding, record the source and page/message pointer, year/semester, skill, original answer, correction, rationale, authenticity status, syllabus suitability, answer review and teacher review. Participant discussions start as unverified; a person's status as a teacher also needs evidence and must not be inferred from a name.

`private/` is ignored by Git so that chat archives and attachments remain local. This provides neither encryption nor a backup; keep your own backup copy. Guidance, profiles, count summaries and import tools can be tracked in the project. This work has not changed app content or published materials.

CNM content preference (2 November 2026): exclude identified news-portal files and newspaper editions. Skipped files are recorded in `private/telegram-cnm-content-exclusions.json`; exact names in the source policy distinguish user exclusions from attachment failures. Telegram Desktop does not provide a bulk filename filter, so periodic checks cannot guarantee that every news file is skipped in time. Examination documents, answer schemes, notes and examination reports are retained.

<a id="eksport-terpilih-tanpa-bahan-berita"></a>

## Selective export without news material

The active record is `private/telegram-batch-2026-11-02-selective.json`. The message list is exported with ALL attachment boxes unchecked, preventing news downloads during bulk export. `tools/plan_telegram_media_review.py` prepares a review queue only; candidate documents must be checked in their Telegram context, and images must be reviewed visually before Save As. Items of uncertain origin are held back. Save selected files with message IDs in their names and track review decisions. Complete metadata does not mean that media downloads or bank imports are complete. CNM attachments are handled last, after the other sources. Do not run the normal import watcher on a metadata-only archive.
