# ==============================================================
#  VinTheGreat CleanDisk v1.0
#  Disk Cleaner for Windows - Drive C & D
#  Author: VinTheGreat
#  Usage:
#    .\CleanDisk.ps1           - Normal mode (with confirmation)
#    .\CleanDisk.ps1 -DryRun   - Simulate only, no files deleted
#    .\CleanDisk.ps1 -Force    - Skip all confirmations
#    .\CleanDisk.ps1 -SkipD    - Only clean Drive C
# ==============================================================

param(
    [switch]$DryRun,
    [switch]$Force,
    [switch]$SkipD
)

# ==============================================================
#  COLOR HELPER
# ==============================================================
function Paint {
    param([string]$Text, [string]$Color = 'White')
    $map = @{
        Gray    = [ConsoleColor]::DarkGray
        Cyan    = [ConsoleColor]::Cyan
        Green   = [ConsoleColor]::Green
        Yellow  = [ConsoleColor]::Yellow
        Red     = [ConsoleColor]::Red
        Blue    = [ConsoleColor]::Blue
        Magenta = [ConsoleColor]::Magenta
        White   = [ConsoleColor]::White
    }
    $prev = $Host.UI.RawUI.ForegroundColor
    if ($map.ContainsKey($Color)) { $Host.UI.RawUI.ForegroundColor = $map[$Color] }
    Write-Host $Text -NoNewline
    $Host.UI.RawUI.ForegroundColor = $prev
}

function PaintLine {
    param([string]$Text, [string]$Color = 'White')
    Paint $Text $Color
    Write-Host ""
}

# ==============================================================
#  PROGRESS BAR
# ==============================================================
function Get-Bar {
    param([long]$Step, [long]$Total, [int]$Width = 36)
    $pct   = if ($Total -gt 0) { [int](($Step / $Total) * 100) } else { 100 }
    $fill  = [int](($pct / 100) * $Width)
    $empty = $Width - $fill
    $bar   = ("[" + ("#" * $fill) + ("-" * $empty) + "]")
    return "$bar $pct%"
}

# ==============================================================
#  SIZE HELPERS
# ==============================================================
function Get-FolderBytes {
    param([string]$Path)
    if (-not (Test-Path $Path -ErrorAction SilentlyContinue)) { return [long]0 }
    try {
        $sum = (Get-ChildItem $Path -Recurse -Force -ErrorAction SilentlyContinue |
                Where-Object { -not $_.PSIsContainer } |
                Measure-Object -Property Length -Sum -ErrorAction SilentlyContinue).Sum
        if ($null -eq $sum) { return [long]0 }
        return [long]$sum
    }
    catch { return [long]0 }
}

function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1073741824L) { return ("{0:N2} GB" -f ($Bytes / 1073741824)) }
    if ($Bytes -ge 1048576L)    { return ("{0:N2} MB" -f ($Bytes / 1048576)) }
    if ($Bytes -ge 1024L)       { return ("{0:N2} KB" -f ($Bytes / 1024)) }
    return "$Bytes B"
}

# ==============================================================
#  DELETE HELPERS
# ==============================================================
function Clear-Folder {
    param([string]$Path)
    if ($DryRun) { return }
    if (-not (Test-Path $Path -ErrorAction SilentlyContinue)) { return }
    try {
        $items = Get-ChildItem $Path -Recurse -Force -ErrorAction SilentlyContinue |
                 Sort-Object FullName -Descending
        foreach ($item in $items) {
            try { Remove-Item $item.FullName -Force -Recurse -ErrorAction SilentlyContinue } catch {}
        }
    }
    catch {}
}

function Clear-FilesByPattern {
    param([string]$Root, [string]$Pattern)
    if ($DryRun) { return }
    try {
        Get-ChildItem $Root -Filter $Pattern -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object { -not $_.PSIsContainer } |
        ForEach-Object {
            try { Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue } catch {}
        }
    }
    catch {}
}

# ==============================================================
#  UI HELPERS
# ==============================================================
function Write-Divider { PaintLine "  ----------------------------------------------------------" "Gray" }
function Write-BoxTop  { PaintLine "  +----------------------------------------------------------+" "Blue" }
function Write-BoxBot  { PaintLine "  +----------------------------------------------------------+" "Blue" }

function Write-Section {
    param([string]$Title)
    Write-Host ""
    Write-BoxTop
    Paint   "  | " "Blue"
    PaintLine ">> $Title" "Cyan"
    Write-BoxBot
    Write-Host ""
}

