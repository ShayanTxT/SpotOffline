from __future__ import annotations

import os
import sys
import tempfile
import unittest
import wave
from pathlib import Path

from PySide6.QtCore import QTimer
from PySide6.QtWidgets import QApplication

APP_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(APP_DIR))

from library import LibraryStore, extract_cover_palette, parse_filename_title_artist, parse_lrc
from player_engine import PlayerEngine
from PySide6.QtGui import QColor, QImage


def make_wav(path: Path, seconds: int = 8) -> None:
    with wave.open(str(path), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(44100)
        w.writeframes(b"\x00\x00" * (44100 * seconds))


class SpotOfflineTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
        cls.app = QApplication.instance() or QApplication([])

    def test_parse_filename_and_lrc(self) -> None:
        self.assertEqual(
            parse_filename_title_artist("03 - Jack Stauber - Oh Klahoma"),
            ("Oh Klahoma", "Jack Stauber"),
        )
        self.assertEqual(
            parse_filename_title_artist("Just A Song"),
            ("Just A Song", "Unknown Artist"),
        )
        lrc = parse_lrc("[00:12.50]Hello world\n[01:02.00]Next line")
        self.assertEqual(len(lrc), 2)
        self.assertAlmostEqual(lrc[0]["time"], 12.5, places=2)
        self.assertEqual(lrc[1]["time"], 62.0)

    def test_library_scan_playlists_and_likes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            music_dir = root / "music"
            music_dir.mkdir()
            song1 = music_dir / "Artist One - First Song.wav"
            song2 = music_dir / "Second Song.wav"
            make_wav(song1, 6)
            make_wav(song2, 5)
            song1.with_suffix(".lrc").write_text("[00:01.00]Line 1", encoding="utf-8")

            store = LibraryStore(root / "data")
            store.folders = [str(music_dir)]
            tracks = store.rescan()
            self.assertEqual(len(tracks), 2)
            t1 = store.tracks[str(song1.resolve())]
            self.assertEqual(t1.title, "First Song")
            self.assertEqual(t1.artist, "Artist One")
            self.assertAlmostEqual(t1.duration, 6.0, delta=0.1)
            self.assertEqual(len(t1.lyrics), 1)

            self.assertTrue(store.toggle_like(t1.path))
            pl = store.create_playlist("Favorites")
            self.assertTrue(store.add_to_playlist(pl["id"], t1.path))

            reloaded = LibraryStore(root / "data")
            self.assertIn(t1.path, reloaded.liked)
            self.assertEqual(reloaded.playlists[0]["tracks"], [t1.path])

            # Play history & most played tracking
            t2 = store.tracks[str(song2.resolve())]
            reloaded.record_play(t1.path)
            reloaded.record_play(t2.path)
            reloaded.record_play(t2.path)
            self.assertEqual([x.path for x in reloaded.recent_tracks()], [t2.path, t1.path])
            self.assertEqual([x.path for x in reloaded.most_played_tracks()], [t2.path, t1.path])

    @unittest.skipIf(
        os.environ.get("CI") == "true",
        "GitHub-hosted Windows runners have no audio output device for live playback clock",
    )
    def test_player_engine_play_seek_pause_resume(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            music_dir = root / "music"
            music_dir.mkdir()
            song1 = music_dir / "Artist - Track One.wav"
            song2 = music_dir / "Перемотка آهنگ - popstar ’….wav"
            make_wav(song1, 10)
            make_wav(song2, 8)

            store = LibraryStore(root / "data")
            store.folders = [str(music_dir)]
            store.rescan()

            engine = PlayerEngine()
            engine.set_volume(0.0)
            failures: list[str] = []
            engine.playbackFailed.connect(failures.append)
            t1 = store.tracks[str(song1.resolve())]
            t2 = store.tracks[str(song2.resolve())]

            def wait_ms(ms: int) -> None:
                done = {"ok": False}
                QTimer.singleShot(ms, lambda: done.__setitem__("ok", True))
                while not done["ok"]:
                    self.app.processEvents()

            engine.load_track(t1, autoplay=True)
            wait_ms(400)
            self.assertTrue(engine.is_playing)
            self.assertGreaterEqual(engine.duration(), 9.9)

            engine.seek(6.0)
            wait_ms(250)
            self.assertGreaterEqual(engine.position(), 5.8)
            self.assertLessEqual(engine.position(), 7.5)

            engine.pause()
            wait_ms(200)
            paused_pos = engine.position()
            wait_ms(400)
            self.assertAlmostEqual(engine.position(), paused_pos, delta=0.15)

            engine.play()
            wait_ms(350)
            self.assertGreater(engine.position(), paused_pos + 0.1)

            engine.load_track(t2, autoplay=True)
            wait_ms(350)
            self.assertEqual(failures, [])
            self.assertGreater(engine.position(), 0.05)
            self.assertLess(engine.position(), 1.5)
            self.assertAlmostEqual(engine.duration(), 8.0, delta=0.2)

            engine.shutdown()

    def test_mainwindow_qml_loads_cleanly(self) -> None:
        from PySide6.QtQuickControls2 import QQuickStyle
        from PySide6.QtQuickWidgets import QQuickWidget
        from main import MainWindow

        QQuickStyle.setStyle("Basic")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            store = LibraryStore(root / "data")
            engine = PlayerEngine()
            win = MainWindow(store, engine)
            self.assertEqual(win.quick.errors(), [])
            self.assertEqual(win.quick.status(), QQuickWidget.Status.Ready)
            import getpass, socket
            expected = os.environ.get("COMPUTERNAME") or socket.gethostname() or getpass.getuser() or "Friend"
            self.assertIn(expected, win.backend.greetingText)
            win.quit_app()

    def test_extract_cover_palette(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            img_path = Path(tmp) / "cover.png"
            img = QImage(32, 32, QImage.Format.Format_ARGB32)
            img.fill(QColor(220, 40, 110))
            self.assertTrue(img.save(str(img_path)))
            pal = extract_cover_palette(str(img_path), "fallback")
            self.assertEqual(len(pal), 3)
            self.assertTrue(all(c.startswith("#") and len(c) == 7 for c in pal))

            fallback = extract_cover_palette("", "Track - Artist")
            self.assertEqual(len(fallback), 3)

    def test_telegram_json_and_html_export_import(self) -> None:
        import json
        from mutagen.id3 import ID3
        from tg_export import import_telegram_export

        def make_dummy_mp3(p: Path) -> None:
            # Valid MPEG1 Layer3 frame (417 bytes at 128kbps 44.1kHz) repeated a few times
            frame = b"\xff\xfb\x90\x00" + (b"\x00" * 413)
            p.write_bytes(frame * 4)

        def save_img(p: Path, color: QColor) -> None:
            img = QImage(64, 64, QImage.Format.Format_ARGB32)
            img.fill(color)
            self.assertTrue(img.save(str(p), "JPG"))

        # 1. JSON export: one track with thumbnail, one track paired with adjacent photo message
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            exp = root / "ChatExport_json"
            (exp / "music").mkdir(parents=True)
            (exp / "photos").mkdir(parents=True)
            mp3_a = exp / "music" / "track_a.mp3"
            mp3_b = exp / "music" / "track_b.mp3"
            make_dummy_mp3(mp3_a)
            make_dummy_mp3(mp3_b)
            save_img(exp / "music" / "track_a.mp3_thumb.jpg", QColor(240, 60, 120))
            save_img(exp / "photos" / "cover_b.jpg", QColor(40, 180, 220))

            (exp / "result.json").write_text(
                json.dumps(
                    {
                        "messages": [
                            {
                                "id": 10,
                                "type": "message",
                                "date_unixtime": "1700000000",
                                "file": "music/track_a.mp3",
                                "thumbnail": "music/track_a.mp3_thumb.jpg",
                                "title": "Song A",
                                "performer": "Artist A",
                            },
                            {
                                "id": 11,
                                "type": "message",
                                "date_unixtime": "1700000100",
                                "photo": "photos/cover_b.jpg",
                            },
                            {
                                "id": 12,
                                "type": "message",
                                "date_unixtime": "1700000101",
                                "file": "music/track_b.mp3",
                                "title": "Song B",
                                "performer": "Artist B",
                            },
                        ]
                    }
                ),
                encoding="utf-8",
            )

            dest = root / "clean_music"
            count = import_telegram_export(exp, dest)
            self.assertEqual(count, 2)
            out_a = dest / "Artist A - Song A.mp3"
            out_b = dest / "Artist B - Song B.mp3"
            self.assertTrue(out_a.is_file())
            self.assertTrue(out_b.is_file())
            tags_a = ID3(str(out_a))
            tags_b = ID3(str(out_b))
            self.assertTrue(any(k.startswith("APIC") for k in tags_a.keys()))
            self.assertTrue(any(k.startswith("APIC") for k in tags_b.keys()))
            self.assertEqual(str(tags_a["TIT2"]), "Song A")
            self.assertEqual(str(tags_b["TPE1"]), "Artist B")

        # 2. HTML export: paired photo + audio title
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            exp = root / "ChatExport_html"
            (exp / "music").mkdir(parents=True)
            (exp / "photos").mkdir(parents=True)
            mp3_h = exp / "music" / "audio_01.mp3"
            make_dummy_mp3(mp3_h)
            save_img(exp / "photos" / "p1.jpg", QColor(30, 200, 90))
            (exp / "messages.html").write_text(
                '<div class="media_wrap"><a class="photo_wrap" href="photos/p1.jpg"></a></div>'
                '<a class="media clearfix pull_left block_link media_audio_file" href="music/audio_01.mp3">'
                '<div class="title bold">Bot Artist – Bot Song</div></a>',
                encoding="utf-8",
            )
            dest = root / "clean_html"
            count = import_telegram_export(exp, dest)
            self.assertEqual(count, 1)
            out_h = dest / "Bot Artist - Bot Song.mp3"
            self.assertTrue(out_h.is_file())
            self.assertTrue(any(k.startswith("APIC") for k in ID3(str(out_h)).keys()))

        # 3. Mismatched extension: MP3 bytes saved with .m4a filename
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            exp = root / "ChatExport_mismatch"
            (exp / "files").mkdir(parents=True)
            fake_m4a = exp / "files" / "song.m4a"
            make_dummy_mp3(fake_m4a)
            save_img(exp / "files" / "song.m4a_thumb.jpg", QColor(200, 120, 40))
            (exp / "result.json").write_text(
                json.dumps(
                    {
                        "messages": [
                            {
                                "id": 1,
                                "type": "message",
                                "date_unixtime": "1700000000",
                                "file": "files/song.m4a",
                                "thumbnail": "files/song.m4a_thumb.jpg",
                                "title": "Misnamed",
                                "performer": "Bot",
                            }
                        ]
                    }
                ),
                encoding="utf-8",
            )
            dest = root / "clean_mismatch"
            self.assertEqual(import_telegram_export(exp, dest), 1)
            fixed_mp3 = dest / "Bot - Misnamed.mp3"
            self.assertTrue(fixed_mp3.is_file())
            self.assertTrue(any(k.startswith("APIC") for k in ID3(str(fixed_mp3)).keys()))


if __name__ == "__main__":
    unittest.main()
