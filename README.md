# VinTheGreat CleanDisk v2.0

Windows disk cleaner and read-only disk auditor for Drive `C:` and Drive `D:`, built for Windows PowerShell 5.1 with zero external dependencies.

## Quick Start

Double-click:

```text
CleanDisk - VinTheGreat.bat
```

Windows prompts for Administrator access, opens a 92-column console, runs Standard Safe cleanup across Drive `C:` and Drive `D:`, and saves a log in `logs/`.

## CLI Modes

```powershell
# Standard Safe cleanup (asks confirmation, then offers optional Deep Clean)
.\CleanDisk.ps1

# Simulate without deleting files
.\CleanDisk.ps1 -DryRun -Force

# Read-only disk health and bloat audit (Safe + Deep estimate, node_modules, large files)
.\CleanDisk.ps1 -Scan

# Include opt-in Deep targets (Gradle, Puppeteer, old backups, .next/Android builds, MongoDB log)
.\CleanDisk.ps1 -Deep

# Run specific categories only (System, Browsers, Dev, Apps, DriveD, Deep)
.\CleanDisk.ps1 -Category Browsers,Dev

# Clean Drive C only
.\CleanDisk.ps1 -SkipD

# Include Windows WinSxS component store cleanup (requires Administrator)
.\CleanDisk.ps1 -OptimizeWindows

# Run built-in path safety guardrail self-check
.\CleanDisk.ps1 -SelfTest
```

## What Gets Cleaned

### Standard Safe (Default)

| Category | Targets |
|---|---|
| **System (C:)** | Windows Temp, User Temp, Windows Logs (`*.log`), Crash Dumps & Minidumps, Windows Error Reports, Recent Shortcuts, Internet Cache, Windows Update Downloads, Prefetch, Explorer Thumbnails, GPU Shader Caches (Intel/DirectX/NVIDIA/AMD), Recycle Bin C |
| **Browsers (C:)** | Chrome (all profiles: Cache, Code Cache, GPU/Dawn caches, Service Worker, Shared Dictionary, `component_crx_cache`), Edge (all profiles + root shader caches), Firefox (`cache2`), Antigravity Browser Profile caches |
| **Dev & IDE (C:)** | IDE/Electron caches (`Antigravity`, `Antigravity IDE`, `Code`, `Kiro`, `Claude`, `Cursor`: Cache, Code Cache, GPUCache, CachedData, CachedExtensionVSIXs, Crashpad, logs, Partition caches), npm, Bun, pip & uv, NuGet, Go build cache, Android Studio crash dumps |
| **Apps (C:)** | Updater installers (`antigravity-updater`, `orca-updater`, `app_shell_cache_*`), Figma, Postman, Stockbit WebView, WhatsApp WebView, Discord cache/logs/`*.nupkg`, Spotify Storage, TikTok LIVE Studio, Zoom downloads/logs, UnityHub, Adobe telemetry (`com.adobe.dunamis`), MetaQuotes MT5 temp & tester cache |
| **Drive D** | Telegram Desktop media cache (`tdata\user_data\cache`), `*.tmp` files (excluding software/Git dirs), `D:\WUDownloadCache`, `.DS_Store`, Recycle Bin D |

### Deep Clean (Opt-In via `-Deep` or Interactive Prompt)

- Gradle caches (`~\.gradle\caches` and `D:\Android_Data\.gradle\caches`)
- Headless browser downloads (`~\.cache\puppeteer`, `~\.agent-browser\browsers`)
- Legacy Antigravity backup (`~\.gemini\antigravity-backup`) and `browser_recordings`
- Project build folders on Drive `D:` (`.next` and Android `app\build` outside `D:\APPS`)
- Oversized MongoDB log (`D:\APPS\MongoDB\log\mongod.log` when >= 10 MB and unlocked)

## Safety Boundaries

CleanDisk routes every deletion through `Test-SafeDeletePath` and skips NTFS reparse points/junctions. It never auto-deletes:
- OS directories (`C:\Windows`, `C:\Windows\System32`, `Program Files`)
- IDE user settings, extensions, or `WebStorage` / `IndexedDB` login state
- Browser cookies, history, passwords, or extensions
- MT5 historical `bases` and `MQL5` scripts, or FlowDesk trading data
- User documents, `.git` folders, databases, or app-bundled `node_modules` inside `D:\APPS`

## Repository Structure

```text
d:\CleanDisk\
├── CleanDisk - VinTheGreat.bat    Auto-elevating launcher
├── CleanDisk.ps1                  Main engine, registry, scanner, and terminal UI
├── PRD.md                         Product requirements (source of truth)
├── DESIGN.md                      Terminal UI spec (Tactical Minimal)
├── AGENTS.md                      Guide for AI coding agents
├── CHECKPOINT.md                  Audit snapshot and milestone tracker
├── archive\                       Legacy one-off scripts from June 2026
└── logs\                          Per-run UTF-8 cleanup logs
```
