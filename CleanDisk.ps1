# VinTheGreat CleanDisk v2.0 (Windows PowerShell 5.1+)
param(
    [switch]$DryRun,
    [switch]$Force,
    [switch]$SkipD,
    [switch]$Deep,
    [string[]]$Category,
    [switch]$Scan,
    [switch]$OptimizeWindows,
    [switch]$SelfTest
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$script:Version = '2.0'
$script:ContentWidth = 86

# Build Unicode glyphs from codepoints so PowerShell 5.1 renders them regardless of file BOM.
$script:G = @{
    TL   = [string][char]0x250C
    TR   = [string][char]0x2510
    BL   = [string][char]0x2514
    BR   = [string][char]0x2518
    H    = [string][char]0x2500
    V    = [string][char]0x2502
    LT   = [string][char]0x251C
    RT   = [string][char]0x2524
    FILL = [string][char]0x2588
    EMPT = [string][char]0x2591
    OK   = [string][char]0x2713
    DOT  = [string][char]0x00B7
    ARR  = [string][char]0x25B8
}

# Embedded .NET I/O skips NTFS reparse points to avoid junction loops and handles read-only files.
if (-not ([System.Management.Automation.PSTypeName]'CleanDiskIO').Type) {
    Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Collections.Generic;

public static class CleanDiskIO {
    public static long GetDirSize(string path) {
        if (string.IsNullOrEmpty(path) || !Directory.Exists(path)) return 0;
        long total = 0;
        var stack = new Stack<string>();
        stack.Push(path);
        while (stack.Count > 0) {
            string current = stack.Pop();
            try {
                var di = new DirectoryInfo(current);
                if ((di.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                foreach (var f in di.EnumerateFiles()) {
                    try { total += f.Length; } catch {}
                }
                foreach (var d in di.EnumerateDirectories()) {
                    try {
                        if ((d.Attributes & FileAttributes.ReparsePoint) == 0)
                            stack.Push(d.FullName);
                    } catch {}
                }
            } catch {}
        }
        return total;
    }

    public static void ClearDirContents(string path, bool removeRoot) {
        if (string.IsNullOrEmpty(path) || !Directory.Exists(path)) return;
        var rootInfo = new DirectoryInfo(path);
        if ((rootInfo.Attributes & FileAttributes.ReparsePoint) != 0) return;

        var walk = new Stack<string>();
        var dirs = new Stack<string>();
        walk.Push(path);
        while (walk.Count > 0) {
            string current = walk.Pop();
            try {
                var di = new DirectoryInfo(current);
                if ((di.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                foreach (var f in di.EnumerateFiles()) {
                    try {
                        if ((f.Attributes & FileAttributes.ReadOnly) != 0)
                            f.Attributes &= ~FileAttributes.ReadOnly;
                        f.Delete();
                    } catch {}
                }
                foreach (var d in di.EnumerateDirectories()) {
                    try {
                        if ((d.Attributes & FileAttributes.ReparsePoint) == 0) {
                            walk.Push(d.FullName);
                            dirs.Push(d.FullName);
                        }
                    } catch {}
                }
            } catch {}
        }

        while (dirs.Count > 0) {
            string d = dirs.Pop();
            try {
                var di = new DirectoryInfo(d);
                if ((di.Attributes & FileAttributes.ReadOnly) != 0)
                    di.Attributes &= ~FileAttributes.ReadOnly;
                Directory.Delete(d, false);
            } catch {}
        }

        if (removeRoot) {
            try { Directory.Delete(path, false); } catch {}
        }
    }

    public static List<Tuple<long, string>> FindFiles(string root, string searchPattern, string[] excludeSubstrings, bool recursive) {
        var results = new List<Tuple<long, string>>();
        if (string.IsNullOrEmpty(root) || !Directory.Exists(root)) return results;
        var stack = new Stack<string>();
        stack.Push(root);
        while (stack.Count > 0) {
            string current = stack.Pop();
            try {
                var di = new DirectoryInfo(current);
                if ((di.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                foreach (var f in di.EnumerateFiles(searchPattern)) {
                    try { results.Add(Tuple.Create(f.Length, f.FullName)); } catch {}
                }
                if (recursive) {
                    foreach (var d in di.EnumerateDirectories()) {
                        try {
                            if ((d.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                            bool skip = false;
                            if (excludeSubstrings != null) {
                                foreach (var ex in excludeSubstrings) {
                                    if (!string.IsNullOrEmpty(ex) && d.FullName.IndexOf(ex, StringComparison.OrdinalIgnoreCase) >= 0) {
                                        skip = true;
                                        break;
                                    }
                                }
                            }
                            if (!skip) stack.Push(d.FullName);
                        } catch {}
                    }
                }
            } catch {}
        }
        return results;
    }

    public static List<Tuple<long, string>> FindNamedDirs(string root, string[] names, long minBytes, int maxDepth, string[] excludePrefixes) {
        var results = new List<Tuple<long, string>>();
        if (string.IsNullOrEmpty(root) || !Directory.Exists(root)) return results;
        var nameSet = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var n in names) nameSet.Add(n);

        var stack = new Stack<Tuple<string, int>>();
        stack.Push(Tuple.Create(root, 0));
        while (stack.Count > 0) {
            var item = stack.Pop();
            string current = item.Item1;
            int depth = item.Item2;
            try {
                var di = new DirectoryInfo(current);
                if (depth > 0 && (di.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                foreach (var d in di.EnumerateDirectories()) {
                    try {
                        if ((d.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                        bool skip = false;
                        if (excludePrefixes != null) {
                            foreach (var ex in excludePrefixes) {
                                if (!string.IsNullOrEmpty(ex) && d.FullName.StartsWith(ex, StringComparison.OrdinalIgnoreCase)) {
                                    skip = true;
                                    break;
                                }
                            }
                        }
                        if (skip) continue;
                        if (nameSet.Contains(d.Name)) {
                            long sz = GetDirSize(d.FullName);
                            if (sz >= minBytes) results.Add(Tuple.Create(sz, d.FullName));
                        } else if (depth < maxDepth) {
                            stack.Push(Tuple.Create(d.FullName, depth + 1));
                        }
                    } catch {}
                }
            } catch {}
        }
        return results;
    }

    public static List<Tuple<long, string>> FindLargeFiles(string root, long minBytes, int maxDepth, string[] excludePrefixes) {
        var results = new List<Tuple<long, string>>();
        if (string.IsNullOrEmpty(root) || !Directory.Exists(root)) return results;
        var stack = new Stack<Tuple<string, int>>();
        stack.Push(Tuple.Create(root, 0));
        while (stack.Count > 0) {
            var item = stack.Pop();
            string current = item.Item1;
            int depth = item.Item2;
            try {
                var di = new DirectoryInfo(current);
                if (depth > 0 && (di.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                foreach (var f in di.EnumerateFiles()) {
                    try {
                        if (f.Length >= minBytes)
                            results.Add(Tuple.Create(f.Length, f.FullName));
                    } catch {}
                }
                if (depth < maxDepth) {
                    foreach (var d in di.EnumerateDirectories()) {
                        try {
                            if ((d.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                            bool skip = false;
                            if (excludePrefixes != null) {
                                foreach (var ex in excludePrefixes) {
                                    if (!string.IsNullOrEmpty(ex) && d.FullName.StartsWith(ex, StringComparison.OrdinalIgnoreCase)) {
                                        skip = true;
                                        break;
                                    }
                                }
                            }
                            if (!skip) stack.Push(Tuple.Create(d.FullName, depth + 1));
                        } catch {}
                    }
                }
            } catch {}
        }
        return results;
    }
}
"@
}

function Format-Size {
    param([long]$Bytes)
    $abs = [Math]::Abs($Bytes)
    $sign = if ($Bytes -lt 0) { '-' } else { '' }
    if ($abs -ge 1073741824L) { return ("{0}{1:N2} GB" -f $sign, ($abs / 1073741824.0)) }
    if ($abs -ge 1048576L)    { return ("{0}{1:N2} MB" -f $sign, ($abs / 1048576.0)) }
    if ($abs -ge 1024L)       { return ("{0}{1:N1} KB" -f $sign, ($abs / 1024.0)) }
    return "{0}{1} B" -f $sign, $abs
}

function Test-SafeDeletePath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    if ($Path -match '\.\.') { return $false }

    try { $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\') }
    catch { return $false }

    if ($full -notmatch '^[A-Za-z]:\\.+') { return $false }

    $protectedExact = @(
        'C:\Windows',
        'C:\Windows\System32',
        'C:\Windows\SysWOW64',
        'C:\Program Files',
        'C:\Program Files (x86)',
        'C:\ProgramData',
        'C:\Users',
        ($env:USERPROFILE.TrimEnd('\')),
        ($env:APPDATA.TrimEnd('\')),
        ($env:LOCALAPPDATA.TrimEnd('\')),
        'D:\APPS',
        'D:\File penting'
    )
    foreach ($p in $protectedExact) {
        if ($full.Equals($p, [StringComparison]::OrdinalIgnoreCase)) { return $false }
    }

    # Block paths containing sensitive user state, Git repos, or bundled app dependencies.
    if ($full -match '\\\.git(\\|$)') { return $false }
    if ($full -match '^D:\\APPS\\.+\\node_modules(\\|$)') { return $false }
    if ($full -match '\\(WebStorage|IndexedDB|Local Storage)(\\|$)') { return $false }
    if ($full -match '\\(Code|Antigravity|Antigravity IDE|Kiro|Claude|Cursor)\\User(\\|$)') { return $false }
    if ($full -match '\\(Code|Antigravity|Antigravity IDE|Kiro)\\extensions(\\|$)') { return $false }
    if ($full -match '\\MetaQuotes\\Terminal\\[^\\]+\\(bases|MQL5)(\\|$)') { return $false }

    # Require at least 2 segments below drive root unless explicitly allowlisted.
    $allowSingleSegment = @('D:\WUDownloadCache')
    $isAllowlisted = $false
    foreach ($a in $allowSingleSegment) {
        if ($full.Equals($a, [StringComparison]::OrdinalIgnoreCase)) { $isAllowlisted = $true; break }
    }
    $segments = $full.Substring(3).Split('\') | Where-Object { $_ -ne '' }
    if (-not $isAllowlisted -and $segments.Count -lt 2) { return $false }

    if (Test-Path -LiteralPath $full) {
        try {
            $item = Get-Item -LiteralPath $full -Force -ErrorAction Stop
            if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { return $false }
        } catch { return $false }
    }

    return $true
}

function Remove-FileSafe {
    param([string]$FilePath)
    if (-not (Test-SafeDeletePath $FilePath)) { return }
    if ($DryRun) { return }
    try {
        $fi = New-Object System.IO.FileInfo($FilePath)
        if ($fi.Exists) {
            if ($fi.IsReadOnly) { $fi.IsReadOnly = $false }
            $fi.Delete()
        }
    } catch {}
}

function Clear-FolderSafe {
    param([string]$Path, [switch]$RemoveRoot)
    if (-not (Test-SafeDeletePath $Path)) { return }
    if ($DryRun) { return }
    [CleanDiskIO]::ClearDirContents($Path, [bool]$RemoveRoot)
}

function New-StepResult {
    param([long]$Before, [long]$After, [string]$Note = '')
    if ($DryRun) {
        return [PSCustomObject]@{
            Before = $Before
            After  = $Before
            Freed  = $Before
            Locked = [long]0
            Note   = $Note
        }
    }
    $freed = [Math]::Max([long]0, ($Before - $After))
    return [PSCustomObject]@{
        Before = $Before
        After  = $After
        Freed  = $freed
        Locked = $After
        Note   = $Note
    }
}

function Invoke-DirListCleanup {
    param(
        [string[]]$Paths,
        [switch]$RemoveRoot
    )
    $valid = @()
    foreach ($p in $Paths) {
        if (-not [string]::IsNullOrWhiteSpace($p) -and (Test-Path -LiteralPath $p) -and (Test-SafeDeletePath $p)) {
            $valid += $p
        }
    }
    if ($valid.Count -eq 0) { return (New-StepResult 0 0) }

    $before = [long]0
    foreach ($p in $valid) { $before += [CleanDiskIO]::GetDirSize($p) }
    if ($before -eq 0 -and -not $RemoveRoot) { return (New-StepResult 0 0) }

    if ($DryRun) { return (New-StepResult $before $before) }

    foreach ($p in $valid) { Clear-FolderSafe -Path $p -RemoveRoot:$RemoveRoot }

    $after = [long]0
    foreach ($p in $valid) {
        if (Test-Path -LiteralPath $p) { $after += [CleanDiskIO]::GetDirSize($p) }
    }
    return (New-StepResult $before $after)
}

function Invoke-FilePatternCleanup {
    param(
        [string]$Root,
        [string]$Pattern,
        [string[]]$ExcludeSubstrings = @(),
        [switch]$Recursive
    )
    if (-not (Test-Path -LiteralPath $Root)) { return (New-StepResult 0 0) }
    $matches = [CleanDiskIO]::FindFiles($Root, $Pattern, $ExcludeSubstrings, [bool]$Recursive)
    if ($matches.Count -eq 0) { return (New-StepResult 0 0) }

    $before = [long]0
    foreach ($m in $matches) { $before += $m.Item1 }
    if ($DryRun) { return (New-StepResult $before $before) }

    foreach ($m in $matches) { Remove-FileSafe $m.Item2 }

    $after = [long]0
    foreach ($m in $matches) {
        if (Test-Path -LiteralPath $m.Item2) {
            try { $after += (Get-Item -LiteralPath $m.Item2 -Force).Length } catch {}
        }
    }
    return (New-StepResult $before $after)
}

function Get-RecycleBinBytesForDrive {
    param([string]$DriveLetter)
    $total = [long]0
    try {
        $shell = New-Object -ComObject Shell.Application
        $rb = $shell.Namespace(0xA)
        $prefix = "{0}:\" -f $DriveLetter
        foreach ($item in $rb.Items()) {
            try {
                if ($item.Path -and $item.Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
                    $total += [long]$item.Size
                }
            } catch {}
        }
    } catch {}
    return $total
}

function Get-ChromiumProfileCacheDirs {
    param(
        [string]$UserDataDir,
        [string[]]$SubCacheNames,
        [switch]$IncludeServiceWorker,
        [switch]$IncludeSharedDict
    )
    $paths = [System.Collections.Generic.List[string]]::new()
    if (-not (Test-Path -LiteralPath $UserDataDir)) { return $paths }
    $profiles = Get-ChildItem -LiteralPath $UserDataDir -Directory -Force |
        Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile*' }
    foreach ($prof in $profiles) {
        foreach ($c in $SubCacheNames) {
            $cp = Join-Path $prof.FullName $c
            if (Test-Path -LiteralPath $cp) { $paths.Add($cp) }
        }
        if ($IncludeServiceWorker) {
            foreach ($sw in @('Service Worker\CacheStorage', 'Service Worker\ScriptCache')) {
                $sp = Join-Path $prof.FullName $sw
                if (Test-Path -LiteralPath $sp) { $paths.Add($sp) }
            }
        }
        if ($IncludeSharedDict) {
            $sd = Join-Path $prof.FullName 'Shared Dictionary\cache'
            if (Test-Path -LiteralPath $sd) { $paths.Add($sd) }
        }
    }
    return $paths
}

# Console painting helpers following DESIGN.md (Tactical Minimal)
function Paint {
    param([string]$Text, [ConsoleColor]$Color = [ConsoleColor]::White)
    $prev = $Host.UI.RawUI.ForegroundColor
    $Host.UI.RawUI.ForegroundColor = $Color
    Write-Host $Text -NoNewline
    $Host.UI.RawUI.ForegroundColor = $prev
}

function PaintLine {
    param([string]$Text, [ConsoleColor]$Color = [ConsoleColor]::White)
    Paint $Text $Color
    Write-Host ''
}

function Write-BoxTop {
    param([int]$Width = $script:ContentWidth)
    PaintLine ("  " + $script:G.TL + ($script:G.H * ($Width - 2)) + $script:G.TR) ([ConsoleColor]::DarkGray)
}

function Write-BoxMid {
    param([int]$Width = $script:ContentWidth)
    PaintLine ("  " + $script:G.LT + ($script:G.H * ($Width - 2)) + $script:G.RT) ([ConsoleColor]::DarkGray)
}

function Write-BoxBottom {
    param([int]$Width = $script:ContentWidth)
    PaintLine ("  " + $script:G.BL + ($script:G.H * ($Width - 2)) + $script:G.BR) ([ConsoleColor]::DarkGray)
}

function Write-Header {
    param([string]$ModeLabel, [bool]$IsAdmin, [string[]]$ExtraTags)
    $w = $script:ContentWidth
    $inner = $w - 4
    $now = Get-Date -Format 'yyyy-MM-dd HH:mm'

    Write-Host ''
    Write-BoxTop $w

    $leftTitle = "CLEANDISK v$($script:Version)"
    $privLabel = if ($IsAdmin) { 'ADMIN' } else { 'USER' }
    $privColor = if ($IsAdmin) { [ConsoleColor]::Green } else { [ConsoleColor]::Yellow }
    $modeColor = switch ($ModeLabel) {
        'DRY RUN' { [ConsoleColor]::Yellow }
        'SCAN'    { [ConsoleColor]::Cyan }
        default   { [ConsoleColor]::Green }
    }

    $tagText = if ($ExtraTags.Count -gt 0) { ' ' + ($ExtraTags -join ' ') } else { '' }
    $rightLen = $ModeLabel.Length + $tagText.Length + 3 + $privLabel.Length + 3 + $now.Length
    $padLen = [Math]::Max(2, $inner - $leftTitle.Length - $rightLen)

    Paint ("  " + $script:G.V + " ") ([ConsoleColor]::DarkGray)
    Paint $leftTitle ([ConsoleColor]::Cyan)
    Paint (" " * $padLen) ([ConsoleColor]::White)
    Paint $ModeLabel $modeColor
    if ($tagText) { Paint $tagText ([ConsoleColor]::Yellow) }
    Paint " | " ([ConsoleColor]::DarkGray)
    Paint $privLabel $privColor
    Paint " | " ([ConsoleColor]::DarkGray)
    Paint $now ([ConsoleColor]::DarkGray)
    PaintLine (" " + $script:G.V) ([ConsoleColor]::DarkGray)

    Write-BoxBottom $w

    if (-not $IsAdmin -and -not $Scan) {
        Paint "  ! " ([ConsoleColor]::Yellow)
        PaintLine "Running without Administrator privileges; Windows system caches may be locked." ([ConsoleColor]::Yellow)
    }
    if ($DryRun) {
        Paint "  ! " ([ConsoleColor]::Yellow)
        PaintLine "DRY RUN active: no files will be modified. Sizes shown are reclaimable estimates." ([ConsoleColor]::DarkGray)
    }
}

function Write-DriveBar {
    param([string]$Letter, [long]$Used, [long]$Total, [long]$DeltaBytes = 0, [switch]$ShowDelta)
    $barWidth = 24
    $pct = if ($Total -gt 0) { [Math]::Round(($Used / $Total) * 100.0, 1) } else { 0.0 }
    $fill = [Math]::Min($barWidth, [int][Math]::Round(($pct / 100.0) * $barWidth))
    $empty = $barWidth - $fill

    $barColor = if ($pct -ge 85) { [ConsoleColor]::Red }
                elseif ($pct -ge 70) { [ConsoleColor]::Yellow }
                else { [ConsoleColor]::Cyan }

    $free = $Total - $Used
    Paint ("  Drive {0}:  " -f $Letter) ([ConsoleColor]::White)
    Paint ($script:G.FILL * $fill) $barColor
    Paint ($script:G.EMPT * $empty) ([ConsoleColor]::DarkGray)
    Paint ("  {0,5:N1}%  " -f $pct) $barColor
    Paint ("{0,9}" -f (Format-Size $free)) ([ConsoleColor]::Green)
    Paint (" free / {0}" -f (Format-Size $Total)) ([ConsoleColor]::DarkGray)
    if ($ShowDelta -and $DeltaBytes -gt 0) {
        Paint ("  (+{0})" -f (Format-Size $DeltaBytes)) ([ConsoleColor]::Green)
    }
    Write-Host ''
}

function Write-CategoryHeader {
    param([string]$Title, [int]$Count = -1)
    Write-Host ''
    $displayMap = @{ DriveD = 'DRIVE D'; Dev = 'DEV & IDE' }
    $disp = if ($displayMap.ContainsKey($Title)) { $displayMap[$Title] } else { $Title.ToUpper() }
    $countSuffix = if ($Count -ge 0) { " ($Count)" } else { '' }
    $label = "  $($script:G.ARR) $disp$countSuffix"
    $rem = [Math]::Max(2, ($script:ContentWidth + 2) - $label.Length - 1)
    Paint $label ([ConsoleColor]::Cyan)
    PaintLine (" " + ($script:G.H * $rem)) ([ConsoleColor]::DarkGray)
}

function Write-StepLine {
    param(
        [int]$Index,
        [int]$Total,
        [string]$Name,
        [PSCustomObject]$Result,
        [double]$Seconds
    )
    $dispName = if ($Name.Length -gt 30) { $Name.Substring(0, 29) + '.' } else { $Name.PadRight(30) }
    $sizeStr = (Format-Size $Result.Freed).PadLeft(10)
    $timeStr = ("{0,5:N1}s" -f $Seconds)

    $marker = $script:G.DOT
    $mColor = [ConsoleColor]::DarkGray
    $nColor = [ConsoleColor]::DarkGray
    $sColor = [ConsoleColor]::DarkGray
    $lockStr = ''.PadRight(18)
    $lColor = [ConsoleColor]::DarkGray

    if ($DryRun) {
        if ($Result.Freed -gt 0) {
            $marker = $script:G.OK
            $mColor = [ConsoleColor]::Yellow
            $nColor = [ConsoleColor]::White
            $sColor = [ConsoleColor]::Cyan
        }
    } else {
        if ($Result.Freed -gt 0 -and $Result.Locked -eq 0) {
            $marker = $script:G.OK
            $mColor = [ConsoleColor]::Green
            $nColor = [ConsoleColor]::White
            $sColor = [ConsoleColor]::Green
        } elseif ($Result.Locked -gt 0) {
            $marker = '~'
            $mColor = [ConsoleColor]::Yellow
            $nColor = [ConsoleColor]::White
            $sColor = if ($Result.Freed -gt 0) { [ConsoleColor]::Green } else { [ConsoleColor]::DarkGray }
            $lockStr = ("{0} locked" -f (Format-Size $Result.Locked)).PadRight(18)
            $lColor = [ConsoleColor]::Yellow
        }
    }

    if ($Result.Note) {
        $lockStr = $Result.Note.PadRight(18).Substring(0, 18)
        $lColor = [ConsoleColor]::DarkGray
    }

    Write-Host "`r" -NoNewline
    Paint ("  {0} " -f $marker) $mColor
    Paint ("{0,2}/{1,-2}  " -f $Index, $Total) ([ConsoleColor]::DarkGray)
    Paint ("{0}  " -f $dispName) $nColor
    Paint ("{0}   " -f $sizeStr) $sColor
    Paint ("{0}  " -f $lockStr) $lColor
    PaintLine ("{0}   " -f $timeStr) ([ConsoleColor]::DarkGray)
}

function Get-TargetRegistry {
    return @(
        # --- System ---
        @{ Id='sys-win-temp'; Name='Windows Temp Files'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @('C:\Windows\Temp')
        }},
        @{ Id='sys-user-temp'; Name='User Temp Files'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @($env:TEMP)
        }},
        @{ Id='sys-win-logs'; Name='Windows Log Files'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-FilePatternCleanup -Root 'C:\Windows\Logs' -Pattern '*.log' -Recursive
        }},
        @{ Id='sys-crashdumps'; Name='Crash Dump Files'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @((Join-Path $env:LOCALAPPDATA 'CrashDumps'), 'C:\Windows\Minidump')
        }},
        @{ Id='sys-wer'; Name='Windows Error Reports'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @('C:\ProgramData\Microsoft\Windows\WER')
        }},
        @{ Id='sys-recent'; Name='Recent Shortcuts'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @((Join-Path $env:APPDATA 'Microsoft\Windows\Recent'))
        }},
        @{ Id='sys-inetcache'; Name='Internet Cache'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @((Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\INetCache'))
        }},
        @{ Id='sys-wu-download'; Name='Windows Update Downloads'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @('C:\Windows\SoftwareDistribution\Download')
        }},
        @{ Id='sys-prefetch'; Name='Windows Prefetch Cache'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @('C:\Windows\Prefetch')
        }},
        @{ Id='sys-thumbcache'; Name='Explorer Thumbnail Cache'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-FilePatternCleanup -Root (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer') -Pattern 'thumbcache_*.db'
        }},
        @{ Id='sys-gpu-shader'; Name='GPU Shader Caches'; Category='System'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @(
                (Join-Path $env:USERPROFILE 'AppData\LocalLow\Intel\ShaderCache'),
                (Join-Path $env:LOCALAPPDATA 'D3DSCache'),
                (Join-Path $env:LOCALAPPDATA 'NVIDIA\DXCache'),
                (Join-Path $env:LOCALAPPDATA 'NVIDIA\GLCache'),
                (Join-Path $env:LOCALAPPDATA 'AMD\DxCache')
            )
        }},
        @{ Id='sys-recycle-c'; Name='Recycle Bin (Drive C)'; Category='System'; Drive='C'; Tier='Safe'; Action={
            $before = Get-RecycleBinBytesForDrive 'C'
            if ($DryRun -or $before -eq 0) { return (New-StepResult $before $before) }
            try { Clear-RecycleBin -DriveLetter C -Force -ErrorAction SilentlyContinue } catch {}
            $after = Get-RecycleBinBytesForDrive 'C'
            New-StepResult $before $after
        }},

        # --- Browsers ---
        @{ Id='br-chrome'; Name='Google Chrome Cache'; Category='Browsers'; Drive='C'; Tier='Safe'; Action={
            $ud = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'
            $dirs = @(Get-ChromiumProfileCacheDirs -UserDataDir $ud `
                -SubCacheNames @('Cache', 'Code Cache', 'GPUCache', 'DawnGraphiteCache', 'DawnWebGPUCache') `
                -IncludeServiceWorker -IncludeSharedDict)
            $crx = Join-Path $ud 'component_crx_cache'
            if (Test-Path -LiteralPath $crx) { $dirs += $crx }
            Invoke-DirListCleanup $dirs
        }},
        @{ Id='br-edge'; Name='Microsoft Edge Cache'; Category='Browsers'; Drive='C'; Tier='Safe'; Action={
            $ud = Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data'
            $dirs = @(Get-ChromiumProfileCacheDirs -UserDataDir $ud `
                -SubCacheNames @('Cache', 'Code Cache', 'GPUCache', 'ShaderCache', 'GrShaderCache', 'GraphiteDawnCache') `
                -IncludeServiceWorker)
            foreach ($g in @('ShaderCache', 'GrShaderCache', 'GraphiteDawnCache')) {
                $gp = Join-Path $ud $g
                if (Test-Path -LiteralPath $gp) { $dirs += $gp }
            }
            Invoke-DirListCleanup $dirs
        }},
        @{ Id='br-firefox'; Name='Mozilla Firefox Cache'; Category='Browsers'; Drive='C'; Tier='Safe'; Action={
            $p = Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles'
            $dirs = @()
            if (Test-Path -LiteralPath $p) {
                $dirs = @(Get-ChildItem -LiteralPath $p -Directory -Force | ForEach-Object {
                    $c = Join-Path $_.FullName 'cache2'
                    if (Test-Path -LiteralPath $c) { $c }
                })
            }
            Invoke-DirListCleanup $dirs
        }},
        @{ Id='br-agy-profile'; Name='Antigravity Browser Cache'; Category='Browsers'; Drive='C'; Tier='Safe'; Action={
            $ud = Join-Path $env:USERPROFILE '.gemini\antigravity-browser-profile'
            $dirs = Get-ChromiumProfileCacheDirs -UserDataDir $ud `
                -SubCacheNames @('Cache', 'Code Cache', 'GPUCache', 'DawnGraphiteCache', 'DawnWebGPUCache') `
                -IncludeServiceWorker
            Invoke-DirListCleanup @($dirs)
        }},

        # --- Dev & IDE ---
        @{ Id='dev-ide-electron'; Name='IDE & Electron Caches'; Category='Dev'; Drive='C'; Tier='Safe'; Action={
            # Preserves User/, WebStorage/, IndexedDB/, and extensions/ across all listed apps.
            $apps = @('Antigravity', 'Antigravity IDE', 'Code', 'Kiro', 'Claude', 'Cursor')
            $subCaches = @('Cache', 'Code Cache', 'GPUCache', 'CachedData', 'CachedExtensionVSIXs', 'Crashpad', 'logs')
            $dirs = [System.Collections.Generic.List[string]]::new()
            foreach ($app in $apps) {
                $root = Join-Path $env:APPDATA $app
                if (-not (Test-Path -LiteralPath $root)) { continue }
                foreach ($sc in $subCaches) {
                    $p = Join-Path $root $sc
                    if (Test-Path -LiteralPath $p) { $dirs.Add($p) }
                }
                $partRoot = Join-Path $root 'Partitions'
                if (Test-Path -LiteralPath $partRoot) {
                    foreach ($part in Get-ChildItem -LiteralPath $partRoot -Directory -Force) {
                        foreach ($pc in @('Cache', 'Code Cache', 'GPUCache')) {
                            $pp = Join-Path $part.FullName $pc
                            if (Test-Path -LiteralPath $pp) { $dirs.Add($pp) }
                        }
                    }
                }
            }
            Invoke-DirListCleanup @($dirs)
        }},
        @{ Id='dev-npm'; Name='npm Cache'; Category='Dev'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @(
                (Join-Path $env:LOCALAPPDATA 'npm-cache'),
                (Join-Path $env:APPDATA 'npm-cache'),
                (Join-Path $env:USERPROFILE '.npm')
            )
        }},
        @{ Id='dev-bun'; Name='Bun Package Cache'; Category='Dev'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @((Join-Path $env:USERPROFILE '.bun\install\cache'))
        }},
        @{ Id='dev-pip-uv'; Name='pip & uv Cache'; Category='Dev'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @(
                (Join-Path $env:LOCALAPPDATA 'pip\Cache'),
                (Join-Path $env:LOCALAPPDATA 'uv\cache')
            )
        }},
        @{ Id='dev-nuget'; Name='NuGet Cache'; Category='Dev'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @(
                (Join-Path $env:LOCALAPPDATA 'NuGet\v3-cache'),
                (Join-Path $env:USERPROFILE '.nuget\packages')
            )
        }},
        @{ Id='dev-go'; Name='Go Build Cache'; Category='Dev'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @((Join-Path $env:LOCALAPPDATA 'go-build'))
        }},
        @{ Id='dev-android-dumps'; Name='Android Studio Crash Dumps'; Category='Dev'; Drive='C'; Tier='Safe'; Action={
            $files = @()
            $hprof = Join-Path $env:USERPROFILE 'java_error_in_studio.hprof'
            if (Test-Path -LiteralPath $hprof) { $files += (Get-Item -LiteralPath $hprof -Force) }
            $files += @(Get-ChildItem -LiteralPath $env:USERPROFILE -Filter 'java_error_in_studio_*.log' -File -Force)
            if ($files.Count -eq 0) { return (New-StepResult 0 0) }
            $before = [long]0
            foreach ($f in $files) { $before += $f.Length }
            if ($DryRun) { return (New-StepResult $before $before) }
            foreach ($f in $files) { Remove-FileSafe $f.FullName }
            $after = [long]0
            foreach ($f in $files) { if (Test-Path -LiteralPath $f.FullName) { $after += (Get-Item -LiteralPath $f.FullName -Force).Length } }
            New-StepResult $before $after
        }},

        # --- Apps ---
        @{ Id='app-updaters'; Name='App Updater Installers'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            $dirs = [System.Collections.Generic.List[string]]::new()
            foreach ($u in @('antigravity-updater', 'orca-updater')) {
                $p = Join-Path $env:LOCALAPPDATA $u
                if (Test-Path -LiteralPath $p) { $dirs.Add($p) }
            }
            $r1 = Invoke-DirListCleanup @($dirs)
            $shellDirs = @(Get-ChildItem -LiteralPath $env:LOCALAPPDATA -Filter 'app_shell_cache_*' -Directory -Force | ForEach-Object { $_.FullName })
            $r2 = Invoke-DirListCleanup $shellDirs -RemoveRoot
            New-StepResult ($r1.Before + $r2.Before) ($r1.After + $r2.After)
        }},
        @{ Id='app-figma'; Name='Figma Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            $dp = Join-Path $env:APPDATA 'Figma\DesktopProfile'
            $dirs = [System.Collections.Generic.List[string]]::new()
            if (Test-Path -LiteralPath $dp) {
                foreach ($v in Get-ChildItem -LiteralPath $dp -Directory -Force) {
                    foreach ($c in @('Cache', 'Code Cache', 'GPUCache')) {
                        $cp = Join-Path $v.FullName $c
                        if (Test-Path -LiteralPath $cp) { $dirs.Add($cp) }
                    }
                }
            }
            Invoke-DirListCleanup @($dirs)
        }},
        @{ Id='app-postman'; Name='Postman Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            $pr = Join-Path $env:APPDATA 'Postman\Partitions'
            $dirs = [System.Collections.Generic.List[string]]::new()
            if (Test-Path -LiteralPath $pr) {
                foreach ($p in Get-ChildItem -LiteralPath $pr -Directory -Force) {
                    foreach ($c in @('Cache', 'Code Cache', 'GPUCache', 'Service Worker\CacheStorage', 'Service Worker\ScriptCache')) {
                        $cp = Join-Path $p.FullName $c
                        if (Test-Path -LiteralPath $cp) { $dirs.Add($cp) }
                    }
                }
            }
            Invoke-DirListCleanup @($dirs)
        }},
        @{ Id='app-stockbit'; Name='Stockbit WebView Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            $base = Join-Path $env:APPDATA 'Stockbit\com.stockbit.desktop\webview\EBWebView\Default'
            Invoke-DirListCleanup @(
                (Join-Path $base 'Cache'),
                (Join-Path $base 'Code Cache'),
                (Join-Path $base 'GPUCache')
            )
        }},
        @{ Id='app-whatsapp'; Name='WhatsApp Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            $pkgRoot = Join-Path $env:LOCALAPPDATA 'Packages'
            $dirs = [System.Collections.Generic.List[string]]::new()
            if (Test-Path -LiteralPath $pkgRoot) {
                foreach ($wa in Get-ChildItem -LiteralPath $pkgRoot -Filter '5319275A.WhatsAppDesktop_*' -Directory -Force) {
                    $base = Join-Path $wa.FullName 'LocalCache\EBWebView\Default'
                    foreach ($c in @('Cache', 'Code Cache', 'GPUCache', 'DawnGraphiteCache', 'DawnWebGPUCache', 'Service Worker\CacheStorage', 'Service Worker\ScriptCache')) {
                        $cp = Join-Path $base $c
                        if (Test-Path -LiteralPath $cp) { $dirs.Add($cp) }
                    }
                }
            }
            Invoke-DirListCleanup @($dirs)
        }},
        @{ Id='app-discord'; Name='Discord Cache & Updates'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            $r1 = Invoke-DirListCleanup @(
                (Join-Path $env:APPDATA 'discord\Cache'),
                (Join-Path $env:APPDATA 'discord\Code Cache'),
                (Join-Path $env:APPDATA 'discord\logs')
            )
            $r2 = Invoke-FilePatternCleanup -Root (Join-Path $env:LOCALAPPDATA 'Discord\packages') -Pattern '*.nupkg'
            New-StepResult ($r1.Before + $r2.Before) ($r1.After + $r2.After)
        }},
        @{ Id='app-spotify'; Name='Spotify Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @((Join-Path $env:LOCALAPPDATA 'Spotify\Storage'))
        }},
        @{ Id='app-tiktok'; Name='TikTok LIVE Studio Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            $base = Join-Path $env:APPDATA 'TikTok LIVE Studio'
            $dirs = @('Cache', 'Code Cache', 'gecko_cache', 'GPUCache', 'shader_cache', 'DawnGraphiteCache', 'DawnWebGPUCache') |
                ForEach-Object { Join-Path $base $_ }
            Invoke-DirListCleanup $dirs
        }},
        @{ Id='app-zoom'; Name='Zoom Logs & Downloads'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @(
                (Join-Path $env:APPDATA 'Zoom\ZoomDownload'),
                (Join-Path $env:APPDATA 'Zoom\logs')
            )
        }},
        @{ Id='app-unityhub'; Name='UnityHub Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @((Join-Path $env:APPDATA 'UnityHub\Cache'))
        }},
        @{ Id='app-adobe-tel'; Name='Adobe Telemetry Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            Invoke-DirListCleanup @((Join-Path $env:APPDATA 'com.adobe.dunamis'))
        }},
        @{ Id='app-mt5-temp'; Name='MT5 Temp & Tester Cache'; Category='Apps'; Drive='C'; Tier='Safe'; Action={
            $termRoot = Join-Path $env:APPDATA 'MetaQuotes\Terminal'
            $dirs = [System.Collections.Generic.List[string]]::new()
            if (Test-Path -LiteralPath $termRoot) {
                foreach ($t in Get-ChildItem -LiteralPath $termRoot -Directory -Force) {
                    foreach ($sub in @('temp', 'Tester\cache')) {
                        $p = Join-Path $t.FullName $sub
                        if (Test-Path -LiteralPath $p) { $dirs.Add($p) }
                    }
                }
            }
            Invoke-DirListCleanup @($dirs)
        }},

        # --- Drive D (Safe) ---
        @{ Id='d-telegram'; Name='Telegram Desktop Cache'; Category='DriveD'; Drive='D'; Tier='Safe'; Action={
            Invoke-DirListCleanup @('D:\APPS\Telegram Desktop\tdata\user_data\cache')
        }},
        @{ Id='d-tmp'; Name='Temp Files (*.tmp)'; Category='DriveD'; Drive='D'; Tier='Safe'; Action={
            Invoke-FilePatternCleanup -Root 'D:\' -Pattern '*.tmp' -ExcludeSubstrings @('D:\APPS', 'Adobe', 'Program', '\.git', '\node_modules', '\.venv', '\.next') -Recursive
        }},
        @{ Id='d-wucache'; Name='Windows Update Cache (D)'; Category='DriveD'; Drive='D'; Tier='Safe'; Action={
            Invoke-DirListCleanup @('D:\WUDownloadCache')
        }},
        @{ Id='d-dsstore'; Name='macOS Leftovers (.DS_Store)'; Category='DriveD'; Drive='D'; Tier='Safe'; Action={
            Invoke-FilePatternCleanup -Root 'D:\' -Pattern '.DS_Store' -ExcludeSubstrings @('D:\APPS', '\.git', '\node_modules', '\.venv', '\.next') -Recursive
        }},
        @{ Id='d-recycle'; Name='Recycle Bin (Drive D)'; Category='DriveD'; Drive='D'; Tier='Safe'; Action={
            $before = Get-RecycleBinBytesForDrive 'D'
            if ($DryRun -or $before -eq 0) { return (New-StepResult $before $before) }
            try { Clear-RecycleBin -DriveLetter D -Force -ErrorAction SilentlyContinue } catch {}
            $after = Get-RecycleBinBytesForDrive 'D'
            New-StepResult $before $after
        }},

        # --- Deep (Opt-in via -Deep or interactive prompt) ---
        @{ Id='deep-gradle'; Name='Gradle Build Caches (C & D)'; Category='Deep'; Drive='D'; Tier='Deep'; Action={
            Invoke-DirListCleanup @(
                (Join-Path $env:USERPROFILE '.gradle\caches'),
                'D:\Android_Data\.gradle\caches'
            )
        }},
        @{ Id='deep-headless'; Name='Puppeteer & Agent Browsers'; Category='Deep'; Drive='C'; Tier='Deep'; Action={
            Invoke-DirListCleanup @(
                (Join-Path $env:USERPROFILE '.cache\puppeteer'),
                (Join-Path $env:USERPROFILE '.agent-browser\browsers')
            )
        }},
        @{ Id='deep-agy-legacy'; Name='Antigravity Backup & Recs'; Category='Deep'; Drive='C'; Tier='Deep'; Action={
            Invoke-DirListCleanup @(
                (Join-Path $env:USERPROFILE '.gemini\antigravity-backup'),
                (Join-Path $env:USERPROFILE '.gemini\antigravity\browser_recordings'),
                (Join-Path $env:USERPROFILE '.gemini\antigravity-ide\browser_recordings')
            )
        }},
        @{ Id='deep-d-builds'; Name='Project Build Caches (.next)'; Category='Deep'; Drive='D'; Tier='Deep'; Action={
            $found = [CleanDiskIO]::FindNamedDirs('D:\', @('.next'), 1MB, 4, @('D:\APPS', 'D:\File penting'))
            $paths = [System.Collections.Generic.List[string]]::new()
            foreach ($f in $found) { $paths.Add($f.Item2) }
            # Include Android app\build folders outside D:\APPS.
            foreach ($d in Get-ChildItem -LiteralPath 'D:\' -Directory -Force) {
                if ($d.Name -in @('APPS', 'File penting', 'Android_Data')) { continue }
                $ab = Join-Path $d.FullName 'app\build'
                if (Test-Path -LiteralPath $ab) { $paths.Add($ab) }
            }
            Invoke-DirListCleanup @($paths)
        }},
        @{ Id='deep-mongolog'; Name='MongoDB Oversized Log'; Category='Deep'; Drive='D'; Tier='Deep'; Action={
            $logPath = 'D:\APPS\MongoDB\log\mongod.log'
            if (-not (Test-Path -LiteralPath $logPath)) { return (New-StepResult 0 0) }
            $before = (Get-Item -LiteralPath $logPath -Force).Length
            if ($before -lt 10MB) { return (New-StepResult 0 0) }
            if ($DryRun) { return (New-StepResult $before $before) }
            Remove-FileSafe $logPath
            $after = if (Test-Path -LiteralPath $logPath) { (Get-Item -LiteralPath $logPath -Force).Length } else { [long]0 }
            New-StepResult $before $after
        }}
    )
}

