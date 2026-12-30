<div align="center">

# ⚡ مُنجِز — Mongez `v5.0`

**Multi-Device Engineering Productivity, Liquid-Glass Motion Studio, Windows 11 Desktop Cockpit, 6 Dark/Light Adaptive Android Widgets & Remote Phone Control**

[![Version](https://img.shields.io/badge/Release-v5.0.0-7C5CFF?style=flat-square)](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases/tag/v5.0.0)
[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white&style=flat-square)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Android-API%2026%E2%80%9336%20(One%20UI%207)-3DDC84?logo=android&logoColor=white&style=flat-square)](#download--install)
[![Windows 11](https://img.shields.io/badge/Windows%2011-x64-0078D6?logo=windows&logoColor=white&style=flat-square)](#download--install)
[![Security](https://img.shields.io/badge/LAN%20Sync-AES--256--GCM%20%2B%20PBKDF2%20%2B%20Anti--Replay-2CE5A7?style=flat-square)](#security--sync-architecture)
[![Storage](https://img.shields.io/badge/Storage-SQLite%20WAL%20v3-003B57?logo=sqlite&logoColor=white&style=flat-square)](#security--sync-architecture)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)

*Adaptive multi-device studio crafted for **Android Phones**, **Samsung Galaxy Tab**, and **Windows 11 Laptops** — featuring **Egyptian Arabic (RTL)** & **English (LTR)**, zero cloud lock-in, and real local SQLite persistence.*

</div>

---

## 🌟 What's New in `v5.0` (Full `v4.1` → `v5.0` Engineering Evolution)

### 🔐 Hardened LAN Security & Anti-Replay (`v4.1`)
- **PIN Brute-Force Lockout & Auto-Expiry:** Locks `/pair` for 5 minutes after **5 consecutive wrong PINs** (`HTTP 429`), and rotates every pairing PIN every **2 minutes** with a live countdown in the Devices screen.
- **256-Bit QR Key Exchange + PBKDF2-HMAC-SHA256:** QR pairing embeds a fresh ephemeral 256-bit random pairing key directly; manual PIN pairing stretches the secret with **PBKDF2-HMAC-SHA256 (100,000 iterations + 128-bit random salt)**. Plaintext fallback removed completely.
- **Anti-Replay Protection:** Server-side handshake nonce deduplication plus per-peer monotonic WebSocket sequence counters (`seq`) cryptographically bound to AES-256-GCM AAD (`mongez-ws-v3:<seq>`).

### ⏱️ Sleep-Proof Wall-Clock Timer & Offline Tombstone Sync (`v4.2`)
- **Zero Sleep Drift:** Persists `sessionEndEpochMs` in SQLite and reconciles via `WidgetsBindingObserver` on resume — sleeping Android (Doze) or Windows causes **0 seconds of drift**.
- **Tombstone + Last-Write-Wins (LWW) Merge:** SQLite schema `v3` records deletion tombstones so tasks, study notes, parking items, and exam plans deleted while offline **stay deleted** upon reconnect, while syncing Tasks, Study Notes (with S-Pen strokes), Focus Sessions, Parking Lot, and Exam Plans symmetrically.

### 🎓 Engineering Study Suite (`v4.4`) & On-Device Insights (`v5.0`)
- **Exam Countdown & Syllabus Planner:** Add exam dates & chapter counts → tracks progress steps, computes daily Pomodoro targets, and generates today's study task in 1 tap.
- **Recurring Tasks & `.ics` Calendar Import:** Auto-rolls completed recurring tasks (`Daily / Weekdays / Weekly`) and imports standard university `.ics` schedules directly into Time Blocks & Exam Plans.
- **Weekly Planned vs. Actual Hours Report:** Per-course `#tag` breakdown with smooth `AnimationController` progress bars.
- **100% On-Device Insights (Zero Cloud):**
  - Bayesian-smoothed **Peak Focus Window Recommender** identifying your highest-completion 2-hour block vs. baseline.
  - **Adaptive Pomodoro Estimator** calibrated per course `#tag` from historical actual vs. estimated ratios.
  - **Notification Urgency Sorter** surfacing VIP/urgent messages at the top of the Quarantine Box + gentle **Wellness Break Nudge** after 3h+ marathon blocks.
- **Exportable Redacted Diagnostic Logs (`v4.3`):** Local rotating diagnostic log exportable in 1 tap from Settings (all secrets automatically redacted).

### ✨ Liquid Glass Motion System, Windows 11 Desktop Studio & 6 Adaptive Widgets (`v5.0`)
- **Unified Design Tokens (`design_tokens.dart`) & Real `AnimationController` Motion:**
  - Continuous 60/120 FPS Focus Ring sweep + `600ms` completion halo pulse, `250ms` Play↔Pause `AnimatedIcon` morph, `300ms` stroke check-mark draw on tasks, `200ms` RTL/LTR directional tab transitions, `450ms` spring Phone Vault Rising Dome, and `400ms` grow-from-zero chart bars.
  - Full WCAG Dark & Light contrast tokens, `Semantics` labels, and global **Reduce Motion** toggle (respecting OS & in-app preferences).
- **Windows 11 Desktop Studio Redesign:** Frosted translucent glass sidebar with conversational greeting + a persistent **Bottom Studio Media & Focus Control Bar** (live progress line, Play/Pause morph, Rain/Brown audio & volume mixer, Next Exam countdown pill, Spotify Play/Pause, and Quick Phone DND — accessible from every tab!).
- **6 Dark & Light Adaptive Android Home Screen Widgets (`values/` + `values-night/`):**
  1. **Aura Focus Pill (`4×1`)** — Live countdown, Canvas progress ring & interactive Play/Pause Orb.
  2. **Aura 1+2 Bento Tasks (`4×2`)** — Daily Score gauge + top tasks + 1-tap `✓` Complete Top Task.
  3. **Wabi Liquid-Glass Droplet Orb (`2×2`)** — Circular glass timer orb with tap-to-toggle Focus.
  4. **Squircle Streak & VIP Shield (`4×2`)** — Streak badge, 7-day activity dots, locked apps count & latest VIP WhatsApp preview.
  5. **Exam Countdown & Syllabus Steps (`4×2`)** *(New!)* — Next exam title, days-remaining badge, and custom step progress bar.
  6. **Focus + Rain/DND Quick Control Bar (`4×1`)** *(New!)* — Compact frosted dock with Play/Pause, Rain Audio, and DND toggles.
- **Samsung Floating Live Drop**, **Contacts Picker + Recent WhatsApp VIP Chats**, **3 Visual Styles**, **3 Clock Faces**, **Flow State Overtime**, and **Boot-Persistent Exact Alarms**.

---

## 🏗️ Security & Sync Architecture

```mermaid
flowchart LR
    Phone["Android Phone\n(6 Dark/Light Widgets + Live Drop\n+ App Locker + VIP WhatsApp + Exact Alarms)"]
    Tab["Samsung Galaxy Tab\n(Glass Side Rail + Samsung Notes Share\n+ Live S-Pen Canvas + Desk Mode)"]
    Laptop["Windows 11 x64 Laptop\n(Desktop Studio Bar + Ctrl+K + Mini HUD\n+ Exam Planner + Remote Phone Shield)"]

    Phone <-->|"AES-256-GCM + AAD Seq Anti-Replay\n256-bit QR Key / PBKDF2-100k + Lockout"| Laptop
    Tab <-->|"Tombstone LWW Offline Merge\nTasks · Notes · Exams · Sessions"| Laptop
    Phone <-->|"Wall-Clock Synced Timer\n& VIP WhatsApp"| Tab
```

---

## 🚀 Download & Install

### Android Phone & Samsung Galaxy Tab
1. Download **`Mongez-Android-v5.0.0.apk`** from the [Releases page](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases/tag/v5.0.0).
2. Install or update in-place over `v4.0.0` (signed with the same release keystore — all SQLite data upgrades seamlessly from v2 → v3!).
3. Long-press your home screen → **Widgets → مُنجِز** to add any of the **6 Dark/Light adaptive widgets**.

### Windows 11 (64-bit) Desktop App
1. Download **`Mongez-Windows-x64.zip`** from the [Releases page](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases/tag/v5.0.0) (built automatically via GitHub Actions).
2. Extract and run **`mongez.exe`** — allow Windows Firewall on **Private networks** for instant LAN Wi-Fi sync.

### Build & Verify From Source
```powershell
cd mongez_app
flutter analyze --no-fatal-infos
flutter test -r expanded
flutter build apk --release
```

---

## 📄 License
Distributed under the **MIT License**. See [LICENSE](LICENSE) for details.
