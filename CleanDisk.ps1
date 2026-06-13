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

# Ensure UTF8 output encoding for modern Unicode icons to prevent any rendering issues
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ==============================================================
#  BLOCK & BULLET CHARACTERS
# ==============================================================
$script:BLK        = [string][char]0x2588   # Solid Block: █ (used for banners)
$script:LITE       = [string][char]0x2591   # Light shade: ░
$script:LARR       = [string][char]0x25B6   # Arrow:       ▶
$script:TICK       = [string][char]0x2714   # Check:       ✔
$script:BULL       = [string][char]0x25CF   # Bullet:      ●
$script:BAR_FILL   = [string][char]0x25CF   # Filled:      ●
$script:BAR_EMPTY  = [string][char]0x25CB   # Empty:       ○
$script:LINE_CHAR  = [string][char]0x2501   # Heavy Line:  ━
$script:LINE_LIGHT = [string][char]0x2500   # Light Line:  ─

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
        DarkCyan = [ConsoleColor]::DarkCyan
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
#  PADDING HELPER (Ensures perfect vertical alignment)
# ==============================================================
function Get-PaddedLabel {
    param([string]$Label, [int]$TargetWidth = 32)
    $clean = $Label
    if ($clean.Length -lt $TargetWidth) {
        return $clean + ("." * ($TargetWidth - $clean.Length))
    }
    return $clean.Substring(0, $TargetWidth)
}

# ==============================================================
#  BULLET PROGRESS BAR (Single line execution)
# ==============================================================
function Write-AnimatedBar {
    param(
        [string]$Prefix,
        [int]$Percent,
        [int]$Width    = 20,
        [string]$Status = ""
    )
    $fill  = [int](($Percent / 100) * $Width)
    $empty = $Width - $fill

    Write-Host "`r$Prefix" -NoNewline

    # Filled - Cyan
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Cyan
    Write-Host ($script:BAR_FILL * $fill) -NoNewline

    # Empty - Dark Gray
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
    Write-Host ($script:BAR_EMPTY * $empty) -NoNewline

    # Percentage
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Yellow
    Write-Host (" {0,3}%" -f $Percent) -NoNewline

    # Status / Info
    if ($Status) {
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
        Write-Host "  $Status" -NoNewline
    }

    # Clean trail characters
    Write-Host (" " * 8) -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
}

# ==============================================================
#  SPINNER (Runs in background runspace)
# ==============================================================
function Start-Spinner {
    param(
        [string]$Prefix,
        [int]$StepPct,
        [string]$FillChar,
        [string]$EmptyChar
    )
    $script:SpinnerActive = $true

    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $rs.SessionStateProxy.SetVariable('prefix',    $Prefix)
    $rs.SessionStateProxy.SetVariable('pct',       $StepPct)
    $rs.SessionStateProxy.SetVariable('fill',      $FillChar)
    $rs.SessionStateProxy.SetVariable('empty',     $EmptyChar)
    $rs.SessionStateProxy.SetVariable('active',    ([ref]$script:SpinnerActive))

    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
        $frames = @('|', '/', '-', '\')
        $dots   = @('   ', '.  ', '.. ', '...')
        $width  = 20
        $fCount = [int](($pct / 100) * $width)
        $eCount = $width - $fCount
        $i      = 0

        while ($active.Value) {
            $frame = $frames[$i % 4]
            $dot   = $dots[[int]($i / 2) % 4]

            Write-Host "`r$prefix" -NoNewline
            
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Cyan
            Write-Host ($fill * $fCount) -NoNewline
            
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
            Write-Host ($empty * $eCount) -NoNewline
            
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Yellow
            Write-Host (" {0,3}%" -f $pct) -NoNewline
            
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
            Write-Host " | $frame Cleaning$dot       " -NoNewline
            
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
            Start-Sleep -Milliseconds 90
            $i++
        }
    })

    $script:SpinnerPS     = $ps
    $script:SpinnerRS     = $rs
    $script:SpinnerHandle = $ps.BeginInvoke()
}

