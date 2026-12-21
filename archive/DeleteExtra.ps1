# DeleteExtra.ps1 - Hapus cache Chrome, versi aplikasi lama, installer sisa, dan duplikat database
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

function Remove-Target {
    param([string]$Path, [string]$Label)
    if (-not (Test-Path $Path -ErrorAction SilentlyContinue)) {
        Write-Host ("  [SKIP] {0}" -f $Label) -ForegroundColor DarkGray
        return [long]0
    }
    
    # Check size
    $sz = [long]0
    if (Test-Path $Path -PathType Container) {
        $sz = Get-FolderSize $Path
    } else {
        $sz = (Get-Item $Path -Force -ErrorAction SilentlyContinue).Length
    }
    
    try {
        Remove-Item $Path -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host ("  [DEL]  {0}  ({1})" -f $Label, (Format-Size $sz)) -ForegroundColor Green
        return $sz
    } catch {
        Write-Host ("  [ERR]  {0} -- {1}" -f $Label, $_.Exception.Message) -ForegroundColor Red
        return [long]0
    }
}

$total = [long]0

Write-Host ""
Write-Host "  ============================================================" -ForegroundColor Cyan
Write-Host "   EXTRA DELETE - Cache Chrome, App Versi Lama & Duplikat" -ForegroundColor White
Write-Host "   $(Get-Date)" -ForegroundColor DarkGray
Write-Host "  ============================================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "  [ DISK SEBELUM ]" -ForegroundColor Yellow
$cBefore = (Get-PSDrive C).Free
$dBefore = (Get-PSDrive D).Free
Write-Host ("  Drive C: {0} free" -f (Format-Size $cBefore))
Write-Host ("  Drive D: {0} free" -f (Format-Size $dBefore))
Write-Host ""

# ================================================================
#  1. DRIVE C - CACHE & APP LAMA
# ================================================================
Write-Host "  ── [1] Drive C: Cache & Installer/Versi App Lama ──" -ForegroundColor Magenta

# Chrome File System Cache
$total += Remove-Target "C:\Users\ASUS\AppData\Local\Google\Chrome\User Data\Default\File System" "Google Chrome File System Cache"

# Figma - old versions & packages
$total += Remove-Target "C:\Users\ASUS\AppData\Local\Figma\app-125.10.8" "Figma app version 125.10.8 (Old)"
$total += Remove-Target "C:\ProgramData\ASUS\Figma\app-125.6.5" "Figma app version 125.6.5 (Old)"
if (Test-Path "C:\Users\ASUS\AppData\Local\Figma\packages") {
    Get-ChildItem "C:\Users\ASUS\AppData\Local\Figma\packages\*.nupkg" -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $total += Remove-Target $_.FullName "Figma Package: $_.Name"
    }
}
if (Test-Path "C:\ProgramData\ASUS\Figma\packages") {
    Get-ChildItem "C:\ProgramData\ASUS\Figma\packages\*.nupkg" -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $total += Remove-Target $_.FullName "Figma ProgramData Package: $_.Name"
    }
}

# Postman - old versions & packages
$total += Remove-Target "C:\Users\ASUS\AppData\Local\Postman\app-11.84.3" "Postman app version 11.84.3 (Old)"
if (Test-Path "C:\Users\ASUS\AppData\Local\Postman\packages") {
    Get-ChildItem "C:\Users\ASUS\AppData\Local\Postman\packages\*.nupkg" -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $total += Remove-Target $_.FullName "Postman Package: $_.Name"
    }
}

# Unity Hub Updater
$total += Remove-Target "C:\Users\ASUS\AppData\Local\unityhub-updater" "Unity Hub Updater Cache"

# Claude Packages
if (Test-Path "C:\Users\ASUS\AppData\Local\AnthropicClaude\packages") {
    Get-ChildItem "C:\Users\ASUS\AppData\Local\AnthropicClaude\packages\*.nupkg" -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $total += Remove-Target $_.FullName "Claude App Package: $_.Name"
    }
}

Write-Host ""

# ================================================================
#  2. DRIVE D - INSTALLERS & DUPLICATES
# ================================================================
Write-Host "  ── [2] Drive D: Installer Media & Duplikat ──" -ForegroundColor Magenta

# SQL Server 2019 installer media
$total += Remove-Target "D:\SQL2019" "SQL Server 2019 Installation Media"

# Adobe setup files inside Firefox dir
$total += Remove-Target "D:\APPS\Mozilla Firefox\Adobe" "Adobe Setup inside Firefox Folder"

# Laragon nested mysql duplicate extraction
$total += Remove-Target "D:\APPS\laragon\bin\mysql\mysql-5.7.39-winx64\mysql-5.7.39-winx64" "Laragon Nested MySQL Duplicate Folder"

# Interrupted Chrome downloads
$total += Remove-Target "D:\BACKUP C\Unconfirmed 460411.crdownload" "Interrupted Chrome Download (.crdownload)"

# WPS download folder
$total += Remove-Target "D:\BACKUP C\DOWNLOAD\wps_download" "WPS Office Setup Folder"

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
Write-Host ("  Drive C: {0} free  (+{1})" -f (Format-Size $cAfter), (Format-Size ($cAfter - $cBefore))) -ForegroundColor Cyan
Write-Host ("  Drive D: {0} free  (+{1})" -f (Format-Size $dAfter), (Format-Size ($dAfter - $dBefore))) -ForegroundColor Cyan
Write-Host ""
