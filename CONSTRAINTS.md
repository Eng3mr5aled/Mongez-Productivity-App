# Mongez `v6.0` — Engineering Constraints (`CONSTRAINTS.md`)

> Last reviewed: `2027-01-02` by `@Eng3mr5aled`

## 1. Non-Negotiable Floor (Always Enforced)
- **Zero suppression shortcuts:** No new `// ignore:` or `// ignore_for_file:` comments to hide analyzer errors or warnings without a dated exception row below.
- **Zero silent error swallowing:** No empty `catch (_) {}` blocks in newly touched Flutter (`lib/`) or Kotlin (`android/.../kotlin/`) code — log via `MongezLogger.warn/error` (with secret redaction) or Kotlin `Log.w`.
- **Zero skipped or deleted tests:** Never skip or delete an existing test to make CI pass; every bug fix adds a regression test.
- **Zero secrets in source or git:** Never commit `.jks`, `key.properties`, `*.apk`, tokens, or plaintext secrets.
- **Contract immutability:** This file is never weakened to make a failing check pass.

## 2. Enforced Quality Gates

| Dimension | Target Rule | Checked By | Runs At |
|---|---|---|---|
| **Static Analysis** | `0` errors, `0` warnings | `flutter analyze --no-fatal-infos` | every edit, CI |
| **Unit, Security & Migration Tests** | 100% pass (Vetted `cryptography` AES-GCM/PBKDF2, At-Rest Encrypted Columns, DB v1→v4 Migration, Per-IP + Global Lockout, Signed UDP, Anti-Replay, Wall-Clock, Tombstone Sync, Alarm Cancellation, VIP Pass-Through) | `flutter test test/mongez_core_test.dart -r expanded` | task end, CI |
| **Responsive UI & Widget Tests** | `0` RenderFlex overflows across Phone (`412×915`), Tablet (`900×640`), Windows 11 (`1400×900`) in Dark & Light, AR (RTL) & EN (LTR), and Reduce Motion | `flutter test test/mongez_widget_test.dart -r expanded` | task end, CI |
| **Android Release Build & Signing** | Clean Gradle release build + valid release keystore signature | `flutter build apk --release --no-pub` + `apksigner verify --print-certs` | release, CI |
| **Windows 11 x64 Build** | Clean Windows release bundle (`mongez.exe`) | `flutter build windows --release` | CI (`windows-latest`) |
| **Widget Bilingual Parity** | `0` hardcoded Arabic-only strings in Android widget XML/Kotlin; instant EN/AR switch on `setLanguage()` | Unit test + Kotlin/XML audit | task end, CI |
| **Widget Live Timer** | Native Android `Chronometer` ticks 1s/s when running; static `TextView` when paused/idle/overtime; exact `AlarmManager` refresh at `endEpochMs` | Kotlin widget review + test | task end |
| **Alarm Reliability** | Process-level `MongezAlarmPlayer` + monotonic Dart generation token + Stop Alarm notification action + elapsedRealtime watchdog | Unit test + Kotlin verification | task end |
| **Accessibility & Motion** | Body text `>= 14px`, WCAG AA contrast (`>= 4.5:1`), `Semantics` on icon buttons, `MediaQuery.disableAnimations` respected on all animations | Widget tests + token audit | task end, CI |

## 3. Ratchets (Measured, Must Not Regress)

| Metric | Baseline (`v5.0.0`) | Direction |
|---|---|---|
| Automated tests passing | `9 / 9` (`100%`) | must grow (`>= 14` in `v6.0`) |
| Android Release APK size | `61.2 MB` | must not exceed `68 MB` |

## 4. Exceptions

| ID | Rule | Path | Reason | Owner | Expires |
|---|---|---|---|---|---|
| E1 | Flutter 3.50 `material.dart` deprecation info | `lib/**/*.dart` | Upstream Flutter 3.50 transitional info lint; `--no-fatal-infos` used until `material_ui` stabilizes | @Eng3mr5aled | 2027-06-01 |
