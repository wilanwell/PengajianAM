"""Build a local source catalogue from completed Telegram reference imports."""

import json
from datetime import datetime, timezone
from pathlib import Path

from catalog_reviewed_web_pdfs import build_web_pdf_index


PRIVATE = Path(__file__).resolve().parents[1] / "content/reference_bank/private"


def build_catalog(private=PRIVATE, imports_root=None):
    private = Path(private)
    imports_root = Path(imports_root) if imports_root is not None else private / "imports"
    media_policies = {}
    for batch_record in private.glob("telegram-batch-*.json"):
        for source in json.loads(batch_record.read_text(encoding="utf-8"))["sources"]:
            media_policies[str(Path(source["directory"]).resolve())] = source.get("media_policy", {})
    sources = []
    media_by_hash = {}
    for manifest_path in sorted(imports_root.glob("tg-*/manifest.json")):
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        batch = manifest["batch_id"]
        unavailable, excluded, excluded_videos, excluded_voice, excluded_content = [], 0, 0, 0, []
        held_content = []
        media_policy = media_policies.get(str(Path(manifest["source_export"]).parent.resolve()), {})
        media_hashes, dates = set(), []
        references, message_count = 0, 0
        with (manifest_path.parent / "messages.jsonl").open(encoding="utf-8") as stream:
            for line in stream:
                message = json.loads(line)
                message_count += 1
                if message.get("date"):
                    dates.append(message["date"])
                for attachment in message["attachments"]:
                    if attachment["field"] == "thumbnail":
                        continue
                    reference = {
                        "batch_id": batch, "chat_key": message["chat_key"],
                        "message_id": message["message_id"],
                        "field": attachment["field"], "path": attachment["export_path"],
                    }
                    if attachment["status"] == "available":
                        references += 1
                        digest = attachment["sha256"]
                        media_hashes.add(digest)
                        media_by_hash.setdefault(digest, []).append(reference)
                    elif str(message["message_id"]) in media_policy.get("held_message_ids", {}):
                        held_content.append({**reference, "filename": message["telegram"].get("file_name"), "reason": media_policy["held_message_ids"][str(message["message_id"])]})
                    elif message["telegram"].get("file_name") in media_policy.get("excluded_filenames", []):
                        excluded_content.append({**reference, "filename": message["telegram"].get("file_name"), "reason": "user_excluded_content"})
                    elif str(message["message_id"]) in media_policy.get("excluded_message_ids", {}):
                        excluded_content.append({**reference, "filename": message["telegram"].get("file_name"), "reason": media_policy["excluded_message_ids"][str(message["message_id"])]})
                    elif message["telegram"].get("media_type") in ("sticker", "animation"):
                        excluded += 1
                    elif media_policy.get("exclude_videos") and (
                        message["telegram"].get("media_type") in ("video_file", "video_message")
                        or message["telegram"].get("mime_type", "").startswith("video/")
                    ):
                        excluded_videos += 1
                    elif media_policy.get("exclude_voice_messages") and message["telegram"].get("media_type") == "voice_message":
                        excluded_voice += 1
                    else:
                        unavailable.append({**reference, "filename": message["telegram"].get("file_name")})
        if message_count != manifest["counts"]["messages"]:
            raise ValueError(f"Bilangan rekod tidak sepadan dengan manifest: {batch}")
        sources.append({
            "batch_id": batch, "source_export": manifest["source_export"],
            "source_format": manifest.get("source_format", "telegram_desktop_json"),
            "chats": manifest["chats"], "counts": manifest["counts"],
            "date_from": min(dates) if dates else None, "date_to": max(dates) if dates else None,
            "primary_media_references": references, "unique_primary_media": len(media_hashes),
            "intentionally_excluded_stickers_and_gifs": excluded,
            "intentionally_excluded_videos": excluded_videos, "media_policy": media_policy,
            "intentionally_excluded_voice_messages": excluded_voice,
            "intentionally_excluded_content": excluded_content,
            "held_for_review_attachments": held_content,
            "unavailable_selected_attachments": unavailable,
            "review_status": manifest["review_status"], "teacher_review": manifest["teacher_review"],
        })
    duplicate_groups = [
        {"sha256": digest, "references": references}
        for digest, references in sorted(media_by_hash.items())
        if len({r["batch_id"] for r in references}) > 1
    ]
    catalogue = {
        "schema_version": 1, "updated_at_utc": datetime.now(timezone.utc).isoformat(),
        "counts": {
            "import_batches": len(sources),
            "distinct_chats": len({c["id"] for source in sources for c in source["chats"]}),
            "message_records": sum(s["counts"]["messages"] for s in sources),
            "unique_primary_media": len(media_by_hash),
            "media_hashes_repeated_across_imports": len(duplicate_groups),
            "unavailable_selected_attachments": sum(len(s["unavailable_selected_attachments"]) for s in sources),
            "held_for_review_attachments": sum(len(s["held_for_review_attachments"]) for s in sources),
        },
        "sources": sources, "duplicate_index": "cross-source-duplicates.jsonl",
        "review_status": "indexed_not_academically_validated",
    }
    private.mkdir(parents=True, exist_ok=True)
    web_pdf_bank = build_web_pdf_index(private)
    if web_pdf_bank is not None:
        catalogue["reviewed_web_pdf_bank"] = web_pdf_bank
    (private / "catalog.json").write_text(json.dumps(catalogue, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    with (private / "cross-source-duplicates.jsonl").open("w", encoding="utf-8") as stream:
        for group in duplicate_groups:
            stream.write(json.dumps(group, ensure_ascii=False) + "\n")
    for batch_record in private.glob("telegram-batch-*.json"):
        record = json.loads(batch_record.read_text(encoding="utf-8"))
        for entry in record["sources"]:
            imported = next((s for s in sources if Path(s["source_export"]).parent.resolve() == Path(entry["directory"]).resolve()), None)
            if imported:
                entry.update({
                    "status": "indexed", "batch_id": imported["batch_id"],
                    "messages_indexed": imported["counts"]["messages"],
                    "selected_attachments_pending": len(imported["unavailable_selected_attachments"]),
                    "attachments_held_for_review": len(imported["held_for_review_attachments"]),
                })
        record["status"] = "all_indexed" if all(e["status"] == "indexed" for e in record["sources"]) else "in_progress"
        batch_record.write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    summary_path = private.parent / "existing-summary.json"
    if summary_path.exists():
        summary = json.loads(summary_path.read_text(encoding="utf-8"))
        summary.update({
            "full_chat_exports_imported": catalogue["counts"]["distinct_chats"],
            "telegram_messages_indexed": catalogue["counts"]["message_records"],
            "telegram_selected_attachments_pending": catalogue["counts"]["unavailable_selected_attachments"],
            "telegram_catalog_updated_at_utc": catalogue["updated_at_utc"],
        })
        summary_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return catalogue["counts"]


if __name__ == "__main__":
    print(json.dumps(build_catalog(), ensure_ascii=False, indent=2))
