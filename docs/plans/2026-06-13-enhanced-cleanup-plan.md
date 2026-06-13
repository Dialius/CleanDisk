# Enhanced Disk Cleanup Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Expand CleanDisk.ps1 with 8 additional cache and system cleanup targets, update README.md, and run the script to clean the user's disks.

**Architecture:** Add new standard steps in Drive C cleanup of `CleanDisk.ps1` with safety checks (`Test-Path`) and background spinners. Update the step count variables and the README documentation, then execute a dry run followed by the live cleanup.

**Tech Stack:** PowerShell 5.1+, Windows Shell.

---

### Task 1: Add Spotify and Discord Cache Cleanup
**Files:**
- Modify: `d:\CleanDisk\CleanDisk.ps1`

**Step 1: Increase total steps variable**
Modify `d:\CleanDisk\CleanDisk.ps1` to change `$steps = 13` to `$steps = 21`.

**Step 2: Add Spotify Cache step**
Add Step 12 (Spotify Cache) before Step 12 (Recycle Bin, which will become Step 20).
Code to insert:
```powershell
# 12. Spotify Cache
$step++
$totalFreed += Run-Step $step $steps "Spotify Cache" {
    $p = Join-Path $env:LOCALAPPDATA "Spotify\Storage"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}
```

**Step 3: Add Discord Cache step**
Add Step 13 (Discord Cache) after Spotify Cache.
Code to insert:
```powershell
# 13. Discord Cache
$step++
$totalFreed += Run-Step $step $steps "Discord Cache" {
    $p1 = Join-Path $env:APPDATA "discord\Cache"
    $p2 = Join-Path $env:APPDATA "discord\Code Cache"
    $sz = (Get-FolderBytes $p1) + (Get-FolderBytes $p2)
    Clear-Folder $p1
    Clear-Folder $p2
    $sz
}
```

**Step 4: Run DryRun to verify syntax**
Run: `powershell -ExecutionPolicy Bypass -File d:\CleanDisk\CleanDisk.ps1 -DryRun -Force`
Expected: Script starts and runs, showing new steps Spotify Cache and Discord Cache.

**Step 5: Commit changes**
Run: `git commit -am "feat: add spotify and discord cache steps"`


### Task 2: Add npm, pip, NuGet, and Go Cache Cleanup
**Files:**
- Modify: `d:\CleanDisk\CleanDisk.ps1`

**Step 1: Add Developer Caches (npm, pip, NuGet, Go)**
Add Steps 14, 15, 16, 17 in `CleanDisk.ps1`.
Code to insert:
```powershell
# 14. npm Cache
$step++
$totalFreed += Run-Step $step $steps "npm Cache" {
    $p1 = Join-Path $env:APPDATA "npm-cache"
    $p2 = Join-Path $env:USERPROFILE ".npm"
    $sz = (Get-FolderBytes $p1) + (Get-FolderBytes $p2)
    Clear-Folder $p1
    Clear-Folder $p2
    $sz
}

# 15. pip Cache
$step++
$totalFreed += Run-Step $step $steps "pip Cache" {
    $p = Join-Path $env:LOCALAPPDATA "pip\Cache"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 16. NuGet Cache
$step++
$totalFreed += Run-Step $step $steps "NuGet Cache" {
    $p1 = Join-Path $env:LOCALAPPDATA "NuGet\v3-cache"
    $p2 = Join-Path $env:USERPROFILE ".nuget\packages"
    $sz = (Get-FolderBytes $p1) + (Get-FolderBytes $p2)
    Clear-Folder $p1
    Clear-Folder $p2
    $sz
}

# 17. Go Build Cache
$step++
$totalFreed += Run-Step $step $steps "Go Build Cache" {
    $p = Join-Path $env:LOCALAPPDATA "go-build"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}
```

**Step 2: Run DryRun to verify syntax**
Run: `powershell -ExecutionPolicy Bypass -File d:\CleanDisk\CleanDisk.ps1 -DryRun -Force`
Expected: Script lists npm, pip, NuGet, and Go caches as steps.

**Step 3: Commit changes**
Run: `git commit -am "feat: add developer cache steps (npm, pip, NuGet, Go)"`


### Task 3: Add Windows Update and Windows Prefetch Cleanup
**Files:**
- Modify: `d:\CleanDisk\CleanDisk.ps1`

**Step 1: Add Windows Update & Prefetch steps**
Add Steps 18 and 19 before Recycle Bin step.
Code to insert:
```powershell
# 18. Windows Update Download
$step++
$totalFreed += Run-Step $step $steps "Windows Update Downloads" {
    $p = "C:\Windows\SoftwareDistribution\Download"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 19. Windows Prefetch Cache
$step++
$totalFreed += Run-Step $step $steps "Windows Prefetch Cache" {
    $p = "C:\Windows\Prefetch"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}
```

**Step 2: Run DryRun to verify syntax**
Run: `powershell -ExecutionPolicy Bypass -File d:\CleanDisk\CleanDisk.ps1 -DryRun -Force`
Expected: Script lists Windows Update and Prefetch cache steps.

**Step 3: Commit changes**
Run: `git commit -am "feat: add windows update download and prefetch cache steps"`


### Task 4: Update README.md
**Files:**
- Modify: `d:\CleanDisk\README.md`

**Step 1: Add new targets to README table**
Modify the tables under "Apa yang Dibersihkan" in `README.md` to include Spotify, Discord, npm, pip, NuGet, Go, Windows Update, and Windows Prefetch caches.

**Step 2: Commit README**
Run: `git commit -am "docs: update README.md with new cleanup targets"`


### Task 5: Run DryRun Verification
**Files:**
- None

**Step 1: Execute complete DryRun**
Run: `powershell -ExecutionPolicy Bypass -File d:\CleanDisk\CleanDisk.ps1 -DryRun -Force`
Expected: The entire script completes in DryRun mode, displaying all 21 steps and the correct Drive C and D statistics without errors.


### Task 6: Perform Live Cleanup
**Files:**
- None

**Step 1: Execute Live cleanup with Force flag**
Run: `powershell -ExecutionPolicy Bypass -File d:\CleanDisk\CleanDisk.ps1 -Force`
Expected: Complete disk cleanup performs on Drive C and Drive D. Verify output displays positive reclaimed values (e.g. `(+1.50 GB reclaimed)`) and writes log file.
