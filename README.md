# SpotOffline

**English | [فارسی](README-fa.md)**

Offline purple-black desktop music player for Windows built with Python, PySide6 (Qt Quick / QML), and native Windows `MediaPlayer` + SMTC (`SystemMediaTransportControls`).

Designed so Windows Dynamic Island tools (like **WinIsland**) and game overlays/mods (such as Minecraft lyrics mods) always receive exact playback `Position`, `EndTime`, `StartTime`, `MinSeekTime`, `MaxSeekTime`, album cover thumbnails, and bidirectional seek/media controls — even when minimized to the System Tray.

## Features

- **Native Windows SMTC Timeline**: Reports real playback position, exact duration, play/pause/stop/next/previous, seek requests, and cover art thumbnails via `Windows.Media.Playback.MediaPlayer`.
- **Unicode-Safe Playback**: Opens tracks through `Windows.Storage.StorageFile` (`MediaSource.create_from_storage_file`) with URI fallback so non-ASCII paths and special characters play reliably.
- **Purple-Black QML Interface**:
  - **Home**: Time-aware greeting, dynamic offline song counter, blurred full-height cover backdrop with fine grain (`ui/noise.png`), **Recently Played** (with **Recently Added** fallback), **Most Played**, **Your Playlists**, and **Quick Picks**.
  - **Search / Library / Playlists**: Smooth view transitions, animated search bar (`Ctrl+F`), live result badge, sorting (`Recently Added`, `Title (A–Z)`, `Artist (A–Z)`, `Duration`), **Liked Songs**, and custom playlists without losing scroll position on playback.
  - **Live Now Playing & Immersive View**: Large cover art, cover-derived palette accents, **Up Next** queue, and clickable synced lyrics (`.lrc` sidecar or embedded tags).
  - **Settings**: Manage music folders, rescan library, toggle **Minimize to System Tray**, and import Telegram exports.
- **Telegram Export Importer**: Imports `ChatExport` folders (`result.json` or `messages.html`), pairs separate thumbnail/cover images directly into audio tags, fixes extensions, and builds a **Telegram Playlist** in exact chat order.
- **Drag & Drop & Supported Formats**: Drop audio files, music folders, or Telegram export folders directly onto the window (`.mp3`, `.flac`, `.m4a`, `.aac`, `.ogg`, `.opus`, `.wav`, `.wma`, `.mp4`).

## Requirements

- Windows 10 / 11
- Python 3.11+
- Dependencies in `requirements.txt`:
  - `PySide6>=6.8.0`
  - `mutagen>=1.47.0`
  - `winsdk>=1.0.0b10`

## Download Ready-to-Run `.exe`

Download the standalone `SpotOffline.exe` directly from [**Releases**](../../releases) — no Python installation required.

## Installation & Running

```powershell
git clone https://github.com/ShayanTxT/SpotOffline.git
cd SpotOffline
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python main.py
```

You can also launch windowless via `SpotOffline.vbs` or `SpotOffline.bat` (auto-detects `.venv` or `pythonw` in `PATH`).

## Building the `.exe`

```powershell
.\build_exe.ps1
```

## Keyboard Shortcuts

- `Space` — Play / Pause
- `Ctrl+F` — Open & focus Search
- `Left` / `Right` — Seek `-5s` / `+5s`
- `Ctrl+Left` / `Ctrl+Right` — Previous / Next track
- `Esc` — Close immersive Now Playing, modal dialog, or sort menu

## Running Tests

```powershell
python -m unittest discover -s tests -v
```

## Project Structure

```text
spotoffline/
├── main.py             # Qt/QML backend bridge, single-instance lock, tray & shortcuts
├── player_engine.py    # Windows MediaPlayer + SMTC timeline & thumbnail engine
├── library.py          # Track scanner, metadata/LRC parser, palette extractor, store
├── tg_export.py        # Ordered Telegram Desktop ChatExport (JSON/HTML) importer
├── ui/
│   ├── App.qml         # Purple-black Qt Quick / QML UI
│   ├── RoundedCover.qml
│   ├── VecIcon.qml
│   └── noise.png
├── tests/
│   └── test_player.py  # Unit tests for scanner, engine playback, QML load, TG import
├── requirements.txt
├── SpotOffline.bat
├── SpotOffline.vbs
├── .gitignore
└── LICENSE
```

## License

MIT — see [LICENSE](LICENSE).
