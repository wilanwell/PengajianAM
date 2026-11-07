"""Register already reviewed browser downloads; never downloads or approves media."""

import argparse
import hashlib
import json
import re
import shutil
from pathlib import Path
from types import SimpleNamespace

from record_telegram_selected_media import PRIVATE, read, write, record


def register(payload_path):
    payload = read(Path(payload_path))
    batch_path = PRIVATE / "telegram-batch-2026-11-02-selective.json"
    batch = read(batch_path)
    source = next(s for s in batch["sources"] if s["key"] == payload["source"])
    if source["status"] == "indexed":
        raise ValueError("Indexed source is immutable; refusing further registration")
    base = Path(source["directory"]).resolve()
    if not base.is_relative_to(PRIVATE.resolve()):
        raise ValueError("Source escapes bank")
    messages = {m["id"]: m for m in read(base / "result.json")["messages"]}
    completed = []
    for item in payload["downloads"]:
        field = item.get("field", "file")
        if field not in ("file", "photo") or field not in messages[item["id"]]:
            raise ValueError("Unsupported media or wrong original message")
        if not item.get("review"):
            raise ValueError("Explicit review evidence is required")
        downloaded = Path(item["path"]).resolve()
        if not downloaded.is_relative_to((Path.home() / "Downloads").resolve()):
            raise ValueError("Download escapes Downloads")
        args = SimpleNamespace(source=payload["source"], message_id=item["id"],
                               field=field, from_downloads=False, local_file=None,
                               download_path=str(downloaded), review=item["review"])
        if field == "photo":
            suffix = ".jpg" if downloaded.suffix.lower() in (".jpg", ".jpeg") else downloaded.suffix.lower()
            if suffix not in (".jpg", ".png"):
                raise ValueError("Unsupported photo format")
            label = re.sub(r"[^A-Za-z0-9_-]", "_", item.get("label", "reviewed_photo"))
            target = base / "selected-photos" / f"{item['id']}__{label}{suffix}"
            target.parent.mkdir(exist_ok=True)
            if target.exists():
                if hashlib.sha256(target.read_bytes()).digest() != hashlib.sha256(downloaded.read_bytes()).digest():
                    raise ValueError("Different target exists; refusing overwrite")
            else:
                shutil.copy2(downloaded, target)
            args.download_path = None
            args.local_file = str(target.relative_to(base))
        result = record(args)
        batch = read(batch_path)
        source = next(s for s in batch["sources"] if s["key"] == payload["source"])
        entry = next(x for x in source["selected_downloads"]
                     if (x["message_id"], x["field"]) == (item["id"], field))
        entry.update(download_path=str(downloaded),
                     download_method="Telegram Web exact reviewed image downloadMedia" if field == "photo"
                     else "Telegram Web context-menu Download and local bank copy")
        write(batch_path, batch)
        completed.append({"id": item["id"], "field": field, "bytes": result["observed_bytes"]})
    return completed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("payload", nargs="?", default=str(PRIVATE / "telegram-web-pending-downloads.json"))
    print(json.dumps(register(parser.parse_args().payload), ensure_ascii=False, indent=2))
