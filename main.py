from __future__ import annotations

import ctypes
import datetime
import getpass
import os
import random
import socket
import sys
from pathlib import Path
from typing import Any

from PySide6.QtCore import Property, QEvent, QObject, Qt, QUrl, Signal, Slot
from PySide6.QtGui import QAction, QColor, QIcon, QPainter, QPainterPath, QPixmap
from PySide6.QtNetwork import QLocalServer, QLocalSocket
from PySide6.QtQuickControls2 import QQuickStyle
from PySide6.QtQuickWidgets import QQuickWidget
from PySide6.QtWidgets import QApplication, QFileDialog, QMainWindow, QMenu, QSystemTrayIcon

from library import AUDIO_EXTENSIONS, LibraryStore, Track
from player_engine import PlayerEngine
from tg_export import import_telegram_export_ordered

APP_DIR = Path(__file__).resolve().parent
BUNDLE_DIR = Path(getattr(sys, "_MEIPASS", APP_DIR))
DATA_DIR = (
    Path(os.environ.get("LOCALAPPDATA", Path.home() / "AppData" / "Local")) / "SpotOffline" / "data"
    if getattr(sys, "frozen", False)
    else APP_DIR / "data"
)
UI_QML = BUNDLE_DIR / "ui" / "App.qml"
SINGLE_INSTANCE_NAME = os.environ.get("SPOTOFFLINE_INSTANCE", "SpotOfflineSingleInstanceSocket")


def fmt_time(seconds: float) -> str:
    sec = max(0, int(seconds))
    h, rem = divmod(sec, 3600)
    m, s = divmod(rem, 60)
    return f"{h}:{m:02d}:{s:02d}" if h > 0 else f"{m}:{s:02d}"


def file_url(path: str) -> str:
    if not path:
        return ""
    try:
        return QUrl.fromLocalFile(str(Path(path).resolve())).toString()
    except Exception:
        return ""


def create_app_icon() -> QIcon:
    px = QPixmap(64, 64)
    px.fill(Qt.GlobalColor.transparent)
    p = QPainter(px)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.setBrush(QColor("#9333EA"))
    p.setPen(Qt.PenStyle.NoPen)
    p.drawEllipse(2, 2, 60, 60)
    path = QPainterPath()
    path.moveTo(25, 19)
    path.lineTo(47, 32)
    path.lineTo(25, 45)
    path.closeSubpath()
    p.setBrush(QColor("#FFFFFF"))
    p.drawPath(path)
    p.end()
    return QIcon(px)


def trim_memory() -> None:
    try:
        ctypes.windll.kernel32.SetProcessWorkingSetSize(
            ctypes.windll.kernel32.GetCurrentProcess(), ctypes.c_size_t(-1), ctypes.c_size_t(-1)
        )
    except Exception:
        pass


def enable_dark_titlebar(hwnd: int) -> None:
    try:
        val = ctypes.c_int(1)
        ctypes.windll.dwmapi.DwmSetWindowAttribute(
            ctypes.c_void_p(hwnd), 20, ctypes.byref(val), ctypes.sizeof(val)
        )
    except Exception:
        pass


