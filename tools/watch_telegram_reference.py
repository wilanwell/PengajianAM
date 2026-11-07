"""Wait for a completed local Telegram export, then index it once."""

import argparse
import json
import time
from datetime import datetime, timezone
from pathlib import Path

from import_telegram_reference import DEFAULT_OUTPUT, export_chats, import_export
from catalog_telegram_reference import build_catalog


def completed_export(path):
    """A live export is normally invalid JSON until Telegram closes its arrays."""
    try:
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        chats = export_chats(data)
    except (OSError, UnicodeError, ValueError):
        return None
    return {"chats": len(chats), "messages": sum(len(chat["messages"]) for chat in chats)}


def archive_signature(folder):
    files = []
    for path in folder.rglob("*"):
        if path.is_file():
            stat = path.stat()
            files.append((path.relative_to(folder).as_posix(), stat.st_size, stat.st_mtime_ns))
    return sorted(files)


def write_status(path, data):
    data = {**data, "checked_at_utc": datetime.now(timezone.utc).isoformat()}
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


def wait_and_import(export_file, status_file, output_root=DEFAULT_OUTPUT, poll_seconds=30, timeout_seconds=86400):
    export_file, status_file = Path(export_file).resolve(), Path(status_file).resolve()
    if export_file.parent == status_file.parent or export_file.parent in status_file.parents:
        raise ValueError("Fail status mesti berada di luar folder eksport.")
    status_file.parent.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    previous = None
    while time.monotonic() - started <= timeout_seconds:
        counts = completed_export(export_file)
        if counts is not None:
            current = archive_signature(export_file.parent)
            if previous == current:
                write_status(status_file, {
                    "status": "indexing", "source_export": str(export_file),
                    "json_valid": True, "json_counts": counts,
                })
                result = import_export(export_file, output_root)
                try:
                    catalogue = {"catalog_counts": build_catalog(Path(output_root).resolve().parent, output_root)}
                except Exception as error:
                    catalogue = {"catalog_error": f"{type(error).__name__}: {error}"}
                write_status(status_file, {
                    "status": "indexed", "source_export": str(export_file),
                    "completion_evidence": "valid Telegram JSON and unchanged archive across two polls",
                    "telegram_completion_screen_checked": False, "result": result,
                    **catalogue,
                })
                return result
            previous = current
        else:
            previous = None
        write_status(status_file, {
            "status": "waiting_for_complete_export", "source_export": str(export_file),
            "json_valid": counts is not None, "json_counts": counts,
        })
        time.sleep(poll_seconds)
    write_status(status_file, {"status": "timed_out", "source_export": str(export_file)})
    raise TimeoutError("Eksport belum lengkap dalam tempoh pemantauan.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export_file", type=Path)
    parser.add_argument("--status", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--poll-seconds", type=float, default=30)
    parser.add_argument("--timeout-seconds", type=float, default=86400)
    args = parser.parse_args()
    if args.poll_seconds <= 0 or args.timeout_seconds <= 0:
        parser.error("poll-seconds dan timeout-seconds mesti positif")
    try:
        result = wait_and_import(args.export_file, args.status, args.output, args.poll_seconds, args.timeout_seconds)
    except Exception as error:
        write_status(args.status, {"status": "failed", "error_type": type(error).__name__, "error": str(error)})
        raise
    print(json.dumps(result, ensure_ascii=False, indent=2), flush=True)


if __name__ == "__main__":
    main()
