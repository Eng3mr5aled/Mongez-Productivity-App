<div align="center">

# ⚡ مُنجِز — Mongez `v4.0`

**Multi-Device Engineering Productivity, Aura Liquid Glass Focus Studio, Floating Samsung Live Drop, Shaped Android Widgets & Encrypted LAN Phone Control**

[![Version](https://img.shields.io/badge/Release-v4.0.0-7C5CFF?style=flat-square)](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases/tag/v4.0.0)
[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white&style=flat-square)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Android-API%2026%E2%80%9336%20(One%20UI%207)-3DDC84?logo=android&logoColor=white&style=flat-square)](#build--install)
[![Windows 11](https://img.shields.io/badge/Windows%2011-x64-0078D6?logo=windows&logoColor=white&style=flat-square)](#build--install)
[![Encryption](https://img.shields.io/badge/LAN%20Sync-AES--256--GCM-4FC3F7?style=flat-square)](#architecture--security)
[![SQLite](https://img.shields.io/badge/Storage-ACID%20SQLite%20WAL-003B57?logo=sqlite&logoColor=white&style=flat-square)](#architecture--security)
[![Languages](https://img.shields.io/badge/Languages-Egyptian%20Arabic%20RTL%20%7C%20English-E8824A?style=flat-square)](#features)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)

*Keep your phone away, silence distractions, float a liquid-glass Pomodoro timer over any Samsung app, read & reply to VIP WhatsApp chats inside Mongez, draw live with S-Pen on Samsung Tab, and sync everything with AES-256-GCM encryption over private Wi-Fi.*

</div>

---

## ✨ What's New in `v4.0.0`

### 💧 Samsung Screen "Liquid Live Drop" Floating Timer Capsule
- Drops smoothly onto your Samsung screen over **any app** (`WindowManager` + `SYSTEM_ALERT_WINDOW`) with spring physics whenever a Pomodoro starts.
- **3 Selectable Live Drop Shapes** in Settings:
  - **Liquid-Glass Droplet** — translucent frosted capsule with iridescent cyan/violet rim glow.
  - **Aura Obsidian Pill** — sleek dark capsule hugging the punch-hole camera cutout.
  - **Rising Iridescent Dome** — soft cyan-indigo dome peeking cleanly at the bottom edge.
- **Draggable & Interactive**: Tap to morph-expand into **Pause / Resume**, **+5m**, **Open Mongez**, and **Hide** controls right over any app.

### 📱 4 Shaped Interactive Android Home Screen Widgets
1. **Aura Focus Pill Capsule (`4×1`)**: Stadium-shaped glass pill with a Canvas-rendered gradient progress ring and a **working Play/Pause Orb button right on the Home Screen**.
2. **Aura Asymmetric 1+2 Bento Dashboard (`4×2`)**: Electric-violet Daily Score circular gauge tile + dark-glass priority task list with a **1-tap Complete Top Task** button.
3. **Liquid-Glass Focus Droplet (`2×2`)**: Circular translucent glass orb with prismatic rim and tap-to-toggle timer.
4. **Aura Streak & VIP Shield Squircle (`4×2`)**: Live 🔥 Streak counter, Today's Deep Work minutes, glowing **7-day activity dots**, locked app count, and latest **VIP WhatsApp** message preview.

### 🎨 Aura Liquid Glass UI + 3 Switchable Appearance Styles (Phone · Tab · Laptop)
- **3 Adaptive Device Layouts**:
  - **Android Phone**: Floating capsule bottom dock with an **Elevated Central Glowing Focus Orb**.
  - **Samsung Galaxy Tab**: Compact floating glass side rail with top live Focus Orb maximizing workspace & S-Pen canvas.
  - **Windows 11 Laptop**: Full Command Cockpit Sidebar, `Ctrl+K` Command Palette, and Always-on-Top Mini HUD.
- **3 Switchable Appearance Styles** (Dark & Light modes + 6 custom Accent Colors + Corner Roundness + Text Size slider + Ambient Backdrop toggle):
  1. **Aura Liquid Glass** (*Obsidian Violet Dark* & *Wabi Warm Blush-Alabaster Light*)
  2. **Warm Zen Studio** (*Espresso Terracotta Dark* & *Warm Parchment Light*)
  3. **Tactile Kinetic** (*Hardware Dot-Matrix & Bold Mechanical Dial*)
- **3 Interactive Focus Clock Faces** (1-tap switchable right on the Focus screen):
  - **Aura 1+2 Bento Hero** (tall gradient timer card with live pulse wave + Arc Progress Gauge + Shield CTA)
  - **Liquid Aura Glow Ring** (tap-to-play/pause tactile spring ring)
  - **3D Mechanical Flip Clock** (animated split-flap tiles for desk & tablet setups)
- **Rising Iridescent Convex Dome** inside the Deep Focus Phone Vault.

### 💬 VIP WhatsApp Chats Inside Mongez + 1-Tap Native Contact & Chat Pickers
- **1-Tap Phone Contacts Picker**: Opens Android's native Contacts picker (zero runtime contacts permission required!) to add VIP people with exact notification spelling.
- **Auto-Discovered Recent WhatsApp Chats & Groups**: Automatically lists incoming WhatsApp groups & individual chats so you pick groups like `CSE Fall 2026` in 1 tap without typing.
- **Read & Direct Reply Inside Mongez**: Reply via Android `RemoteInput` without opening WhatsApp — and sync VIP messages to your Windows 11 Laptop / Samsung Tab over encrypted LAN!

### 🌊 Creative Engineering Productivity & Samsung Android 14/15 Reliability
- **Flow State Overtime Mode (`وضع الانغماس`)**: Keep deep coding flow unbroken after `00:00` — softly chimes and counts up bonus Focus Overtime (`+04:15`) logged to SQLite until you choose *"Finish & Take Break"*.
- **Peak Deep-Work Hours Analytics**: Real SQLite bar-chart analysis grouping your focus history into Morning, Afternoon, Evening, and Night windows alongside the 12-week heatmap.
- **Social Media App Locker**: Opening any locked social app during Deep Focus immediately redirects straight back to **Mongez Deep Focus Vault**.
- **Android 15 (`specialUse`) Live Chronometer**: Native OS ticking countdown in Samsung's upper notification bar with Pause/Resume/Stop actions and zero 6-hour `dataSync` timeout.
- **Boot-Persistent Exact Alarms & Samsung Battery Helper**: `MongezBootReceiver` automatically restores daily `AlarmManager` study alarms after device reboot, with 1-tap buttons for **Alarms & Reminders** and **Unrestricted Battery (Never Sleep)**.
- **Offline Rain / Brown Noise / Deep Drone + Spotify Integration** & **Samsung Notes Share + Live S-Pen Canvas**.

---

## 🏗️ Architecture & Security

```mermaid
flowchart LR
    Phone["Android Phone\n(Liquid Live Drop + 4 Shaped Widgets\n+ App Locker + NotificationListener\n+ specialUse Chronometer + Boot Alarms)"]
    Tab["Samsung Galaxy Tab\n(Glass Side Rail + Desk Mode\n+ Samsung Notes Share + Live S-Pen Canvas)"]
    Laptop["Windows 11 x64 Laptop\n(Command Cockpit + Ctrl+K + Mini HUD\n+ Remote Phone Shield & VIP WhatsApp)"]

    Phone <-->|"Private LAN Wi-Fi\nUDP Auto-Discovery + PIN Sealed Pair\nNIST AES-256-GCM Encrypted WebSocket"| Laptop
    Tab <-->|"AES-256-GCM Encrypted\nLive S-Pen Strokes & Focus Sync"| Laptop
    Phone <-->|"Encrypted Focus State\n& VIP WhatsApp Sync"| Tab
```

- **NIST SP 800-38D AES-256-GCM End-to-End Encryption**: Every LAN WebSocket message and pairing secret exchange is encrypted & integrity-authenticated with random 96-bit IVs and replay-protected handshake timestamps — safe on shared university/campus Wi-Fi.
- **Real ACID SQLite Persistence (WAL mode)** (`mongez_data.db`, schema v2) with **1-Click Full JSON Backup & Restore**.
- **Real Android Release Signing**: Signed with a dedicated RSA-2048 release keystore (`mongez-release.jks`, kept local & gitignored) for seamless in-place APK upgrades.

---

## 📂 Repository Layout

```text
.
├── mongez_app/                  # Unified Flutter + Native Kotlin Android app
│   ├── android/                 # Kotlin services (Liquid Live Drop, 4 Shaped Widgets, App Locker,
│   │                            # NotificationListener + WA Contact/Group Picker, specialUse Chronometer, Boot Alarms)
│   ├── lib/
│   │   ├── core/                # Theme tokens (3 styles), Bilingual l10n, NIST AES-256-GCM, Procedural WAV audio
│   │   ├── data/                # Models & ACID SQLite v2 persistence (Android + Windows FFI)
│   │   ├── services/            # Android Method/EventChannel bridge, Encrypted LAN Sync, Audio & Media control
│   │   ├── state/               # Zero-lag AppController (ValueNotifier tick/appearance isolation + Flow Overtime)
│   │   └── ui/                  # 3-tier Adaptive Shell (Phone/Tab/Laptop), Aura Bento, Flip Clock, Liquid Dome, Screens
│   └── test/                    # Unit (NIST AES-GCM, SQLite, WAV, Encrypted Sync) & 3-Device Responsive Widget tests
├── build_android_apk.ps1        # One-command Release APK builder
├── setup_windows_build.ps1      # One-time Windows 11 C++ Build Tools & Developer Mode helper
├── build_windows_app.ps1        # One-command Windows 11 x64 release bundler
└── LICENSE                      # MIT License
```

---

## 🚀 Download, Build & Install

### Direct Android Install (Phone & Samsung Galaxy Tab)
Download the latest signed APK directly from **[GitHub Releases (`v4.0.0`)](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases/latest)** and install it on your Android Phone or Samsung Tab.

> **Upgrading from `v3.0.0` (debug-signed)?** Export a JSON backup in Settings first, uninstall `v3.0.0`, install `v4.0.0`, and restore your JSON backup. All future updates (`v4.x+`) will install seamlessly in place!

### Build From Source
```powershell
# 1. Verify analysis & full unit + multi-device widget test suite (7/7 tests)
cd mongez_app
flutter analyze --no-fatal-infos
flutter test -r expanded

# 2. Build Android Release APK
flutter build apk --release
# Output: mongez_app/build/app/outputs/flutter-apk/app-release.apk
```

### Build Windows 11 (64-bit) Desktop App
```powershell
# First-time setup (Run once in Administrator PowerShell):
.\setup_windows_build.ps1

# Build standalone Windows 11 release bundle:
.\build_windows_app.ps1
# Output: releases/Mongez-Windows-x64/mongez.exe
```

---

## 📄 License
Distributed under the **MIT License**. See [LICENSE](LICENSE) for details.
