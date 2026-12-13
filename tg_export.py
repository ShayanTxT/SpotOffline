from __future__ import annotations

import base64
import json
import re
import shutil
from pathlib import Path
from typing import Any

from PySide6.QtCore import QBuffer, QIODevice, Qt
from PySide6.QtGui import QImage
from mutagen import File as MutagenFile
from mutagen.flac import FLAC, Picture
from mutagen.id3 import APIC, ID3, TIT2, TPE1, ID3NoHeaderError
from mutagen.mp4 import MP4, MP4Cover

from library import AUDIO_EXTENSIONS, _first_tag, parse_filename_title_artist

INVALID_FILENAME_RE = re.compile(r'[<>:"/\\|?*\x00-\x1f]')
HTML_PHOTO_OR_AUDIO_RE = re.compile(
    r'href="(?P<photo>photos/[^"]+)"'
    r'|class="[^"]*media_audio_file[^"]*"\s+href="(?P<audio>[^"]+)"'
    r'|<div class="title bold">\s*(?P<html_title>[^<]+?)\s*</div>',
    re.IGNORECASE,
)


def _sanitize_filename(name: str) -> str:
    cleaned = INVALID_FILENAME_RE.sub("_", name).strip(" .")
    return cleaned[:140] or "Unknown Track"


def _normalize_jpeg_bytes(image_path: Path) -> bytes | None:
    if not image_path.is_file():
        return None
    img = QImage(str(image_path))
    if img.isNull():
        try:
            return image_path.read_bytes()
        except OSError:
            return None
    if img.width() > 600 or img.height() > 600:
        img = img.scaled(
            600, 600, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation
        )
    buf = QBuffer()
    buf.open(QIODevice.OpenModeFlag.WriteOnly)
    if img.save(buf, "JPG", 90):
        return bytes(buf.data())
    try:
        return image_path.read_bytes()
    except OSError:
        return None


def _has_embedded_cover(audio_path: Path) -> bool:
    try:
        audio = MutagenFile(str(audio_path))
    except Exception:
        return False
    if audio is None:
        return False
    tags = getattr(audio, "tags", None)
    if tags:
        if any(str(k).startswith("APIC") for k in tags.keys()):
            return True
        if "covr" in tags and tags["covr"]:
            return True
        if "metadata_block_picture" in tags and tags["metadata_block_picture"]:
            return True
    if getattr(audio, "pictures", None):
        return True
    return False


def _detect_container(audio_path: Path) -> str:
    try:
        mf = MutagenFile(str(audio_path))
    except Exception:
        mf = None
    name = type(mf).__name__ if mf is not None else ""
    if name == "MP3":
        return ".mp3"
    if name == "MP4":
        return ".m4a"
    if name == "FLAC":
        return ".flac"
    if name in ("OggOpus",):
        return ".opus"
    if name.startswith("Ogg"):
        return ".ogg"
    return audio_path.suffix.lower()


