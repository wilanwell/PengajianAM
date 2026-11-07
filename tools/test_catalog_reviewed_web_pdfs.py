import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from catalog_reviewed_web_pdfs import build_web_pdf_index
from record_telegram_web_partial import link_forward


class ReviewedPdfBankTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.private = Path(self.tmp.name)
        self.root = self.private / "cnm"
        self.root.mkdir()
        self.data = b"%PDF-1.4\nexample\n%%EOF"
        (self.root / "42.pdf").write_bytes(self.data)
        self.item = {"message_id": 42, "field": "file", "relative_path": "42.pdf",
                     "observed_bytes": len(self.data), "sha256": hashlib.sha256(self.data).hexdigest(),
                     "review_basis": "Original teacher exam-question caption",
                     "known_issue": "Student answers unverified"}
        self.write("web-message-observations.json", {"messages": [{"message_id": 42, "text": "Question paper"}]})
        self.write("web-selected-media.json", {"messages_evidence": "web-message-observations.json",
                                               "selected_downloads": [self.item]})
        self.batch = {"sources": [{"key": "cnm", "chat": "CNM", "directory": str(self.root),
                                   "status": "partial_web_collection_in_progress"}]}
        (self.private / "telegram-batch-2026-11-02-selective.json").write_text(json.dumps(self.batch))

    def write(self, name, value):
        (self.root / name).write_text(json.dumps(value), encoding="utf-8")

    def test_indexes_partial_without_completing_source_and_preserves_caveats(self):
        before = (self.private / "telegram-batch-2026-11-02-selective.json").read_bytes()
        result = build_web_pdf_index(self.private)
        row = json.loads((self.private / result["index"]).read_text())
        self.assertEqual(result["counts"]["selected_pdf_records"], 1)
        self.assertFalse(row["source_full_chat_or_all_media_complete"])
        self.assertEqual(row["selected_media"]["known_issue"], self.item["known_issue"])
        self.assertEqual(row["teacher_review"], "pending")
        self.assertEqual(before, (self.private / "telegram-batch-2026-11-02-selective.json").read_bytes())

    def test_changed_bytes_fail_without_replacing_existing_index(self):
        build_web_pdf_index(self.private)
        before = (self.private / "reviewed-web-pdfs.jsonl").read_bytes()
        (self.root / "42.pdf").write_bytes(b"%PDF-1.4\nchanged\n%%EOF")
        with self.assertRaises(ValueError):
            build_web_pdf_index(self.private)
        self.assertEqual(before, (self.private / "reviewed-web-pdfs.jsonl").read_bytes())

    def test_missing_original_evidence_fails(self):
        self.write("web-message-observations.json", {"messages": []})
        with self.assertRaises(ValueError):
            build_web_pdf_index(self.private)

    def test_indexed_source_is_skipped(self):
        self.batch["sources"][0]["status"] = "indexed"
        (self.private / "telegram-batch-2026-11-02-selective.json").write_text(json.dumps(self.batch))
        result = build_web_pdf_index(self.private)
        self.assertEqual(result["counts"]["selected_pdf_records"], 0)

    def test_forward_reuses_verified_original_in_both_directions(self):
        name = "Practice.pdf"
        original = {"message_id": 42, "file_name": name, "display_size": "1 KB", "text": name}
        forwarded = dict(original, message_id=52, text="Forwarded from CNM\nPractice.pdf")
        observed = {42: original, 52: forwarded}
        proof = {"from_message_id": 52, "message_id": 42, "chat_url_before": "CNM",
                 "chat_url_after": "CNM", "native_forward_navigation_verified": True}
        for target, bank_id in ((52, 42), (42, 52)):
            item = {"id": target, "field": "file", "filename": name, "review": "Verified practice",
                    "forward_origin": proof}
            entry = dict(self.item, message_id=bank_id, display_size="1 KB", original_filename=name)
            result = link_forward(self.root, observed[target], item, observed, {(bank_id, "file"): entry})
            self.assertEqual(result["verified_bank_message_id"], bank_id)
            self.assertEqual(result["relative_path"], entry["relative_path"])
            self.assertIsNone(result["download_path"])
            self.assertEqual(result["sha256"], entry["sha256"])
        item["forward_origin"] = dict(proof, native_forward_navigation_verified=False)
        with self.assertRaises(ValueError):
            link_forward(self.root, observed[target], item, observed, {(bank_id, "file"): entry})


if __name__ == "__main__":
    unittest.main()
