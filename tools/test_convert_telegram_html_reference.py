import json
import tempfile
import unittest
from pathlib import Path

from convert_telegram_html_reference import convert_export
from import_telegram_reference import import_export


class TelegramHTMLReferenceTest(unittest.TestCase):
    def test_copy_preserves_native_html_reply_media_unicode_and_omitted_video(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "source"
            (source / "files").mkdir(parents=True)
            (source / "files/soalan.pdf").write_bytes(b"synthetic attachment")
            first = '''<html><body>
            <div class="message service" id="message-1">Display date</div>
            <div class="message default" id="message51"><div class="body">
              <div class="pull_right date details" title="02.11.2026 10:00:00 UTC+08:00">10:00</div>
              <div class="from_name">Cikgu</div><div class="text">Soalan &amp; jawapan<br>Peratus – 第</div>
              <a class="media media_file" href="files/soalan.pdf"><div class="title">soalan.pdf</div></a>
            </div></div></body></html>'''
            second = '''<html><body><div class="message default joined" id="message52"><div class="body">
              <div class="pull_right date details" title="02.11.2026 10:01:00 UTC+08:00">10:01</div>
              <div class="reply_to"><a href="messages.html#go_to_message51">this message</a></div>
              <div class="text">Pembetulan</div><div class="media media_video"><div class="title">Video file</div>
                <div class="description">Not included, change data exporting settings to download.</div></div>
              <div class="media media_poll">A: 50%, B: 50%</div>
            </div></div></body></html>'''
            (source / "messages.html").write_text(first, encoding="utf-8")
            (source / "messages2.html").write_text(second, encoding="utf-8")
            output = convert_export(source, 2, {"id": 7, "name": "Sintetik", "type": "public_channel"}, root / "preserved")
            derived = json.loads(output.read_text(encoding="utf-8"))
            self.assertEqual(derived["_source_format"], "telegram_desktop_html_derived")
            self.assertEqual(len(derived["messages"]), 2)
            self.assertEqual(derived["messages"][0]["text"], "Soalan & jawapan\nPeratus – 第")
            self.assertEqual(derived["messages"][1]["reply_to_message_id"], 51)
            self.assertEqual(derived["messages"][1]["from"], "Cikgu")
            self.assertTrue(derived["messages"][1]["html_sender_inherited"])
            self.assertEqual(derived["messages"][1]["media_type"], "video_file")
            self.assertEqual(len(derived["messages"][1]["html_media"]), 1)
            self.assertIn("A: 50%", derived["messages"][1]["html_visible_text"])
            self.assertEqual((source / "messages.html").read_text(encoding="utf-8"), first)
            result = import_export(output, root / "imports")
            manifest = json.loads((Path(result["output"]) / "manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(manifest["source_format"], "telegram_desktop_html_derived")
            self.assertEqual(result["counts"]["messages"], 2)

    def test_incomplete_export_cannot_be_converted_or_copied(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "source"
            source.mkdir()
            (source / "messages.html").write_text('<html><div class="message default" id="message1">Partial', encoding="utf-8")
            with self.assertRaises(ValueError):
                convert_export(source, 1, {"id": 7}, root / "copy")
            self.assertFalse((root / "copy").exists())
            (source / "messages.html").write_text('<html><div class="message default" id="message1">Complete</div></html>', encoding="utf-8")
            with self.assertRaises(ValueError):
                convert_export(source, 2, {"id": 7}, root / "copy")
            self.assertFalse((root / "copy").exists())


if __name__ == "__main__":
    unittest.main()