def embed_metadata_and_cover(
    audio_path: Path, title: str = "", artist: str = "", cover_bytes: bytes | None = None
) -> None:
    ext = _detect_container(audio_path)
    try:
        if ext == ".mp3":
            try:
                tags = ID3(str(audio_path))
            except ID3NoHeaderError:
                tags = ID3()
            if title and "TIT2" not in tags:
                tags.add(TIT2(encoding=3, text=title))
            if artist and "TPE1" not in tags:
                tags.add(TPE1(encoding=3, text=artist))
            if cover_bytes and not any(k.startswith("APIC") for k in tags.keys()):
                tags.add(
                    APIC(
                        encoding=3,
                        mime="image/jpeg",
                        type=3,
                        desc="Cover",
                        data=cover_bytes,
                    )
                )
            tags.save(str(audio_path))
        elif ext == ".flac":
            audio = FLAC(str(audio_path))
            if title and "title" not in audio:
                audio["title"] = title
            if artist and "artist" not in audio:
                audio["artist"] = artist
            if cover_bytes and not audio.pictures:
                pic = Picture()
                pic.type = 3
                pic.mime = "image/jpeg"
                pic.desc = "Cover"
                pic.data = cover_bytes
                audio.add_picture(pic)
            audio.save()
        elif ext in (".m4a", ".mp4", ".aac"):
            audio = MP4(str(audio_path))
            if audio.tags is None:
                audio.add_tags()
            if title and "\xa9nam" not in audio.tags:
                audio.tags["\xa9nam"] = [title]
            if artist and "\xa9ART" not in audio.tags:
                audio.tags["\xa9ART"] = [artist]
            if cover_bytes and "covr" not in audio.tags:
                audio.tags["covr"] = [MP4Cover(cover_bytes, imageformat=MP4Cover.FORMAT_JPEG)]
            audio.save()
        elif ext in (".ogg", ".opus"):
            audio = MutagenFile(str(audio_path))
            if audio is not None:
                if audio.tags is None:
                    audio.add_tags()
                if title and "title" not in audio.tags:
                    audio.tags["title"] = title
                if artist and "artist" not in audio.tags:
                    audio.tags["artist"] = artist
                if cover_bytes and "metadata_block_picture" not in audio.tags:
                    pic = Picture()
                    pic.type = 3
                    pic.mime = "image/jpeg"
                    pic.desc = "Cover"
                    pic.data = cover_bytes
                    audio.tags["metadata_block_picture"] = [
                        base64.b64encode(pic.write()).decode("ascii")
                    ]
                audio.save()
    except Exception:
        pass


def find_sidecar_thumb(audio_path: Path) -> Path | None:
    candidates = [
        audio_path.with_name(audio_path.name + "_thumb.jpg"),
        audio_path.with_name(audio_path.name + "_thumb.png"),
        audio_path.with_name(audio_path.stem + "_thumb.jpg"),
        audio_path.with_name(audio_path.stem + "_thumb.png"),
        audio_path.with_suffix(".jpg"),
        audio_path.with_suffix(".png"),
    ]
    for c in candidates:
        if c.is_file():
            return c
    return None


def parse_telegram_export(export_dir: Path) -> list[dict[str, Any]]:
    entries: list[dict[str, Any]] = []
    seen_files: set[Path] = set()

    json_file = export_dir / "result.json"
    if json_file.is_file():
        try:
            data = json.loads(json_file.read_text(encoding="utf-8"))
        except Exception:
            data = {}
        messages = data.get("messages", [])
        last_photo: tuple[int, int, Path] | None = None  # (msg_id, unixtime, photo_path)
        for msg in messages:
            if not isinstance(msg, dict) or msg.get("type") != "message":
                continue
            msg_id = int(msg.get("id", 0) or 0)
            try:
                unix_ts = int(msg.get("date_unixtime", 0) or 0)
            except ValueError:
                unix_ts = 0
            photo_rel = msg.get("photo")
            if isinstance(photo_rel, str) and photo_rel:
                pp = (export_dir / photo_rel).resolve()
                if pp.is_file():
                    last_photo = (msg_id, unix_ts, pp)
                continue

            file_rel = msg.get("file")
            if not isinstance(file_rel, str) or not file_rel:
                continue
            media_type = str(msg.get("media_type", ""))
            if media_type in ("voice_message", "video_message", "sticker", "animation", "video_file"):
                continue
            src = (export_dir / file_rel).resolve()
            if not src.is_file() or src.suffix.lower() not in AUDIO_EXTENSIONS or src in seen_files:
                continue

            thumb_path: Path | None = None
            thumb_rel = msg.get("thumbnail")
            if isinstance(thumb_rel, str) and thumb_rel:
                tp = (export_dir / thumb_rel).resolve()
                if tp.is_file():
                    thumb_path = tp
            if thumb_path is None:
                thumb_path = find_sidecar_thumb(src)
            if thumb_path is None and last_photo is not None:
                p_id, p_ts, p_path = last_photo
                if abs(msg_id - p_id) <= 2 and abs(unix_ts - p_ts) <= 5:
                    thumb_path = p_path

            seen_files.add(src)
            entries.append(
                {
                    "src": src,
                    "title": str(msg.get("title", "") or "").strip(),
                    "artist": str(msg.get("performer", "") or "").strip(),
                    "thumb": thumb_path,
                }
            )

    # HTML export fallback: parse messages*.html to pair adjacent photo messages with audio files
    if not json_file.is_file():
        html_files = sorted(export_dir.glob("messages*.html"))
        for hf in html_files:
            try:
                html_text = hf.read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue
            last_photo: Path | None = None
            pending_entry: dict[str, Any] | None = None
            for m in HTML_PHOTO_OR_AUDIO_RE.finditer(html_text):
                if m.group("photo"):
                    pp = (export_dir / m.group("photo")).resolve()
                    if pp.is_file():
                        last_photo = pp
                    pending_entry = None
                elif m.group("audio"):
                    src = (export_dir / m.group("audio")).resolve()
                    if src.is_file() and src.suffix.lower() in AUDIO_EXTENSIONS and src not in seen_files:
                        thumb = find_sidecar_thumb(src) or last_photo
                        last_photo = None
                        seen_files.add(src)
                        pending_entry = {
                            "src": src,
                            "title": "",
                            "artist": "",
                            "thumb": thumb,
                        }
                        entries.append(pending_entry)
                elif m.group("html_title") and pending_entry is not None:
                    raw_t = re.sub(r"\s+", " ", m.group("html_title")).strip()
                    if " – " in raw_t:
                        a, t = raw_t.split(" – ", 1)
                        pending_entry["artist"] = a.strip()
                        pending_entry["title"] = t.strip()
                    pending_entry = None

    # Also pick up audio files in music/ or files/ (e.g. unindexed files)
    for sub_name in ("music", "files", "."):
        base = export_dir if sub_name == "." else export_dir / sub_name
        if not base.is_dir():
            continue
        for p in sorted(base.iterdir()):
            if not p.is_file() or p.suffix.lower() not in AUDIO_EXTENSIONS:
                continue
            rp = p.resolve()
            if rp in seen_files:
                continue
            seen_files.add(rp)
            entries.append(
                {
                    "src": rp,
                    "title": "",
                    "artist": "",
                    "thumb": find_sidecar_thumb(rp),
                }
            )

    return entries


