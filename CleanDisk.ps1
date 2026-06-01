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
#  BLOCK CHARACTERS (runtime-generated, no encoding issues)
#  Cast to [string] so PowerShell allows string * int multiplication
# ==============================================================
$script:BLK  = [string][char]0x2588   # Full block:  █
$script:LITE = [string][char]0x2591   # Light shade: ░
$script:LARR = [string][char]0x25B6   # Arrow:       ▶
$script:TICK = [string][char]0x2714   # Check:       ✔
$script:BULL = [string][char]0x25CF   # Bullet:      ●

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
#  ANIMATED PROGRESS BAR  (renders on a single line, in-place)
#  Looks like: ████████████████░░░░░░░░  64%
# ==============================================================
function Write-AnimatedBar {
    param(
        [int]$Percent,
        [int]$Width    = 40,
        [string]$Label = ""
    )
    $fill  = [int](($Percent / 100) * $Width)
    $empty = $Width - $fill
    $bar   = ($script:BLK * $fill) + ($script:LITE * $empty)

    Write-Host "`r  " -NoNewline

    # Filled portion - cyan
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Cyan
    Write-Host ($script:BLK * $fill) -NoNewline

    # Empty portion - dark gray
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
    Write-Host ($script:LITE * $empty) -NoNewline

    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
    Write-Host "  " -NoNewline

    # Percentage
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Yellow
    Write-Host ("{0,3}%" -f $Percent) -NoNewline

    # Optional label (spinner / status)
    if ($Label) {
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
        Write-Host "  $Label" -NoNewline
    }

    # Pad to erase leftover characters
    Write-Host ("  " * 5) -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
}

