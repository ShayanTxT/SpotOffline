from __future__ import annotations

import base64
import colorsys
import hashlib
import json
import os
import re
import time
import uuid
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Any

from PySide6.QtCore import Qt
from PySide6.QtGui import QImage
from mutagen import File as MutagenFile
from mutagen.flac import Picture

AUDIO_EXTENSIONS = {
    ".mp3",
    ".flac",
    ".m4a",
    ".aac",
    ".ogg",
    ".opus",
    ".wav",
    ".wma",
    ".mp4",
}

LRC_LINE_RE = re.compile(r"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]")


@dataclass
class Track:
    path: str
    title: str
    artist: str
    album: str
    duration: float
    cover_path: str = ""
    palette: list[str] = field(default_factory=list)
    lyrics: list[dict[str, Any]] = field(default_factory=list)
    mtime: float = 0.0
    size: int = 0
    added_at: float = 0.0

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "Track":
        return cls(
            path=data["path"],
            title=data.get("title", "Unknown"),
            artist=data.get("artist", "Unknown Artist"),
            album=data.get("album", ""),
            duration=float(data.get("duration", 0.0)),
            cover_path=data.get("cover_path", ""),
            palette=list(data.get("palette", [])),
            lyrics=data.get("lyrics", []),
            mtime=float(data.get("mtime", 0.0)),
            size=int(data.get("size", 0)),
            added_at=float(data.get("added_at", 0.0)),
        )


def parse_lrc(text: str) -> list[dict[str, Any]]:
    lines: list[dict[str, Any]] = []
    for raw in text.splitlines():
        matches = list(LRC_LINE_RE.finditer(raw))
        lyric_text = LRC_LINE_RE.sub("", raw).strip()
        if not matches:
            continue
        for m in matches:
            mins = int(m.group(1))
            secs = int(m.group(2))
            frac = m.group(3) or "0"
            if len(frac) == 1:
                ms = int(frac) * 100
            elif len(frac) == 2:
                ms = int(frac) * 10
            else:
                ms = int(frac[:3])
            t = mins * 60.0 + secs + ms / 1000.0
            lines.append({"time": round(t, 3), "text": lyric_text})
    lines.sort(key=lambda x: x["time"])
    return lines


def parse_filename_title_artist(stem: str) -> tuple[str, str]:
    clean = re.sub(r"^\d+[\s._-]+", "", stem).strip() or stem
    for sep in (" — ", " – ", " - "):
        if sep in clean:
            left, right = clean.split(sep, 1)
            if left.strip() and right.strip():
                return right.strip(), left.strip()
    return clean, "Unknown Artist"


def _first_tag(tags: Any, keys: list[str]) -> str:
    if not tags:
        return ""
    for k in keys:
        if k in tags:
            val = tags[k]
            if isinstance(val, list):
                if val:
                    item = val[0]
                    text = getattr(item, "text", None)
                    if isinstance(text, list) and text:
                        return str(text[0]).strip()
                    return str(item).strip()
            else:
                text = getattr(val, "text", None)
                if isinstance(text, list) and text:
                    return str(text[0]).strip()
                return str(val).strip()
    return ""


def _extract_cover_bytes(audio: Any) -> bytes | None:
    if audio is None:
        return None
    tags = getattr(audio, "tags", None)
    # ID3 (MP3)
    if tags:
        for k in list(tags.keys()):
            if str(k).startswith("APIC"):
                frame = tags[k]
                data = getattr(frame, "data", None)
                if data:
                    return bytes(data)
        # MP4/M4A
        if "covr" in tags and tags["covr"]:
            return bytes(tags["covr"][0])
        # OGG / Opus metadata_block_picture
        if "metadata_block_picture" in tags:
            for b64 in tags["metadata_block_picture"]:
                try:
                    pic = Picture(base64.b64decode(b64))
                    if pic.data:
                        return bytes(pic.data)
                except Exception:
                    pass
    # FLAC
    pics = getattr(audio, "pictures", None)
    if pics:
        for p in pics:
            if getattr(p, "data", None):
                return bytes(p.data)
    return None


def _extract_embedded_lyrics(audio: Any) -> list[dict[str, Any]]:
    tags = getattr(audio, "tags", None)
    if not tags:
        return []
    for k in list(tags.keys()):
        ks = str(k)
        if ks.startswith("USLT") or ks in ("©lyr", "LYRICS", "lyrics"):
            val = tags[k]
            raw = ""
            if isinstance(val, list) and val:
                raw = str(val[0])
            else:
                raw = str(getattr(val, "text", val))
            if raw:
                parsed = parse_lrc(raw)
                if parsed:
                    return parsed
                return [{"time": -1, "text": line} for line in raw.splitlines() if line.strip()]
    return []