function Invoke-SelfTest {
    $mustBlock = @(
        '',
        '   ',
        'C:\',
        'D:\',
        'C:\Windows',
        'C:\Windows\System32',
        'C:\Program Files',
        'C:\Users',
        $env:USERPROFILE,
        $env:APPDATA,
        $env:LOCALAPPDATA,
        'D:\APPS',
        'D:\File penting',
        'D:\CleanDisk\.git',
        'D:\APPS\Antigravity\resources\app\node_modules',
        (Join-Path $env:APPDATA 'Code\User'),
        (Join-Path $env:APPDATA 'Antigravity\WebStorage'),
        (Join-Path $env:APPDATA 'MetaQuotes\Terminal\ABC123\bases'),
        'C:\Windows\..\Windows\System32'
    )
    $mustAllow = @(
        'C:\Windows\Temp',
        (Join-Path $env:USERPROFILE '.bun\install\cache'),
        (Join-Path $env:APPDATA 'Code\CachedExtensionVSIXs'),
        (Join-Path $env:APPDATA 'MetaQuotes\Terminal\ABC123\temp'),
        'D:\WUDownloadCache',
        'D:\APPS\Telegram Desktop\tdata\user_data\cache'
    )

    $failed = 0
    foreach ($p in $mustBlock) {
        if (Test-SafeDeletePath $p) {
            PaintLine ("  FAIL: expected BLOCK for '{0}'" -f $p) ([ConsoleColor]::Red)
            $failed++
        }
    }
    foreach ($p in $mustAllow) {
        if (-not (Test-SafeDeletePath $p)) {
            PaintLine ("  FAIL: expected ALLOW for '{0}'" -f $p) ([ConsoleColor]::Red)
            $failed++
        }
    }

    if ($failed -eq 0) {
        PaintLine ("  {0} Self-test passed ({1} blocked, {2} allowed)." -f $script:G.OK, $mustBlock.Count, $mustAllow.Count) ([ConsoleColor]::Green)
        exit 0
    }
    exit 1
}