# ==============================================================
#  SPINNER (runs in a background runspace while work executes)
# ==============================================================
function Start-Spinner {
    param([int]$StepPct)
    $script:SpinnerActive = $true

    # Pass everything as variables into the runspace (no $script: sharing)
    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $rs.SessionStateProxy.SetVariable('pct',    $StepPct)
    $rs.SessionStateProxy.SetVariable('blk',    $script:BLK)   # already [string]
    $rs.SessionStateProxy.SetVariable('lite',   $script:LITE)  # already [string]
    $rs.SessionStateProxy.SetVariable('active', ([ref]$script:SpinnerActive))

    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
        $frames = @('|', '/', '-', '\')
        $dots   = @('   ', '.  ', '.. ', '...')
        $width  = 40
        $fill   = [int](($pct / 100) * $width)
        $empty  = $width - $fill
        $i      = 0

        while ($active.Value) {
            $frame = $frames[$i % 4]
            $dot   = $dots[[int]($i / 2) % 4]

            Write-Host "`r  " -NoNewline
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Cyan
            Write-Host ($blk * $fill) -NoNewline
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
            Write-Host ($lite * $empty) -NoNewline
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
            Write-Host '  ' -NoNewline
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Yellow
            Write-Host ("{0,3}%" -f $pct) -NoNewline
            $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
            Write-Host "  $frame Cleaning$dot        " -NoNewline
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
    PaintLine ("  " + ($script:BLK * 56)) $Color
    Paint "  $($script:LARR) " $Color
    PaintLine $Title 'White'
    PaintLine ("  " + ($script:BLK * 56)) $Color
    Write-Host ""
}

# ==============================================================
#  STEP RUNNER  (the core UI loop)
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

    # --- Print step header ---
    Write-Host ""
    Paint   "  " "Gray"
    Paint   "[$Step/$Total] " "DarkCyan"
    PaintLine $Label "White"

    # --- Show initial bar at step% ---
    Write-AnimatedBar -Percent $stepPct -Width 40
    Write-Host ""

    # --- Start spinner animation ---
    Start-Spinner -StepPct $stepPct

    # --- Run actual work ---
    $result = [long]0
    try {
        $raw = & $Action
        if ($null -ne $raw) { $result = [long]$raw }
    }
    catch {}

    # --- Stop spinner ---
    Stop-Spinner

    # --- Animate bar filling to 100% for this step ---
    $barWidth = 40
    $startFill = [int](($stepPct / 100) * $barWidth)
    for ($f = $startFill; $f -le $barWidth; $f++) {
        $pct  = [int](($f / $barWidth) * 100)
        $empt = $barWidth - $f
        Write-Host "`r  " -NoNewline
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Green
        Write-Host ($script:BLK * $f) -NoNewline
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
        Write-Host ($script:LITE * $empt) -NoNewline
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Yellow
        Write-Host ("  {0,3}%  " -f 100) -NoNewline
        $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
        Start-Sleep -Milliseconds 6
    }

    # --- Final done line ---
    $sizeStr = Format-Size $result
    Write-Host ""
    Paint   "  $($script:TICK) Done" "Green"
    Paint   " -- Freed: " "Gray"
    PaintLine $sizeStr "Cyan"

    $global:VTG_Log.Add("  [$Step/$Total] $Label => $sizeStr")
    return $result
}

# ==============================================================
#  DRIVE BAR  (for disk usage display)
# ==============================================================
function Write-DriveBar {
    param([long]$Used, [long]$Total, [string]$Letter)
    $width  = 36
    $pct    = if ($Total -gt 0) { [int](($Used / $Total) * 100) } else { 0 }
    $fill   = [int](($pct / 100) * $width)
    $empty  = $width - $fill

    # Color: green < 70%, yellow < 85%, red >= 85%
    $barColor = if ($pct -ge 85) { [ConsoleColor]::Red }
                elseif ($pct -ge 70) { [ConsoleColor]::Yellow }
                else { [ConsoleColor]::Cyan }

    Paint    "  Drive $Letter " "Cyan"
    $Host.UI.RawUI.ForegroundColor = $barColor
    Write-Host ($script:BLK * $fill) -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::DarkGray
    Write-Host ($script:LITE * $empty) -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Yellow
    Write-Host ("  {0}%" -f $pct) -NoNewline
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::White
    Write-Host "  " -NoNewline
    Paint (Format-Size ($Total - $Used)) "Green"
    Paint " free / " "Gray"
    PaintLine (Format-Size $Total) "Gray"
}

# ==============================================================
#  BANNER
# ==============================================================
Clear-Host
Write-Host ""
$line = $script:BLK * 58
PaintLine "  $line" "Blue"
Paint     "  $($script:BLK)$($script:BLK)  " "Blue"
Paint     "VinTheGreat  " "Cyan"
Paint     "CLEANDISK" "White"
Paint     "  v1.0" "DarkCyan"
PaintLine ("  " + " " * 22 + $script:BLK + $script:BLK) "Blue"
Paint     "  $($script:BLK)$($script:BLK)  " "Blue"
Paint     "Windows Disk Cleaner  " "Gray"
Paint     "C: & D:" "Cyan"
PaintLine ("  " + " " * 20 + $script:BLK + $script:BLK) "Blue"
Paint     "  $($script:BLK)$($script:BLK)  " "Blue"
Paint     "                                by " "Gray"
Paint     "VinTheGreat" "Yellow"
PaintLine ("  " + " " * 7 + $script:BLK + $script:BLK) "Blue"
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
$steps      = 13

# ==============================================================
#  DRIVE C - CLEANUP
# ==============================================================
Write-Section "DRIVE C  --  System Cleanup" "Blue"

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
$totalFreed += Run-Step $step $steps "Recycle Bin  --  Drive C" {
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
            $totalFreed += Run-Step $step $steps "Gradle Build Cache (~/.gradle/caches)" {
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
#  FINAL OVERALL PROGRESS BAR  (all steps done = 100%)
# ==============================================================
Write-Host ""
Write-Host ""
PaintLine "  --------------------------------------------------------" "Green"

Paint "  " "White"
for ($f = 0; $f -le 56; $f++) {
    $Host.UI.RawUI.ForegroundColor = [ConsoleColor]::Green
    Write-Host ($script:BLK) -NoNewline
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
