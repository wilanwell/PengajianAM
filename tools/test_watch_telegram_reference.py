import json
import tempfile
import unittest
from pathlib import Path

from watch_telegram_reference import completed_export, wait_and_import


class TelegramExportWatchTest(unittest.TestCase):
    def test_partial_export_is_not_complete(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "result.json"
            path.write_text('{"messages":[{"id":1}', encoding="utf-8")
            self.assertIsNone(completed_export(path))

    def test_complete_export_is_indexed_after_stability_check(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "source"
            source.mkdir()
            path = source / "result.json"
            path.write_text(json.dumps({"id": 1, "messages": [{"id": 2, "text": "Sintetik"}]}), encoding="utf-8")
            result = wait_and_import(path, root / "status.json", root / "imports", poll_seconds=0.01, timeout_seconds=5)
            self.assertEqual(result["counts"]["messages"], 1)
            self.assertEqual(json.loads((root / "status.json").read_text(encoding="utf-8"))["status"], "indexed")
            self.assertTrue((Path(result["output"]) / "messages.jsonl").is_file())


if __name__ == "__main__":
    unittest.main()