class Backend(QObject):
    libraryUpdated = Signal()
    tracksUpdated = Signal()
    playbackUpdated = Signal()
    positionUpdated = Signal()
    themeUpdated = Signal()
    trackStarted = Signal()
    toastTriggered = Signal(str)
    scenePressed = Signal(float, float)

    def __init__(self, store: LibraryStore, engine: PlayerEngine, parent_win: QMainWindow):
        super().__init__(parent_win)
        self.store = store
        self.engine = engine
        self.win = parent_win

        self._view = "home"
        self._search = ""
        self._sort_by = "recent"
        self._queue: list[str] = []
        self._queue_index = -1
        self._shuffle = bool(store.settings.get("shuffle", False))
        self._repeat = str(store.settings.get("repeat", "all"))
        self._volume = float(store.settings.get("volume", 0.85))
        self._active_lyric_idx = -1

        self.engine.set_volume(self._volume)
        self.engine.positionChanged.connect(self._on_pos_changed)
        self.engine.durationChanged.connect(lambda _d: self.positionUpdated.emit())
        self.engine.stateChanged.connect(self._on_state_changed)
        self.engine.trackEnded.connect(self._on_track_ended)
        self.engine.playbackFailed.connect(lambda msg: self.toastTriggered.emit(f"Playback failed: {msg}"))
        self.engine.smtcButton.connect(self._on_smtc_button)
        self.engine.smtcSeekRequested.connect(self.seek)

        self._restore_last_track()

    def _restore_last_track(self) -> None:
        all_tracks = self.store.sorted_tracks()
        self._queue = [t.path for t in all_tracks]
        last = self.store.settings.get("last_track", "")
        if last and last in self.store.tracks:
            self.engine.load_track(self.store.tracks[last], autoplay=False, start_pos=0.0)
            if last in self._queue:
                self._queue_index = self._queue.index(last)

    def _on_state_changed(self, _playing: bool) -> None:
        self.playbackUpdated.emit()

    def _on_pos_changed(self, pos: float) -> None:
        self.positionUpdated.emit()
        self._update_active_lyric(pos)

    def _update_active_lyric(self, pos: float) -> None:
        cur = self.engine.current_track
        lines = cur.lyrics if cur else []
        idx = -1
        for i, line in enumerate(lines):
            t = float(line.get("time", -1))
            if t >= 0 and t <= pos + 0.15:
                idx = i
        if idx != self._active_lyric_idx:
            self._active_lyric_idx = idx
            self.positionUpdated.emit()

    def _on_track_ended(self) -> None:
        if self._repeat == "one" and self.engine.current_track is not None:
            self.engine.load_track(self.engine.current_track, autoplay=True, start_pos=0.0)
            self._notify_track_change()
            return
        self.nextTrack(auto=True)

    def _on_smtc_button(self, btn: str) -> None:
        if btn == "play":
            self.engine.play()
        elif btn == "pause":
            self.engine.pause()
        elif btn == "stop":
            self.engine.stop()
        elif btn == "next":
            self.nextTrack()
        elif btn == "previous":
            self.prevTrack()
        self.playbackUpdated.emit()

    def _notify_track_change(self) -> None:
        self._active_lyric_idx = -1
        self.playbackUpdated.emit()
        self.positionUpdated.emit()
        self.themeUpdated.emit()
        self.libraryUpdated.emit()

    def _visible_tracks(self) -> list[Track]:
        tracks = list(self.store.tracks.values())
        if self._view == "liked":
            liked = set(self.store.liked)
            tracks = [t for t in tracks if t.path in liked]
        elif self._view.startswith("playlist:"):
            pid = self._view[9:]
            pl = next((p for p in self.store.playlists if p["id"] == pid), None)
            order = pl.get("tracks", []) if pl else []
            tracks = [self.store.tracks[p] for p in order if p in self.store.tracks]

        q = self._search.strip().lower()
        if q:
            tracks = [
                t
                for t in tracks
                if q in t.title.lower()
                or q in t.artist.lower()
                or q in t.album.lower()
                or q in t.path.lower()
            ]

        if self._sort_by == "title":
            tracks.sort(key=lambda t: t.title.lower())
        elif self._sort_by == "artist":
            tracks.sort(key=lambda t: t.artist.lower())
        elif self._sort_by == "duration":
            tracks.sort(key=lambda t: -t.duration)
        elif not self._view.startswith("playlist:"):
            tracks.sort(key=lambda t: (-t.added_at, t.title.lower()))
        return tracks

    def _track_vm(self, t: Track) -> dict[str, Any]:
        cur = self.engine.current_track
        return {
            "path": t.path,
            "title": t.title,
            "artist": t.artist,
            "album": t.album or "—",
            "duration": t.duration,
            "durationText": fmt_time(t.duration),
            "coverUrl": file_url(t.cover_path),
            "liked": t.path in self.store.liked,
            "isCurrent": bool(cur and cur.path == t.path),
            "playCount": self.store.play_counts.get(t.path, 0),
        }

    # --- Properties ---
    @Property(str, notify=libraryUpdated)
    def greetingText(self) -> str:
        pc_name = (
            os.environ.get("COMPUTERNAME")
            or socket.gethostname()
            or getpass.getuser()
            or "Friend"
        )
        hr = datetime.datetime.now().hour
        if 5 <= hr < 11:
            return f"صبح بخیر، {pc_name}"
        if 11 <= hr < 16:
            return f"ظهر بخیر، {pc_name}"
        if 16 <= hr < 19:
            return f"عصر بخیر، {pc_name}"
        return f"شب بخیر، {pc_name}"

    @Property("QVariantList", notify=libraryUpdated)
    def recentlyPlayed(self) -> list[dict[str, Any]]:
        return [self._track_vm(t) for t in self.store.recent_tracks(8)]

    @Property("QVariantList", notify=libraryUpdated)
    def recentlyAdded(self) -> list[dict[str, Any]]:
        return [self._track_vm(t) for t in self.store.sorted_tracks()[:6]]

    @Property("QVariantList", notify=libraryUpdated)
    def quickPicksHome(self) -> list[dict[str, Any]]:
        recent_set = set(self.store.recently_played[:8])
        all_sorted = self.store.sorted_tracks()
        picks = [t for t in all_sorted if t.path not in recent_set and t.cover_path]
        if len(picks) < 6:
            seen = {t.path for t in picks}
            picks.extend(t for t in all_sorted if t.path not in seen)
        return [self._track_vm(t) for t in picks[:6]]

    @Property("QVariantList", notify=libraryUpdated)
    def mostPlayed(self) -> list[dict[str, Any]]:
        return [self._track_vm(t) for t in self.store.most_played_tracks(8)]

    @Property("QVariantList", notify=libraryUpdated)
    def playlistCards(self) -> list[dict[str, Any]]:
        liked_cover = ""
        for lp in self.store.liked:
            t = self.store.tracks.get(lp)
            if t and t.cover_path:
                liked_cover = file_url(t.cover_path)
                break
        cards: list[dict[str, Any]] = [
            {
                "id": "liked",
                "name": "Liked Songs",
                "count": len(self.store.liked),
                "coverUrl": liked_cover,
                "isLiked": True,
            }
        ]
        for pl in self.store.playlists:
            cov = ""
            for tp in pl.get("tracks", []):
                t = self.store.tracks.get(tp)
                if t and t.cover_path:
                    cov = file_url(t.cover_path)
                    break
            cards.append(
                {
                    "id": f"playlist:{pl['id']}",
                    "name": pl["name"],
                    "count": len(pl.get("tracks", [])),
                    "coverUrl": cov,
                    "isLiked": False,
                }
            )
        return cards

    @Property("QVariantList", notify=libraryUpdated)
    def upNextItems(self) -> list[dict[str, Any]]:
        if not self._queue:
            return []
        if 0 <= self._queue_index < len(self._queue):
            ordered = self._queue[self._queue_index + 1 :] + self._queue[: self._queue_index]
        else:
            ordered = self._queue
        return [
            self._track_vm(self.store.tracks[p])
            for p in ordered[:30]
            if p in self.store.tracks
        ]

    @Property(bool, notify=libraryUpdated)
    def minimizeToTray(self) -> bool:
        return bool(self.store.settings.get("minimize_to_tray", True))

    @Property(str, notify=libraryUpdated)
    def view(self) -> str:
        return self._view

    @Property(str, notify=libraryUpdated)
    def search(self) -> str:
        return self._search

    @Property(str, notify=libraryUpdated)
    def sortBy(self) -> str:
        return self._sort_by

    @Property("QVariantList", notify=tracksUpdated)
    def tracks(self) -> list[dict[str, Any]]:
        return [self._track_vm(t) for t in self._visible_tracks()]

    @Property("QVariantList", notify=libraryUpdated)
    def likedPaths(self) -> list[str]:
        return list(self.store.liked)

    @Property("QVariantList", notify=libraryUpdated)
    def quickPicks(self) -> list[dict[str, Any]]:
        if self._view != "all" or self._search.strip():
            return []
        vis = self._visible_tracks()
        if len(vis) < 2:
            return []
        return [self._track_vm(t) for t in vis[:4]]

    @Property("QVariantList", notify=libraryUpdated)
    def playlists(self) -> list[dict[str, Any]]:
        return [
            {
                "id": pl["id"],
                "name": pl["name"],
                "count": len(pl.get("tracks", [])),
                "active": self._view == f"playlist:{pl['id']}",
            }
            for pl in self.store.playlists
        ]

    @Property("QVariantList", notify=libraryUpdated)
    def folders(self) -> list[dict[str, Any]]:
        return [
            {"path": f, "name": Path(f).name or f}
            for f in self.store.folders
        ]

    @Property("QVariantList", notify=libraryUpdated)
    def queueItems(self) -> list[dict[str, Any]]:
        return [self._track_vm(self.store.tracks[p]) for p in self._queue if p in self.store.tracks]

    @Property("QVariantList", notify=playbackUpdated)
    def lyricsLines(self) -> list[dict[str, Any]]:
        cur = self.engine.current_track
        return list(cur.lyrics) if cur else []

    @Property(int, notify=positionUpdated)
    def activeLyricIndex(self) -> int:
        return self._active_lyric_idx

    @Property(int, notify=libraryUpdated)
    def totalCount(self) -> int:
        return len(self.store.tracks)

    @Property(int, notify=libraryUpdated)
    def likedCount(self) -> int:
        return len(self.store.liked)

    @Property(str, notify=libraryUpdated)
    def heroKind(self) -> str:
        if self._view == "liked":
            return "COLLECTION"
        if self._view.startswith("playlist:"):
            return "PLAYLIST"
        return "OFFLINE LIBRARY"

    @Property(str, notify=libraryUpdated)
    def heroTitle(self) -> str:
        if self._view == "liked":
            return "Liked Songs"
        if self._view.startswith("playlist:"):
            pid = self._view[9:]
            pl = next((p for p in self.store.playlists if p["id"] == pid), None)
            return pl["name"] if pl else "Playlist"
        return "All Songs"

    @Property(str, notify=libraryUpdated)
    def heroSub(self) -> str:
        vis = self._visible_tracks()
        total_secs = sum(t.duration for t in vis)
        return f"{len(vis)} songs · {fmt_time(total_secs)}"

    @Property(str, notify=libraryUpdated)
    def heroCoverUrl(self) -> str:
        if self._view == "liked":
            return ""
        vis = self._visible_tracks()
        cur = self.engine.current_track
        if cur and cur.cover_path and any(t.path == cur.path for t in vis):
            return file_url(cur.cover_path)
        first = next((t for t in vis if t.cover_path), None)
        return file_url(first.cover_path) if first else ""

    @Property(bool, notify=libraryUpdated)
    def isPlaylistView(self) -> bool:
        return self._view.startswith("playlist:")

    @Property(bool, notify=libraryUpdated)
    def isLikedView(self) -> bool:
        return self._view == "liked"

    @Property(str, notify=playbackUpdated)
    def currentPath(self) -> str:
        return self.engine.current_track.path if self.engine.current_track else ""

    @Property(str, notify=playbackUpdated)
    def currentTitle(self) -> str:
        return self.engine.current_track.title if self.engine.current_track else "Not Playing"

    @Property(str, notify=playbackUpdated)
    def currentArtist(self) -> str:
        if self.engine.current_track:
            return self.engine.current_track.artist
        return "Add a music folder or drop audio files"

    @Property(str, notify=playbackUpdated)
    def currentAlbum(self) -> str:
        return self.engine.current_track.album if self.engine.current_track else ""

    @Property(str, notify=playbackUpdated)
    def currentCoverUrl(self) -> str:
        cur = self.engine.current_track
        return file_url(cur.cover_path) if cur and cur.cover_path else ""

    @Property(bool, notify=libraryUpdated)
    def currentLiked(self) -> bool:
        cur = self.engine.current_track
        return bool(cur and cur.path in self.store.liked)

    @Property(bool, notify=playbackUpdated)
    def isPlaying(self) -> bool:
        return self.engine.is_playing

    @Property(float, notify=positionUpdated)
    def position(self) -> float:
        return self.engine.position()

    @Property(float, notify=positionUpdated)
    def duration(self) -> float:
        return self.engine.duration()

    @Property(bool, notify=playbackUpdated)
    def shuffle(self) -> bool:
        return self._shuffle

    @Property(str, notify=playbackUpdated)
    def repeat(self) -> str:
        return self._repeat

    @Property(float, notify=playbackUpdated)
    def volume(self) -> float:
        return self._volume

    def _palette(self) -> list[str]:
        cur = self.engine.current_track
        if cur and len(cur.palette) >= 3:
            return cur.palette
        if self._view == "liked":
            return ["#3b0764", "#1e1b4b", "#c084fc"]
        return ["#2e1065", "#14082b", "#a855f7"]

    @Property(str, notify=themeUpdated)
    def amb1(self) -> str:
        return self._palette()[0]

    @Property(str, notify=themeUpdated)
    def amb2(self) -> str:
        return self._palette()[1]

    @Property(str, notify=themeUpdated)
    def ambAccent(self) -> str:
        return self._palette()[2]

    # --- Slots ---
    @Slot(float, result=str)
    def formatTime(self, secs: float) -> str:
        return fmt_time(secs)

    @Slot(str)
    def setView(self, view: str) -> None:
        self._view = view
        self.tracksUpdated.emit()
        self.libraryUpdated.emit()
        self.themeUpdated.emit()

    @Slot(str)
    def setSearch(self, q: str) -> None:
        if self._search == q:
            return
        self._search = q
        self.tracksUpdated.emit()
        self.libraryUpdated.emit()

    @Slot(str)
    def setSortBy(self, sort: str) -> None:
        self._sort_by = sort
        self.tracksUpdated.emit()
        self.libraryUpdated.emit()

    @Slot(str)
    def playTrack(self, path: str) -> None:
        if self._view in ("home", "settings"):
            ctx = [t.path for t in self.store.sorted_tracks()]
        else:
            ctx = [t.path for t in self._visible_tracks()]
        self.play_track(path, ctx)

    @Slot(str)
    def playFromQueue(self, path: str) -> None:
        self.play_track(path, self._queue)

    def play_track(self, path: str, context: list[str] | None = None) -> None:
        track = self.store.tracks.get(path)
        if not track:
            return
        if context:
            self._queue = [p for p in context if p in self.store.tracks]
        if path not in self._queue:
            self._queue = [t.path for t in self.store.sorted_tracks()]
        self._queue_index = self._queue.index(path) if path in self._queue else -1
        self.store.record_play(path)
        self.engine.load_track(track, autoplay=True, start_pos=0.0)
        self._notify_track_change()
        self.trackStarted.emit()

    @Slot(bool)
    def setMinimizeToTray(self, enabled: bool) -> None:
        self.store.settings["minimize_to_tray"] = bool(enabled)
        self.store.save()
        self.libraryUpdated.emit()
        self.toastTriggered.emit("Minimize to Tray enabled" if enabled else "Close quits app")

    @Slot()
    def playAll(self) -> None:
        vis = self._visible_tracks()
        if vis:
            self.play_track(vis[0].path, [t.path for t in vis])

    @Slot()
    def shufflePlay(self) -> None:
        vis = self._visible_tracks()
        if not vis:
            return
        if not self._shuffle:
            self.toggleShuffle()
        pick = random.choice(vis)
        self.play_track(pick.path, [t.path for t in vis])

    @Slot()
    def togglePlayPause(self) -> None:
        if self.engine.current_track is None:
            self.playAll()
            return
        self.engine.toggle_play_pause()
        self.playbackUpdated.emit()

    @Slot()
    def nextTrack(self, auto: bool = False) -> None:
        if not self._queue:
            self._queue = [t.path for t in self.store.sorted_tracks()]
        if not self._queue:
            return
        if self._shuffle and len(self._queue) > 1:
            candidates = [i for i in range(len(self._queue)) if i != self._queue_index]
            nxt = random.choice(candidates)
        else:
            nxt = self._queue_index + 1
            if nxt >= len(self._queue):
                if self._repeat == "all" or not auto:
                    nxt = 0
                else:
                    self.engine.stop()
                    self._notify_track_change()
                    return
        self._queue_index = nxt
        path = self._queue[nxt]
        track = self.store.tracks.get(path)
        if track:
            self.store.record_play(path)
            self.engine.load_track(track, autoplay=True, start_pos=0.0)
            self._notify_track_change()

    @Slot()
    def prevTrack(self) -> None:
        if self.engine.current_track is not None and self.engine.position() > 3.0:
            self.engine.seek(0.0)
            return
        if not self._queue:
            self._queue = [t.path for t in self.store.sorted_tracks()]
        if not self._queue:
            return
        prv = self._queue_index - 1
        if prv < 0:
            prv = len(self._queue) - 1
        self._queue_index = prv
        path = self._queue[prv]
        track = self.store.tracks.get(path)
        if track:
            self.store.record_play(path)
            self.engine.load_track(track, autoplay=True, start_pos=0.0)
            self._notify_track_change()

    @Slot(float)
    def seek(self, seconds: float) -> None:
        self.engine.seek(seconds)
        self.positionUpdated.emit()

    @Slot(float)
    def setVolume(self, volume: float) -> None:
        v = max(0.0, min(1.0, float(volume)))
        self._volume = v
        self.engine.set_volume(v)
        self.store.settings["volume"] = v
        self.store.save()
        self.playbackUpdated.emit()

    @Slot()
    def toggleShuffle(self) -> None:
        self._shuffle = not self._shuffle
        self.store.settings["shuffle"] = self._shuffle
        self.store.save()
        self.playbackUpdated.emit()

    @Slot()
    def cycleRepeat(self) -> None:
        order = ["off", "all", "one"]
        idx = order.index(self._repeat) if self._repeat in order else 0
        self._repeat = order[(idx + 1) % len(order)]
        self.store.settings["repeat"] = self._repeat
        self.store.save()
        self.playbackUpdated.emit()

    def _refresh_library(self, tracks_changed: bool = True) -> None:
        if tracks_changed:
            self.tracksUpdated.emit()
        self.libraryUpdated.emit()

    @Slot(str)
    def toggleLike(self, path: str) -> None:
        if not path:
            return
        liked = self.store.toggle_like(path)
        self._refresh_library(tracks_changed=(self._view == "liked"))
        self.toastTriggered.emit("Added to Liked Songs" if liked else "Removed from Liked Songs")

    @Slot(str)
    def createPlaylist(self, name: str) -> None:
        pl = self.store.create_playlist(name)
        self._refresh_library(tracks_changed=False)
        self.toastTriggered.emit(f"Created \"{pl['name']}\"")

    @Slot()
    def deleteCurrentPlaylist(self) -> None:
        if not self._view.startswith("playlist:"):
            return
        pid = self._view[9:]
        self._view = "all"
        self.store.delete_playlist(pid)
        self._refresh_library(tracks_changed=True)
        self.themeUpdated.emit()
        self.toastTriggered.emit("Playlist deleted")

    @Slot(str, str)
    def addToPlaylist(self, pid: str, path: str) -> None:
        if self.store.add_to_playlist(pid, path):
            self._refresh_library(tracks_changed=(self._view == f"playlist:{pid}"))
            self.toastTriggered.emit("Added to playlist")

    @Slot(str)
    def removeFromCurrentPlaylist(self, path: str) -> None:
        if self._view.startswith("playlist:"):
            pid = self._view[9:]
            if self.store.remove_from_playlist(pid, path):
                self._refresh_library(tracks_changed=True)
                self.toastTriggered.emit("Removed from playlist")

    @Slot()
    def pickFolder(self) -> None:
        start = str(Path.home() / "Downloads")
        if (Path.home() / "Downloads" / "Telegram Desktop").is_dir():
            start = str(Path.home() / "Downloads" / "Telegram Desktop")
        folder = QFileDialog.getExistingDirectory(self.win, "Select Music Folder", start)
        if folder:
            self.store.add_folder(folder)
            self._refresh_library(tracks_changed=True)
            self.toastTriggered.emit(f"Added folder · {len(self.store.tracks)} tracks")

    @Slot()
    def pickFiles(self) -> None:
        exts = " ".join(f"*{e}" for e in sorted(AUDIO_EXTENSIONS))
        files, _ = QFileDialog.getOpenFileNames(
            self.win,
            "Select Audio Files",
            str(Path.home()),
            f"Audio Files ({exts});;All Files (*.*)",
        )
        if files:
            added = self.store.add_files(files)
            self._refresh_library(tracks_changed=bool(added))
            if added:
                self.toastTriggered.emit(f"Added {added} track(s)")

    @Slot(str)
    def removeFolder(self, folder: str) -> None:
        self.store.remove_folder(folder)
        self._refresh_library(tracks_changed=True)
        self.toastTriggered.emit("Folder removed")

    @Slot()
    def rescan(self) -> None:
        self.store.rescan()
        self._refresh_library(tracks_changed=True)
        self.toastTriggered.emit(f"Library synced · {len(self.store.tracks)} tracks")

    @Slot()
    def importTelegramExport(self) -> None:
        start = str(Path.home() / "Downloads")
        if (Path.home() / "Downloads" / "Telegram Desktop").is_dir():
            start = str(Path.home() / "Downloads" / "Telegram Desktop")
        folder = QFileDialog.getExistingDirectory(
            self.win, "Select Telegram Export Folder (ChatExport_...)", start
        )
        if not folder:
            return
        self._run_tg_import(Path(folder))

    def _run_tg_import(self, export_dir: Path) -> None:
        dest = Path.home() / "Music" / "Telegram"
        paths = import_telegram_export_ordered(export_dir, dest)
        if paths:
            self.store.add_folder(str(dest))
            self.store.rescan()
            ordered_strs = [str(p) for p in paths if str(p) in self.store.tracks]
            pl = next((p for p in self.store.playlists if p.get("name") == "Telegram Playlist"), None)
            if pl is None:
                pl = self.store.create_playlist("Telegram Playlist")
            pl["tracks"] = ordered_strs
            self.store.save()
            self._refresh_library(tracks_changed=True)
            self.toastTriggered.emit(f"Imported {len(paths)} track(s) in chat order")
        else:
            self.toastTriggered.emit("No audio tracks found in export folder")

    def handle_dropped_paths(self, paths: list[str]) -> None:
        normal_paths: list[str] = []
        for raw in paths:
            p = Path(raw)
            if p.is_dir() and ((p / "result.json").is_file() or (p / "messages.html").is_file()):
                self._run_tg_import(p)
            else:
                normal_paths.append(raw)
        if normal_paths:
            added = self.store.add_files(normal_paths)
            if added:
                self._refresh_library(tracks_changed=True)
                self.toastTriggered.emit(f"Added {added} item(s)")


