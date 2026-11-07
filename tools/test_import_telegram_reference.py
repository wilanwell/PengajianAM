"""Verify provenance, chat context, incomplete exports and repeat imports."""

import json
import tempfile
import unittest
from pathlib import Path

from import_telegram_reference import import_export


class TelegramImportTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.source = self.root / "source"
        self.source.mkdir()
        self.export = self.source / "result.json"
        self.output = self.root / "output"

    def write_export(self, data):
        self.export.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8-sig")

    def test_preserves_reply_entities_service_messages_and_duplicate_attachments(self):
        (self.source / "files").mkdir()
        (self.source / "files/a.txt").write_text("contoh sintetik", encoding="utf-8")
        (self.source / "files/b.txt").write_text("contoh sintetik", encoding="utf-8")
        self.write_export({"id": 99, "name": "Ujian sahaja", "messages": [
            {"id": 1, "text": ["Soalan\n", {"type": "bold", "text": "peratus – 第"}], "file": "files/a.txt"},
            {"id": 2, "reply_to_message_id": 1, "text": "Pembetulan", "file": "files/b.txt"},
            {"id": 3, "type": "service", "action": "pin_message", "text": ""},
        ]})
        original = self.export.read_bytes()
        result = import_export(self.export, self.output)
        batch = Path(result["output"])
        records = [json.loads(line) for line in (batch / "messages.jsonl").read_text(encoding="utf-8").splitlines()]
        self.assertEqual(result["counts"], {"chats": 1, "messages": 3, "files": 2, "duplicate_files": 1, "unavailable_attachment_paths": 0})
        self.assertEqual(records[0]["text"], "Soalan\nperatus – 第")
        self.assertEqual(records[1]["reply_to_message_id"], records[0]["message_id"])
        self.assertEqual(records[2]["telegram"]["action"], "pin_message")
        self.assertEqual(self.export.read_bytes(), original)
        self.assertEqual(import_export(self.export, self.output)["status"], "already_imported")
        (self.source / "files/a.txt").write_text("pembetulan baharu", encoding="utf-8")
        self.assertNotEqual(import_export(self.export, self.output)["output"], str(batch))

    def test_reports_missing_and_outside_paths_without_reading_them(self):
        (self.root / "outside.txt").write_text("jangan indeks", encoding="utf-8")
        self.write_export({"messages": [
            {"id": 1, "file": "files/missing.pdf", "text": ""},
            {"id": 2, "file": "../outside.txt", "text": ""},
        ]})
        result = import_export(self.export, self.output)
        manifest = json.loads((Path(result["output"]) / "manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(result["counts"]["files"], 0)
        self.assertEqual({item["status"] for item in manifest["unavailable_attachments"]}, {"missing", "outside_export"})
        self.assertFalse(manifest["attachment_content_extracted"])

    def test_account_export_keeps_same_message_ids_in_distinct_chats(self):
        self.write_export({"chats": {"list": [
            {"id": 1, "messages": [{"id": 10, "text": "A"}]},
            {"id": 2, "messages": [{"id": 10, "text": "B"}]},
        ]}})
        result = import_export(self.export, self.output)
        records = [json.loads(line) for line in (Path(result["output"]) / "messages.jsonl").read_text(encoding="utf-8").splitlines()]
        self.assertNotEqual(records[0]["chat_key"], records[1]["chat_key"])
        self.assertEqual(result["counts"]["messages"], 2)

    def test_invalid_json_schema_and_output_inside_source_leave_no_batch(self):
        self.write_export({"messages": ["not a message object"]})
        with self.assertRaises(ValueError):
            import_export(self.export, self.output)
        self.assertFalse(self.output.exists())
        self.write_export({"messages": []})
        with self.assertRaises(ValueError):
            import_export(self.export, self.source / "output")
        self.assertFalse((self.source / "output").exists())


if __name__ == "__main__":
    unittest.main()
