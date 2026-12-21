# DeleteAdobe.ps1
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

function Remove-AdobeFolder {
    param([string]$Path, [string]$Label)
    if (-not (Test-Path $Path -ErrorAction SilentlyContinue)) {
        Write-Host ("  [SKIP] {0}  -- tidak ditemukan" -f $Label) -ForegroundColor DarkGray
        return [long]0
    }
    $sz = Get-FolderSize $Path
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
Write-Host "   DELETE ADOBE - VinTheGreat CleanDisk" -ForegroundColor White
Write-Host "   $(Get-Date)" -ForegroundColor DarkGray
Write-Host "  ============================================================" -ForegroundColor Cyan

Write-Host ""
Write-Host "  [ DISK SEBELUM ]" -ForegroundColor Yellow
$cBefore = (Get-PSDrive C).Free
$dBefore = (Get-PSDrive D).Free
Write-Host ("  Drive C: {0} free" -f (Format-Size $cBefore))
Write-Host ("  Drive D: {0} free" -f (Format-Size $dBefore))

# ── Step 1: Hapus Creative Cloud dulu (agar tidak ada proses yang jalan) ──
Write-Host ""
Write-Host "  ── [1] Menghentikan proses Adobe yang berjalan..." -ForegroundColor Magenta
$adobeProcesses = @("Creative Cloud", "AdobeUpdateService", "AGMService", "AGSService",
                     "AdobeIPCBroker", "Adobe CEF Helper", "Illustrator", "Acrobat", "AcroRd32")
foreach ($proc in $adobeProcesses) {
    Get-Process -Name $proc -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
Write-Host "     Proses Adobe dihentikan." -ForegroundColor DarkGray

# ── Step 2: Hapus folder aplikasi utama di D:\APPS ──
Write-Host ""
Write-Host "  ── [2] Hapus Folder Aplikasi Adobe (D:\APPS\Adobe) ──" -ForegroundColor Magenta
$total += Remove-AdobeFolder "D:\APPS\Adobe\Adobe Illustrator 2021" "Adobe Illustrator 2021"
$total += Remove-AdobeFolder "D:\APPS\Adobe\Acrobat DC"             "Adobe Acrobat DC"
$total += Remove-AdobeFolder "D:\APPS\Adobe\Adobe Creative Cloud"    "Adobe Creative Cloud (D:\APPS)"
$total += Remove-AdobeFolder "D:\APPS\Adobe\Adobe Creative Cloud Experience" "Adobe CC Experience (D:\APPS)"
$total += Remove-AdobeFolder "D:\APPS\Adobe"                        "Sisa folder D:\APPS\Adobe"

# ── Step 3: Hapus dari Program Files ──
Write-Host ""
Write-Host "  ── [3] Hapus dari Program Files ──" -ForegroundColor Magenta
$total += Remove-AdobeFolder "C:\Program Files\Adobe"               "Program Files\Adobe"
$total += Remove-AdobeFolder "C:\Program Files (x86)\Adobe"         "Program Files (x86)\Adobe"

# ── Step 4: Hapus Common Files Adobe ──
Write-Host ""
Write-Host "  ── [4] Hapus Common Files Adobe ──" -ForegroundColor Magenta
$total += Remove-AdobeFolder "C:\Program Files\Common Files\Adobe"           "Common Files\Adobe (64-bit)"
$total += Remove-AdobeFolder "C:\Program Files (x86)\Common Files\Adobe"     "Common Files\Adobe (32-bit)"

# ── Step 5: Hapus ProgramData & AppData ──
Write-Host ""
Write-Host "  ── [5] Hapus ProgramData & AppData Adobe ──" -ForegroundColor Magenta
$total += Remove-AdobeFolder "C:\ProgramData\Adobe"                                       "ProgramData\Adobe"
$total += Remove-AdobeFolder "C:\Users\$env:USERNAME\AppData\Local\Adobe"                 "AppData\Local\Adobe"
$total += Remove-AdobeFolder "C:\Users\$env:USERNAME\AppData\Roaming\Adobe"               "AppData\Roaming\Adobe"

# ── Step 6: Hapus Registry (uninstall entry Creative Cloud) ──
Write-Host ""
Write-Host "  ── [6] Hapus Registry Entry Adobe Creative Cloud ──" -ForegroundColor Magenta
$regPaths = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall",
    "HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall"
)
foreach ($rp in $regPaths) {
    if (Test-Path $rp) {
        Get-ChildItem $rp -ErrorAction SilentlyContinue | ForEach-Object {
            $dn = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).DisplayName
            if ($dn -match "Adobe") {
                try {
                    Remove-Item $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue
                    Write-Host ("  [REG DEL] {0}" -f $dn) -ForegroundColor Green
                } catch {}
            }
        }
    }
}

# ── HASIL ──
Write-Host ""
Write-Host "  ============================================================" -ForegroundColor Green
Write-Host ("  ADOBE DELETED! Total dibebaskan: " + (Format-Size $total)) -ForegroundColor Green
Write-Host "  ============================================================" -ForegroundColor Green
Write-Host ""
Write-Host "  [ DISK SESUDAH ]" -ForegroundColor Yellow
$cAfter = (Get-PSDrive C).Free
$dAfter = (Get-PSDrive D).Free
Write-Host ("  Drive C: {0} free  (+{1})" -f (Format-Size $cAfter), (Format-Size ($cAfter - $cBefore))) -ForegroundColor Cyan
Write-Host ("  Drive D: {0} free  (+{1})" -f (Format-Size $dAfter), (Format-Size ($dAfter - $dBefore))) -ForegroundColor Cyan
Write-Host ""
