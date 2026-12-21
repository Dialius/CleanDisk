# Product Requirements Document: CleanDisk v2.0

- **Product:** VinTheGreat CleanDisk
- **Version:** 2.0
- **Owner:** VinTheGreat
- **Last Updated:** 2026-12-16
- **Status:** Active

## 1. Purpose

CleanDisk is a local Windows disk maintenance utility written in PowerShell 5.1 for Drive `C:` (system and apps) and Drive `D:` (data and dev projects). Version 2.0 expands safe cache coverage based on the 2026-12-16 full-disk audit, fixes freed-space accounting bugs from v1.0, adds a built-in read-only disk scanner, and upgrades the terminal interface to a clearer, faster layout.

## 2. Goals and Non-Goals

### Goals
1. Reclaim safe temporary files, browser caches, IDE/Electron caches, package manager caches, GPU shader caches, and stale updater installers without touching user data or login sessions.
2. Report accurate freed space (`Before - After` in live mode) and explicitly surface locked/skipped bytes instead of over-reporting.
3. Provide a single-command read-only disk audit (`-Scan`) so one-off helper scripts are no longer needed.
4. Keep deep/optional targets (headless browsers, old backups, Gradle caches, build folders, WinSxS DISM) strictly opt-in via `-Deep` or `-OptimizeWindows`.
5. Run cleanly and quickly on Windows PowerShell 5.1 (`conhost.exe` and Windows Terminal) with zero external dependencies.

### Non-Goals
- No GUI desktop app or web dashboard.
- No automatic deletion of user documents, media, Git repositories, databases, active `node_modules`, IDE settings/extensions, or browser login profiles.
- No registry cleaning or aggressive Windows service modification.

## 3. Target Registry

### 3.1 Standard Safe Targets (Default Mode)

#### System (Drive C)
- Windows Temp (`C:\Windows\Temp`)
- User Temp (`%TEMP%`)
- Windows Logs (`C:\Windows\Logs\*.log`)
- Crash Dumps (`%LOCALAPPDATA%\CrashDumps`, `C:\Windows\Minidump`)
- Windows Error Reports (`C:\ProgramData\Microsoft\Windows\WER`)
- Recent Shortcuts (`%APPDATA%\Microsoft\Windows\Recent`)
- Internet Cache (`%LOCALAPPDATA%\Microsoft\Windows\INetCache`)
- Windows Update Downloads (`C:\Windows\SoftwareDistribution\Download`)
- Windows Prefetch (`C:\Windows\Prefetch`)
- Explorer Thumbnail Cache (`%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db`)
- GPU Shader Caches (`%LOCALAPPDATA%Low\Intel\ShaderCache`, `%LOCALAPPDATA%\D3DSCache`, `%LOCALAPPDATA%\NVIDIA\DXCache`, `%LOCALAPPDATA%\NVIDIA\GLCache`, `%LOCALAPPDATA%\AMD\DxCache`)
- Recycle Bin (Drive C only)

#### Browsers (Drive C)
- Google Chrome: per-profile `Cache`, `Code Cache`, `GPUCache`, `DawnGraphiteCache`, `DawnWebGPUCache`, `Service Worker\CacheStorage`, `Service Worker\ScriptCache`, `Shared Dictionary\cache`, plus `User Data\component_crx_cache`
- Microsoft Edge: per-profile and root cache folders (`Cache`, `Code Cache`, `GPUCache`, `ShaderCache`, `GrShaderCache`, `GraphiteDawnCache`)
- Mozilla Firefox: `Profiles\*\cache2`
- Antigravity Browser Profile: `.gemini\antigravity-browser-profile\*\Cache`, `Code Cache`, `Service Worker\CacheStorage`, `Service Worker\ScriptCache`

#### IDE & Developer Caches (Drive C)
- IDE / Electron Caches (`Antigravity`, `Antigravity IDE`, `Code`, `Kiro`, `Claude`, `Cursor`): `Cache`, `Code Cache`, `GPUCache`, `CachedData`, `CachedExtensionVSIXs`, `Crashpad`, `logs`, and `Partitions\*\Cache`, `Partitions\*\Code Cache`
  - Protected inside these apps: `User`, `WebStorage`, `Local Storage`, `IndexedDB`, `extensions`
- npm Cache (`%LOCALAPPDATA%\npm-cache`, `%APPDATA%\npm-cache`, `~\.npm`)
- Bun Package Cache (`~\.bun\install\cache`)
- pip & uv Cache (`%LOCALAPPDATA%\pip\Cache`, `%LOCALAPPDATA%\uv\cache`)
- NuGet Cache (`%LOCALAPPDATA%\NuGet\v3-cache`, `~\.nuget\packages`)
- Go Build Cache (`%LOCALAPPDATA%\go-build`)
- Android Studio Crash Dumps (`~\java_error_in_studio.hprof`, `~\java_error_in_studio_*.log`)