class MainWindow(QMainWindow):
    def __init__(self, store: LibraryStore, engine: PlayerEngine):
        super().__init__()
        self.store = store
        self.engine = engine
        self._force_quit = False
        self._dark_applied = False

        self.setWindowTitle("SpotOffline")
        self.resize(1180, 760)
        self.setMinimumSize(880, 580)
        self.setAcceptDrops(True)
        self.setStyleSheet("background: #06030b;")

        icon = create_app_icon()
        self.setWindowIcon(icon)

        self.backend = Backend(store, engine, self)
        self.quick = QQuickWidget(self)
        self.quick.setResizeMode(QQuickWidget.ResizeMode.SizeRootObjectToView)
        self.quick.setClearColor(QColor("#06030b"))
        self.quick.setAcceptDrops(False)
        self.quick.installEventFilter(self)
        self.quick.rootContext().setContextProperty("backend", self.backend)
        self.quick.setSource(QUrl.fromLocalFile(str(UI_QML)))
        self.setCentralWidget(self.quick)

        # System Tray
        self.tray = QSystemTrayIcon(icon, self)
        self.tray.setToolTip("SpotOffline")
        menu = QMenu()
        act_show = QAction("Open SpotOffline", self)
        act_pp = QAction("Play / Pause", self)
        act_next = QAction("Next Track", self)
        act_prev = QAction("Previous Track", self)
        act_quit = QAction("Quit", self)
        act_show.triggered.connect(self.restore_from_tray)
        act_pp.triggered.connect(self.backend.togglePlayPause)
        act_next.triggered.connect(self.backend.nextTrack)
        act_prev.triggered.connect(self.backend.prevTrack)
        act_quit.triggered.connect(self.quit_app)
        menu.addAction(act_show)
        menu.addSeparator()
        menu.addAction(act_pp)
        menu.addAction(act_next)
        menu.addAction(act_prev)
        menu.addSeparator()
        menu.addAction(act_quit)
        self.tray.setContextMenu(menu)
        self.tray.activated.connect(self._on_tray_activated)
        self.tray.show()

    def eventFilter(self, obj, event) -> bool:
        if obj is self.quick and event.type() == QEvent.Type.MouseButtonPress:
            pos = event.position()
            self.backend.scenePressed.emit(float(pos.x()), float(pos.y()))
        return super().eventFilter(obj, event)

    def showEvent(self, event) -> None:
        super().showEvent(event)
        if not self._dark_applied:
            self._dark_applied = True
            enable_dark_titlebar(int(self.winId()))
            trim_memory()

    def _on_tray_activated(self, reason: QSystemTrayIcon.ActivationReason) -> None:
        if reason in (
            QSystemTrayIcon.ActivationReason.Trigger,
            QSystemTrayIcon.ActivationReason.DoubleClick,
        ):
            self.restore_from_tray()

    def restore_from_tray(self) -> None:
        self.showNormal()
        self.raise_()
        self.activateWindow()

    def quit_app(self) -> None:
        self._force_quit = True
        self.tray.hide()
        self.engine.shutdown()
        QApplication.quit()

    def closeEvent(self, event) -> None:
        if not self._force_quit and self.store.settings.get("minimize_to_tray", True):
            event.ignore()
            self.hide()
            trim_memory()
            return
        self.tray.hide()
        self.engine.shutdown()
        event.accept()

    def _set_drag_active(self, active: bool) -> None:
        root = self.quick.rootObject()
        if root is not None:
            root.setProperty("dragActive", active)

    def dragEnterEvent(self, event) -> None:
        if event.mimeData().hasUrls():
            event.acceptProposedAction()
            self._set_drag_active(True)

    def dragLeaveEvent(self, event) -> None:
        self._set_drag_active(False)
        super().dragLeaveEvent(event)

    def dropEvent(self, event) -> None:
        self._set_drag_active(False)
        urls = event.mimeData().urls()
        paths = [u.toLocalFile() for u in urls if u.isLocalFile()]
        if paths:
            self.backend.handle_dropped_paths(paths)
            event.acceptProposedAction()


