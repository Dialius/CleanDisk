# DeleteJunk.ps1 - Hapus file sampah prioritas tinggi
# VinTheGreat CleanDisk - Manual Junk Remover
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1073741824) { return ("{0:N2} GB" -f ($Bytes / 1073741824)) }
    if ($Bytes -ge 1048576)    { return ("{0:N2} MB" -f ($Bytes / 1048576)) }
    if ($Bytes -ge 1024)       { return ("{0:N2} KB" -f ($Bytes / 1024)) }
    return "$Bytes B"
}

function Remove-SafeItem {
    param([string]$Path, [string]$Label, [switch]$IsDir)
    if (-not (Test-Path $Path -ErrorAction SilentlyContinue)) {
        Write-Host ("  [SKIP] {0} -- tidak ditemukan" -f $Label) -ForegroundColor DarkGray
        return [long]0
    }
    try {
        if ($IsDir) {
            $sz = (Get-ChildItem $Path -Recurse -Force -ErrorAction SilentlyContinue |
                Where-Object { -not $_.PSIsContainer } |
                Measure-Object Length -Sum -ErrorAction SilentlyContinue).Sum
            if ($null -eq $sz) { $sz = [long]0 }
            Remove-Item $Path -Recurse -Force -ErrorAction SilentlyContinue
        } else {
            $sz = (Get-Item $Path -Force -ErrorAction SilentlyContinue).Length
            Remove-Item $Path -Force -ErrorAction SilentlyContinue
        }
        Write-Host ("  [DEL]  {0}  ({1})" -f $Label, (Format-Size $sz)) -ForegroundColor Green
        return [long]$sz
    } catch {
        Write-Host ("  [ERR]  {0} -- {1}" -f $Label, $_.Exception.Message) -ForegroundColor Red
        return [long]0
    }
}

$total = [long]0

Write-Host ""
Write-Host "  ============================================================" -ForegroundColor Cyan
Write-Host "   DELETE JUNK - VinTheGreat CleanDisk" -ForegroundColor White
Write-Host "   $(Get-Date)" -ForegroundColor DarkGray
Write-Host "  ============================================================" -ForegroundColor Cyan

# ── DISK BEFORE ──
Write-Host ""
Write-Host "  [ DISK SEBELUM ]" -ForegroundColor Yellow
$cBefore = (Get-PSDrive C).Free
$dBefore = (Get-PSDrive D).Free
Write-Host ("  Drive C: Free = {0}" -f (Format-Size $cBefore)) -ForegroundColor White
Write-Host ("  Drive D: Free = {0}" -f (Format-Size $dBefore)) -ForegroundColor White

# ================================================================
#  1. MONGODB DEBUG FILES (.pdb) - ~4 GB
# ================================================================
Write-Host ""
Write-Host "  ── [1/6] MongoDB Debug Files (.pdb) ──" -ForegroundColor Magenta

$total += Remove-SafeItem "D:\APPS\MongoDB\bin\mongod.pdb"                                                          "MongoDB\bin\mongod.pdb"
$total += Remove-SafeItem "D:\APPS\MongoDB\bin\mongos.pdb"                                                          "MongoDB\bin\mongos.pdb"
$total += Remove-SafeItem "D:\APPS\mongodb-windows-x86_64-8.0.9\mongodb-win32-x86_64-windows-8.0.9\bin\mongod.pdb" "mongodb-8.0.9\mongod.pdb"
$total += Remove-SafeItem "D:\APPS\mongodb-windows-x86_64-8.0.9\mongodb-win32-x86_64-windows-8.0.9\bin\mongos.pdb" "mongodb-8.0.9\mongos.pdb"

# ================================================================
#  2. PIXDASH ZIP DUPLIKAT - ~1.3 GB
# ================================================================
Write-Host ""
Write-Host "  ── [2/6] PixDash ZIP Duplikat ──" -ForegroundColor Magenta

$total += Remove-SafeItem "D:\APPS\Unity\PixDash-main\PixDash-main\PixDash-main.zip" "PixDash-main.zip duplikat"

