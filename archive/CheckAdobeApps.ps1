# CheckAdobeApps.ps1
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host "=== MENCARI APLIKASI ADOBE YANG TERINSTAL DI SISTEM ===" -ForegroundColor Cyan

# 1. Cari di Registry Windows (64-bit & 32-bit)
$regPaths = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

$installedApps = Get-ItemProperty $regPaths -ErrorAction SilentlyContinue | 
    Where-Object { $_.DisplayName -match "Adobe" } | 
    Select-Object DisplayName, DisplayVersion, Publisher, UninstallString

if ($installedApps) {
    Write-Host "Ditemukan di Registry (Installed Apps):" -ForegroundColor Green
    foreach ($app in $installedApps) {
        Write-Host "  ● Name    : $($app.DisplayName)"
        Write-Host "    Version : $($app.DisplayVersion)"
        Write-Host "    Publisher: $($app.Publisher)"
        Write-Host "------------------------------------------------"
    }
} else {
    Write-Host "Tidak ada aplikasi Adobe yang terdaftar secara resmi di Registry Windows." -ForegroundColor Yellow
}

# 2. Cek apakah executable utama Illustrator dan Acrobat masih ada di folder target
Write-Host ""
Write-Host "Checking Executable Files in Folders:" -ForegroundColor Cyan

$executables = @(
    @{ Name = "Adobe Illustrator 2021"; Path = "D:\APPS\Adobe\Adobe Illustrator 2021\Support Files\Contents\Windows\Illustrator.exe" },
    @{ Name = "Adobe Acrobat Reader / Pro"; Path = "D:\APPS\Adobe\Acrobat DC\Acrobat\Acrobat.exe" },
    @{ Name = "Adobe Acrobat Reader / Pro (Alternatif)"; Path = "D:\APPS\Adobe\Acrobat DC\Acrobat\AcroRd32.exe" }
)

foreach ($exe in $executables) {
    if (Test-Path $exe.Path) {
        $file = Get-Item $exe.Path
        Write-Host "  [ADA] $($exe.Name)" -ForegroundColor Green
        Write-Host "        Path   : $($file.FullName)"
        Write-Host "        Ukuran : $([math]::Round($file.Length / 1MB, 2)) MB"
    } else {
        Write-Host "  [TIDAK ADA] $($exe.Name) di path yang diperkirakan." -ForegroundColor DarkGray
    }
}
