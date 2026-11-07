"""Checkpoint a partial, manually reviewed Telegram Web collection.

This never declares a source complete or imports a partial source into the catalog.
"""
import argparse
import hashlib
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

from record_telegram_web_partial import PRIVATE, read, write, register


def checkpoint(source_key, run):
    batch_path = PRIVATE / "telegram-batch-2026-11-02-selective.json"
    batch = read(batch_path)
    source = next(s for s in batch["sources"] if s["key"] == source_key)
    if source["status"] == "indexed":
        raise ValueError("Indexed source is immutable")
    root = Path(source["directory"])
    registry_path = root / "web-selected-media.json"
    registry = read(registry_path)
    existing = {(x["message_id"], x["field"]) for x in registry["selected_downloads"]}
    downloads = []
    for name in ("web-pending-downloads.json", "web-pending-photos.json"):
        for item in read(root / name)["downloads"]:
            if item.get("registration_disposition") == "preserved_outside_pdf_priority":
                continue
            key = item["id"], item["field"]
            if key not in existing:
                downloads.append(item)
                existing.add(key)
    if downloads:
        payload = root / "web-latest-registration.json"
        write(payload, {"source": source_key, "downloads": downloads})
        register(payload)
    registry = read(registry_path)
    new_keys = {(x["id"], x["field"]) for x in downloads}
    for item in registry["selected_downloads"]:
        if (item["message_id"], item["field"]) in new_keys:
            data = (root / item["relative_path"]).read_bytes()
            if len(data) != item["observed_bytes"] or hashlib.sha256(data).hexdigest() != item["sha256"]:
                raise ValueError("Stored bytes changed")
            item.setdefault("academic_accuracy", "not_verified")
            item.setdefault("teacher_review", "pending")
            item.setdefault("cohort_2026_alignment", "not_verified")
    write(registry_path, registry)
    entries = registry["selected_downloads"]
    dispositions = read(root / "web-review-dispositions.json")
    queue_path = root / "web-files-review-queue.json"
    queue = read(queue_path)
    selected_files = {x["message_id"] for x in entries if x["field"] == "file"}
    linked_forwards = {x["message_id"] for x in entries if x.get("forward_origin")}
    screening_path = root / "web-pdf-screening-decisions.json"
    screening = read(screening_path) if screening_path.exists() else None
    approved = {x["message_id"]: x["review"] for x in screening["selected_pending_download"]} if screening else {}
    states = (("excluded_message_ids", "excluded_before_download"),
              ("downloaded_non_pdf_message_ids", "downloaded_non_pdf_preserved_outside_priority"),
              ("held_message_ids", "held_before_download"),
              ("deferred_file_image_reviews", "technical_visual_review_deferred"))
    for row in queue["rows"]:
        key = str(row["message_id"])
        if row["message_id"] in selected_files:
            state = "selected_verified_forward_reference" if row["message_id"] in linked_forwards else "selected_download_complete"
            row.update(review_status=state, note=None)
        elif row["message_id"] in approved:
            row.update(review_status="reviewed_selected_pending_download", note=approved[row["message_id"]])
        else:
            for mapping, state in states:
                if key in dispositions.get(mapping, {}):
                    row.update(review_status=state, note=dispositions[mapping][key])
                    break
    now = datetime.now(timezone.utc).isoformat()
    queue["counts"] = dict(Counter(x["review_status"] for x in queue["rows"]))
    queue["checked_at_utc"] = now
    write(queue_path, queue)
    photo_counts = {}
    gallery_path = root / "web-photos-gallery-observation.json"
    if gallery_path.exists():
        gallery = read(gallery_path)
        selected_photos = {x["message_id"] for x in entries if x["field"] == "photo"}
        photo_states = (("excluded_video_message_ids", "excluded_user_video"),
                        ("excluded_acquired_photo_message_ids", "excluded_after_inadvertent_download"),
                        ("excluded_photo_message_ids", "excluded_before_download"),
                        ("held_photo_message_ids", "held_before_download"),
                        ("deferred_photo_reviews", "technical_visual_review_deferred"))
        photo_rows = []
        for item in gallery["items"]:
            row = dict(item, status="pending_native_visual_context_review")
            key = str(item["message_id"])
            if item["message_id"] in selected_photos:
                row["status"] = "selected_download_complete"
            else:
                for mapping, state in photo_states:
                    if key in dispositions.get(mapping, {}):
                        row.update(status=state, note=dispositions[mapping][key])
                        break
            photo_rows.append(row)
        photo_counts = dict(Counter(x["status"] for x in photo_rows))
        write(root / "web-photos-review-queue.json", {
            "generated_at_utc": now, "source_complete": False,
            "coverage": "Native gallery inventory; visual review and downloads remain partial",
            "enumeration_boundary": gallery.get("enumeration_boundary"),
            "counts": photo_counts, "items": photo_rows,
        })
    batch = read(batch_path)
    source = next(s for s in batch["sources"] if s["key"] == source_key)
    evidence = read(root / "web-message-observations.json")
    source.update(selected_downloads=entries, verified_completed_media=len(entries),
                  metadata_observed_messages=len(evidence["messages"]),
                  last_progress_checked_at_utc=now, selection_complete=False)
    counts = {"held_documents": len(dispositions.get("held_message_ids", {})),
              "excluded_documents": len(dispositions.get("excluded_message_ids", {})),
              "held_photos": len(dispositions.get("held_photo_message_ids", {})),
              "excluded_photos": len(dispositions.get("excluded_photo_message_ids", {})),
              "technical_visual_review_deferred_ids": list(dispositions.get("deferred_file_image_reviews", {}))}
    source["partial_dispositions"] = counts
    if screening:
        source["pdf_priority_progress"] = {
            "checked_at_utc": now,
            "known_inventory_pdfs": screening["inventory_pdf_count"],
            "screened": screening["screened_count"],
            "remaining_to_screen": screening["remaining_to_screen"],
            "inventory_selected_verified": sum(queue["counts"].get(state, 0) for state in
                                               ("selected_download_complete", "selected_verified_forward_reference")),
            "inventory_verified_forward_references": queue["counts"].get("selected_verified_forward_reference", 0),
            "inventory_selected_pending_download": queue["counts"].get("reviewed_selected_pending_download", 0),
            "held": queue["counts"].get("held_before_download", 0),
            "excluded": queue["counts"].get("excluded_before_download", 0),
            "scope": "PDFs in the observed Telegram Files inventory. Full chat and other media remain partial.",
        }
    source["gallery_review_counts"] = photo_counts
    source["media_policy"].update(held_message_ids=dispositions.get("held_message_ids", {}),
                                  excluded_message_ids=dispositions.get("excluded_message_ids", {}))
    batch["last_progress_checked_at_utc"] = now
    batch["last_updated_at_utc"] = now
    write(batch_path, batch)
    files = len(selected_files)
    photos = sum(x["field"] == "photo" for x in entries)
    progress_path = PRIVATE / "telegram-web-progress-2026-11-02.json"
    progress = read(progress_path)
    progress.update(checked_at_utc=now,
                    verified_documents=batch["verified_completed_documents"],
                    verified_photos=batch["verified_completed_photos"], overall_complete=False)
    status = next(s for s in progress["source_statuses"] if s["key"] == source_key)
    status.update(selected_documents=files, selected_photos=photos,
                  observed_messages=len(evidence["messages"]),
                  selected_unique_hashes=len({x["sha256"] for x in entries}), **counts)
    write(progress_path, progress)
    baseline = set(read(root / f"web-run-baseline-{run}.json")["keys"])
    session = [x for x in entries if f'{x["message_id"]}:{x["field"]}' not in baseline]
    result = {"checked_at_utc": now, "source": source_key, "newly_registered": len(downloads),
              "session_documents": sum(x["field"] == "file" for x in session),
              "session_photos": sum(x["field"] == "photo" for x in session),
              "total_documents": files, "total_photos": photos,
              "total_records": len(entries), "unique_sha256": status["selected_unique_hashes"],
              "files_queue_counts": queue["counts"], "gallery_queue_counts": photo_counts,
              "coverage": "partial_not_indexed",
              "source_complete": False, "session_ids": [x["message_id"] for x in session]}
    write(root / f"web-checkpoint-{run}.json", result)
    return result


if __name__ == "__main__":
    import json
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source")
    parser.add_argument("--run", required=True)
    args = parser.parse_args()
    result = checkpoint(args.source, args.run)
    print(json.dumps({k: v for k, v in result.items() if k != "session_ids"}, indent=2))
