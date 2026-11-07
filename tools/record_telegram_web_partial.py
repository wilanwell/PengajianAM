"""Register reviewed Web downloads without pretending partial DOM metadata is a full export."""

import argparse
import hashlib
import json
import re
import shutil
import zipfile
from datetime import datetime, timezone
from pathlib import Path

PRIVATE = Path(__file__).resolve().parents[1] / "content/reference_bank/private"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def link_forward(root, message, item, observed, entries):
    proof = item["forward_origin"]
    origin_id = proof["message_id"]
    forwarded_id = proof["from_message_id"]
    target = item["id"]
    if origin_id >= forwarded_id or target not in (origin_id, forwarded_id) or item["field"] != "file":
        raise ValueError("Native forward must connect this message to its earlier original")
    bank_id = origin_id if target == forwarded_id else forwarded_id
    origin = entries.get((bank_id, "file"))
    if not origin:
        raise ValueError("Missing registered PDF for native forward")
    if (not proof.get("native_forward_navigation_verified")
            or proof["chat_url_before"] != proof["chat_url_after"]
            or not observed[forwarded_id]["text"].startswith("Forwarded from")
            or observed[origin_id].get("file_name") != item["filename"]
            or observed[forwarded_id].get("file_name") != item["filename"]
            or origin.get("original_filename") != item["filename"]
            or message.get("display_size") != origin.get("display_size")):
        raise ValueError("Forwarded PDF identity is not established")
    path = (root / origin["relative_path"]).resolve(strict=True)
    if not path.is_relative_to(root) or path.suffix.lower() != ".pdf":
        raise ValueError("Invalid registered PDF path")
    data = path.read_bytes()
    if (len(data) != origin["observed_bytes"] or hashlib.sha256(data).hexdigest() != origin["sha256"]
            or not data.startswith(b"%PDF-") or b"%%EOF" not in data[-8192:]):
        raise ValueError("Registered original PDF failed integrity verification")
    return {
        **origin, "message_id": item["id"], "download_path": None,
        "review_basis": item["review"], "forward_origin": proof,
        "verified_bank_message_id": bank_id,
        "status": "verified_bank_pdf_linked_via_native_forward_origin",
        "acquisition_method": "reference_to_verified_forwarded_original",
        "verified_at_utc": datetime.now(timezone.utc).isoformat(),
    }