def main() -> int:
    os.environ.setdefault("QT_ENABLE_HIGHDPI_SCALING", "1")
    QQuickStyle.setStyle("Basic")
    app = QApplication(sys.argv)
    app.setApplicationName("SpotOffline")
    app.setQuitOnLastWindowClosed(False)

    probe = QLocalSocket()
    probe.connectToServer(SINGLE_INSTANCE_NAME)
    if probe.waitForConnected(200):
        probe.write(b"SHOW")
        probe.flush()
        probe.waitForBytesWritten(200)
        probe.disconnectFromServer()
        return 0

    server = QLocalServer()
    QLocalServer.removeServer(SINGLE_INSTANCE_NAME)
    server.listen(SINGLE_INSTANCE_NAME)

    store = LibraryStore(DATA_DIR)
    engine = PlayerEngine()
    win = MainWindow(store, engine)

    def on_new_conn() -> None:
        sock = server.nextPendingConnection()
        if sock:
            sock.waitForReadyRead(100)
            sock.close()
        win.restore_from_tray()

    server.newConnection.connect(on_new_conn)
    app.aboutToQuit.connect(engine.shutdown)

    win.show()
    try:
        ctypes.windll.user32.ShowWindow(int(win.winId()), 1)
    except Exception:
        pass
    win.raise_()
    win.activateWindow()
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