function Invoke-ScanMode {
    param([bool]$IsAdmin)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    Write-Header -ModeLabel 'SCAN' -IsAdmin $IsAdmin -ExtraTags @('READ-ONLY')

    Write-Host ''
    PaintLine "  DISK HEALTH" ([ConsoleColor]::White)
    foreach ($letter in @('C', 'D')) {
        $drv = Get-PSDrive $letter -ErrorAction SilentlyContinue
        if ($null -eq $drv) { continue }
        Write-DriveBar -Letter $letter -Used ([long]$drv.Used) -Total ([long]$drv.Used + [long]$drv.Free)
    }

    # Estimate reclaimable bytes across Safe and Deep registries without deleting anything.
    $prevDry = $DryRun
    $script:DryRun = $true
    $DryRun = $true
    $registry = Get-TargetRegistry

    $catTotals = [ordered]@{}
    $safeTotal = [long]0
    $deepTotal = [long]0
    $hits = [System.Collections.Generic.List[object]]::new()

    foreach ($t in $registry) {
        if ($SkipD -and $t.Drive -eq 'D') { continue }
        $res = & $t.Action
        if (-not $catTotals.Contains($t.Category)) { $catTotals[$t.Category] = [long]0 }
        $catTotals[$t.Category] += $res.Freed
        if ($t.Tier -eq 'Deep') { $deepTotal += $res.Freed } else { $safeTotal += $res.Freed }
        if ($res.Freed -ge 5MB) {
            $hits.Add([PSCustomObject]@{ Name=$t.Name; Category=$t.Category; Tier=$t.Tier; Bytes=$res.Freed })
        }
    }
    $DryRun = $prevDry

    Write-CategoryHeader 'Reclaimable Cache Estimate' ($hits.Count)
    foreach ($k in $catTotals.Keys) {
        $tag = if ($k -eq 'Deep') { '  (opt-in: -Deep)' } else { '' }
        $c = if ($catTotals[$k] -gt 0) { [ConsoleColor]::Cyan } else { [ConsoleColor]::DarkGray }
        Paint ("  {0,-14}" -f $k) ([ConsoleColor]::White)
        Paint ("{0,11}" -f (Format-Size $catTotals[$k])) $c
        PaintLine $tag ([ConsoleColor]::DarkGray)
    }
    Write-Host ''
    Paint "  Standard Safe total : " ([ConsoleColor]::White)
    PaintLine (Format-Size $safeTotal) ([ConsoleColor]::Green)
    Paint "  Deep opt-in total   : " ([ConsoleColor]::White)
    PaintLine (Format-Size $deepTotal) ([ConsoleColor]::Yellow)

    if ($hits.Count -gt 0) {
        Write-CategoryHeader 'Top Reclaimable Targets (>= 5 MB)' ($hits.Count)
        $hits | Sort-Object Bytes -Descending | Select-Object -First 12 | ForEach-Object {
            $tierTag = if ($_.Tier -eq 'Deep') { '[Deep]' } else { '[Safe]' }
            $tc = if ($_.Tier -eq 'Deep') { [ConsoleColor]::Yellow } else { [ConsoleColor]::Green }
            Paint ("  {0,10}  " -f (Format-Size $_.Bytes)) ([ConsoleColor]::Cyan)
            Paint ("{0,-7}" -f $tierTag) $tc
            PaintLine ("{0} ({1})" -f $_.Name, $_.Category) ([ConsoleColor]::White)
        }
    }

    # Manual review candidates on D:\ without crawling WinSxS (100k+ hardlinks).
    Write-CategoryHeader 'Manual Review Candidates (Never Auto-Deleted)' -1
    $nmDirs = [CleanDiskIO]::FindNamedDirs('D:\', @('node_modules'), 50MB, 4, @('D:\APPS'))
    $nmTotal = [long]0
    foreach ($x in $nmDirs) { $nmTotal += $x.Item1 }
    Paint ("  Project node_modules on D:\ (>=50 MB): {0} across {1} folders" -f (Format-Size $nmTotal), $nmDirs.Count) ([ConsoleColor]::White)
    Write-Host ''
    $nmDirs | Sort-Object Item1 -Descending | Select-Object -First 6 | ForEach-Object {
        Paint ("    {0,10}  " -f (Format-Size $_.Item1)) ([ConsoleColor]::Yellow)
        PaintLine $_.Item2 ([ConsoleColor]::DarkGray)
    }

    $largeD = @([CleanDiskIO]::FindLargeFiles('D:\', 200MB, 4, @('D:\APPS')) | Where-Object { $_.Item2 -notmatch '\\\.git\\' })
    if ($largeD.Count -gt 0) {
        Write-Host ''
        PaintLine "  Large files on D:\ (>=200 MB, excl. D:\APPS and .git):" ([ConsoleColor]::White)
        $largeD | Sort-Object Item1 -Descending | Select-Object -First 6 | ForEach-Object {
            Paint ("    {0,10}  " -f (Format-Size $_.Item1)) ([ConsoleColor]::Yellow)
            PaintLine $_.Item2 ([ConsoleColor]::DarkGray)
        }
    }

    Write-Host ''
    Paint "  Windows Component Store (WinSxS): " ([ConsoleColor]::White)
    PaintLine "run -OptimizeWindows as Admin to clean superseded updates." ([ConsoleColor]::DarkGray)

    $sw.Stop()
    Write-Host ''
    Write-BoxTop
    $footer = "Scan complete in {0:N1}s  |  Run .\CleanDisk.ps1 to clean Safe targets" -f $sw.Elapsed.TotalSeconds
    Paint ("  " + $script:G.V + " ") ([ConsoleColor]::DarkGray)
    Paint $footer.PadRight($script:ContentWidth - 4) ([ConsoleColor]::White)
    PaintLine (" " + $script:G.V) ([ConsoleColor]::DarkGray)
    Write-BoxBottom
    Write-Host ''
}

if ($SelfTest) { Invoke-SelfTest }

$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if ($Scan) {
    Invoke-ScanMode -IsAdmin $isAdmin
    exit 0
}

# Build active target list based on CLI flags.
$allTargets = Get-TargetRegistry
$activeTargets = [System.Collections.Generic.List[hashtable]]::new()
$catFilter = @()
if ($Category) { $catFilter = @($Category | ForEach-Object { $_.ToLowerInvariant() }) }

foreach ($t in $allTargets) {
    if ($SkipD -and $t.Drive -eq 'D') { continue }
    if ($t.Tier -eq 'Deep' -and -not $Deep -and ($catFilter -notcontains 'deep')) { continue }
    if ($catFilter.Count -gt 0 -and ($catFilter -notcontains $t.Category.ToLowerInvariant())) { continue }
    $activeTargets.Add($t)
}

$extraTags = [System.Collections.Generic.List[string]]::new()
if ($Deep) { $extraTags.Add('+DEEP') }
if ($SkipD) { $extraTags.Add('C-ONLY') }
if ($OptimizeWindows) { $extraTags.Add('+DISM') }
if ($catFilter.Count -gt 0) { $extraTags.Add(('CAT:' + ($Category -join ','))) }

$modeLabel = if ($DryRun) { 'DRY RUN' } else { 'LIVE' }

if (-not $Force -and $Host.Name -eq 'ConsoleHost') {
    try { Clear-Host } catch {}
}

Write-Header -ModeLabel $modeLabel -IsAdmin $isAdmin -ExtraTags @($extraTags)

Write-Host ''
PaintLine "  DISK HEALTH BEFORE" ([ConsoleColor]::White)
$drivesBefore = @{}
foreach ($letter in @('C', 'D')) {
    $drv = Get-PSDrive $letter -ErrorAction SilentlyContinue
    if ($null -eq $drv) { continue }
    $free = [long]$drv.Free
    $used = [long]$drv.Used
    $drivesBefore[$letter] = $free
    Write-DriveBar -Letter $letter -Used $used -Total ($used + $free)
}

if (-not $Force -and -not $DryRun) {
    Write-Host ''
    Paint ("  Ready to run {0} targets. Press ENTER to start, or Ctrl+C to cancel: " -f $activeTargets.Count) ([ConsoleColor]::Yellow)
    $null = Read-Host
}

$totalWatch = [System.Diagnostics.Stopwatch]::StartNew()
$totalFreed = [long]0
$totalLocked = [long]0
$records = [System.Collections.Generic.List[object]]::new()
$catStats = [ordered]@{}
$categoryOrder = @('System', 'Browsers', 'Dev', 'Apps', 'DriveD', 'Deep')

$stepIndex = 0
$totalSteps = $activeTargets.Count

foreach ($cat in $categoryOrder) {
    $group = @($activeTargets | Where-Object { $_.Category -eq $cat })
    if ($group.Count -eq 0) { continue }

    Write-CategoryHeader $cat $group.Count
    $catStats[$cat] = [PSCustomObject]@{ Freed = [long]0; Locked = [long]0; Seconds = 0.0; Count = $group.Count }

    foreach ($t in $group) {
        $stepIndex++
        $disp = if ($t.Name.Length -gt 30) { $t.Name.Substring(0, 29) + '.' } else { $t.Name.PadRight(30) }
        Paint ("`r  .. {0,2}/{1,-2}  {2}  Working..." -f $stepIndex, $totalSteps, $disp) ([ConsoleColor]::DarkGray)

        $stepSw = [System.Diagnostics.Stopwatch]::StartNew()
        $res = New-StepResult 0 0
        try {
            $raw = & $t.Action
            if ($null -ne $raw) { $res = $raw }
        } catch {
            $res = New-StepResult 0 0 -Note 'error'
        }
        $stepSw.Stop()

        $sec = $stepSw.Elapsed.TotalSeconds
        Write-StepLine -Index $stepIndex -Total $totalSteps -Name $t.Name -Result $res -Seconds $sec

        $totalFreed += $res.Freed
        $totalLocked += $res.Locked
        $catStats[$cat].Freed += $res.Freed
        $catStats[$cat].Locked += $res.Locked
        $catStats[$cat].Seconds += $sec

        $records.Add([PSCustomObject]@{
            Index    = $stepIndex
            Category = $cat
            Name     = $t.Name
            Freed    = $res.Freed
            Locked   = $res.Locked
            Seconds  = $sec
        })
    }
}

# Interactive offer for Deep targets when running manually without -Deep or -Force.
if (-not $Deep -and -not $Force -and -not $DryRun -and $catFilter.Count -eq 0) {
    $deepTargets = @($allTargets | Where-Object { $_.Tier -eq 'Deep' -and (-not $SkipD -or $_.Drive -ne 'D') })
    if ($deepTargets.Count -gt 0) {
        Write-Host ''
        Paint "  Optional Deep Clean (Gradle, Puppeteer, old backups, .next builds). Run now? [y/N]: " ([ConsoleColor]::Yellow)
        $ans = (Read-Host).Trim().ToLowerInvariant()
        if ($ans -eq 'y') {
            Write-CategoryHeader 'Deep' $deepTargets.Count
            $catStats['Deep'] = [PSCustomObject]@{ Freed = [long]0; Locked = [long]0; Seconds = 0.0; Count = $deepTargets.Count }
            $dIdx = 0
            foreach ($t in $deepTargets) {
                $dIdx++
                $stepIndex++
                $disp = if ($t.Name.Length -gt 30) { $t.Name.Substring(0, 29) + '.' } else { $t.Name.PadRight(30) }
                Paint ("`r  .. {0,2}/{1,-2}  {2}  Working..." -f $dIdx, $deepTargets.Count, $disp) ([ConsoleColor]::DarkGray)
                $stepSw = [System.Diagnostics.Stopwatch]::StartNew()
                $res = & $t.Action
                $stepSw.Stop()
                $sec = $stepSw.Elapsed.TotalSeconds
                Write-StepLine -Index $dIdx -Total $deepTargets.Count -Name $t.Name -Result $res -Seconds $sec
                $totalFreed += $res.Freed
                $totalLocked += $res.Locked
                $catStats['Deep'].Freed += $res.Freed
                $catStats['Deep'].Locked += $res.Locked
                $catStats['Deep'].Seconds += $sec
                $records.Add([PSCustomObject]@{ Index=$stepIndex; Category='Deep'; Name=$t.Name; Freed=$res.Freed; Locked=$res.Locked; Seconds=$sec })
            }
        }
    }
}

# Optional DISM WinSxS component store optimization.
$dismStatus = ''
if ($OptimizeWindows) {
    Write-CategoryHeader 'Windows Optimization' 1
    if ($DryRun) {
        PaintLine "  ! DISM StartComponentCleanup skipped (DRY RUN)." ([ConsoleColor]::Yellow)
        $dismStatus = 'Skipped (DryRun)'
    } elseif (-not $isAdmin) {
        PaintLine "  ! DISM StartComponentCleanup requires Administrator privileges." ([ConsoleColor]::Red)
        $dismStatus = 'Skipped (Not Admin)'
    } else {
        Paint "  .. Running Dism.exe /Online /Cleanup-Image /StartComponentCleanup ..." ([ConsoleColor]::DarkGray)
        $dSw = [System.Diagnostics.Stopwatch]::StartNew()
        $null = & Dism.exe /Online /Cleanup-Image /StartComponentCleanup /Quiet 2>&1
        $dSw.Stop()
        Write-Host "`r" -NoNewline
        if ($LASTEXITCODE -eq 0) {
            PaintLine ("  {0} DISM component cleanup complete ({1:N1}s).                        " -f $script:G.OK, $dSw.Elapsed.TotalSeconds) ([ConsoleColor]::Green)
            $dismStatus = 'OK'
        } else {
            PaintLine ("  ! DISM exited with code {0} ({1:N1}s).                              " -f $LASTEXITCODE, $dSw.Elapsed.TotalSeconds) ([ConsoleColor]::Yellow)
            $dismStatus = "Exit $LASTEXITCODE"
        }
    }
}

$totalWatch.Stop()

# Summary panel
Write-Host ''
Write-BoxTop
$sumTitle = if ($DryRun) { 'SUMMARY (DRY RUN - ESTIMATED RECLAIMABLE)' } else { 'SUMMARY' }
$hdrRow = ("{0,-18} {1,12}   {2,12}   {3,8}" -f 'Category', $(if ($DryRun) { 'Reclaimable' } else { 'Reclaimed' }), 'Locked', 'Time')
Paint ("  " + $script:G.V + " ") ([ConsoleColor]::DarkGray)
Paint $sumTitle.PadRight($script:ContentWidth - 4) ([ConsoleColor]::Cyan)
PaintLine (" " + $script:G.V) ([ConsoleColor]::DarkGray)
Write-BoxMid

Paint ("  " + $script:G.V + " ") ([ConsoleColor]::DarkGray)
Paint $hdrRow.PadRight($script:ContentWidth - 4) ([ConsoleColor]::DarkGray)
PaintLine (" " + $script:G.V) ([ConsoleColor]::DarkGray)

foreach ($k in $catStats.Keys) {
    $st = $catStats[$k]
    $fStr = Format-Size $st.Freed
    $lStr = if ($st.Locked -gt 0) { Format-Size $st.Locked } else { '-' }
    $tStr = "{0:N1}s" -f $st.Seconds
    $row = "{0,-18} {1,12}   {2,12}   {3,8}" -f $k, $fStr, $lStr, $tStr
    Paint ("  " + $script:G.V + " ") ([ConsoleColor]::DarkGray)
    Paint $row.PadRight($script:ContentWidth - 4) ([ConsoleColor]::White)
    PaintLine (" " + $script:G.V) ([ConsoleColor]::DarkGray)
}

Write-BoxMid
$totLabel = if ($DryRun) { 'TOTAL RECLAIMABLE' } else { 'TOTAL RECLAIMED' }
$totFreedStr = Format-Size $totalFreed
$totLockStr = if ($totalLocked -gt 0) { Format-Size $totalLocked } else { '0 B' }
$totTimeStr = "{0:N1}s" -f $totalWatch.Elapsed.TotalSeconds
$totLine = "{0,-18} {1,12}   {2,12}   {3,8}" -f $totLabel, $totFreedStr, $totLockStr, $totTimeStr
Paint ("  " + $script:G.V + " ") ([ConsoleColor]::DarkGray)
Paint $totLine.PadRight($script:ContentWidth - 4) $(if ($DryRun) { [ConsoleColor]::Yellow } else { [ConsoleColor]::Green })
PaintLine (" " + $script:G.V) ([ConsoleColor]::DarkGray)
Write-BoxBottom

if ($totalFreed -eq 0) {
    Write-Host ''
    PaintLine "  Nothing to reclaim (all checked targets are already clean)." ([ConsoleColor]::DarkGray)
} else {
    $top5 = @($records | Where-Object { $_.Freed -gt 0 } | Sort-Object Freed -Descending | Select-Object -First 5)
    if ($top5.Count -gt 0) {
        Write-Host ''
        PaintLine $(if ($DryRun) { '  TOP RECLAIMABLE' } else { '  TOP RECLAIMED' }) ([ConsoleColor]::White)
        foreach ($item in $top5) {
            Paint ("  {0,10}  " -f (Format-Size $item.Freed)) ([ConsoleColor]::Cyan)
            Paint ("{0,-32}" -f $item.Name) ([ConsoleColor]::White)
            PaintLine ("[{0}]" -f $item.Category) ([ConsoleColor]::DarkGray)
        }
    }
}

Write-Host ''
PaintLine "  DISK HEALTH AFTER" ([ConsoleColor]::White)
$postFreeLines = [System.Collections.Generic.List[string]]::new()
foreach ($letter in @('C', 'D')) {
    $drv = Get-PSDrive $letter -ErrorAction SilentlyContinue
    if ($null -eq $drv) { continue }
    $free = [long]$drv.Free
    $used = [long]$drv.Used
    $delta = if ($drivesBefore.ContainsKey($letter) -and -not $DryRun) { $free - $drivesBefore[$letter] } else { [long]0 }
    Write-DriveBar -Letter $letter -Used $used -Total ($used + $free) -DeltaBytes $delta -ShowDelta:(-not $DryRun)
    $deltaTag = if ($delta -gt 0) { " (+$(Format-Size $delta))" } else { '' }
    $postFreeLines.Add("Drive $letter Free : $(Format-Size $free)$deltaTag")
}

# Save UTF-8 log relative to script directory
$logDir = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path -LiteralPath $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}
$logFile = Join-Path $logDir ("CleanupLog_" + (Get-Date -Format 'yyyyMMdd_HHmm') + '.txt')

$logLines = [System.Collections.Generic.List[string]]::new()
$logLines.Add("VinTheGreat CleanDisk v$($script:Version)")
$logLines.Add("Date        : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
$logLines.Add("Mode        : $modeLabel$(if ($extraTags.Count -gt 0) { ' (' + ($extraTags -join ', ') + ')' })")
$logLines.Add("Admin       : $isAdmin")
$logLines.Add("Duration    : $([Math]::Round($totalWatch.Elapsed.TotalSeconds, 2))s")
$logLines.Add("Reclaimed   : $(Format-Size $totalFreed)")
$logLines.Add("Locked      : $(Format-Size $totalLocked)")
if ($dismStatus) { $logLines.Add("DISM        : $dismStatus") }
$logLines.Add('')
$logLines.Add('=== Steps ===')
foreach ($r in $records) {
    $lockNote = if ($r.Locked -gt 0) { " | locked: $(Format-Size $r.Locked)" } else { '' }
    $logLines.Add(("  [{0,2}/{1}] [{2,-8}] {3,-30} => {4,10}{5} ({6:N1}s)" -f $r.Index, $records.Count, $r.Category, $r.Name, (Format-Size $r.Freed), $lockNote, $r.Seconds))
}
$logLines.Add('')
$logLines.Add('=== Post Cleanup ===')
foreach ($pl in $postFreeLines) { $logLines.Add($pl) }
$logLines | Out-File -FilePath $logFile -Encoding UTF8

Write-Host ''
Paint "  Log: " ([ConsoleColor]::DarkGray)
PaintLine $logFile ([ConsoleColor]::Cyan)
Write-Host ''
