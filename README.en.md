<div align="center">

# ReSDW Launcher

**An Android Mod Launcher for Stardew Valley**

Built with **.NET 9 for Android + Flutter Impeller (Material 3) + Rust + SMAPI-Android + SDWModFixes**

[![Version](https://img.shields.io/badge/version-v1.0.2-2f6f4e?style=flat-square)](https://github.com/qbhx224/ReSDW-Launcher/releases)
[![Android](https://img.shields.io/badge/Android-9.0%2B%20(API%2028%2B)%20%7C%20arm64--v8a-3ddc84?style=flat-square)](#requirements--first-launch)
[![Game](https://img.shields.io/badge/Stardew%20Valley-1.6.15.3%2B-f4a261?style=flat-square)](#requirements--first-launch)
[![License](https://img.shields.io/badge/License-GPLv3-blue?style=flat-square)](./LICENSE)

[简体中文](./README.md) · [繁體中文](./README.zh-Hant.md) · **English**

</div>

---

## Overview

**ReSDW Launcher** is a Stardew Valley mod launcher designed for Android. It uses a **dual-process architecture** that completely isolates the Flutter launcher UI from the `:game` runtime process, keeping all mods, saves, backups, and settings inside app-private storage with no broad storage permissions required.

> This project does not include any Stardew Valley Vanilla Game files or assets. Install a supported version of Stardew Valley (`1.6.15.3` or newer) on your device before launching.

> [!WARNING]
> **Do not uninstall the launcher just to update it.** Uninstalling or clearing app data may also delete your saves, mods, and in-app backups stored in app-specific storage. Always export important data outside the launcher and verify the exported files before uninstalling or resetting your device. For routine updates, install directly over the existing app.

---

## Key Features

### 1. Mods & Profiles Management
- **Built-in Mod Browser & Background Downloads**: Browse Nexus Mods directly (with quick Mod ID jump and Simplified Chinese immersive dual-language translation), queuing downloads in the background with dedup, custom save folder, Android 16+ Live Updates progress capsules, automatic Installed matching, and a native 3-layer back stack.
- **Categorized Multi-format Import & Translation Preservation**: Powered by a native Rust core supporting `.zip`, `.7z`, and `.rar` across Mod / Translation / HD Portraits / Resource Overlay flows, non-UTF-8 (`GBK` / `GB18030`) `manifest.json` encodings, multi-component bundle splitting (such as SVE), fallback manual Chinese `i18n` preservation on mod upgrades, and unsupported XNB rejection.
- **Visual Config Editor**: Edit mod `config.json` files visually or in raw JSON, with string `"true"`/`"false"` switches, local `i18n` option labels, and one-tap bilingual key translation.
- **Mod Profiles & Global Pack Progress**: Switch cleanly between independent mod sets linked 1:1 with on-screen key layouts; batch/single mod backups, mod pack exports (with optional saves, keys, and plugin settings), and restores show a global top-level real-time progress overlay.
- **Update & Compatibility Checks**: Check mods for updates (including batch ignore) and flag known incompatible mods or missing Compatibility Plugins against offline and online baselines.

### 2. SMAPI Core & Android Compatibility Plugins
- **Multi-Mirror Online Registry**: [`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry) distributes updates across Tencent CNB, Cloudflare R2, and GitHub Raw with SHA-256 verification, shipping **SMAPI Android 4.5.2.7** with universal PC-to-Android IL rewriting and desktop shims.
- **On-Demand Compatibility Plugins**: Provides **downloadable Android Compatibility Plugins** with category filtering via [`qbhx224/SDWModFixes`](https://github.com/qbhx224/SDWModFixes) (plus an optional Recommended Plugins picker during first-launch onboarding), with schema-driven config forms rendered from each plugin's `info.json`:
  - Mobile fixes for `SDV-Radiance` (mobile shader & GPU optimizer), `LookupAnything`, `GenericModConfigMenu`, `CjbItemSpawner`, `FashionSense`, `SpaceCore`, `FarmTypeManager`, `Stardew Valley Expanded (SVE)`, `Sunberry Village`, `WearMoreRings`, `CustomBackpackFramework`, `MobilePhone`, `Harvest With Scythe`, `Unlockable Bundles`, `ExtraMachineConfig` / `ExtraAnimalConfig`, and more;
  - **Virtual Joypad Enhancer & Virtual Cursor**: Overhauled joystick and A/B controls (360° slingshot aiming, smart context tools) with a toggleable coexisting virtual mouse cursor;
  - **Smart Save**: Mid-day quick saves isolated from your 6:00 AM morning save plus atomic daily morning backups;
  - **On-Screen Keys**: 1:1 landscape virtual key editor with scanned mod hotkey selection;
  - **Heavy Mod Performance**: Frame-pacing and texture memory cleanup optimizations for large modpacks;
  - **Multiplayer Enhancements**: LAN discovery, mod consistency checks, and Remote Co-op room integration.

### 3. Saves & Backup Center
- **Safe Backups & Restore**: Create, restore, export, and delete backups for saves and mods with atomic write safeguards.
- **Vanilla Game Isolation**: Reads game assemblies and assets into launcher-private storage without modifying your installed Vanilla Game.
- **External Backup Advice**: In-app backups are designed for quick progress recovery. Before uninstalling, clearing app data, switching phones, or factory resetting, export your important saves and mods outside the app (such as to a PC, another device, or trusted cloud storage) and verify the exported files are intact.

### 4. Log Analysis & AI Diagnosis (BYOK)
- **Built-in Log Parser**: Inspects `SMAPI-latest.txt` locally with level filters and highlights missing dependencies, version mismatches, and crash traces.
- **Bring-Your-Own-Key (BYOK) AI Diagnosis**: Configure DeepSeek, Kimi, or any OpenAI-compatible API endpoint with upstream model listing and per-log fingerprint caching, alongside one-tap prompt copy for external AI apps.
- **One-Tap Redacted Diagnostic Bundle**: Exports launcher logs, crash records, SMAPI logs, and device summary with sensitive paths and secrets stripped for troubleshooting.

### 5. Remote Co-op (Beta, Off by Default)
- Enable under **Settings → Remote Co-op (Beta)** to show the co-op entry on the Start page.
- **Prerequisites**: Both host and guests must install and enable the **Multiplayer Enhancements (`MobileCoopEnhancer`)** plugin (`2.1.0+`) with its Remote Co-op toggle enabled.
- Powered by **EasyTier v2.6.4** using a dual `no_tun` architecture that **does not occupy Android's `VpnService` slot**, avoiding conflicts with other VPNs or proxies.
- Generates room invite codes valid until the room closes (share privately with friends only), includes built-in relay nodes with **Smart / Prefer Custom / Custom Only** selection strategies and a Docker self-hosting guide.
- Once connected, the host launches the game and opens a farm in Co-op while guests join from the Join tab; includes environment preflight checks and redacted **Co-op Diagnostics** with live UDP farm probing.

### 6. Full Trilingual Support & Adaptive UI
- Complete **Simplified Chinese, Traditional Chinese, and English** localization across the launcher UI, onboarding, system dialogs, AI diagnosis prompts, screen-key defaults, startup loading overlay, and all Compatibility Plugins (follows system locale by default).
- Material 3 adaptive layout supporting portrait/landscape phones, two-column tablets, `0.8x–2.0x` global font scaling, a 6-step cross-tab spotlight starter guide, system dark/light mode, and multiple themes.

---

## Requirements & First Launch

| Item | Requirement |
|---|---|
| Operating System | Android 9.0 or higher (`minSdkVersion = 28`, `targetSdkVersion = 35`) |
| CPU Architecture | `arm64-v8a` (64-bit ARM devices) |
| Vanilla Game | Stardew Valley `1.6.15.3` or newer installed on the device (recognizes Google Play and Samsung Galaxy Store package IDs) |
| Permissions | No "All files access" permission required; in-app APK updates prompt for "Install unknown apps" permission when needed |

### First Launch Guide
1. Confirm your installed Stardew Valley Vanilla Game launches normally, then install ReSDW Launcher.
2. Stay online for your first launch—if SMAPI Core is not installed yet, the launcher will automatically download it. Test reaching the title screen before adding heavy mods.
3. Return to the launcher to import your mods and frameworks, then open **SMAPI → Compatibility Plugins → Online Download Center** to install any needed plugins.

---

## Architecture & Repository Layout

```text
ReSDW-Launcher/
├── src/
│   ├── ReSDW.Launcher/               # .NET 9 for Android host & :game runtime
│   │   ├── Core/                     # Streaming asset extraction, Mono.Cecil rewriter, SMAPI manager
│   │   ├── Game/                     # Isolated :game SMAPIActivity, loading overlay & perf monitor
│   │   ├── Localization/             # C# host trilingual string tables (host_zh_Hans / zh_Hant / en)
│   │   ├── Native/                   # Rust FFI & EasyTier FFI interop bindings
│   │   ├── Services/                 # Mods, saves, backups, AI diagnosis, registry & Remote Co-op
│   │   ├── UI/                       # Flutter MethodChannel/EventChannel bridge & RPC handlers
│   │   └── ThirdParty/               # Open-source runtime assemblies, native libs & EasyTier license
│   ├── flutter-ui/                   # Flutter Add-to-App UI module (Material 3 + Impeller)
│   │   ├── lib/                      # Pages, API clients, models, themes, widgets & trilingual l10n
│   │   └── test/                     # Flutter widget & localization regression tests (89 tests)
│   └── rust-core/                    # Rust native acceleration library (libresdw_core.so)
│       └── src/                      # zip/7z/rar extraction, XABA unpacking & mod scanning
├── tests/
│   └── ReSDW.Launcher.ManifestTests/ # .NET regression & trilingual host-key test suite
├── scripts/
│   ├── build-release.ps1             # One-step Flutter Release AAR + signed APK build & hash check
│   └── smapi-perf-monitor.py         # In-game FPS & memory telemetry helper
└── LICENSE                           # GNU GPLv3 license
```

### Dual-Process Model
- **Main Process (`FlutterLauncherActivity`)**: Hosts the Flutter UI and .NET services over async `MethodChannel` / `EventChannel` RPC; runs `CoopKeepAliveService` only while a Remote Co-op session is active.
- **Game Process (`:game` / `SMAPIActivity`)**: Loads MonoGame and SMAPI-Android in an isolated process so UI memory stays separate and game memory is cleanly reclaimed on exit.

---

## Privacy & Network Access

- **Local First**: Mods, saves, backups, preferences, and your own AI API key remain in local app-private storage and are never uploaded automatically. The launcher does not collect personal identity info, device identifiers, location, analytics, or ad telemetry.
- **Update Checks & Network Boundaries**: Everyday play and local management work offline. The launcher checks for launcher and mod updates on startup; when checking eligible mods (automatically or manually), it sends Mod IDs, installed versions, update keys, plus platform, game, and SMAPI versions to `smapi.io`. Other network traffic only occurs when downloading/updating SMAPI or plugins, testing download mirrors, or when you actively run AI diagnosis or Remote Co-op.
- **AI Diagnosis & Remote Co-op**: Your API key stays on-device and is only used to authenticate with your configured provider when fetching model lists or running AI diagnosis. AI diagnosis requests include a redacted diagnostic summary and may list enabled mod names, IDs, and versions—only configure endpoints you trust. Remote Co-op is disabled by default and only connects when you explicitly host or join a room.

---

## Building from Source

### Prerequisites
- **.NET 9 SDK** with the Android workload (`dotnet workload install android`)
- **Flutter SDK** (Dart SDK `^3.13.7`)
- **Android SDK** (API 35) and **JDK 17**
- *Optional*: Rust toolchain, `aarch64-linux-android` target, and Android NDK (only if rebuilding `src/rust-core`)

### 1. Configure Release Signing
```powershell
Copy-Item src\ReSDW.Launcher\signing.local.props.example src\ReSDW.Launcher\signing.local.props
# Edit signing.local.props with your .keystore / .jks path, alias, and passwords
```
> For local unsigned test builds, pass `-p:AllowUnsignedRelease=true` to `dotnet build`.

### 2. Build Signed Release APK
```powershell
.\scripts\build-release.ps1
```
This script generates Flutter localizations, builds and syncs `flutter_release.aar`, builds the signed `org.qbhx.resdwlauncher-Signed.apk`, and verifies that `lib/arm64-v8a/libapp.so` matches the AAR SHA-256.

### 3. Run Automated Tests
```powershell
# Flutter static analysis and widget/l10n tests
Push-Location src\flutter-ui
flutter gen-l10n
flutter analyze
flutter test
Pop-Location

# .NET core, co-op, profile bundle, and host l10n regression runner (exits 0 on pass)
dotnet run --project tests\ReSDW.Launcher.ManifestTests\ReSDW.Launcher.ManifestTests.csproj -c Release
```

---

## Companion Repositories & Feedback

| Repository | Purpose |
|---|---|
| [`qbhx224/ReSDW-Launcher`](https://github.com/qbhx224/ReSDW-Launcher) | Main Android launcher repository (default branch: `release`) |
| [`qbhx224/SMAPI-Android`](https://github.com/qbhx224/SMAPI-Android) | Community SMAPI-Android core port maintained for ReSDW |
| [`qbhx224/SDWModFixes`](https://github.com/qbhx224/SDWModFixes) | Android Compatibility Plugins and shared library |
| [`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry) | Official multi-mirror online distribution registry |

- **Community & Bug Reports**: Open an issue at [GitHub Issues](https://github.com/qbhx224/ReSDW-Launcher/issues) or join the [QQ Community](https://qm.qq.com/q/gxDHxZ8mE8). When reporting publicly, prefer sharing relevant error excerpts first; if attaching a diagnostic bundle from **About → Export diagnostic report**, review it beforehand and avoid sharing room invite codes, API keys, or personal information.

---

## Credits & Third-Party Components

- [Pathoschild / SMAPI](https://github.com/Pathoschild/SMAPI) and the Stardew Valley Android modding community
- [EasyTier](https://github.com/EasyTier/EasyTier) (GNU LGPLv3; see [EasyTier-LICENSE.txt](./src/ReSDW.Launcher/ThirdParty/native/EasyTier-LICENSE.txt))
- [MonoGame](https://github.com/MonoGame/MonoGame), [Harmony](https://github.com/pardeike/Harmony), [MonoMod](https://github.com/MonoMod/MonoMod), [Mono.Cecil](https://github.com/jbevain/cecil), [SkiaSharp](https://github.com/mono/SkiaSharp)
- Flutter, .NET for Android, and Rust ecosystems (`zip`, `sevenz-rust`, `unrar-rs`, `lz4_flex`, `rayon`, `encoding_rs`)
- See [src/THIRD_PARTY_LICENSES.md](./src/THIRD_PARTY_LICENSES.md) for the full component attribution list.

---

## Official Free Notice

Official builds of ReSDW Launcher are completely free. Downloading, installing, and using the launcher never require paid activation codes, paid groups, or tips to unlock features. Tips are strictly voluntary and do not affect functionality.

Please use the official [ReSDW project page](https://github.com/qbhx224/ReSDW-Launcher) and watch out for third-party paid download sites or fake licenses claiming affiliation.

This project does not include Stardew Valley Vanilla Game files. Please install a supported copy of Stardew Valley Vanilla Game separately.

## License

ReSDW Launcher source code is released under [GNU GPLv3](./LICENSE). SMAPI-Android, SDWModFixes, and other third-party components are governed by their respective licenses. When modifying or redistributing, please follow all applicable copyright notice, license, and corresponding source requirements.

Copyright © 2026 qbhx224 (ReSDW Project). Licensed under GNU GPLv3.
