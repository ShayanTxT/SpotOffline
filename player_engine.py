from __future__ import annotations

import asyncio
import threading
from datetime import timedelta
from pathlib import Path
from typing import Optional

from PySide6.QtCore import QObject, QTimer, Signal
from winsdk.windows.foundation import Uri
from winsdk.windows.media import (
    MediaPlaybackStatus,
    MediaPlaybackType,
    SystemMediaTransportControlsButton,
    SystemMediaTransportControlsTimelineProperties,
)
from winsdk.windows.media.core import MediaSource
from winsdk.windows.media.playback import MediaPlaybackState, MediaPlayer
from winsdk.windows.storage import StorageFile
from winsdk.windows.storage.streams import RandomAccessStreamReference

from library import Track


class PlayerEngine(QObject):
    stateChanged = Signal(bool)  # is_playing
    positionChanged = Signal(float)
    durationChanged = Signal(float)
    trackEnded = Signal()
    playbackFailed = Signal(str)
    smtcButton = Signal(str)  # play, pause, stop, next, previous
    smtcSeekRequested = Signal(float)

    def __init__(self, parent: QObject | None = None):
        super().__init__(parent)
        self._mp: Optional[MediaPlayer] = MediaPlayer()
        self._mp.command_manager.is_enabled = False
        self._smtc = self._mp.system_media_transport_controls
        self._smtc.is_enabled = True
        self._smtc.is_play_enabled = True
        self._smtc.is_pause_enabled = True
        self._smtc.is_stop_enabled = True
        self._smtc.is_next_enabled = True
        self._smtc.is_previous_enabled = True

        self._current_track: Optional[Track] = None
        self._fallback_duration = 0.0
        self._is_playing = False
        self._pending_start_pos = 0.0
        self._track_epoch = 0
        self._last_smtc_push = 0.0

        self._bind_events()

        self._tick_timer = QTimer(self)
        self._tick_timer.setInterval(250)
        self._tick_timer.timeout.connect(self._on_tick)
        # Starts only while playing -> 0% timer CPU when paused/idle

    def _bind_events(self) -> None:
        assert self._mp is not None

        def on_button(_sender, args) -> None:
            btn = args.button
            mapping = {
                SystemMediaTransportControlsButton.PLAY: "play",
                SystemMediaTransportControlsButton.PAUSE: "pause",
                SystemMediaTransportControlsButton.STOP: "stop",
                SystemMediaTransportControlsButton.NEXT: "next",
                SystemMediaTransportControlsButton.PREVIOUS: "previous",
            }
            name = mapping.get(btn)
            if name:
                self.smtcButton.emit(name)

        def on_seek_req(_sender, args) -> None:
            secs = args.requested_playback_position.total_seconds()
            self.smtcSeekRequested.emit(max(0.0, float(secs)))

        def on_media_ended(_sender, _args) -> None:
            self._tick_timer.stop()
            self.trackEnded.emit()

        def on_media_failed(_sender, args) -> None:
            self._tick_timer.stop()
            self._is_playing = False
            try:
                self._smtc.playback_status = MediaPlaybackStatus.STOPPED
            except Exception:
                pass
            self.stateChanged.emit(False)
            msg = getattr(args, "error_message", "") or "Unable to play this audio file"
            self.playbackFailed.emit(str(msg))

        def on_state_changed(sender, _args) -> None:
            st = sender.playback_state
            playing = st in (MediaPlaybackState.PLAYING, MediaPlaybackState.OPENING, MediaPlaybackState.BUFFERING)
            # Only emit stable playing/paused transitions; actual playing check also runs in _on_tick
            if st == MediaPlaybackState.PLAYING:
                self.stateChanged.emit(True)
            elif st == MediaPlaybackState.PAUSED:
                self.stateChanged.emit(False)
            elif st == MediaPlaybackState.NONE and playing is False:
                self.stateChanged.emit(False)

        def on_nat_dur_changed(sender, _args) -> None:
            dur = sender.natural_duration.total_seconds()
            if dur > 0:
                self.durationChanged.emit(float(dur))

        def on_media_opened(sender, _args) -> None:
            if self._pending_start_pos > 0.0:
                pos = self._pending_start_pos
                self._pending_start_pos = 0.0
                try:
                    sender.playback_session.position = timedelta(seconds=pos)
                except Exception:
                    pass
                self.positionChanged.emit(pos)
                self.push_smtc_timeline(force_pos=pos)

        self._tokens = [
            self._smtc.add_button_pressed(on_button),
            self._smtc.add_playback_position_change_requested(on_seek_req),
            self._mp.add_media_ended(on_media_ended),
            self._mp.add_media_failed(on_media_failed),
            self._mp.add_media_opened(on_media_opened),
            self._mp.playback_session.add_playback_state_changed(on_state_changed),
            self._mp.playback_session.add_natural_duration_changed(on_nat_dur_changed),
        ]

    @property
    def current_track(self) -> Optional[Track]:
        return self._current_track

    @property
    def is_playing(self) -> bool:
        return self._is_playing

    def set_volume(self, volume: float) -> None:
        if self._mp is not None:
            self._mp.volume = max(0.0, min(1.0, float(volume)))

    def position(self) -> float:
        if self._mp is None or self._current_track is None:
            return 0.0
        try:
            pos = self._mp.playback_session.position.total_seconds()
            dur = self.duration()
            if dur > 0:
                return max(0.0, min(dur, float(pos)))
            return max(0.0, float(pos))
        except Exception:
            return 0.0

    def duration(self) -> float:
        if self._mp is None or self._current_track is None:
            return 0.0
        try:
            nat = self._mp.playback_session.natural_duration.total_seconds()
            if nat > 0:
                return float(nat)
        except Exception:
            pass
        return max(0.0, self._fallback_duration)

    def _create_media_source(self, track_path: str) -> MediaSource:
        resolved = Path(track_path).resolve()

        async def _open_sf() -> StorageFile:
            return await StorageFile.get_file_from_path_async(str(resolved))

        try:
            sf = asyncio.run(_open_sf())
            return MediaSource.create_from_storage_file(sf)
        except Exception:
            return MediaSource.create_from_uri(Uri(resolved.as_uri()))

    def load_track(self, track: Track, autoplay: bool = True, start_pos: float = 0.0) -> None:
        if self._mp is None:
            return
        self._track_epoch += 1
        epoch = self._track_epoch
        self._current_track = track
        self._fallback_duration = track.duration
        self._pending_start_pos = max(0.0, float(start_pos))

        self._mp.source = self._create_media_source(track.path)

        self._update_smtc_metadata(track, epoch)

        if autoplay:
            self._mp.play()
            self._is_playing = True
            self._smtc.playback_status = MediaPlaybackStatus.PLAYING
            self._tick_timer.start()
            self.stateChanged.emit(True)
        else:
            self._mp.pause()
            self._is_playing = False
            self._smtc.playback_status = MediaPlaybackStatus.PAUSED
            self._tick_timer.stop()
            self.stateChanged.emit(False)

        self.durationChanged.emit(self.duration())
        self.positionChanged.emit(start_pos)
        self.push_smtc_timeline(force_pos=start_pos)

    def play(self) -> None:
        if self._mp is None or self._current_track is None:
            return
        self._mp.play()
        self._is_playing = True
        self._smtc.playback_status = MediaPlaybackStatus.PLAYING
        self._tick_timer.start()
        self.stateChanged.emit(True)
        self.push_smtc_timeline()

    def pause(self) -> None:
        if self._mp is None or self._current_track is None:
            return
        self._mp.pause()
        self._is_playing = False
        self._smtc.playback_status = MediaPlaybackStatus.PAUSED
        self._tick_timer.stop()
        self.stateChanged.emit(False)
        self.push_smtc_timeline()

    def toggle_play_pause(self) -> None:
        if self._is_playing:
            self.pause()
        else:
            self.play()

    def stop(self) -> None:
        if self._mp is None:
            return
        self._mp.pause()
        try:
            self._mp.playback_session.position = timedelta(0)
        except Exception:
            pass
        self._is_playing = False
        self._smtc.playback_status = MediaPlaybackStatus.STOPPED
        self._tick_timer.stop()
        self.stateChanged.emit(False)
        self.positionChanged.emit(0.0)
        self.push_smtc_timeline(force_pos=0.0)

    def seek(self, seconds: float) -> None:
        if self._mp is None or self._current_track is None:
            return
        dur = self.duration()
        target = max(0.0, min(dur, float(seconds)) if dur > 0 else max(0.0, float(seconds)))
        try:
            self._mp.playback_session.position = timedelta(seconds=target)
        except Exception:
            pass
        self.positionChanged.emit(target)
        self.push_smtc_timeline(force_pos=target)

    def push_smtc_timeline(self, force_pos: Optional[float] = None) -> None:
        if self._mp is None or self._current_track is None:
            return
        dur = self.duration()
        pos = self.position() if force_pos is None else max(0.0, force_pos)
        if dur > 0:
            pos = min(pos, dur)
        try:
            self._smtc.playback_rate = 1.0
            tl = SystemMediaTransportControlsTimelineProperties()
            tl.start_time = timedelta(0)
            tl.min_seek_time = timedelta(0)
            tl.max_seek_time = timedelta(seconds=dur)
            tl.end_time = timedelta(seconds=dur)
            tl.position = timedelta(seconds=pos)
            self._smtc.update_timeline_properties(tl)
        except Exception:
            pass

    def _update_smtc_metadata(self, track: Track, epoch: int) -> None:
        try:
            du = self._smtc.display_updater
            du.clear_all()
            du.type = MediaPlaybackType.MUSIC
            du.music_properties.title = track.title
            du.music_properties.artist = track.artist
            if track.album:
                du.music_properties.album_title = track.album
            du.update()
        except Exception:
            return

        if track.cover_path and Path(track.cover_path).is_file():
            cover = track.cover_path

            def load_thumb() -> None:
                async def _apply() -> None:
                    sf = await StorageFile.get_file_from_path_async(cover)
                    if self._track_epoch != epoch or self._mp is None:
                        return
                    ref = RandomAccessStreamReference.create_from_file(sf)
                    du2 = self._smtc.display_updater
                    du2.thumbnail = ref
                    du2.update()

                try:
                    asyncio.run(_apply())
                except Exception:
                    pass

            threading.Thread(target=load_thumb, daemon=True).start()

    def _on_tick(self) -> None:
        if self._mp is None or self._current_track is None:
            return
        pos = self.position()
        self.positionChanged.emit(pos)
        if self._is_playing:
            self._last_smtc_push += 0.25
            if self._last_smtc_push >= 0.5:
                self._last_smtc_push = 0.0
                self.push_smtc_timeline()

    def shutdown(self) -> None:
        self._tick_timer.stop()
        if self._mp is not None:
            try:
                self._smtc.is_enabled = False
            except Exception:
                pass
            try:
                self._mp.pause()
                self._mp.close()
            except Exception:
                pass
            self._mp = None
