"""Prepare a conservative review queue; never download or approve attachments."""

import argparse
import hashlib
import json
import re
from collections import Counter
from pathlib import Path


NEWS = re.compile(
    r"harian[ _-]*metro|metro[ _-]*ahad|berita[ _-]*harian|"
    r"sinar[ _-]*(?:harian|ahad)|the[ _-]*star|\bnstp?[-_\d]|"
    r"astro[ _-]*awani|malaysiakini|borneo[ _-]*post|daily[ _-]*express|"
    r"bharian\.com|hmetro\.com|sinarharian\.com|thestar\.com|nst\.com",
    re.I,
)
EXAM = re.compile(
    r"stpm|pengajian\s*am|skema|soalan|objektif|esei|exam|peperiksaan|"
    r"percubaan|\bsem(?:ester)?\s*[123]\b", re.I,
)


def plain(value):
    if isinstance(value, str):
        return value
    return "".join(x if isinstance(x, str) else x.get("text", "") for x in value)


def plan(export):
    export = Path(export).resolve()
    raw = json.loads(export.read_text(encoding="utf-8-sig"))
    output = export.parent / "selection-review.json"
    old = json.loads(output.read_text(encoding="utf-8")) if output.exists() else {}
    previous = {(r["message_id"], r["kind"]): r for r in old.get("attachments", [])}
    rows = []
    for message in raw["messages"]:
        for kind in ("file", "photo"):
            if kind not in message:
                continue
            name = message.get("file_name", "")
            text = plain(message.get("text", ""))
            evidence = " ".join((name, text, message.get("forwarded_from") or ""))
            media_type = message.get("media_type", "")
            mime = message.get("mime_type", "")
            decision = "hold_for_review"
            reason = "Origin or educational relevance is not established."
            if media_type in ("video_file", "video_message", "voice_message", "sticker", "animation", "audio_file") or mime.startswith(("video/", "audio/")) or Path(name).suffix.lower() in (".mp4", ".mkv", ".mov", ".avi", ".webm", ".m4v", ".mp3", ".ogg", ".m4a", ".wav", ".gif"):
                decision, reason = "exclude_media_type", "User permits photos and documents only."
            elif NEWS.search(evidence):
                decision, reason = "exclude_news_signal", "News publisher signal in filename, caption, or forwarded source."
            elif kind == "photo" or mime.startswith("image/"):
                decision, reason = "visual_review_required", "Inspect the native Telegram image and context before saving."
            elif Path(name).suffix.lower() in (".zip", ".rar", ".7z"):
                reason = "Archive contents are unknown; do not download automatically."
            elif EXAM.search(evidence):
                decision = "candidate_document_native_context_review_required"
                reason = "Educational terms found; candidate status is not download approval."
            row = {
                "message_id": message["id"], "date": message.get("date"),
                "kind": kind, "filename": name, "size": message.get("file_size"),
                "forwarded_from": message.get("forwarded_from"), "caption": text,
                "decision": decision, "reason": reason, "downloaded": False,
            }
            # Never reset a review decision or download record from an earlier pass.
            row.update(previous.get((message["id"], kind), {}))
            rows.append(row)
    result = {
        "source": raw["name"], "chat_id": raw["id"],
        "metadata_sha256": hashlib.sha256(export.read_bytes()).hexdigest(),
        "policy": "No news-origin media. All candidates need native context review; images need visual review. Unknowns are held. This tool performs no downloads and provides no guarantee that a heuristic detects all news material.",
        "attachments": rows,
    }
    output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return dict(Counter(row["decision"] for row in rows))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    args = parser.parse_args()
    print(json.dumps(plan(args.export), ensure_ascii=False, indent=2))