def import_telegram_export_ordered(export_dir: Path, dest_dir: Path) -> list[Path]:
    entries = parse_telegram_export(export_dir)
    if not entries:
        return []
    dest_dir.mkdir(parents=True, exist_ok=True)
    imported_paths: list[Path] = []

    for item in entries:
        src: Path = item["src"]
        title = item["title"]
        artist = item["artist"]
        if not title or not artist:
            try:
                mf = MutagenFile(str(src))
                tags = getattr(mf, "tags", None)
                if not title:
                    title = _first_tag(tags, ["TIT2", "\xa9nam", "title", "TITLE", "Title"])
                if not artist:
                    artist = _first_tag(tags, ["TPE1", "\xa9ART", "artist", "ARTIST", "Author", "TPE2"])
            except Exception:
                pass
        if not title:
            t_guess, a_guess = parse_filename_title_artist(src.stem)
            title = t_guess
            if not artist and a_guess != "Unknown Artist":
                artist = a_guess

        base_name = f"{artist} - {title}" if artist and title else (title or src.stem)
        safe_stem = _sanitize_filename(base_name)
        real_ext = _detect_container(src)
        target = dest_dir / f"{safe_stem}{real_ext}"
        idx = 2
        while target.exists():
            try:
                if target.stat().st_size == src.stat().st_size:
                    break
            except OSError:
                pass
            target = dest_dir / f"{safe_stem} ({idx}){real_ext}"
            idx += 1

        if not target.exists():
            shutil.copy2(src, target)

        cover_bytes = None
        if not _has_embedded_cover(target) and item["thumb"] is not None:
            cover_bytes = _normalize_jpeg_bytes(item["thumb"])

        embed_metadata_and_cover(target, title=title, artist=artist, cover_bytes=cover_bytes)
        imported_paths.append(target.resolve())

    return imported_paths


def import_telegram_export(export_dir: Path, dest_dir: Path) -> int:
    return len(import_telegram_export_ordered(export_dir, dest_dir))
