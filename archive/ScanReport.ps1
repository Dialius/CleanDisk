# ScanReport.ps1 - Scan for large files and cleanup suggestions
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1073741824) { return ("{0:N2} GB" -f ($Bytes / 1073741824)) }
    if ($Bytes -ge 1048576)    { return ("{0:N2} MB" -f ($Bytes / 1048576)) }
    if ($Bytes -ge 1024)       { return ("{0:N2} KB" -f ($Bytes / 1024)) }
    return "$Bytes B"
}

function Get-FolderSize {
    param([string]$Path)
    if (-not (Test-Path $Path -ErrorAction SilentlyContinue)) { return [long]0 }
    try {
        $sum = (Get-ChildItem $Path -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object { -not $_.PSIsContainer } |
            Measure-Object -Property Length -Sum -ErrorAction SilentlyContinue).Sum
        if ($null -eq $sum) { return [long]0 }
        return [long]$sum
    } catch { return [long]0 }
}

Write-Host ""
Write-Host "  ============================================================" -ForegroundColor Cyan
Write-Host "   DISK SCAN REPORT - VinTheGreat CleanDisk" -ForegroundColor White
Write-Host "   $(Get-Date)" -ForegroundColor DarkGray
Write-Host "  ============================================================" -ForegroundColor Cyan

# ── DISK STATUS ──
Write-Host ""
Write-Host "  [ DISK STATUS ]" -ForegroundColor Yellow
foreach ($letter in @('C', 'D')) {
    $drv = Get-PSDrive $letter -ErrorAction SilentlyContinue
    if ($null -eq $drv) { continue }
    $free  = [long]$drv.Free
    $used  = [long]$drv.Used
    $total = $used + $free
    $pct   = if ($total -gt 0) { [int](($used / $total) * 100) } else { 0 }
    $color = if ($pct -ge 90) { 'Red' } elseif ($pct -ge 75) { 'Yellow' } else { 'Green' }
    Write-Host ("  Drive {0}: {1,3}% used  |  Free: {2}  |  Total: {3}" -f $letter, $pct, (Format-Size $free), (Format-Size $total)) -ForegroundColor $color
}

# ── LARGE FILES ON C ──
Write-Host ""
Write-Host "  ── LARGE FILES (>100MB) on Drive C ──" -ForegroundColor Cyan
$largeC = Get-ChildItem "C:\" -Recurse -Force -ErrorAction SilentlyContinue |
    Where-Object { -not $_.PSIsContainer -and $_.Length -gt 100MB } |
    Sort-Object Length -Descending |
    Select-Object -First 20

if ($largeC) {
    foreach ($f in $largeC) {
        Write-Host ("  {0,8}  {1}" -f (Format-Size $f.Length), $f.FullName) -ForegroundColor White
    }
} else {
    Write-Host "  (no files >100MB found)" -ForegroundColor DarkGray
}

# ── LARGE FILES ON D ──
Write-Host ""
Write-Host "  ── LARGE FILES (>500MB) on Drive D ──" -ForegroundColor Magenta
$largeD = Get-ChildItem "D:\" -Recurse -Force -ErrorAction SilentlyContinue |
    Where-Object { -not $_.PSIsContainer -and $_.Length -gt 500MB } |
    Sort-Object Length -Descending |
    Select-Object -First 20

if ($largeD) {
    foreach ($f in $largeD) {
        Write-Host ("  {0,8}  {1}" -f (Format-Size $f.Length), $f.FullName) -ForegroundColor White
    }
} else {
    Write-Host "  (no files >500MB found)" -ForegroundColor DarkGray
}

# ── KEY FOLDER SIZES ──
Write-Host ""
Write-Host "  ── KEY FOLDER SIZES ──" -ForegroundColor Yellow
$keyFolders = @(
    "C:\Program Files",
    "C:\Program Files (x86)",
    "C:\Windows\Installer",
    "C:\Windows\WinSxS",
    "C:\ProgramData",
    "C:\Users\$env:USERNAME\AppData\Local",
    "C:\Users\$env:USERNAME\AppData\Roaming",
    "C:\Users\$env:USERNAME\Downloads"
)
foreach ($folder in $keyFolders) {
    $sz = Get-FolderSize $folder
    if ($sz -gt 0) {
        $color = if ($sz -gt 10GB) { 'Red' } elseif ($sz -gt 2GB) { 'Yellow' } else { 'White' }
        Write-Host ("  {0,8}  {1}" -f (Format-Size $sz), $folder) -ForegroundColor $color
    }
}

# ── NODE_MODULES ──
Write-Host ""
Write-Host "  ── node_modules (aman dihapus, buat ulang dengan npm install) ──" -ForegroundColor Green
$nodeModulesC = Get-ChildItem "C:\Users\$env:USERNAME" -Filter "node_modules" -Recurse -Directory -Force -ErrorAction SilentlyContinue
$nodeModulesD = Get-ChildItem "D:\" -Filter "node_modules" -Recurse -Directory -Force -ErrorAction SilentlyContinue
$allNodeModules = @($nodeModulesC) + @($nodeModulesD) | Where-Object { $_ -ne $null }

