<div align="center">

# ⚡ مُنجِز — Mongez

**Multi-Device Engineering Productivity, Deep Focus, Social Media App Locker & Remote Android Phone Control**

[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Android-API%2026%E2%80%9336-3DDC84?logo=android&logoColor=white)](#build--install)
[![Windows 11](https://img.shields.io/badge/Windows%2011-x64-0078D6?logo=windows&logoColor=white)](#build--install)
[![SQLite](https://img.shields.io/badge/Storage-Real%20SQLite%20WAL-003B57?logo=sqlite&logoColor=white)](#architecture)
[![Languages](https://img.shields.io/badge/Languages-Egyptian%20Arabic%20RTL%20%7C%20English-E8824A)](#features)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

*Keep your phone away, silence distractions, read VIP WhatsApp messages without opening WhatsApp, draw live on your Samsung Tab, and sync everything privately over local Wi-Fi.*

</div>

---

## ✨ Key Features

### 🔒 Real Android Phone Control & Social Media App Locker
- **Instant Social Media Redirect**: Opening any locked social app (Instagram, TikTok, Facebook, X, YouTube, etc.) during Deep Focus immediately redirects straight back to **Mongez's Deep Focus Vault** (`UsageStatsManager` + `SYSTEM_ALERT_WINDOW`).
- **Per-App Notification Quarantine (`صندوق الانتظار`)**: Native Android `NotificationListenerService` silences and quarantines noisy apps cleanly while letting VIP contacts/keywords (e.g., `ماما`, `بابا`, `OTP`) bypass automatically.
- **Remote Control from Windows 11 & Samsung Tab**: Toggle phone Do-Not-Disturb (DND), mute/unmute apps, and inspect quarantined alerts directly from your laptop.

### 💬 VIP WhatsApp Chats Inside Mongez (No Distractions)
- Add specific important WhatsApp contacts or groups (`واتساب VIP`) so their messages stream cleanly inside Mongez without ever opening WhatsApp.
- **Direct Inline Reply**: Reply directly from Mongez using Android's `RemoteInput` notification actions — and sync VIP threads to your **Windows 11 Laptop / Samsung Tab** over private LAN!

### ⏱️ Engineering Pomodoro, Live Samsung Status-Bar Timer & Alarms
- **Interactive Tactile Focus Dial & Live Mini-Timer Pill**: Tap the Focus dial directly to Play/Pause with haptic spring feedback, monitor live daily metrics from the top efficiency HUD strip, and control a running session from ANY tab via the live top-bar timer pill.
- **Android 15 (`specialUse`) Live Chronometer**: Real ticking countdown (`setUsesChronometer` + `setChronometerCountDown`) + progress bar + interactive **Pause / Resume / Stop** buttons directly in Samsung One UI's status bar with zero 6-hour `dataSync` timeout.
- **Boot-Persistent Exact Study Alarms**: Offline synthesized alarm tones (`Zen Bell`, `Classic Alarm`, `Digital Pulse`, plus `Phone System Alarm` that breaks silent mode) AND Android `AlarmManager` exact daily alarms restored automatically after reboot via `MongezBootReceiver`, plus 1-tap Exact Alarm & Samsung Unrestricted Battery checks.
- **Auto-Cycle + Rain Soundscapes + Spotify**: Automatic Focus ↔ Break transitions, 100% offline procedural **Rain / Brown Noise / Deep Drone** audio, and **Spotify Study Playlists** with auto-launch & OS media play/pause.

### 📱 Android Home Screen Widgets
- **Pomodoro Widget (`MongezPomodoroWidgetProvider`)**: Live countdown readout, active phase pill, current task, and 1-tap jump into Focus.
- **Today's Tasks Widget (`MongezTasksWidgetProvider`)**: Live progress counter (`done / total`) and top priority tasks pinned right on your Android / Samsung Tab home screen.

### ✍️ Samsung Notes Bridge & Live S-Pen Canvas
- **Share from Samsung Notes → مُنجِز**: Share PDFs, images, or text from Samsung Notes on your Galaxy Tab and watch them sync automatically to your Windows 11 laptop.
- **Auto-Watch Export Folder**: Automatically imports new exports from your Samsung Notes folder.
- **Live S-Pen Canvas (`سبورة S-Pen الحية`)**: Draw equations or diagrams with S-Pen on your tablet and see strokes stream live onto Windows 11.

### 🎨 Full Appearance Studio + Bilingual RTL/LTR
- **3 Flagship Visual Styles**: *Warm Zen Studio* (default), *Obsidian Precision* (OLED), and *Hardware Tactile* (Nothing OS dot-matrix & mechanical dial).
- **Deep Customization**: 6 Accent Color overrides, Corner Roundness (`Sharp` / `Balanced` / `Soft`), UI Text Size Slider (`90%–115%`), Ambient Backdrop toggle, Dark & Light modes, and native **Egyptian Arabic (العامية المصرية · RTL)** & **English (LTR)**.

### 🗄️ Real Persistence & Zero-Cloud Private LAN Sync
- **Real ACID SQLite Database (WAL mode)** (`mongez_data.db`) storing all tasks, subtasks, habits, focus sessions, analytics heatmaps, study notes, canvas strokes, alarms, and VIP WhatsApp threads — plus **1-click Full JSON Export & Restore**.
- **Private End-to-End Encrypted Wi-Fi Mesh**: UDP peer auto-discovery + QR Code / 6-digit PIN encrypted key exchange + **NIST SP 800-38D AES-256-GCM encrypted** WebSockets with replay-protected HMAC handshakes. Safe on university & shared Wi-Fi — zero cloud servers, zero accounts, zero subscriptions!

---

## 🏗️ Architecture

```mermaid
flowchart LR
    Phone["Android Phone\n(NotificationListener + App Locker\n+ Chronometer + Home Widgets)"]
    Tab["Samsung Galaxy Tab\n(Desk Mode + Samsung Notes Share\n+ Live S-Pen Canvas)"]
    Laptop["Windows 11 x64 Laptop\n(Command Palette Ctrl+K + Mini HUD\n+ Remote Phone Shield)"]

    Phone <-->|"Private LAN Wi-Fi\nUDP Discovery + PIN Pair\nHMAC-SHA256 WebSocket"| Laptop
    Tab <-->|"Live S-Pen Strokes\n& Timer/Task Sync"| Laptop
    Phone <-->|"Synced Focus State\n& VIP WhatsApp"| Tab
```

---

## 📂 Repository Layout

```text
.
├── mongez_app/                  # Unified Flutter + Native Kotlin Android app
│   ├── android/                 # Kotlin services (App Locker, NotificationListener, Chronometer, Widgets, AlarmManager)
│   ├── lib/
│   │   ├── core/                # Theme tokens, Appearance Studio, Bilingual l10n, Procedural WAV generator
│   │   ├── data/                # Models & ACID SQLite v2 persistence (Android + Windows FFI)
│   │   ├── services/            # Android Method/EventChannel bridge, LAN Sync, Audio & Media control
│   │   ├── state/               # Zero-lag AppController (ValueNotifier tick/appearance isolation)
│   │   └── ui/                  # Adaptive Shell, Focus Studio, Tasks, Samsung Notes, Shield & WA VIP, Devices, Settings
│   └── test/                    # Unit & Responsive Widget tests (Phone RTL/LTR, Samsung Tab, Desktop)
├── build_android_apk.ps1        # One-command Release APK builder
├── setup_windows_build.ps1      # One-time Windows 11 C++ Build Tools & Developer Mode helper
├── build_windows_app.ps1        # One-command Windows 11 x64 release bundler
└── LICENSE                      # MIT License
```

---

## 🚀 Build & Install

### Prerequisites
- Flutter SDK (`>= 3.24`) & Dart SDK (`>= 3.5`)
- For Android: JDK 17 + Android SDK (API 36)
- For Windows 11 x64: Visual Studio 2022 Build Tools (*Desktop development with C++*) + Windows Developer Mode enabled

### 1. Run Tests & Static Analysis
```powershell
cd mongez_app
flutter analyze --no-fatal-infos
flutter test -r expanded
```

### 2. Build Android Release APK (Phone + Samsung Tab)
```powershell
cd mongez_app
flutter build apk --release
# Output: mongez_app/build/app/outputs/flutter-apk/app-release.apk
```
Or run `./build_android_apk.ps1` from the repository root (copies output to `releases/Mongez-Android.apk`).

> **Android Permissions Setup (inside the `Phone Shield` tab):**
> 1. **Notification Access** — enables per-app muting, Quarantine Box, and VIP WhatsApp reading/reply.
> 2. **Do Not Disturb Policy** — enables automatic & remote DND toggling.
> 3. **Usage Access** + **Appear on Top** — enables instant Social Media App Lock redirect straight to Mongez Deep Focus.
> 4. **Home Screen Widgets** — long-press your home screen → *Widgets* → **مُنجِز (Mongez)** to add the Pomodoro & Tasks widgets.

### 3. Build Windows 11 (64-bit) Desktop App
```powershell
# First-time setup (Run in Administrator PowerShell):
.\setup_windows_build.ps1

# Build standalone Windows 11 release bundle:
.\build_windows_app.ps1
# Output: releases/Mongez-Windows-x64/mongez.exe
```

### Sharing Releases on GitHub
Large compiled binaries (`*.apk`, `Mongez-Windows-x64.zip`) are excluded from git history via `.gitignore`. Upload `releases/Mongez-Android.apk` as an asset under **GitHub Releases** so friends can download and install it directly!

---

## 📄 License
Distributed under the **MIT License**. See [LICENSE](LICENSE) for details.