def _hsl_hex(h: float, s: float, l: float) -> str:
    r, g, b = colorsys.hls_to_rgb(h % 1.0, max(0.0, min(1.0, l)), max(0.0, min(1.0, s)))
    return f"#{int(r * 255):02x}{int(g * 255):02x}{int(b * 255):02x}"


def default_palette_for_key(key: str) -> list[str]:
    digest = hashlib.sha1(key.encode("utf-8", errors="ignore")).digest()
    h1 = digest[0] / 255.0
    h2 = (h1 + 0.11 + (digest[1] % 35) / 255.0) % 1.0
    return [
        _hsl_hex(h1, 0.58, 0.36),
        _hsl_hex(h2, 0.52, 0.28),
        _hsl_hex(h1, 0.85, 0.66),
    ]


def extract_cover_palette(cover_path: str, fallback_key: str) -> list[str]:
    if not cover_path:
        return default_palette_for_key(fallback_key)
    img = QImage(cover_path)
    if img.isNull():
        return default_palette_for_key(fallback_key)
    small = img.scaled(28, 28)
    buckets: dict[int, list[float]] = {}
    for y in range(small.height()):
        for x in range(small.width()):
            c = small.pixelColor(x, y)
            r, g, b = c.red() / 255.0, c.green() / 255.0, c.blue() / 255.0
            h, l, s = colorsys.rgb_to_hls(r, g, b)
            if l < 0.09 or l > 0.90 or s < 0.14:
                continue
            weight = (s ** 1.3) * (1.0 - abs(l - 0.50) * 1.1)
            bin_idx = int(h * 18) % 18
            acc = buckets.setdefault(bin_idx, [0.0, 0.0, 0.0, 0.0])
            acc[0] += weight
            acc[1] += h * weight
            acc[2] += s * weight
            acc[3] += l * weight

    if not buckets:
        return default_palette_for_key(fallback_key)

    ranked = sorted(buckets.values(), key=lambda a: a[0], reverse=True)
    w1, h1_sum, s1_sum, _ = ranked[0]
    h1 = h1_sum / w1
    s1 = max(0.45, min(0.85, s1_sum / w1))

    h2 = (h1 + 0.14) % 1.0
    s2 = max(0.40, s1 * 0.88)
    for w, hs, ss, _ in ranked[1:]:
        cand_h = hs / w
        diff = min(abs(cand_h - h1), 1.0 - abs(cand_h - h1))
        if diff >= 0.08:
            h2 = cand_h
            s2 = max(0.40, min(0.82, ss / w))
            break

    return [
        _hsl_hex(h1, s1, 0.38),
        _hsl_hex(h2, s2, 0.28),
        _hsl_hex(h1, min(0.95, s1 + 0.16), 0.66),
    ]


def _save_cover(data: bytes, covers_dir: Path) -> str:
    digest = hashlib.sha1(data).hexdigest()[:20]
    out = covers_dir / f"{digest}.jpg"
    if out.exists():
        return str(out)
    covers_dir.mkdir(parents=True, exist_ok=True)
    img = QImage.fromData(data)
    if not img.isNull():
        if img.width() > 480 or img.height() > 480:
            img = img.scaled(480, 480, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)
        if img.save(str(out), "JPG", 90):
            return str(out)
    ext = ".png" if data.startswith(b"\x89PNG\r\n\x1a\n") else ".jpg"
    raw_out = covers_dir / f"{digest}{ext}"
    if not raw_out.exists():
        raw_out.write_bytes(data)
    return str(raw_out)


