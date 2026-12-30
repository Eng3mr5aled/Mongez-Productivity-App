<div align="center">

# ⚡ مُنجِز — Mongez `v4.0`

**Multi-Device Engineering Productivity, Aura Liquid Glass Focus Studio, Floating Samsung Live Drop, Shaped Android Widgets & Remote Phone Control**

[![Version](https://img.shields.io/badge/Release-v4.0.0-7C5CFF?style=flat-square)](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases/tag/v4.0.0)
[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white&style=flat-square)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Android-API%2026%E2%80%9336%20(One%20UI%207)-3DDC84?logo=android&logoColor=white&style=flat-square)](#build--install)
[![Windows 11](https://img.shields.io/badge/Windows%2011-x64-0078D6?logo=windows&logoColor=white&style=flat-square)](#build--install)
[![Encryption](https://img.shields.io/badge/LAN%20Sync-AES--256--GCM-2CE5A7?style=flat-square)](#architecture)
[![Storage](https://img.shields.io/badge/Storage-SQLite%20WAL%20v2-003B57?logo=sqlite&logoColor=white&style=flat-square)](#architecture)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)

*Adaptive UI crafted for **Android Phones**, **Samsung Galaxy Tab**, and **Windows 11 Laptops** — featuring **Egyptian Arabic (RTL)** & **English (LTR)**, zero cloud lock-in, and real local persistence.*

</div>

---

## 🌟 What's New in `v4.0`

### 🛸 Samsung Screen Floating "Live Drop" Capsule
- Native Android `WindowManager` overlay (`MongezLiveDropOverlayService`) that smoothly springs onto your screen over **any app** while a Pomodoro session is active.
- **3 Selectable Drop Shapes** (Settings → Live Drop):
  - **Rising Iridescent Bottom Dome** *(Default)* — luminous cyan-to-indigo translucent dome rising smoothly from the bottom edge.
  - **Refractive Liquid-Glass Droplet** — frosted glass pill with prismatic rim glow around the top camera cutout.
  - **Aura Obsidian Pill** — deep obsidian dynamic island capsule with glowing violet highlight.
- **Interactive Controls**: Drag anywhere on screen or tap to morph-expand into **Pause / Resume**, **+5m**, **Open Vault**, and **Hide**.

### 📱 4 Shaped Interactive Android Home Screen Widgets
All 4 widgets render crisp anti-aliased **Canvas progress rings & weekly glow dots** and support **direct Home Screen actions** without even opening the app:
1. **Aura Focus Pill (`4×1` / `4×2`)** — Stadium pill capsule with live countdown, circular progress ring, and interactive **▶ / ⏸ Play-Pause Orb**.
2. **Aura 1+2 Bento Tasks (`4×2`)** — Asymmetric Bento split: electric-violet circular Daily Score gauge on the left + priority tasks & **1-tap `✓` Complete Top Task** button on the right.
3. **Liquid-Glass Droplet Orb (`2×2`)** — Circular translucent glass focus orb with prismatic ring; tap directly to toggle Focus.
4. **Squircle Streak & VIP Shield (`4×2`)** — Displays 🔥 Streak days, today's deep-work minutes, 7 glowing weekly activity dots, locked apps counter, and latest VIP WhatsApp preview.

### ✨ Aura Liquid Glass × Adaptive 3-Device UI + 3 Appearance Styles
- **3 Device-Specific Adaptive Layouts**:
  - **Android Phone:** Floating capsule bottom dock with an **Elevated Central Glowing Focus Orb** + live top-bar mini-timer pill when browsing other tabs.
  - **Samsung Galaxy Tab:** Compact floating glass side rail with a live focus orb header maximizing workspace for S-Pen Notes & Bento cockpits.
  - **Windows 11 Laptop:** Full engineering command sidebar, `Ctrl+K` Command Palette, and Always-on-Top compact Mini HUD.
- **3 Switchable Appearance Styles** *(Dark & Light Modes)*:
  1. **Aura Liquid Glass** *(Default)* — Obsidian violet dark & warm blush-alabaster light with asymmetric **1+2 Bento** hero, glowing wave curve, and **Rising Iridescent Dome** Phone Vault.
  2. **Warm Zen Studio** — Warm espresso & parchment palette with terracotta/sage highlights.
  3. **Tactile Kinetic** — Hardware matte aesthetic with vivid coral/lime accents, dot-matrix canvas, and 48-tick mechanical dial.
- **3 Live Switchable Clock Faces** right on the Focus screen: **Aura 1+2 Bento**, **Liquid Glow Ring**, and **3D Mechanical Flip Clock**.
- Plus **6 Accent Color overrides**, **Corner Roundness**, **UI Text Size slider (`90%–115%`)**, and **Ambient Backdrop toggle**.

### 💬 VIP WhatsApp Chats + 1-Tap Contacts & Recent Groups Picker
- **Pick Without Typing**: Tap **Pick Contact** to open Samsung's native Contacts picker (zero runtime contacts permission required) OR **WhatsApp Chats** to 1-tap select auto-detected recent WhatsApp individual & group chats!
- Read incoming VIP WhatsApp messages calmly inside Mongez and **reply inline** via Android `RemoteInput` — synced over encrypted LAN to your **Windows 11 Laptop & Samsung Tab**.

### 🌊 Creative Engineering Productivity Features
- **Flow State Overtime (`وضع الانغماس`)**: Keep coding seamlessly past `00:00` — counts bonus `+MM:SS` deep work minutes until you tap *Finish & Take Break*.
- **Peak Deep-Work Hours Analytics**: Real SQLite breakdown bar chart showing your highest-focus periods (*Morning / Afternoon / Evening / Night*) alongside the 12-week Focus Heatmap.
- **Offline Rain / Brown / Deep Drone Soundscapes + Spotify Study Playlists** with auto-cycle focus/break transitions.
- **Samsung Notes Share Bridge & Live S-Pen Canvas**: Share PDFs/images/text from Samsung Notes or sketch live with S-Pen straight to Windows 11.

### 🔐 Production Security & Android 14 / 15 Reliability
- **NIST SP 800-38D AES-256-GCM Encrypted LAN Sync**: Pure-Dart end-to-end encrypted WebSocket mesh + PIN-derived encrypted key exchange + replay-protected handshakes — safe on university & shared Wi-Fi.
- **Android 15 (`One UI 7`) `specialUse` Foreground Service**: Avoids Android 15's 6-hour `dataSync` timeout so live status-bar Chronometer countdown & Social Media App Lock run all day.
- **Boot-Persistent Exact Alarms & Samsung Battery Controls**: Daily study alarms automatically reschedule after phone reboot (`MongezBootReceiver`), with 1-tap **Alarms & Reminders** and **Unrestricted Battery** setup inside *Phone Shield*.
- **Real Release Keystore Signing** for seamless in-place APK updates without losing your SQLite database.

---

## 🏗️ Architecture

```mermaid
flowchart LR
    Phone["Android Phone\n(Floating Live Drop + 4 Shaped Widgets\n+ App Locker + VIP WhatsApp + Exact Alarms)"]
    Tab["Samsung Galaxy Tab\n(Glass Side Rail + Samsung Notes Share\n+ Live S-Pen Canvas + Desk Mode)"]
    Laptop["Windows 11 x64 Laptop\n(Command Cockpit + Ctrl+K + Mini HUD\n+ Remote Phone Shield)"]

    Phone <-->|"AES-256-GCM Encrypted LAN Mesh\nUDP Discovery + PIN Encrypted Pair"| Laptop
    Tab <-->|"Live S-Pen Strokes\n& Timer/Task Sync"| Laptop
    Phone <-->|"Synced Focus State\n& VIP WhatsApp"| Tab
```

---

## 🚀 Download & Install

### Android Phone & Samsung Galaxy Tab
1. Download **`Mongez-Android-v4.0.0.apk`** from the [Releases page](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases/tag/v4.0.0).
2. Install the APK on your phone or Samsung Tab.
3. Open the **Phone Shield (`التحكم في الموبايل`)** tab to grant optional native permissions (Notification Access, DND, Usage Access, Appear on Top, Exact Alarms, Unrestricted Battery) with 1 tap each.
4. Long-press your home screen → **Widgets → مُنجِز** to add any of the 4 shaped widgets.

### Windows 11 (64-bit) Desktop App
1. Download **`Mongez-Windows-x64.zip`** from the [Releases page](https://github.com/Eng3mr5aled/Mongez-Productivity-App/releases/tag/v4.0.0) (built automatically via GitHub Actions).
2. Extract the folder and double-click **`mongez.exe`** — no Visual Studio or installation needed!
3. When Windows Firewall prompts, allow access on **Private networks** so LAN Wi-Fi sync connects seamlessly with your Android Phone & Samsung Tab.

### Build From Source
```powershell
# 1. Analyze & Run Unit + Responsive Widget Tests (Phone, Samsung Tab, Desktop)
cd mongez_app
flutter analyze --no-fatal-infos
flutter test -r expanded

# 2. Build Android Release APK
flutter build apk --release

# 3. Build Windows 11 (64-bit) Release Bundle (after running .\setup_windows_build.ps1 once as Admin)
cd ..
.\build_windows_app.ps1
```

---

## 📄 License
Distributed under the **MIT License**. See [LICENSE](LICENSE) for details.