$global:VTG_Log = [System.Collections.Generic.List[string]]::new()

function Run-Step {
    param(
        [int]$Step,
        [int]$Total,
        [string]$Label,
        [scriptblock]$Action
    )

    $bar = Get-Bar -Step $Step -Total $Total
    Write-Host ""
    Paint   "  [$Step/$Total] " "Gray"
    PaintLine $Label "White"
    Paint   "  " "White"
    PaintLine $bar "Cyan"
    Paint   "  >> Running..." "Yellow"

    $result = [long]0
    try {
        $raw = & $Action
        if ($null -ne $raw) { $result = [long]$raw }
    }
    catch {}

    $sizeStr = Format-Size $result
    Write-Host "`r" -NoNewline
    Paint   "  >> Done " "Green"
    Paint   "-- Freed: " "White"
    PaintLine $sizeStr "Cyan"

    $global:VTG_Log.Add("  [$Step/$Total] $Label => $sizeStr")
    return $result
}

# ==============================================================
#  BANNER
# ==============================================================
Clear-Host
Write-Host ""
PaintLine "  +============================================================+" "Blue"
Paint     "  |" "Blue"; PaintLine "     VinTheGreat  CLEANDISK  v1.0                          " "Cyan"; # no pipe needed
Paint     "  |" "Blue"; PaintLine "     Windows Disk Cleaner - Drive C & D                   " "Gray"
Paint     "  |" "Blue"; PaintLine "                                        by VinTheGreat     " "Gray"
PaintLine "  +============================================================+" "Blue"
Write-Host ""

# ==============================================================
#  ADMIN CHECK
# ==============================================================
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if ($isAdmin) {
    Paint   "  [OK] " "Green"
    PaintLine "Running as Administrator - Full access granted." "White"
}
else {
    Paint   "  [WARN] " "Yellow"
    PaintLine "NOT running as Administrator." "White"
    PaintLine "         Some system folders may be skipped." "Gray"
}

if ($DryRun) {
    Write-Host ""
    Paint   "  [DRY RUN] " "Yellow"
    PaintLine "Simulation mode - no files will actually be deleted." "White"
}

# ==============================================================
#  DISK STATUS BEFORE
# ==============================================================
Write-Host ""
Write-Divider
PaintLine "  DISK STATUS BEFORE CLEANUP" "White"
Write-Divider

$drivesBefore = @{}
foreach ($letter in @('C', 'D')) {
    $drv = Get-PSDrive $letter -ErrorAction SilentlyContinue
    if ($null -eq $drv) { continue }
    $free         = [long]$drv.Free
    $used         = [long]$drv.Used
    $total        = $used + $free
    $drivesBefore[$letter] = $free
    $bar          = Get-Bar -Step $used -Total $total -Width 26
    Paint   "  Drive $letter " "Cyan"
    Paint   $bar "Cyan"
    Paint   "  " "White"
    Paint   (Format-Size $free) "Yellow"
    Paint   " free / " "White"
    PaintLine (Format-Size $total) "Gray"
}
Write-Divider

# ==============================================================
#  CONFIRM
# ==============================================================
if (-not $Force -and -not $DryRun) {
    Write-Host ""
    Paint "  >> Press ENTER to start, or Ctrl+C to cancel: " "Yellow"
    $null = Read-Host
}

$totalFreed = [long]0
$step       = 0
$steps      = 13

# ==============================================================
#  DRIVE C - CLEANUP
# ==============================================================
Write-Section "DRIVE C - System Cleanup"

# 1. Windows Temp
$step++
$totalFreed += Run-Step $step $steps "Windows Temp Files  (C:\Windows\Temp)" {
    $sz = Get-FolderBytes "C:\Windows\Temp"
    Clear-Folder "C:\Windows\Temp"
    $sz
}

# 2. User Temp
$step++
$totalFreed += Run-Step $step $steps "User Temp Files  ($env:TEMP)" {
    $sz = Get-FolderBytes $env:TEMP
    Clear-Folder $env:TEMP
    $sz
}

