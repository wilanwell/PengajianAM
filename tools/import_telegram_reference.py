"""Index a local Telegram JSON export without contacting Telegram or changing sources."""

import argparse
import hashlib
import json
import tempfile
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path


DEFAULT_OUTPUT = Path(__file__).resolve().parents[1] / "content/reference_bank/private/imports"


def sha256_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def plain_text(value):
    if isinstance(value, str):
        return value
    if isinstance(value, list):
        return "".join(plain_text(part) for part in value)
    if isinstance(value, dict):
        return plain_text(value.get("text", ""))
    return ""


def export_chats(data):
    if isinstance(data, dict) and isinstance(data.get("messages"), list):
        chats = [data]
    elif isinstance(data, dict) and isinstance(data.get("chats"), dict):
        chats = data["chats"].get("list")
    else:
        chats = None
    if not isinstance(chats, list) or any(
        not isinstance(chat, dict)
        or not isinstance(chat.get("messages"), list)
        or any(not isinstance(message, dict) for message in chat["messages"])
        for chat in chats
    ):
        raise ValueError("Bukan eksport JSON Telegram yang disokong (messages atau chats.list).")
    return chats


def json_line(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True) + "\n"


def import_export(export_file, output_root=DEFAULT_OUTPUT):
    export_file = Path(export_file).resolve(strict=True)
    source_root = export_file.parent
    output_root = Path(output_root).resolve()
    if output_root == source_root or source_root in output_root.parents:
        raise ValueError("Folder output mesti berada di luar folder eksport Telegram.")
    export_hash = sha256_file(export_file)
    chats = export_chats(json.loads(export_file.read_text(encoding="utf-8-sig")))

    files = []
    by_path = {}
    first_by_hash = {}
    for path in sorted(source_root.rglob("*")):
        if not path.is_file():
            continue
        resolved = path.resolve()
        if source_root not in resolved.parents:
            raise ValueError("Eksport mengandungi pautan fail di luar folder sumber.")
        if path == export_file:
            continue
        relative = path.relative_to(source_root).as_posix()
        digest = sha256_file(path)
        record = {
            "path": relative,
            "bytes": path.stat().st_size,
            "sha256": digest,
            "duplicate_of": first_by_hash.get(digest),
        }
        first_by_hash.setdefault(digest, relative)
        files.append(record)
        by_path[relative] = record

    fingerprint = hashlib.sha256()
    fingerprint.update(export_hash.encode("ascii"))
    for record in files:
        fingerprint.update(json_line(record).encode("utf-8"))
    archive_hash = fingerprint.hexdigest()
    batch_id = "tg-" + archive_hash[:24]
    batch_dir = output_root / batch_id

    missing = set()
    messages = []
    chat_summaries = []
    for chat_index, chat in enumerate(chats):
        chat_key = f"{chat_index}:{chat.get('id', 'unknown')}"
        chat_summaries.append({
            "chat_key": chat_key, "id": chat.get("id"), "name": chat.get("name"),
            "type": chat.get("type"), "messages": len(chat["messages"]),
        })
        for message_index, message in enumerate(chat["messages"]):
            attachments = []
            for field in ("file", "photo", "thumbnail"):
                value = message.get(field)
                if not isinstance(value, str) or not value:
                    continue
                candidate = (source_root / value).resolve()
                safe = source_root in candidate.parents
                relative = candidate.relative_to(source_root).as_posix() if safe else None
                found = by_path.get(relative) if safe else None
                state = "available" if found else ("missing" if safe else "outside_export")
                attachments.append({
                    "field": field, "export_path": value, "status": state,
                    "sha256": found["sha256"] if found else None,
                })
                if not found:
                    missing.add((value, state))
            messages.append({
                "batch_id": batch_id, "chat_key": chat_key,
                "message_index": message_index, "message_id": message.get("id"),
                "date": message.get("date"), "reply_to_message_id": message.get("reply_to_message_id"),
                "text": plain_text(message.get("text", "")),
                "attachments": attachments, "review_status": "unverified",
                "telegram": message,
            })

    if sha256_file(export_file) != export_hash:
        raise ValueError("Fail eksport berubah semasa import. Cuba lagi selepas eksport selesai.")
    manifest = {
        "schema_version": 1, "batch_id": batch_id, "archive_sha256": archive_hash,
        "export_sha256": export_hash, "source_export": str(export_file),
        "imported_at_utc": datetime.now(timezone.utc).isoformat(),
        "review_status": "unverified", "teacher_review": "pending",
        "source_format": chats[0].get("_source_format", "telegram_desktop_json") if chats else "telegram_desktop_json",
        "source_pages": chats[0].get("_source_pages") if chats else None,
        "attachment_content_extracted": False,
        "counts": {
            "chats": len(chats), "messages": len(messages), "files": len(files),
            "duplicate_files": sum(count - 1 for count in Counter(f["sha256"] for f in files).values()),
            "unavailable_attachment_paths": len(missing),
        },
        "unavailable_attachments": [{"path": path, "status": state} for path, state in sorted(missing)],
        "chats": chat_summaries,
    }
    if batch_dir.exists():
        prior = json.loads((batch_dir / "manifest.json").read_text(encoding="utf-8"))
        if prior.get("archive_sha256") != archive_hash:
            raise ValueError("ID kelompok bertindih; output sedia ada tidak ditulis semula.")
        return {"status": "already_imported", "output": str(batch_dir), "counts": prior["counts"]}

    output_root.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".telegram-import-", dir=output_root) as temporary:
        staging = Path(temporary) / "batch"
        staging.mkdir()
        (staging / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        for filename, records in (("messages.jsonl", messages), ("files.jsonl", files)):
            with (staging / filename).open("w", encoding="utf-8", newline="\n") as stream:
                for record in records:
                    stream.write(json_line(record))
        staging.rename(batch_dir)
    return {"status": "imported", "output": str(batch_dir), "counts": manifest["counts"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export_file", type=Path, help="Laluan result.json daripada Telegram Desktop")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    try:
        result = import_export(args.export_file, args.output)
    except (OSError, ValueError) as error:
        parser.exit(1, f"Import gagal: {error}\n")
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