def register(payload_path):
    payload = read(payload_path)
    batch_path = PRIVATE / "telegram-batch-2026-11-02-selective.json"
    batch = read(batch_path)
    source = next(s for s in batch["sources"] if s["key"] == payload["source"])
    if source["status"] == "indexed":
        raise ValueError("Indexed source is immutable")
    root = Path(source["directory"]).resolve()
    if not root.is_relative_to(PRIVATE.resolve()):
        raise ValueError("Source escapes bank")
    evidence = read(root / "web-message-observations.json")
    observed = {m["message_id"]: m for m in evidence["messages"]}
    registry_path = root / "web-selected-media.json"
    registry = read(registry_path) if registry_path.exists() else {
        "source_format": "telegram_web_reviewed_downloads_with_partial_dom_evidence",
        "coverage": "Partial source, not a native export or complete media bank",
        "messages_evidence": "web-message-observations.json", "selected_downloads": []}
    entries = {(x["message_id"], x["field"]): x for x in registry["selected_downloads"]}
    for item in payload["downloads"]:
        mid = item["id"]
        field = item["field"]
        if field not in ("file", "photo") or not item.get("review"):
            raise ValueError("Only explicitly reviewed documents/photos supported")
        message = observed[mid]
        if field == "file" and message.get("file_name") != item["filename"]:
            raise ValueError("Filename not supported by original visible message")
        if "forward_origin" in item:
            inventory_url = read(root / "web-files-observation.json").get("chat_url")
            if not inventory_url or item["forward_origin"].get("chat_url_before") != inventory_url:
                raise ValueError("Forwarded message is outside the observed chat")
            if (mid, field) not in entries:
                entries[mid, field] = link_forward(root, message, item, observed, entries)
            continue
        downloaded = Path(item["path"]).resolve(strict=True)
        if not downloaded.is_relative_to((Path.home() / "Downloads").resolve()):
            raise ValueError("Download escapes Downloads")
        data = downloaded.read_bytes()
        if field == "file":
            suffix = Path(item["filename"]).suffix.lower()
            extension_from_visible_label = (
                not suffix and message.get("file_extension_label", "").strip().lower() == "pdf"
            )
            extension_from_signature = (
                not suffix and not extension_from_visible_label
                and data.startswith(b"%PDF-") and b"%%EOF" in data[-8192:]
            )
            if extension_from_visible_label or extension_from_signature:
                suffix = ".pdf"
            if suffix == ".pdf":
                if not data.startswith(b"%PDF-") or b"%%EOF" not in data[-8192:]:
                    raise ValueError("PDF signature/trailer incomplete")
                status = "download_complete_pdf_signature_trailer_and_rounded_display_size_verified"
            elif suffix in (".docx", ".pptx"):
                body_part = "word/document.xml" if suffix == ".docx" else "ppt/presentation.xml"
                with zipfile.ZipFile(downloaded) as archive:
                    for part in ("[Content_Types].xml", body_part):
                        if archive.getinfo(part).file_size > 20 * 1024 * 1024:
                            raise ValueError("Unexpectedly large Office XML part")
                        if not archive.read(part).lstrip().startswith(b"<"):
                            raise ValueError("Office XML part missing")
                status = f"download_complete_{suffix[1:]}_zip_parts_and_rounded_display_size_verified"
            elif suffix == ".doc":
                if (len(data) < 512 or not data.startswith(bytes.fromhex("d0cf11e0a1b11ae1"))
                        or "WordDocument\0".encode("utf-16-le") not in data
                        or not any(name.encode("utf-16-le") in data
                                   for name in ("0Table\0", "1Table\0"))):
                    raise ValueError("Legacy Word OLE signature/stream markers missing")
                status = "download_complete_doc_ole_signature_stream_markers_and_rounded_display_size_verified"
            elif suffix == ".ppt":
                # Validate legacy PowerPoint container/stream markers without launching Office.
                if (len(data) < 512 or not data.startswith(bytes.fromhex("d0cf11e0a1b11ae1"))
                        or not all((name + "\0").encode("utf-16-le") in data
                                   for name in ("PowerPoint Document", "Current User"))):
                    raise ValueError("Legacy PowerPoint OLE signature/stream markers missing")
                status = "download_complete_ppt_ole_signature_stream_markers_and_rounded_display_size_verified"
            else:
                raise ValueError("Unsupported reviewed document format")
            match = re.fullmatch(r"(\d+(?:\.\d+)?) (KB|MB)", message["display_size"])
            if not match:
                raise ValueError("Unrecognized displayed file size")
            scale = 1024 if match[2] == "KB" else 1024**2
            if abs(len(data) / scale - float(match[1])) > 0.11:
                raise ValueError("Byte size inconsistent with rounded Web display")
            name = item["filename"] + (
                ".pdf" if extension_from_visible_label or extension_from_signature else "")
            folder = "selected-files"
        else:
            if data.startswith(b"\xff\xd8") and data.endswith(b"\xff\xd9"):
                suffix = ".jpg"
            elif data.startswith(b"\x89PNG\r\n\x1a\n") and b"IEND" in data[-16:]:
                suffix = ".png"
            else:
                raise ValueError("Image signature/trailer incomplete")
            name = re.sub(r"[^A-Za-z0-9_-]", "_", item.get("label", "reviewed_photo")) + suffix
            folder, status = "selected-photos", "download_complete_image_signature_trailer_verified"
        digest = hashlib.sha256(data).hexdigest()
        if Path(name).name != name:
            raise ValueError("Unsafe filename")
        local_name = re.sub(r'[<>:"|?*\x00-\x1f]', "_", name).rstrip(" .")
        if not local_name:
            raise ValueError("Empty safe local filename")
        sanitized_for_windows = local_name != name
        name = local_name
        target = root / folder / f"{mid}__{name}"
        shortened_for_windows_path = len(str(target)) > 240
        if shortened_for_windows_path:
            # Keep the Telegram filename in the registry while bounding the local
            # path for Windows CopyFile2. The content hash disambiguates long names.
            original_suffix = Path(name).suffix
            tail = f"__{digest[:12]}{original_suffix}"
            stem_limit = 240 - len(str(root / folder)) - 1 - len(f"{mid}__") - len(tail)
            if stem_limit < 1:
                raise ValueError("Source directory too long for a safe local filename")
            target = root / folder / f"{mid}__{Path(name).stem[:stem_limit]}{tail}"
        target.parent.mkdir(exist_ok=True)
        if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() != digest:
            raise ValueError("Refusing overwrite of different content")
        if not target.exists():
            shutil.copy2(downloaded, target)
        assert hashlib.sha256(target.read_bytes()).hexdigest() == digest
        entries[mid, field] = {
            "message_id": mid, "field": field,
            "original_filename": item.get("filename") if field == "file" else None,
            "local_filename_sanitized_for_windows": sanitized_for_windows,
            "local_filename_shortened_for_windows_path": shortened_for_windows_path,
            "relative_path": target.relative_to(root).as_posix(),
            "download_path": str(downloaded), "observed_bytes": len(data),
            "expected_exact_bytes": None, "display_size": message.get("display_size"),
            "observed_file_extension_label": message.get("file_extension_label"),
            "saved_extension_derived_from_visible_label": (
                extension_from_visible_label if field == "file" else False),
            "saved_extension_derived_from_signature": (
                extension_from_signature if field == "file" else False),
            "sha256": digest, "review_basis": item["review"],
            "native_download_filename": item.get("native_download_filename"),
            "viewer_download_identity_verified": bool(item.get("viewer_download_identity_verified", False)),
            "status": status,
            "verified_at_utc": datetime.now(timezone.utc).isoformat()}
    registry["selected_downloads"] = list(entries.values())
    write(registry_path, registry)
    source.update(status="partial_web_collection_in_progress", metadata_completion_verified=False,
                  web_observation_file="web-message-observations.json",
                  partial_media_register="web-selected-media.json",
                  selected_downloads=registry["selected_downloads"],
                  verified_completed_media=len(entries), selection_complete=False,
                  media_downloads_started=True)
    batch["verified_completed_documents"] = sum(
        x["field"] == "file" for s in batch["sources"] for x in s.get("selected_downloads", []))
    batch["verified_completed_photos"] = sum(
        x["field"] == "photo" for s in batch["sources"] for x in s.get("selected_downloads", []))
    batch["last_progress_checked_at_utc"] = datetime.now(timezone.utc).isoformat()
    write(batch_path, batch)
    return [{"id": x["message_id"], "bytes": x["observed_bytes"]} for x in entries.values()]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("payload", type=Path)
    print(json.dumps(register(parser.parse_args().payload), indent=2))
