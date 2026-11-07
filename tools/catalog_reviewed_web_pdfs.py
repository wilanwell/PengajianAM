"""Index verified, selected Web PDFs while preserving partial-source coverage.

This does not import or reconstruct a full Telegram chat, and does not mark an
acquisition source complete. It never opens PDFs in an external application.
"""
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def build_web_pdf_index(private):
    private = Path(private).resolve()
    batch_path = private / "telegram-batch-2026-11-02-selective.json"
    if not batch_path.exists():
        return None
    records, collections = [], []
    for source in read(batch_path)["sources"]:
        # Full exports retain their existing immutable import records.
        if source["status"] == "indexed":
            continue
        root = Path(source["directory"]).resolve()
        if not root.is_relative_to(private):
            raise ValueError("Selected source escapes private bank")
        registry_path = root / "web-selected-media.json"
        if not registry_path.exists():
            continue
        registry = read(registry_path)
        evidence_path = (root / registry["messages_evidence"]).resolve()
        if not evidence_path.is_relative_to(root):
            raise ValueError("Message evidence escapes selected source")
        observed = {m["message_id"]: m for m in read(evidence_path)["messages"]}
        selected = []
        seen = set()
        for item in registry["selected_downloads"]:
            if item["field"] != "file" or Path(item["relative_path"]).suffix.lower() != ".pdf":
                continue
            mid = item["message_id"]
            if mid in seen:
                raise ValueError("Duplicate selected message ID")
            seen.add(mid)
            if not item.get("review_basis") or mid not in observed:
                raise ValueError("PDF requires explicit review and original-message evidence")
            path = (root / item["relative_path"]).resolve(strict=True)
            if not path.is_relative_to(root):
                raise ValueError("Selected PDF escapes source")
            data = path.read_bytes()
            if (len(data) != item["observed_bytes"]
                    or hashlib.sha256(data).hexdigest() != item["sha256"]
                    or not data.startswith(b"%PDF-") or b"%%EOF" not in data[-8192:]):
                raise ValueError(f"Selected PDF no longer matches verified bytes: {source['key']}:{mid}")
            record = {
                "reference_id": f"telegram-web:{source['key']}:{mid}:file",
                "source_key": source["key"], "chat_name": source["chat"],
                "message_id": mid, "source_format": "reviewed_telegram_web_partial_dom",
                "coverage": "selected_pdf_only_partial_chat_metadata",
                "source_full_chat_or_all_media_complete": False,
                "original_message": observed[mid],
                "evidence_path": evidence_path.relative_to(private).as_posix(),
                "bank_relative_path": path.relative_to(private).as_posix(),
                # Preserve caveats, verification details and original filenames.
                "selected_media": item,
                "academic_accuracy": item.get("academic_accuracy", "not_verified"),
                "teacher_review": item.get("teacher_review", "pending"),
                "cohort_2026_alignment": item.get("cohort_2026_alignment", "not_verified"),
            }
            selected.append(record)
        records.extend(selected)
        collections.append({
            "source_key": source["key"], "chat_name": source["chat"],
            "source_format": "reviewed_telegram_web_partial_dom",
            "coverage": "selected_pdf_only_partial_chat_metadata",
            "source_full_chat_or_all_media_complete": False,
            "selected_pdf_records": len(selected),
            "unique_pdf_sha256": len({x["selected_media"]["sha256"] for x in selected}),
            "registry": registry_path.relative_to(private).as_posix(),
            "academic_accuracy": "not_verified", "teacher_review": "pending",
        })
    index_name = "reviewed-web-pdfs.jsonl"
    # Validate everything before replacing the searchable index.
    temporary = private / (index_name + ".tmp")
    temporary.write_text("".join(json.dumps(r, ensure_ascii=False) + "\n" for r in records), encoding="utf-8")
    temporary.replace(private / index_name)
    return {
        "updated_at_utc": datetime.now(timezone.utc).isoformat(),
        "index": index_name, "collections": collections,
        "counts": {"selected_pdf_records": len(records),
                   "unique_pdf_sha256": len({r["selected_media"]["sha256"] for r in records})},
        "coverage": "Selected PDFs indexed; full chats and media acquisition remain partial",
        "academic_accuracy": "not_verified", "teacher_review": "pending",
    }


if __name__ == "__main__":
    private = Path(__file__).resolve().parents[1] / "content/reference_bank/private"
    result = build_web_pdf_index(private)
    catalog_path = private / "catalog.json"
    catalog = read(catalog_path)
    catalog["reviewed_web_pdf_bank"] = result
    catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))