$totalNodeMod = [long]0
foreach ($nm in $allNodeModules) {
    $sz = Get-FolderSize $nm.FullName
    if ($sz -gt 20MB) {
        $totalNodeMod += $sz
        Write-Host ("  {0,8}  {1}" -f (Format-Size $sz), $nm.FullName) -ForegroundColor White
    }
}
if ($totalNodeMod -gt 0) {
    Write-Host ("  Total node_modules: {0}" -f (Format-Size $totalNodeMod)) -ForegroundColor Cyan
}

# ── DOWNLOADS FOLDER ──
Write-Host ""
Write-Host "  ── Downloads Folder (perlu di-review manual) ──" -ForegroundColor Yellow
$dlPath = "C:\Users\$env:USERNAME\Downloads"
if (Test-Path $dlPath) {
    $dlSize = Get-FolderSize $dlPath
    Write-Host ("  Total Downloads: {0}" -f (Format-Size $dlSize)) -ForegroundColor White
    Write-Host "  Top 10 largest files:" -ForegroundColor DarkGray
    $topDL = Get-ChildItem $dlPath -Force -ErrorAction SilentlyContinue |
        Where-Object { -not $_.PSIsContainer } |
        Sort-Object Length -Descending |
        Select-Object -First 10
    foreach ($f in $topDL) {
        Write-Host ("    {0,8}  {1}" -f (Format-Size $f.Length), $f.Name) -ForegroundColor White
    }
}

# ── HIBERNATION FILE ──
Write-Host ""
Write-Host "  ── HIBERNATION FILE ──" -ForegroundColor Yellow
$hibPath = "C:\hiberfil.sys"
if (Test-Path $hibPath -ErrorAction SilentlyContinue) {
    try {
        $hibSize = (Get-Item $hibPath -Force -ErrorAction SilentlyContinue).Length
        Write-Host ("  hiberfil.sys: {0}  (Jalankan: powercfg /h off  untuk hapus)" -f (Format-Size $hibSize)) -ForegroundColor Red
    } catch {
        Write-Host "  hiberfil.sys: ada (perlu admin untuk lihat ukuran)" -ForegroundColor Yellow
    }
} else {
    Write-Host "  hiberfil.sys: tidak ada (hibernasi dinonaktifkan)" -ForegroundColor Green
}

# ── PAGEFILE ──
Write-Host ""
Write-Host "  ── PAGE FILE (Virtual Memory) ──" -ForegroundColor Yellow
$pagePath = "C:\pagefile.sys"
if (Test-Path $pagePath -ErrorAction SilentlyContinue) {
    try {
        $pageSize = (Get-Item $pagePath -Force -ErrorAction SilentlyContinue).Length
        Write-Host ("  pagefile.sys: {0}  (jangan dihapus, diperlukan Windows)" -f (Format-Size $pageSize)) -ForegroundColor Yellow
    } catch {
        Write-Host "  pagefile.sys: ada (perlu admin untuk lihat ukuran)" -ForegroundColor Yellow
    }
}

# ── INSTALLED APPS SIZE ──
Write-Host ""
Write-Host "  ── TOP INSTALLED APPS BY SIZE (C:\Program Files) ──" -ForegroundColor Cyan
if (Test-Path "C:\Program Files") {
    $apps = Get-ChildItem "C:\Program Files" -Directory -Force -ErrorAction SilentlyContinue
    $appSizes = foreach ($app in $apps) {
        $sz = Get-FolderSize $app.FullName
        [PSCustomObject]@{ Name = $app.Name; Size = $sz }
    }
    $appSizes | Sort-Object Size -Descending | Select-Object -First 10 | ForEach-Object {
        $color = if ($_.Size -gt 5GB) { 'Red' } elseif ($_.Size -gt 1GB) { 'Yellow' } else { 'White' }
        Write-Host ("  {0,8}  {1}" -f (Format-Size $_.Size), $_.Name) -ForegroundColor $color
    }
}

Write-Host ""
Write-Host "  ============================================================" -ForegroundColor Cyan
Write-Host "   SARAN PEMBERSIHAN MANUAL" -ForegroundColor White
Write-Host "  ============================================================" -ForegroundColor Cyan
Write-Host "  1. Downloads folder  - Hapus file installer lama (.exe, .msi, .zip)" -ForegroundColor White
Write-Host "  2. node_modules      - Hapus di project yang tidak aktif (npm install untuk buat ulang)" -ForegroundColor White
Write-Host "  3. hiberfil.sys      - Jalankan: powercfg /h off (hemat RAM x 75%)" -ForegroundColor White
Write-Host "  4. WinSxS            - Jalankan: Dism /Online /Cleanup-Image /StartComponentCleanup" -ForegroundColor White
Write-Host "  5. Program Files     - Uninstall app yang tidak dipakai via Settings > Apps" -ForegroundColor White
Write-Host "  6. Windows.old       - Jika ada, hapus via Disk Cleanup > Previous Installations" -ForegroundColor White
Write-Host ""