def read_track_metadata(path: Path, covers_dir: Path, added_at: float | None = None) -> Track | None:
    try:
        st = path.stat()
    except OSError:
        return None
    if not path.is_file():
        return None

    audio = None
    try:
        audio = MutagenFile(str(path))
    except Exception:
        audio = None

    duration = 0.0
    if audio is not None and getattr(audio, "info", None) is not None:
        duration = float(getattr(audio.info, "length", 0.0) or 0.0)

    tags = getattr(audio, "tags", None)
    title = _first_tag(tags, ["TIT2", "\xa9nam", "title", "TITLE", "Title"])
    artist = _first_tag(tags, ["TPE1", "\xa9ART", "artist", "ARTIST", "Author", "TPE2"])
    album = _first_tag(tags, ["TALB", "\xa9alb", "album", "ALBUM"])

    if not title:
        parsed_title, parsed_artist = parse_filename_title_artist(path.stem)
        title = parsed_title
        if not artist:
            artist = parsed_artist
    elif not artist:
        artist = "Unknown Artist"

    cover_path = ""
    cover_bytes = _extract_cover_bytes(audio)
    if cover_bytes is None:
        for sidecar in (
            path.with_name(path.name + "_thumb.jpg"),
            path.with_name(path.name + "_thumb.png"),
            path.with_name(path.stem + "_thumb.jpg"),
            path.with_name(path.stem + "_thumb.png"),
            path.with_suffix(".jpg"),
            path.with_suffix(".png"),
        ):
            if sidecar.is_file():
                try:
                    cover_bytes = sidecar.read_bytes()
                    break
                except OSError:
                    pass
    if cover_bytes:
        cover_path = _save_cover(cover_bytes, covers_dir)
    palette = extract_cover_palette(cover_path, f"{title}-{artist}")

    lyrics: list[dict[str, Any]] = []
    lrc_file = path.with_suffix(".lrc")
    if lrc_file.is_file():
        try:
            lyrics = parse_lrc(lrc_file.read_text(encoding="utf-8", errors="replace"))
        except OSError:
            pass
    if not lyrics:
        lyrics = _extract_embedded_lyrics(audio)

    return Track(
        path=str(path),
        title=title,
        artist=artist,
        album=album,
        duration=round(duration, 3),
        cover_path=cover_path,
        palette=palette,
        lyrics=lyrics,
        mtime=st.st_mtime,
        size=st.st_size,
        added_at=added_at if added_at is not None else st.st_mtime,
    )