# ================================================================
#  3. BACKUP.REG DESKTOP - ~500 MB
# ================================================================
Write-Host ""
Write-Host "  ── [3/6] backup.reg dari Desktop ──" -ForegroundColor Magenta

$total += Remove-SafeItem "C:\Users\ASUS\OneDrive\Desktop\backup.reg" "OneDrive\Desktop\backup.reg"

# ================================================================
#  4. PUPPETEER & PLAYWRIGHT CACHE - ~530 MB
# ================================================================
Write-Host ""
Write-Host "  ── [4/6] Puppeteer & Playwright Browser Cache ──" -ForegroundColor Magenta

$total += Remove-SafeItem "C:\Users\ASUS\.cache\puppeteer" "Puppeteer cache" -IsDir
$total += Remove-SafeItem "C:\Users\ASUS\AppData\Local\ms-playwright" "Playwright cache" -IsDir

# ================================================================
#  5. ASUS ROG SCREENSAVER DUPLIKAT - ~427 MB
# ================================================================
Write-Host ""
Write-Host "  ── [5/6] ASUS ROG Screensaver Duplikat (DriverStore) ──" -ForegroundColor Magenta
# Hapus salinan di DriverStore (duplikat dari C:\Windows\ASUS)
$total += Remove-SafeItem "C:\Windows\System32\DriverStore\FileRepository\rogscreensaver.inf_amd64_9a00d45a5bd608c2\Zephyrus_Duo_Screensaver.scr" "DriverStore screensaver duplikat"

# ================================================================
#  6. NODE_MODULES PROJECT TIDAK AKTIF
# ================================================================
Write-Host ""
Write-Host "  ── [6/6] node_modules Project Tidak Aktif ──" -ForegroundColor Magenta

$nodeTargets = @(
    # Backup folders - aman dihapus
    "D:\JastipHype\backup\domains\terminal.jastiphype.shop\public_html\.builds\source\repository\node_modules",
    "D:\JastipHype\backup\domains\terminal.jastiphype.shop\public_html\.builds\source\repository\frontend\node_modules",
    "D:\JastipHype\domains\rosybrown-horse-106773.hostingersite.com\public_html\backup\api\node_modules",
    "D:\JastipHype\backup\node_modules",
    # Project lama / tidak aktif
    "D:\Discord-Verify-App\node_modules",
    "D:\gt-monitor\node_modules",
    "D:\setup-bot-discord\node_modules",
    "D:\APPS\laragon\www\belajar-laravel\node_modules",
    "D:\APPS\laragon\www\hello-world\node_modules",
    "D:\APPS\laragon\www\projek-sidejobs\node_modules",
    # Duplikat laragon www (sudah ada di D:\APPS\jastiphype)
    "D:\APPS\laragon\www\jastiphype\node_modules"
)

foreach ($nm in $nodeTargets) {
    $label = $nm -replace "^D:\\", "D:\" 
    $label = ($nm -split "\\")[-2..-1] -join "\"
    $total += Remove-SafeItem $nm ("node_modules: " + $label) -IsDir
}

# ================================================================
#  HASIL AKHIR
# ================================================================
Write-Host ""
Write-Host "  ============================================================" -ForegroundColor Green
Write-Host ("  SELESAI! Total dibebaskan: " + (Format-Size $total)) -ForegroundColor Green
Write-Host "  ============================================================" -ForegroundColor Green

Write-Host ""
Write-Host "  [ DISK SESUDAH ]" -ForegroundColor Yellow
$cAfter = (Get-PSDrive C).Free
$dAfter = (Get-PSDrive D).Free
Write-Host ("  Drive C: Free = {0}  (+" + (Format-Size ($cAfter - $cBefore)) + ")") -f (Format-Size $cAfter) -ForegroundColor Cyan
Write-Host ("  Drive D: Free = {0}  (+" + (Format-Size ($dAfter - $dBefore)) + ")") -f (Format-Size $dAfter) -ForegroundColor Cyan
Write-Host ""