#### Desktop Apps & Updaters (Drive C)
- App Updater Installers (`%LOCALAPPDATA%\antigravity-updater`, `%LOCALAPPDATA%\orca-updater`, `%LOCALAPPDATA%\app_shell_cache_*`)
- Figma (`%APPDATA%\Figma\DesktopProfile\*\Cache`, `Code Cache`, `GPUCache`)
- Postman (`%APPDATA%\Postman\Partitions\*\Cache`, `Code Cache`, `Service Worker\CacheStorage`)
- Stockbit Desktop (`%APPDATA%\Stockbit\com.stockbit.desktop\webview\EBWebView\Default\Cache`, `Code Cache`)
- WhatsApp Desktop (`Packages\5319275A.WhatsAppDesktop_*\LocalCache\EBWebView\Default\Cache`, `Code Cache`, `GPUCache`, `Service Worker\CacheStorage`, `Service Worker\ScriptCache`)
- Discord (`%APPDATA%\discord\Cache`, `Code Cache`, `logs`, `%LOCALAPPDATA%\Discord\packages\*.nupkg`)
- Spotify (`%LOCALAPPDATA%\Spotify\Storage`)
- TikTok LIVE Studio (`%APPDATA%\TikTok LIVE Studio` cache subfolders)
- Zoom (`%APPDATA%\Zoom\ZoomDownload`, `%APPDATA%\Zoom\logs`)
- UnityHub (`%APPDATA%\UnityHub\Cache`)
- Adobe Telemetry (`%APPDATA%\com.adobe.dunamis`)
- MetaQuotes MT5 Temp & Tester Cache (`%APPDATA%\MetaQuotes\Terminal\*\temp`, `*\Tester\cache`; excludes `bases` and `MQL5`)

#### Drive D Safe Targets
- Telegram Desktop Cache (`D:\APPS\Telegram Desktop\tdata\user_data\cache`)
- Temp files (`D:\**\*.tmp`, excluding `Adobe`, `APPS`, `Program`, `.git`)
- Windows Update Cache (`D:\WUDownloadCache`)
- macOS Leftovers (`D:\**\.DS_Store`)
- Recycle Bin (Drive D only)

### 3.2 Optional / Deep Targets (`-Deep` or Interactive Prompt)
- Gradle Caches (`~\.gradle\caches`, `D:\Android_Data\.gradle\caches`)
- Headless Browser Caches (`~\.cache\puppeteer`, `~\.agent-browser\browsers`)
- Antigravity Legacy Backup & Recordings (`~\.gemini\antigravity-backup`, `~\.gemini\antigravity\browser_recordings`, `~\.gemini\antigravity-ide\browser_recordings`)
- Project Build Caches on Drive D (`.next` and Android `app\build` directories outside `D:\APPS`)
- MongoDB Oversized Log (`D:\APPS\MongoDB\log\mongod.log`, truncated only if not locked)

### 3.3 Windows Optimization (`-OptimizeWindows`)
- Runs `Dism.exe /Online /Cleanup-Image /StartComponentCleanup` when elevated as Administrator.

## 4. Protected Paths (Hard Guardrail)

The deletion engine must reject any path that is empty, has fewer than 2 directory segments (e.g. `C:\`, `D:\`, `C:\Users`), or resolves to a protected root (`C:\Windows`, `C:\Windows\System32`, `C:\Program Files`, `C:\Program Files (x86)`, `C:\Users\<user>`, `D:\APPS`, `D:\File penting`, any `.git` folder, or `node_modules` inside `D:\APPS`). Directory traversal must never follow NTFS reparse points/junctions.

## 5. CLI Interface & Modes

| Parameter | Behavior |
|---|---|
| *(default)* | Run Standard Safe cleanup with confirmation prompt (plus optional interactive prompt for Deep targets when `-Force` is not set). |
| `-DryRun` | Simulate cleanup without deleting files; reports reclaimable size per target. |
| `-Force` | Skip confirmation prompts (used by `CleanDisk - VinTheGreat.bat`). |
| `-SkipD` | Clean Drive C targets only. |
| `-Deep` | Include Deep/Optional targets in addition to Standard Safe targets. |
| `-Category <string[]>` | Run only matching categories (`System`, `Browsers`, `Dev`, `Apps`, `DriveD`, `Deep`). |
| `-Scan` | Read-only audit mode: disk health, top folders on C & D, reclaimable cache estimate, and manual review candidates (`node_modules`, archives, large files). |
| `-OptimizeWindows` | Run DISM WinSxS component cleanup (requires Admin, skipped in `-DryRun`). |

## 6. Logging & Telemetry

Every cleanup run writes a UTF-8 log to `<ScriptRoot>\logs\CleanupLog_YYYYMMDD_HHmm.txt` containing:
- Version, timestamp, mode (`LIVE` / `DRY RUN`), admin status, flags, and elapsed duration
- Per-step category, target name, status (`OK`, `PARTIAL`, `SKIP`, `DRY`), reclaimed bytes, locked bytes, and elapsed time
- Category subtotals and Drive C/D before-and-after free space with actual OS-reclaimed delta

## 7. Acceptance Criteria

1. `CleanDisk.ps1` parses cleanly with zero errors on Windows PowerShell 5.1.
2. `-DryRun -Force` deletes zero files and produces an aligned summary table + log file.
3. `-Scan` completes in under 30 seconds without following NTFS junctions and lists actionable manual-review items.
4. `Test-SafeDeletePath` blocks root/protected paths (verified by runnable self-check).
5. `CleanDisk - VinTheGreat.bat` elevates cleanly and launches v2.0 in an appropriately sized console (`92 x 44`).