class LibraryStore:
    def __init__(self, data_dir: Path):
        self.data_dir = data_dir
        self.covers_dir = data_dir / "covers"
        self.db_path = data_dir / "library.json"
        self.data_dir.mkdir(parents=True, exist_ok=True)
        self.covers_dir.mkdir(parents=True, exist_ok=True)

        self.folders: list[str] = []
        self.extra_files: list[str] = []
        self.tracks: dict[str, Track] = {}
        self.liked: list[str] = []
        self.playlists: list[dict[str, Any]] = []
        self.recently_played: list[str] = []
        self.play_counts: dict[str, int] = {}
        self.settings: dict[str, Any] = {
            "volume": 0.85,
            "shuffle": False,
            "repeat": "all",
            "last_track": "",
            "minimize_to_tray": True,
        }
        self.load()

    def load(self) -> None:
        if not self.db_path.exists():
            default_music = Path.home() / "Music"
            if default_music.is_dir():
                self.folders.append(str(default_music))
            self.save()
            return
        try:
            raw = json.loads(self.db_path.read_text(encoding="utf-8"))
        except Exception:
            return
        self.folders = [f for f in raw.get("folders", []) if isinstance(f, str)]
        self.extra_files = [f for f in raw.get("extra_files", []) if isinstance(f, str)]
        self.liked = [p for p in raw.get("liked", []) if isinstance(p, str)]
        self.playlists = raw.get("playlists", [])
        self.recently_played = [p for p in raw.get("recently_played", []) if isinstance(p, str)]
        self.play_counts = {
            k: int(v) for k, v in raw.get("play_counts", {}).items() if isinstance(k, str)
        }
        self.settings.update(raw.get("settings", {}))
        for item in raw.get("tracks", []):
            try:
                t = Track.from_dict(item)
                if len(t.palette) < 3:
                    t.palette = extract_cover_palette(t.cover_path, f"{t.title}-{t.artist}")
                self.tracks[t.path] = t
            except Exception:
                pass

    def save(self) -> None:
        payload = {
            "folders": self.folders,
            "extra_files": self.extra_files,
            "liked": self.liked,
            "playlists": self.playlists,
            "recently_played": self.recently_played,
            "play_counts": self.play_counts,
            "settings": self.settings,
            "tracks": [t.to_dict() for t in self.tracks.values()],
        }
        tmp = self.db_path.with_suffix(".tmp")
        tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
        tmp.replace(self.db_path)

    def add_folder(self, folder: str) -> bool:
        norm = str(Path(folder).resolve())
        if not Path(norm).is_dir():
            return False
        if norm not in self.folders:
            self.folders.append(norm)
            self.rescan()
            return True
        return False

    def remove_folder(self, folder: str) -> None:
        norm = str(Path(folder).resolve())
        self.folders = [f for f in self.folders if str(Path(f).resolve()) != norm]
        self.rescan()

    def add_files(self, paths: list[str]) -> int:
        added = 0
        for raw in paths:
            p = Path(raw)
            if p.is_dir():
                if self.add_folder(str(p)):
                    added += 1
            elif p.is_file() and p.suffix.lower() in AUDIO_EXTENSIONS:
                sp = str(p.resolve())
                if sp not in self.extra_files:
                    self.extra_files.append(sp)
                meta = read_track_metadata(p.resolve(), self.covers_dir, added_at=time.time())
                if meta:
                    self.tracks[sp] = meta
                    added += 1
        if added:
            self.save()
        return added

    def rescan(self) -> list[Track]:
        found: dict[str, Path] = {}
        for folder in self.folders:
            root = Path(folder)
            if not root.is_dir():
                continue
            for dirpath, _, filenames in os.walk(root):
                for fn in filenames:
                    p = Path(dirpath) / fn
                    if p.suffix.lower() in AUDIO_EXTENSIONS:
                        sp = str(p.resolve())
                        found[sp] = p.resolve()

        kept_extras: list[str] = []
        for ef in self.extra_files:
            p = Path(ef)
            if p.is_file() and p.suffix.lower() in AUDIO_EXTENSIONS:
                sp = str(p.resolve())
                found[sp] = p.resolve()
                kept_extras.append(sp)
        self.extra_files = kept_extras

        new_tracks: dict[str, Track] = {}
        for sp, p in found.items():
            try:
                st = p.stat()
            except OSError:
                continue
            cached = self.tracks.get(sp)
            if (
                cached
                and abs(cached.mtime - st.st_mtime) < 1e-3
                and cached.size == st.st_size
                and len(cached.palette) >= 3
                and (not cached.cover_path or Path(cached.cover_path).exists())
            ):
                new_tracks[sp] = cached
            else:
                meta = read_track_metadata(p, self.covers_dir, added_at=cached.added_at if cached else None)
                if meta:
                    new_tracks[sp] = meta

        self.tracks = new_tracks
        valid_paths = set(self.tracks.keys())
        self.liked = [p for p in self.liked if p in valid_paths]
        self.recently_played = [p for p in self.recently_played if p in valid_paths]
        self.play_counts = {k: v for k, v in self.play_counts.items() if k in valid_paths}
        for pl in self.playlists:
            pl["tracks"] = [p for p in pl.get("tracks", []) if p in valid_paths]
        self.save()
        return self.sorted_tracks()

    def record_play(self, path: str) -> None:
        if path not in self.tracks:
            return
        self.recently_played = [p for p in self.recently_played if p != path]
        self.recently_played.insert(0, path)
        self.recently_played = self.recently_played[:24]
        self.play_counts[path] = self.play_counts.get(path, 0) + 1
        self.settings["last_track"] = path
        self.save()

    def recent_tracks(self, limit: int = 8) -> list[Track]:
        return [self.tracks[p] for p in self.recently_played if p in self.tracks][:limit]

    def most_played_tracks(self, limit: int = 8) -> list[Track]:
        ranked = sorted(
            ((cnt, self.tracks[p]) for p, cnt in self.play_counts.items() if p in self.tracks and cnt > 0),
            key=lambda x: (-x[0], x[1].title.lower()),
        )
        return [t for _, t in ranked[:limit]]

    def sorted_tracks(self) -> list[Track]:
        return sorted(self.tracks.values(), key=lambda t: (-t.added_at, t.title.lower()))

    def toggle_like(self, path: str) -> bool:
        if path in self.liked:
            self.liked.remove(path)
            liked = False
        else:
            self.liked.append(path)
            liked = True
        self.save()
        return liked

    def create_playlist(self, name: str) -> dict[str, Any]:
        pl = {
            "id": uuid.uuid4().hex[:10],
            "name": name.strip() or "New Playlist",
            "tracks": [],
            "created_at": time.time(),
        }
        self.playlists.append(pl)
        self.save()
        return pl

    def rename_playlist(self, pid: str, name: str) -> bool:
        for pl in self.playlists:
            if pl["id"] == pid:
                pl["name"] = name.strip() or pl["name"]
                self.save()
                return True
        return False

    def delete_playlist(self, pid: str) -> None:
        self.playlists = [pl for pl in self.playlists if pl["id"] != pid]
        self.save()

    def add_to_playlist(self, pid: str, track_path: str) -> bool:
        if track_path not in self.tracks:
            return False
        for pl in self.playlists:
            if pl["id"] == pid:
                if track_path not in pl["tracks"]:
                    pl["tracks"].append(track_path)
                    self.save()
                return True
        return False

    def remove_from_playlist(self, pid: str, track_path: str) -> bool:
        for pl in self.playlists:
            if pl["id"] == pid and track_path in pl["tracks"]:
                pl["tracks"].remove(track_path)
                self.save()
                return True
        return False
