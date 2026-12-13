# SpotOffline

**[English](README.md) | فارسی**

موزیک‌پلیر آفلاین دسکتاپ برای ویندوز با رابط کاربری بنفش-مشکی (Python + PySide6 / Qt Quick QML) و پشتیبانی کامل و بومی از تایم‌لاین **SMTC ویندوز** (`SystemMediaTransportControls`).

این برنامه به‌گونه‌ای طراحی شده است که ابزارهای داینامیک آیلند ویندوز (مانند **WinIsland**) و مادهای لیریکس (از جمله ماد لیریکس ماینکرفت) همیشه زمان دقیق پخش (`Position`، `EndTime`، `StartTime`، `MinSeekTime`، `MaxSeekTime`)، کاور آهنگ و کنترل دوطرفه پخش/توقف/جستجو را دریافت کنند — حتی زمانی که پنجره در System Tray مینیمایز شده است.

## ویژگی‌ها

- **تایم‌لاین دقیق SMTC ویندوز**: اجرا روی موتور `Windows.Media.Playback.MediaPlayer` با گزارش لحظه‌ای ثانیه پخش، مدت واقعی آهنگ، کاور آلبوم و کنترل کامل پخش و Seek از طریق ویندوز.
- **پخش مطمئن مسیرهای یونیکد**: بازکردن فایل‌ها از طریق `Windows.Storage.StorageFile` (همراه با Fallback به URI) تا آهنگ‌هایی با حروف فارسی، سیریلیک یا کاراکترهای خاص بدون خطا پخش شوند.
- **رابط کاربری بنفش-مشکی (Qt Quick / QML)**:
  - **Home**: خوش‌آمدگویی بر اساس ساعت، نمایش تعداد کل آهنگ‌های کتابخانه، پس‌زمینه کاور بلرشده تمام‌صفحه همراه با بافت نویز، بخش‌های **Recently Played** (یا **Recently Added** در حالت خالی)، **Most Played**، **Your Playlists** و **Quick Picks**.
  - **Search / Library / Playlists**: تغییر نرم صفحات، نوار جستجوی انیمیشنی (`Ctrl+F`)، شمارنده نتایج، مرتب‌سازی (`Recently Added`، `Title`، `Artist`، `Duration`)، **Liked Songs** و پلی‌لیست‌های شخصی بدون پرش اسکرول هنگام پخش.
  - **Now Playing زنده و نمای تمام‌صفحه**: کاور بزرگ، پالت رنگی برگرفته از کاور، صف پخش (**Up Next**) و لیریکس هم‌زمان با کلیک روی هر خط (پشتیبانی از فایل `.lrc` و تگ‌های داخلی).
  - **Settings**: مدیریت پوشه‌های موسیقی، اسکن مجدد کتابخانه، تنظیم مینیمایز به System Tray و ایمپورت از تلگرام.
- **ایمپورت خروجی تلگرام (`ChatExport`)**: خواندن پوشه‌های خروجی تلگرام (`result.json` یا `messages.html`)، متصل‌کردن عکس کاور جداگانه به فایل صوتی، اصلاح پسوندها و ساخت پلی‌لیست **Telegram Playlist** دقیقاً به ترتیب پیام‌های چت.
- **کشیدن و رهاکردن (Drag & Drop)**: پشتیبانی از رهاکردن فایل‌های صوتی، پوشه آهنگ‌ها یا پوشه خروجی تلگرام روی پنجره (`.mp3`، `.flac`، `.m4a`، `.aac`، `.ogg`، `.opus`، `.wav`، `.wma`، `.mp4`).

## دانلود نسخه آماده (EXE)

می‌توانید فایل اجرایی آماده `SpotOffline.exe` را مستقیماً از بخش [**Releases**](../../releases) دانلود و بدون نیاز به نصب پایتون اجرا کنید.

## نصب و اجرا از سورس

### پیش‌نیازها
- ویندوز ۱۰ یا ۱۱
- پایتون ۳.۱۱ یا بالاتر

```powershell
git clone https://github.com/ShayanTxT/SpotOffline.git
cd SpotOffline
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python main.py
```

همچنین می‌توانید برنامه را بدون بازماندن پنجره ترمینال با `SpotOffline.vbs` یا `SpotOffline.bat` اجرا کنید.

## ساخت فایل EXE

```powershell
.\build_exe.ps1
```

خروجی نهایی در مسیر `dist\SpotOffline.exe` ساخته می‌شود.

## میانبرهای کیبورد

- `Space` — پخش / توقف
- `Ctrl+F` — رفتن به سرچ و فوکوس روی کادر جستجو
- `Left` / `Right` — جلو یا عقب بردن ۵ ثانیه‌ای
- `Ctrl+Left` / `Ctrl+Right` — آهنگ قبلی / بعدی
- `Esc` — بستن نمای تمام‌صفحه، پنجره مودال یا منوی مرتب‌سازی

## اجرای تست‌ها

```powershell
python -m unittest discover -s tests -v
```

## لایسنس

منتشرشده تحت لایسنس MIT — فایل [LICENSE](LICENSE) را ببینید.
