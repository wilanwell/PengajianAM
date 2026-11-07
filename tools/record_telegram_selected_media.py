"""Verify and register media already reviewed/downloaded through Telegram UI."""

import argparse
import hashlib
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path


PRIVATE = Path(__file__).resolve().parents[1] / "content/reference_bank/private"


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write(path, value):
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


def record(args):
    batch_path = PRIVATE / "telegram-batch-2026-11-02-selective.json"
    batch = read(batch_path)
    source = next(s for s in batch["sources"] if s["key"] == args.source)
    base = Path(source["directory"]).resolve()
    if not base.is_relative_to(PRIVATE.resolve()):
        raise ValueError("Source directory is outside the local bank")
    raw = read(base / "result.json")
    message = next(m for m in raw["messages"] if m["id"] == args.message_id)
    if args.field not in message:
        raise ValueError("Message has no attachment of this kind")
    original = None
    if args.from_downloads or args.download_path:
        name = message.get("file_name", "")
        if args.field != "file" or not name or Path(name).name != name or "/" in name or "\\" in name:
            raise ValueError("Unsafe filename or unsupported attachment kind")
        downloads = Path.home() / "Downloads"
        original = Path(args.download_path).resolve() if args.download_path else (downloads / "Telegram Desktop" / name).resolve()
        if not original.is_relative_to(downloads.resolve()):
            raise ValueError("Download path escapes its folder")
        candidate = original
        target = base / "selected-files" / f"{args.message_id}__{name}"
    else:
        if not args.local_file:
            raise ValueError("Provide a local file or --from-downloads")
        candidate = (base / args.local_file).resolve()
        if not candidate.is_relative_to(base):
            raise ValueError("Local file is outside its source folder")
        target = candidate
    data = candidate.read_bytes()
    if not data:
        raise ValueError("Empty download cannot be recorded as complete")
    expected = message.get("file_size") if args.field == "file" else None
    if expected is not None and len(data) != expected:
        raise ValueError(f"Incomplete download: {len(data)} / {expected} bytes")
    suffix = candidate.suffix.lower()
    if suffix == ".pdf" and not data.startswith(b"%PDF-"):
        raise ValueError("Invalid PDF signature")
    if suffix in (".docx", ".pptx", ".xlsx", ".odt") and not data.startswith(b"PK"):
        raise ValueError("Invalid document container signature")
    if args.field == "photo":
        if suffix in (".jpg", ".jpeg"):
            if not (data.startswith(b"\xff\xd8") and data.endswith(b"\xff\xd9")):
                raise ValueError("Incomplete JPEG")
        elif suffix == ".png":
            if not (data.startswith(b"\x89PNG\r\n\x1a\n") and b"IEND" in data[-12:]):
                raise ValueError("Incomplete PNG")
        else:
            raise ValueError("Unsupported photo format; inspect manually")
    digest = hashlib.sha256(data).hexdigest()
    if original:
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists():
            if hashlib.sha256(target.read_bytes()).hexdigest() != digest:
                raise ValueError("Target exists with different content; refusing overwrite")
        else:
            shutil.copy2(original, target)
        if hashlib.sha256(target.read_bytes()).hexdigest() != digest:
            raise ValueError("Bank copy failed hash verification")
    item = {
        "message_id": args.message_id, "field": args.field,
        "relative_path": str(target.relative_to(base)), "observed_bytes": len(data),
        "sha256": digest, "status": "download_complete_verified",
        "review_basis": args.review,
        "verified_at_utc": datetime.now(timezone.utc).isoformat(),
    }
    if expected is not None:
        item["expected_bytes"] = expected
    if message.get("file_name"):
        item["original_filename"] = message["file_name"]
    if original:
        item["download_path"] = str(original)
        item["download_method"] = "Telegram Web browser Download and local bank copy" if args.download_path else "Telegram Desktop Download and local bank copy"
    items = source.setdefault("selected_downloads", [])
    previous = next((x for x in items if (x["message_id"], x["field"]) == (args.message_id, args.field)), None)
    if previous is not None:
        if previous.get("sha256") and previous["sha256"] != digest:
            raise ValueError("A different verified file is already registered for this message")
        previous.update(item)
    else:
        items.append(item)
    source.update({"status": "selective_media_download_in_progress", "media_downloads_started": True,
                   "verified_completed_media": sum(bool(x.get("sha256")) for x in items)})
    plan_path = base / "selection-review.json"
    plan = read(plan_path)
    row = next(r for r in plan["attachments"] if (r["message_id"], r["kind"]) == (args.message_id, args.field))
    row.update({"decision": "approved_exam_material_native_review", "downloaded": True,
                "relative_path": item["relative_path"], "bytes": len(data), "sha256": digest,
                "review_basis": args.review, "verified_at_utc": item["verified_at_utc"]})
    for kind, key in (("photo", "verified_completed_photos"), ("file", "verified_completed_documents")):
        batch[key] = sum(x["field"] == kind and bool(x.get("sha256"))
                         for s in batch["sources"] for x in s.get("selected_downloads", []))
    batch["last_progress_checked_at_utc"] = item["verified_at_utc"]
    write(plan_path, plan)
    write(batch_path, batch)
    return item


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source")
    parser.add_argument("message_id", type=int)
    parser.add_argument("field", choices=("file", "photo"))
    choice = parser.add_mutually_exclusive_group(required=True)
    choice.add_argument("--from-downloads", action="store_true")
    choice.add_argument("--download-path", help="Exact browser download path returned by the browser tool")
    choice.add_argument("--local-file")
    parser.add_argument("--review", required=True, help="Observed native context and/or visual review evidence")
    print(json.dumps(record(parser.parse_args()), ensure_ascii=False, indent=2))
