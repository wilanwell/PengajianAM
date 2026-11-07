"""Derive searchable JSON from a verified-complete native Telegram HTML export.

Native HTML pages and attachments remain the source of record. This is not a
native Telegram JSON export and does not reconstruct omitted sender identifiers.
"""

import argparse
import hashlib
import json
import re
import shutil
from datetime import datetime
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote


class Node:
    def __init__(self, tag, attrs=()):
        self.tag, self.attrs, self.children = tag, dict(attrs), []

    @property
    def classes(self):
        return set(self.attrs.get("class", "").split())

    def walk(self):
        yield self
        for child in self.children:
            if isinstance(child, Node):
                yield from child.walk()

    def text(self):
        value = "".join(child.text() if isinstance(child, Node) else child for child in self.children)
        return "\n" if self.tag == "br" else value


class TelegramHTML(HTMLParser):
    VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.root = Node("root")
        self.stack = [self.root]

    def handle_starttag(self, tag, attrs):
        node = Node(tag, attrs)
        self.stack[-1].children.append(node)
        if tag not in self.VOID:
            self.stack.append(node)

    def handle_startendtag(self, tag, attrs):
        self.stack[-1].children.append(Node(tag, attrs))

    def handle_endtag(self, tag):
        for index in range(len(self.stack) - 1, 0, -1):
            if self.stack[index].tag == tag:
                del self.stack[index:]
                break

    def handle_data(self, data):
        self.stack[-1].children.append(data)


def clean_text(value):
    return "\n".join(line.strip() for line in value.splitlines() if line.strip())


def page_order(path):
    match = re.fullmatch(r"messages(\d*)\.html", path.name)
    return int(match.group(1) or "1")


def read_header(path):
    # The early metadata survives even when a previous JSON export was stopped.
    with Path(path).open(encoding="utf-8-sig") as stream:
        prefix = stream.read(16384).split('"messages"', 1)[0].rstrip().rstrip(",")
    return json.loads(prefix + "}")