# 3. Chrome Cache
$step++
$totalFreed += Run-Step $step $steps "Google Chrome Cache" {
    $p  = Join-Path $env:LOCALAPPDATA "Google\Chrome\User Data\Default\Cache"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 4. Edge Cache
$step++
$totalFreed += Run-Step $step $steps "Microsoft Edge Cache" {
    $p  = Join-Path $env:LOCALAPPDATA "Microsoft\Edge\User Data\Default\Cache"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 5. Firefox Cache
$step++
$totalFreed += Run-Step $step $steps "Mozilla Firefox Cache" {
    $p    = Join-Path $env:LOCALAPPDATA "Mozilla\Firefox\Profiles"
    $dirs = Get-ChildItem $p -Filter "cache2" -Recurse -Directory -Force -ErrorAction SilentlyContinue
    $sz   = [long]0
    foreach ($d in $dirs) { $sz += Get-FolderBytes $d.FullName }
    foreach ($d in $dirs) { Clear-Folder $d.FullName }
    $sz
}

# 6. Windows Logs
$step++
$totalFreed += Run-Step $step $steps "Windows Log Files  (C:\Windows\Logs)" {
    $sz = Get-FolderBytes "C:\Windows\Logs"
    Clear-FilesByPattern "C:\Windows\Logs" "*.log"
    $sz
}

# 7. Crash Dumps
$step++
$totalFreed += Run-Step $step $steps "Crash Dump Files" {
    $p  = Join-Path $env:LOCALAPPDATA "CrashDumps"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 8. Windows Error Reports
$step++
$totalFreed += Run-Step $step $steps "Windows Error Reports (WER)" {
    $p  = "C:\ProgramData\Microsoft\Windows\WER"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 9. Recent Shortcuts
$step++
$totalFreed += Run-Step $step $steps "Recent Files Shortcuts" {
    $p  = Join-Path $env:APPDATA "Microsoft\Windows\Recent"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 10. INetCache
$step++
$totalFreed += Run-Step $step $steps "Internet Cache (INetCache)" {
    $p  = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\INetCache"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 11. Recycle Bin C
$step++
$totalFreed += Run-Step $step $steps "Recycle Bin - Drive C" {
    $sz = [long]0
    try {
        $shell = New-Object -ComObject Shell.Application
        $rb    = $shell.Namespace(0xA)
        foreach ($item in $rb.Items()) {
            try { $sz += [long]$item.Size } catch {}
        }
    }
    catch {}
    if (-not $DryRun) {
        try { Clear-RecycleBin -DriveLetter C -Force -ErrorAction SilentlyContinue } catch {}
    }
    $sz
}

# ==============================================================
#  DRIVE D - CLEANUP
# ==============================================================
if (-not $SkipD) {
    Write-Section "DRIVE D - Data Cleanup"

    # 12. *.tmp on D
    $step++
    $totalFreed += Run-Step $step $steps "Temp Files (*.tmp) on Drive D" {
        $files = Get-ChildItem "D:\" -Filter "*.tmp" -Recurse -Force -ErrorAction SilentlyContinue |
                 Where-Object { -not $_.PSIsContainer -and ($_.FullName -notmatch "Adobe|APPS|Program") }
        $sz = [long]0
        foreach ($f in $files) { try { $sz += [long]$f.Length } catch {} }
        if (-not $DryRun) {
            foreach ($f in $files) {
                try { Remove-Item $f.FullName -Force -ErrorAction SilentlyContinue } catch {}
            }
        }
        $sz
    }

    # 13. .DS_Store + Recycle Bin D
    $step++
    $totalFreed += Run-Step $step $steps "Mac leftovers (.DS_Store) + Recycle Bin D" {
        $freed = [long]0
        $ds    = Get-ChildItem "D:\" -Filter ".DS_Store" -Recurse -Force -ErrorAction SilentlyContinue |
                 Where-Object { -not $_.PSIsContainer }
        foreach ($f in $ds) { try { $freed += [long]$f.Length } catch {} }
        if (-not $DryRun) {
            foreach ($f in $ds) { try { Remove-Item $f.FullName -Force -ErrorAction SilentlyContinue } catch {} }
            try { Clear-RecycleBin -DriveLetter D -Force -ErrorAction SilentlyContinue } catch {}
        }
        $freed
    }

    # --- Gradle Cache (Optional) ---
    $gradlePath = Join-Path $env:USERPROFILE ".gradle\caches"
    if (Test-Path $gradlePath -ErrorAction SilentlyContinue) {
        $gSize    = Get-FolderBytes $gradlePath
        $gSizeStr = Format-Size $gSize

        Write-Host ""
        PaintLine "  +-- OPTIONAL: Gradle Build Cache -------------------------+" "Magenta"
        Paint     "  | " "Magenta"; PaintLine "Path    : $gradlePath" "White"
        Paint     "  | " "Magenta"; Paint "Size    : " "White"; PaintLine $gSizeStr "Cyan"
        Paint     "  | " "Magenta"; PaintLine "WARNING : Deleting forces re-download on next Android build." "Yellow"
        PaintLine "  +---------------------------------------------------------+" "Magenta"

        $ans = 'n'
        if ($Force) {
            $ans = 'y'
        }
        else {
            Paint "  >> Hapus Gradle Cache? [y/N]: " "Yellow"
            $ans = (Read-Host).Trim().ToLower()
        }

        if ($ans -eq 'y') {
            $steps++
            $step++
            $totalFreed += Run-Step $step $steps "Gradle Build Cache (~/.gradle/caches)" {
                $sz = Get-FolderBytes $gradlePath
                Clear-Folder $gradlePath
                $sz
            }
        }
        else {
            Paint   "  [SKIP] " "Gray"
            PaintLine "Gradle Cache dilewati." "Gray"
        }
    }
}

# ==============================================================
#  SUMMARY
# ==============================================================
Write-Host ""
PaintLine "  +============================================================+" "Green"
Paint     "  |" "Green"; PaintLine "              CLEANUP COMPLETE!                             " "Cyan"
PaintLine "  +============================================================+" "Green"
Write-Host ""

PaintLine "  DISK STATUS AFTER CLEANUP" "White"
Write-Divider

foreach ($letter in @('C', 'D')) {
    $drv = Get-PSDrive $letter -ErrorAction SilentlyContinue
    if ($null -eq $drv) { continue }
    $free   = [long]$drv.Free
    $used   = [long]$drv.Used
    $total  = $used + $free
    $bar    = Get-Bar -Step $used -Total $total -Width 26
    $gained = if ($drivesBefore.ContainsKey($letter)) { $free - $drivesBefore[$letter] } else { [long]0 }

    Paint   "  Drive $letter " "Cyan"
    Paint   $bar "Cyan"
    Paint   "  " "White"
    Paint   (Format-Size $free) "Yellow"
    Paint   " free" "White"
    if ($gained -gt 0) {
        Paint   " (+" "Green"
        Paint   (Format-Size $gained) "Green"
        Paint   " reclaimed)" "Green"
    }
    Write-Host ""
}

Write-Divider
Write-Host ""
Paint   "  TOTAL FREED : " "White"
PaintLine (Format-Size $totalFreed) "Cyan"

if ($DryRun) {
    Write-Host ""
    Paint   "  [DRY RUN] " "Yellow"
    PaintLine "No actual files were deleted." "White"
}

# ==============================================================
#  SAVE LOG
# ==============================================================
$logDir  = "D:\CleanDisk\logs"
if (-not (Test-Path $logDir -ErrorAction SilentlyContinue)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}
$logFile = Join-Path $logDir ("CleanupLog_" + (Get-Date -Format "yyyyMMdd_HHmm") + ".txt")

$logLines = [System.Collections.Generic.List[string]]::new()
$logLines.Add("VinTheGreat CleanDisk v1.0")
$logLines.Add("Date      : $(Get-Date)")
$logLines.Add("Mode      : $(if ($DryRun) { 'DRY RUN' } else { 'LIVE' })")
$logLines.Add("Admin     : $isAdmin")
$logLines.Add("Total Freed : $(Format-Size $totalFreed)")
$logLines.Add("")
$logLines.Add("=== Steps ===")
foreach ($line in $global:VTG_Log) { $logLines.Add($line) }
$logLines.Add("")
$logLines.Add("=== Post Cleanup ===")
$logLines.Add("Drive C Free : $(Format-Size ([long](Get-PSDrive C -ErrorAction SilentlyContinue).Free))")
$logLines.Add("Drive D Free : $(Format-Size ([long](Get-PSDrive D -ErrorAction SilentlyContinue).Free))")

$logLines | Out-File -FilePath $logFile -Encoding UTF8

Write-Host ""
Paint   "  Log saved : " "Gray"
PaintLine $logFile "Blue"
Write-Host ""
Write-Divider
PaintLine "                  by VinTheGreat - CleanDisk v1.0" "Gray"
Write-Divider
Write-Host ""
