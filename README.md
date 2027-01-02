<div align="center">

# ⚡ مُنجِز — Mongez `v6.0`

**Multi-Device Engineering Productivity, Editorial Kinetic Glass UI (Anton Headers), Samsung One UI Wavy Live Drop, 6 Live Bilingual Android Widgets & Hardened At-Rest Encrypted Sync**

[![Version](https://img.shields.io/badge/Release-v6.0.0-8B4DFF?style=flat-square)](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases)
[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white&style=flat-square)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Android-API%2026%E2%80%9336%20(One%20UI%207)-3DDC84?logo=android&logoColor=white&style=flat-square)](#download--install)
[![Windows 11](https://img.shields.io/badge/Windows%2011-x64-0078D6?logo=windows&logoColor=white&style=flat-square)](#download--install)
[![Security](https://img.shields.io/badge/Crypto-Vetted%20AES--256--GCM%20%2B%20Keystore%20DEK-2CE5A7?style=flat-square)](#threat-model--key-rotation)
[![Storage](https://img.shields.io/badge/Storage-SQLite%20WAL%20v4%20(Encrypted)-003B57?style=flat-square)](#threat-model--key-rotation)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)

*Adaptive multi-device studio crafted for **Android Phones**, **Samsung Galaxy Tab**, and **Windows 11 Laptops** — featuring **Egyptian Arabic (RTL)** & **English (LTR)**, zero cloud lock-in, and real local SQLite persistence.*

</div>

---

## 🌟 What's New in `v6.0`

### 🛸 Samsung One UI Wavy Media-Style Live Drop (`mediaCard`)
- Redesigned floating overlay (`MongezLiveDropOverlayService`) inspired by Samsung One UI's translucent media card: dark frosted charcoal glass, battery-safe (~24fps, auto-paused on screen-off/Battery Saver/paused) custom **`WavyProgressView`** glowing sinusoidal progress wave, elapsed/remaining timestamps, and zero-split-brain bottom transport (`↺ Reset`, `-5m`, `⏸/▶`, `+5m`, `✕`).

### 📱 6 Live-Ticking Bilingual (EN/AR) Dark & Light Android Widgets
- **Real 1-Second Live Countdown:** Native Android `<Chronometer android:countDown="true" />` synced to `SystemClock.elapsedRealtime()` ticks live on your home screen when running, switches cleanly to static text when paused/overtime, and schedules an exact `AlarmManager` refresh at `00:00` so it never ticks negative.
- **Instant English ↔ Arabic Localization:** Switching language inside Mongez updates every label across all 6 widgets immediately.
- **Auto Dark & Light Glass Themes** (`values/` + `values-night/`) across: Focus Pill, Bento Tasks, Liquid Droplet Orb, Streak & VIP Shield, Exam Countdown Card, and Quick Control Dock.

### 🛡️ Dedicated VIP Hub & WhatsApp Group Upper-Notification Pass-Through
- **⭐ VIP Hub Tab:** Every app marked VIP appears immediately in its own VIP Apps list for 1-tap management.
- **2-Mode WhatsApp VIP (Chats & Groups):** Choose per person or group between **`🔔 Upper Shade`** (lets that specific group/chat appear natively in Samsung's upper notification shade even while WhatsApp is muted!) and **`💬 In-App Only`** (hides upper banner, reads & replies calmly inside Mongez).

### 🔔 Race-Free Alarm-After-Break Reliability
- Process-level singleton **`MongezAlarmPlayer`** (decoupled from `MainActivity` lifecycle) + direct **`Stop Alarm`** button on the Android notification + `elapsedRealtime` 20s auto-stop watchdog + monotonic generation token in `FocusSoundService` + default **Gentle Chime after Break** so alarms never get stuck ringing.

### 🎨 Anton Editorial Typography, 3 Themes & Kinetic Animations
- Bundled **`Anton-Regular.ttf`** condensed display headers for English + bold Arabic display pairing.
- **3 Enhanced WCAG-Verified Themes (Dark & Light):** **Obsidian Violet**, **Espresso Copper**, and **Cobalt Ice + Lime**.
- **Pixel-Sculpted Sun↔Moon Theme Toggle** with amber rim glow & dot-matrix pixel morph + **Full-Bleed Emerald Completion Burst** (all honoring `Reduce Motion`).

---

## 🔐 Threat Model & Key Rotation

| Threat | Defense in Mongez `v6.0` |
|---|---|
| **Passive / Active LAN Sniffing** | All WebSocket sync frames use vetted `package:cryptography` **AES-256-GCM** with per-peer monotonic sequence counters (`seq`) bound into GCM AAD (`mongez-ws-v3:<seq>`), plus sequential per-peer async queues. |
| **PIN Brute-Force & DoS on Shared Wi-Fi** | Per-IP rate-limiting (**5 bad PINs → 5m `HTTP 429` lockout**, bounded IP table) + global PIN rotation/lockout + **2-minute PIN expiry** + incremental **16 KB `/pair` body cap** (`HTTP 413`). |
| **Offline Dictionary Attack on Pairing** | QR pairing uses an ephemeral **256-bit random key**; manual PIN entry uses vetted **PBKDF2-HMAC-SHA256 (100,000 iterations + 128-bit salt)**. |
| **MITM / Spoofed UDP Discovery** | Every paired device displays an **8-char TOFU fingerprint (`SHA-256(sharedSecret)`)** for visual verification; unsigned UDP beacons **never** mutate a paired device's IP/port without per-peer HMAC. |
| **Local SQLite Secret Exposure** | SQLite schema `v4` encrypts `devices.shared_secret` and `whatsapp_messages.body` at rest (`enc:v1:...`) with an Android Keystore-wrapped 256-bit DEK (`android:allowBackup="false"`), WAL-checkpointed pre-migration backup cleanup, `PRAGMA busy_timeout = 5000`, and `PRAGMA integrity_check`. |

### Key Rotation / Re-Pair Flow
1. Open **Devices & Sync (`الأجهزة والربط`)** on either device and tap the unlink icon beside the paired device.
2. Tap **Refresh PIN** to generate a fresh 6-digit PIN + ephemeral 256-bit QR key.
3. Pair again and confirm the **8-char TOFU ID** matches on both screens.

---

## 🚀 Download & Install

### Android Phone & Samsung Galaxy Tab
1. Download **`Mongez-Android-v6.0.0.apk`** from the [Releases page](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases).
2. Install or update in-place over `v5.0.0` (same release keystore — SQLite `v3 → v4` migrates and encrypts sensitive columns automatically!).

### Windows 11 (64-bit) Desktop App
1. Download **`Mongez-Windows-x64.zip`** from the [Releases page](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases), extract, and launch **`mongez.exe`**.

### Build & Verify From Source
See [CONSTRAINTS.md](CONSTRAINTS.md) for the enforced quality gates:
```powershell
cd mongez_app
flutter analyze --no-fatal-infos
flutter test -r expanded
flutter build apk --release
```

---

## 📄 License
Distributed under the **MIT License**. See [LICENSE](LICENSE) for details.