def convert_export(source, expected_messages, metadata, destination=None):
    source = Path(source).resolve(strict=True)
    pages = sorted(source.glob("messages*.html"), key=page_order)
    if not pages:
        raise ValueError("Tiada halaman HTML Telegram.")
    page_numbers = [page_order(page) for page in pages]
    if page_numbers != list(range(1, len(pages) + 1)):
        raise ValueError("Urutan halaman HTML tidak lengkap.")
    records, page_proofs, ids = [], [], set()
    previous_sender = None
    for page in pages:
        raw = page.read_text(encoding="utf-8-sig")
        if not raw.rstrip().lower().endswith("</html>"):
            raise ValueError("Halaman HTML masih belum lengkap.")
        parser = TelegramHTML()
        parser.feed(raw)
        page_proofs.append({"path": page.name, "sha256": hashlib.sha256(page.read_bytes()).hexdigest()})
        for node in parser.root.walk():
            match = re.fullmatch(r"message(\d+)", node.attrs.get("id", ""))
            if "message" not in node.classes or not match:
                continue  # Negative IDs are display-only date separators.
            message_id = int(match.group(1))
            if message_id in ids:
                raise ValueError(f"ID mesej berulang dalam HTML: {message_id}")
            ids.add(message_id)
            descendants = list(node.walk())
            body = next((child for child in node.children if isinstance(child, Node) and "body" in child.classes), node)
            sender = next((clean_text(child.text()) for child in body.children if isinstance(child, Node) and "from_name" in child.classes), None)
            inherited = sender is None and "joined" in node.classes
            if inherited:
                sender = previous_sender
            if sender:
                previous_sender = sender
            dates = [n.attrs["title"] for n in descendants if "date" in n.classes and "pull_right" in n.classes and n.attrs.get("title")]
            date = None
            if dates:
                try:
                    date = datetime.strptime(dates[0], "%d.%m.%Y %H:%M:%S UTC%z").isoformat()
                except ValueError:
                    date = dates[0]
            visible = clean_text(node.text())
            caption = "\n".join(clean_text(n.text()) for n in descendants if n.tag == "div" and "text" in n.classes)
            record = {
                "id": message_id, "type": "service" if "service" in node.classes else "message",
                "date": date, "from": sender, "text": caption or visible,
                "html_visible_text": visible, "html_source": f"{page.name}#message{message_id}",
                "html_sender_inherited": inherited, "source_format": "telegram_desktop_html_derived",
            }
            media = []
            for child in descendants:
                if child.tag == "a":
                    href = child.attrs.get("href", "")
                    reply = re.search(r"#go_to_message(\d+)$", href)
                    if reply:
                        record["reply_to_message_id"] = int(reply.group(1))
                asset_classes = {"photo_wrap", "media_photo", "media_file", "media_video", "media_video_message", "media_voice_message", "media_sticker", "media_animation", "media_audio_file", "media_audio"}
                if not child.classes.intersection(asset_classes):
                    continue
                href = child.attrs.get("href")
                descriptions = [clean_text(n.text()) for n in child.walk() if "description" in n.classes]
                path = unquote(href) if href else "(" + (" ".join(descriptions) or "Media unavailable in HTML export") + ")"
                kind = "photo" if child.classes.intersection({"photo_wrap", "media_photo"}) else "file"
                media_type = next((value for cls, value in (
                    ("media_video", "video_file"), ("media_video_message", "video_message"),
                    ("media_voice_message", "voice_message"), ("media_sticker", "sticker"),
                    ("media_animation", "animation"),
                ) if cls in child.classes), None)
                title = next((clean_text(n.text()) for n in child.walk() if "title" in n.classes), None)
                if title == "Animation":
                    media_type = "animation"
                elif title == "Sticker":
                    media_type = "sticker"
                media.append({"field": kind, "path": path, "media_type": media_type})
                record.setdefault(kind, path)
                if media_type:
                    record.setdefault("media_type", media_type)
                if title and kind == "file":
                    record.setdefault("file_name", title)
                thumbnail = next((n.attrs.get("src") for n in child.walk() if n.tag == "img" and n.attrs.get("src")), None)
                if thumbnail:
                    record.setdefault("thumbnail", unquote(thumbnail))
            if media:
                record["html_media"] = media
            records.append(record)
    if len(records) != expected_messages:
        raise ValueError(f"HTML mengandungi {len(records)} mesej; jangkaan Telegram {expected_messages}.")
    target = Path(destination).resolve() if destination else source
    if target != source:
        if target.exists() and any(target.iterdir()):
            raise ValueError("Folder destinasi mesti kosong untuk mengekalkan sumber asal.")
        if source in target.parents or target in source.parents:
            raise ValueError("Folder sumber dan destinasi tidak boleh bersarang.")
        shutil.copytree(source, target, dirs_exist_ok=True)
        for page in page_proofs:
            if hashlib.sha256((target / page["path"]).read_bytes()).hexdigest() != page["sha256"]:
                raise ValueError("Halaman sumber berubah semasa disalin.")
    derived = {
        "name": metadata.get("name"), "id": metadata.get("id"), "type": metadata.get("type"),
        "_source_format": "telegram_desktop_html_derived", "_source_pages": page_proofs,
        "_derivation_note": "Derived from preserved native HTML; omitted account identifiers are not reconstructed.",
        "messages": records,
    }
    output = target / "derived-from-html.json"
    if output.exists():
        raise FileExistsError("JSON terbitan sudah ada; tidak ditulis semula.")
    output.write_text(json.dumps(derived, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return output


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--expected-messages", type=int, required=True)
    parser.add_argument("--metadata-from", type=Path, required=True)
    parser.add_argument("--copy-to", type=Path)
    parser.add_argument("--completion-verified", action="store_true", required=True)
    args = parser.parse_args()
    print(convert_export(args.source, args.expected_messages, read_header(args.metadata_from), args.copy_to))
