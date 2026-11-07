import json
import tempfile
import unittest
from pathlib import Path

from catalog_telegram_reference import build_catalog


class TelegramCatalogueMediaPolicyTest(unittest.TestCase):
    def test_excluded_video_is_separate_from_unavailable_document(self):
        with tempfile.TemporaryDirectory() as temporary:
            private = Path(temporary)
            source = private / "source"
            source.mkdir()
            batch = private / "imports/tg-test"
            batch.mkdir(parents=True)
            manifest = {
                "batch_id": "tg-test", "source_export": str(source / "result.json"),
                "counts": {"messages": 7}, "chats": [{"id": 7}],
                "review_status": "unverified", "teacher_review": "pending",
            }
            (batch / "manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
            records = []
            for message_id, media_type in enumerate(("video_file", "sticker", "document", "voice_message", "document", "photo", "document"), 1):
                records.append({
                    "chat_key": "0:7", "message_id": message_id,
                    "date": "2026-11-02T10:00:00",
                    "telegram": {"media_type": media_type, "file_name": "BeritaHarian14082021.pdf" if message_id == 5 else "example"},
                    "attachments": [{"field": "file", "status": "missing", "export_path": "(not included)"}],
                })
            (batch / "messages.jsonl").write_text("".join(json.dumps(r) + "\n" for r in records), encoding="utf-8")
            job = {"sources": [{"key": "test", "directory": str(source), "status": "pending", "media_policy": {"exclude_videos": True, "exclude_voice_messages": True, "excluded_filenames": ["BeritaHarian14082021.pdf"], "excluded_message_ids": {"6": "nonacademic_advertisement"}, "held_message_ids": {"7": "unidentified_content"}}}]}
            (private / "telegram-batch-test.json").write_text(json.dumps(job), encoding="utf-8")
            counts = build_catalog(private)
            catalogue = json.loads((private / "catalog.json").read_text(encoding="utf-8"))
            self.assertEqual(counts["unavailable_selected_attachments"], 1)
            self.assertEqual(catalogue["sources"][0]["intentionally_excluded_videos"], 1)
            self.assertEqual(catalogue["sources"][0]["intentionally_excluded_stickers_and_gifs"], 1)
            self.assertEqual(catalogue["sources"][0]["unavailable_selected_attachments"][0]["message_id"], 3)
            self.assertEqual(catalogue["sources"][0]["intentionally_excluded_voice_messages"], 1)
            self.assertEqual(catalogue["sources"][0]["intentionally_excluded_content"][0]["message_id"], 5)
            self.assertEqual(catalogue["sources"][0]["intentionally_excluded_content"][1]["reason"], "nonacademic_advertisement")
            self.assertEqual(counts["held_for_review_attachments"], 1)
            self.assertEqual(catalogue["sources"][0]["held_for_review_attachments"][0]["message_id"], 7)
            self.assertEqual(counts["message_records"], 7)


if __name__ == "__main__":
    unittest.main()