function Stop-Spinner {
    $script:SpinnerActive = $false
    Start-Sleep -Milliseconds 200
    try {
        $script:SpinnerPS.Stop()
        $script:SpinnerRS.Close()
        $script:SpinnerRS.Dispose()
        $script:SpinnerPS.Dispose()
    } catch {}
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
#  SECTION HEADER
# ==============================================================
function Write-Section {
    param([string]$Title, [string]$Color = 'Blue')
    Write-Host ""
    PaintLine ("  " + ($script:LINE_CHAR * 56)) $Color
    Paint "  $($script:LARR) " $Color
    PaintLine $Title 'White'
    PaintLine ("  " + ($script:LINE_CHAR * 56)) $Color
    Write-Host ""
}

# ==============================================================
#  STEP RUNNER (Single-line bullet tracker execution)
# ==============================================================
$global:VTG_Log = [System.Collections.Generic.List[string]]::new()

function Run-Step {
    param(
        [int]$Step,
        [int]$Total,
        [string]$Label,
        [scriptblock]$Action
    )

    $stepPct = [int](($Step / $Total) * 100)
    $padded  = Get-PaddedLabel -Label $Label -TargetWidth 30
    $prefix  = "  [{0,2}/{1,2}] {2} " -f $Step, $Total, $padded

    # --- Render initial bar ---
    Write-AnimatedBar -Prefix $prefix -Percent $stepPct -Width 20

    # --- Start Spinner ---
    Start-Spinner -Prefix $prefix -StepPct $stepPct -FillChar $script:BAR_FILL -EmptyChar $script:BAR_EMPTY

    # --- Run work ---
    $result = [long]0
    try {
        $raw = & $Action
        if ($null -ne $raw) { $result = [long]$raw }
    }
    catch {}

    # --- Stop Spinner ---
    Stop-Spinner

    # --- Animate Fill to 100% ---
    $barWidth = 20
    $startFill = [int](($stepPct / 100) * $barWidth)
    for ($f = $startFill; $f -le $barWidth; $f++) {
        $pct  = [int](($f / $barWidth) * 100)
        $empt = $barWidth - $f
        Write-Host "`r$prefix" -NoNewline
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Green
        Write-Host ($script:BAR_FILL * $f) -NoNewline
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
        Write-Host ($script:BAR_EMPTY * $empt) -NoNewline
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Yellow
        Write-Host (" {0,3}%" -f 100) -NoNewline
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
        Start-Sleep -Milliseconds 12
    }

    # --- Final Done Status ---
    $sizeStr = Format-Size $result
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Green
    Write-Host " | $($script:TICK) Done " -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Cyan
    Write-Host "($sizeStr)"
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White

    $global:VTG_Log.Add("  [$Step/$Total] $Label => $sizeStr")
    return $result
}

# ==============================================================
#  DRIVE BAR (Disk usage display)
# ==============================================================
function Write-DriveBar {
    param([long]$Used, [long]$Total, [string]$Letter)
    $width  = 20
    $pct    = if ($Total -gt 0) { [int](($Used / $Total) * 100) } else { 0 }
    $fill   = [int](($pct / 100) * $width)
    $empty  = $width - $fill

    $barColor = if ($pct -ge 85) { [ConsoleColor]::Red }
                elseif ($pct -ge 70) { [ConsoleColor]::Yellow }
                else { [ConsoleColor]::Cyan }

    Paint    "  Drive $Letter " "Cyan"
    $Host.UI.RawUI.ForegroundColor = $barColor
    Write-Host ($script:BAR_FILL * $fill) -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
    Write-Host ($script:BAR_EMPTY * $empty) -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Yellow
    Write-Host (" {0,3}%  " -f $pct) -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
    Paint (Format-Size ($Total - $Used)) "Green"
    Paint " free / " "Gray"
    PaintLine (Format-Size $Total) "Gray"
}

# ==============================================================
#  BANNER
# ==============================================================
Clear-Host
Write-Host ""
$line = $script:LINE_CHAR * 58
PaintLine "  $line" "Blue"
Paint     "  $($script:LINE_CHAR)$($script:LINE_CHAR)  " "Blue"
Paint     "VinTheGreat  " "Cyan"
Paint     "CLEANDISK" "White"
Paint     "  v1.0" "DarkCyan"
PaintLine ("  " + " " * 22 + $script:LINE_CHAR + $script:LINE_CHAR) "Blue"
Paint     "  $($script:LINE_CHAR)$($script:LINE_CHAR)  " "Blue"
Paint     "Windows Disk Cleaner  " "Gray"
Paint     "C: & D:" "Cyan"
PaintLine ("  " + " " * 20 + $script:LINE_CHAR + $script:LINE_CHAR) "Blue"
Paint     "  $($script:LINE_CHAR)$($script:LINE_CHAR)  " "Blue"
Paint     "                                by " "Gray"
Paint     "VinTheGreat" "Yellow"
PaintLine ("  " + " " * 7 + $script:LINE_CHAR + $script:LINE_CHAR) "Blue"
PaintLine "  $line" "Blue"
Write-Host ""

# ==============================================================
#  ADMIN CHECK
# ==============================================================
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if ($isAdmin) {
    Paint   "  $($script:TICK) " "Green"
    PaintLine "Running as Administrator  --  Full access granted." "White"
} else {
    Paint   "  ! " "Yellow"
    PaintLine "NOT running as Administrator  --  some paths may be skipped." "Yellow"
}

if ($DryRun) {
    Write-Host ""
    Paint   "  [ " "Yellow"
    Paint   "DRY RUN" "Yellow"
    PaintLine " ]  Simulation only -- no files will be deleted." "Gray"
}

# ==============================================================
#  DISK STATUS BEFORE
# ==============================================================
Write-Host ""
PaintLine "  --------------------------------------------------------" "DarkCyan"
PaintLine "   DISK STATUS BEFORE CLEANUP" "White"
PaintLine "  --------------------------------------------------------" "DarkCyan"
Write-Host ""

$drivesBefore = @{}
foreach ($letter in @('C', 'D')) {
    $drv = Get-PSDrive $letter -ErrorAction SilentlyContinue
    if ($null -eq $drv) { continue }
    $free  = [long]$drv.Free
    $used  = [long]$drv.Used
    $total = $used + $free
    $drivesBefore[$letter] = $free
    Write-DriveBar -Used $used -Total $total -Letter $letter
}

Write-Host ""
PaintLine "  --------------------------------------------------------" "DarkCyan"

# ==============================================================
#  CONFIRM
# ==============================================================
if (-not $Force -and -not $DryRun) {
    Write-Host ""
    Paint "  Press ENTER to start, or Ctrl+C to cancel ... " "Yellow"
    $null = Read-Host
}

$totalFreed = [long]0
$step       = 0
$steps      = 21

# ==============================================================
#  DRIVE C - CLEANUP
# ==============================================================
Write-Section "DRIVE C  --  System Cleanup" "Blue"

# 1. Windows Temp
$step++
$totalFreed += Run-Step $step $steps "Windows Temp Files" {
    $sz = Get-FolderBytes "C:\Windows\Temp"
    Clear-Folder "C:\Windows\Temp"
    $sz
}

# 2. User Temp
$step++
$totalFreed += Run-Step $step $steps "User Temp Files" {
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
$totalFreed += Run-Step $step $steps "Windows Log Files" {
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
$totalFreed += Run-Step $step $steps "Windows Error Reports" {
    $p  = "C:\ProgramData\Microsoft\Windows\WER"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 9. Recent Shortcuts
$step++
$totalFreed += Run-Step $step $steps "Recent Shortcuts" {
    $p  = Join-Path $env:APPDATA "Microsoft\Windows\Recent"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 10. INetCache
$step++
$totalFreed += Run-Step $step $steps "Internet Cache" {
    $p  = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\INetCache"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 11. Spotify Cache
$step++
$totalFreed += Run-Step $step $steps "Spotify Cache" {
    $p = Join-Path $env:LOCALAPPDATA "Spotify\Storage"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 12. Discord Cache
$step++
$totalFreed += Run-Step $step $steps "Discord Cache" {
    $p1 = Join-Path $env:APPDATA "discord\Cache"
    $p2 = Join-Path $env:APPDATA "discord\Code Cache"
    $sz = (Get-FolderBytes $p1) + (Get-FolderBytes $p2)
    Clear-Folder $p1
    Clear-Folder $p2
    $sz
}

# 13. npm Cache
$step++
$totalFreed += Run-Step $step $steps "npm Cache" {
    $p1 = Join-Path $env:APPDATA "npm-cache"
    $p2 = Join-Path $env:USERPROFILE ".npm"
    $sz = (Get-FolderBytes $p1) + (Get-FolderBytes $p2)
    Clear-Folder $p1
    Clear-Folder $p2
    $sz
}

# 14. pip Cache
$step++
$totalFreed += Run-Step $step $steps "pip Cache" {
    $p = Join-Path $env:LOCALAPPDATA "pip\Cache"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 15. NuGet Cache
$step++
$totalFreed += Run-Step $step $steps "NuGet Cache" {
    $p1 = Join-Path $env:LOCALAPPDATA "NuGet\v3-cache"
    $p2 = Join-Path $env:USERPROFILE ".nuget\packages"
    $sz = (Get-FolderBytes $p1) + (Get-FolderBytes $p2)
    Clear-Folder $p1
    Clear-Folder $p2
    $sz
}

# 16. Go Build Cache
$step++
$totalFreed += Run-Step $step $steps "Go Build Cache" {
    $p = Join-Path $env:LOCALAPPDATA "go-build"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 17. Windows Update Downloads
$step++
$totalFreed += Run-Step $step $steps "Windows Update Downloads" {
    $p = "C:\Windows\SoftwareDistribution\Download"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 18. Windows Prefetch Cache
$step++
$totalFreed += Run-Step $step $steps "Windows Prefetch Cache" {
    $p = "C:\Windows\Prefetch"
    $sz = Get-FolderBytes $p
    Clear-Folder $p
    $sz
}

# 19. Recycle Bin C
$step++
$totalFreed += Run-Step $step $steps "Recycle Bin (Drive C)" {
    $sz = [long]0
    try {
        $shell = New-Object -ComObject Shell.Application
        $rb    = $shell.Namespace(0xA)
        foreach ($item in $rb.Items()) {
            try { $sz += [long]$item.Size } catch {}
        }
    } catch {}
    if (-not $DryRun) {
        try { Clear-RecycleBin -DriveLetter C -Force -ErrorAction SilentlyContinue } catch {}
    }
    $sz
}

# ==============================================================
#  DRIVE D - CLEANUP
# ==============================================================
if (-not $SkipD) {
    Write-Section "DRIVE D  --  Data Cleanup" "Magenta"

    # 20. *.tmp on D
    $step++
    $totalFreed += Run-Step $step $steps "Temp Files (Drive D)" {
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

    # 21. .DS_Store + Recycle Bin D
    $step++
    $totalFreed += Run-Step $step $steps "Mac Leftovers (.DS_Store)" {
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
        PaintLine "  --------------------------------------------------------" "Magenta"
        Paint     "  " "Magenta"
        Paint     "OPTIONAL " "Yellow"
        PaintLine "Gradle Build Cache" "White"
        Paint     "  Path : " "Gray"; PaintLine $gradlePath "DarkCyan"
        Paint     "  Size : " "Gray"; PaintLine $gSizeStr "Cyan"
        Paint     "  Warn : " "Gray"; PaintLine "Deleting forces re-download on next Android build." "Yellow"
        PaintLine "  --------------------------------------------------------" "Magenta"

        $ans = 'n'
        if ($Force) { $ans = 'y' }
        else {
            Write-Host ""
            Paint "  Hapus Gradle Cache? [y/N]: " "Yellow"
            $ans = (Read-Host).Trim().ToLower()
        }

        if ($ans -eq 'y') {
            $steps++
            $step++
            $totalFreed += Run-Step $step $steps "Gradle Build Cache" {
                $sz = Get-FolderBytes $gradlePath
                Clear-Folder $gradlePath
                $sz
            }
        } else {
            Paint   "  -- " "Gray"
            PaintLine "Gradle Cache skipped." "Gray"
        }
    }
}

# ==============================================================
#  FINAL OVERALL PROGRESS BAR
# ==============================================================
Write-Host ""
Write-Host ""
PaintLine "  --------------------------------------------------------" "Green"

Paint "  " "White"
for ($f = 0; $f -le 56; $f++) {
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Green
    Write-Host ($script:BULL) -NoNewline
    Start-Sleep -Milliseconds 8
}
Write-Host ""

Paint     "  " "Green"
Paint     "CLEANUP COMPLETE! " "Green"
Paint     "-- Total freed: " "White"
PaintLine (Format-Size $totalFreed) "Cyan"
PaintLine "  --------------------------------------------------------" "Green"

# ==============================================================
#  DISK STATUS AFTER
# ==============================================================
Write-Host ""
PaintLine "   DISK STATUS AFTER CLEANUP" "White"
Write-Host ""

foreach ($letter in @('C', 'D')) {
    $drv = Get-PSDrive $letter -ErrorAction SilentlyContinue
    if ($null -eq $drv) { continue }
    $free   = [long]$drv.Free
    $used   = [long]$drv.Used
    $total  = $used + $free
    Write-DriveBar -Used $used -Total $total -Letter $letter
    if ($drivesBefore.ContainsKey($letter)) {
        $gained = $free - $drivesBefore[$letter]
        if ($gained -gt 0) {
            Paint   "          (+" "Green"
            Paint   (Format-Size $gained) "Green"
            PaintLine " reclaimed)" "Green"
        } else { Write-Host "" }
    } else { Write-Host "" }
}

if ($DryRun) {
    Write-Host ""
    Paint   "  [ DRY RUN ] " "Yellow"
    PaintLine "No actual files were deleted." "Gray"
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
foreach ($l in $global:VTG_Log) { $logLines.Add($l) }
$logLines.Add("")
$logLines.Add("=== Post Cleanup ===")
$logLines.Add("Drive C Free : $(Format-Size ([long](Get-PSDrive C -ErrorAction SilentlyContinue).Free))")
$logLines.Add("Drive D Free : $(Format-Size ([long](Get-PSDrive D -ErrorAction SilentlyContinue).Free))")
$logLines | Out-File -FilePath $logFile -Encoding UTF8

Write-Host ""
Paint   "  Log : " "Gray"
PaintLine $logFile "DarkCyan"
Write-Host ""
PaintLine "  --------------------------------------------------------" "DarkCyan"
PaintLine "                  by VinTheGreat  --  CleanDisk v1.0" "Gray"
PaintLine "  --------------------------------------------------------" "DarkCyan"
Write-Host ""
