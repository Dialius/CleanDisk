# DeleteBig.ps1 - Hapus Android SDK, Visual Studio, node_modules project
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
Write-Host "   BIG DELETE - Android SDK + VS + node_modules" -ForegroundColor White
Write-Host "   $(Get-Date)" -ForegroundColor DarkGray
Write-Host "  ============================================================" -ForegroundColor Cyan

Write-Host ""
Write-Host "  [ DISK SEBELUM ]" -ForegroundColor Yellow
$cBefore = (Get-PSDrive C).Free
$dBefore = (Get-PSDrive D).Free
Write-Host ("  Drive C: {0} free" -f (Format-Size $cBefore))
Write-Host ("  Drive D: {0} free" -f (Format-Size $dBefore))

# ================================================================
#  1. ANDROID SDK SYSTEM IMAGES
# ================================================================
Write-Host ""
Write-Host "  ── [1] Android SDK System Images ──" -ForegroundColor Magenta
$total += Remove-Target "D:\Android_Data\Sdk\system-images" "Android SDK system-images (semua)"

# ================================================================
#  2. VISUAL STUDIO
# ================================================================
Write-Host ""
Write-Host "  ── [2] Microsoft Visual Studio ──" -ForegroundColor Magenta

# Stop proses VS terlebih dahulu
Get-Process -Name "devenv","VSInitializer","vs_installer","ServiceHub*" -ErrorAction SilentlyContinue | 
    Stop-Process -Force -ErrorAction SilentlyContinue

$total += Remove-Target "C:\Program Files\Microsoft Visual Studio"         "Program Files\Microsoft Visual Studio"
$total += Remove-Target "C:\Program Files (x86)\Microsoft Visual Studio"   "Program Files (x86)\Microsoft Visual Studio"
$total += Remove-Target "C:\ProgramData\Microsoft\VisualStudio"            "ProgramData\Microsoft\VisualStudio"
$total += Remove-Target "C:\Users\$env:USERNAME\AppData\Local\Microsoft\VisualStudio"  "AppData\Local\Microsoft\VisualStudio"
$total += Remove-Target "C:\Users\$env:USERNAME\AppData\Roaming\Microsoft\VisualStudio" "AppData\Roaming\Microsoft\VisualStudio"

# Hapus registry VS
Write-Host "  [REG]  Membersihkan registry Visual Studio..." -ForegroundColor DarkGray
$vsRegPaths = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall",
    "HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall"
)
foreach ($rp in $vsRegPaths) {
    if (Test-Path $rp) {
        Get-ChildItem $rp -ErrorAction SilentlyContinue | ForEach-Object {
            $dn = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).DisplayName
            if ($dn -match "Visual Studio" -and $dn -notmatch "Code" -and $dn -notmatch "Build Tools") {
                try {
                    Remove-Item $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue
                    Write-Host ("  [REG DEL] {0}" -f $dn) -ForegroundColor Green
                } catch {}
            }
        }
    }
}

# ================================================================
#  3. NODE_MODULES PROJECT (Aman di-delete, npm install untuk restore)
# ================================================================
Write-Host ""
Write-Host "  ── [3] node_modules Project ──" -ForegroundColor Magenta
Write-Host "  (Internal tools seperti VS Code, Antigravity, npm global dilewati)" -ForegroundColor DarkGray

$projectNodeModules = @(
    # Project Portofolio
    @{ Path = "D:\Portofolio-real\node_modules";                     Label = "Portofolio-real" },
    # Project Task Monitor
    @{ Path = "D:\task-monitor\node_modules";                        Label = "task-monitor" },
    # Project JAJ
    @{ Path = "D:\JAJ\jaj-frontend\node_modules";                    Label = "JAJ\jaj-frontend" },
    @{ Path = "D:\JAJ\jaj-backend\node_modules";                     Label = "JAJ\jaj-backend" },
    # Laragon projects
    @{ Path = "D:\APPS\laragon\www\task-monitor\node_modules";       Label = "laragon\task-monitor" },
    @{ Path = "D:\APPS\laragon\www\task-monitor\apps\web\node_modules"; Label = "laragon\task-monitor\apps\web" },
    @{ Path = "D:\APPS\laragon\www\wedding-invitation\node_modules"; Label = "laragon\wedding-invitation" },
    @{ Path = "D:\APPS\laragon\www\jastiphype\node_modules";         Label = "laragon\jastiphype" },
    # JastipHype
    @{ Path = "D:\APPS\jastiphype\node_modules";                     Label = "APPS\jastiphype" },
    @{ Path = "D:\JastipHype\domains\terminal.jastiphype.shop\api\node_modules"; Label = "JastipHype\api" },
    # Bot / Project kecil lainnya
    @{ Path = "D:\delete_bot_command\node_modules";                  Label = "delete_bot_command" },
    @{ Path = "D:\Nalar\nalar-backend\node_modules";                 Label = "Nalar\nalar-backend" },
    # Invora (bisa npm install ulang kapan saja)
    @{ Path = "D:\Invora\node_modules";                              Label = "Invora (root)" },
    @{ Path = "D:\Invora\backend\node_modules";                      Label = "Invora\backend" },
    @{ Path = "D:\Invora\frontend\node_modules";                     Label = "Invora\frontend" },
    # OneDrive RDP mods
    @{ Path = "C:\Users\$env:USERNAME\OneDrive\Documents\Rotasi luci\RDP ALL\mods2\mods2\node_modules"; Label = "OneDrive\mods2" },
    @{ Path = "C:\Users\$env:USERNAME\OneDrive\Documents\Rotasi luci\RDP ALL\Online_Mods\mods2\node_modules"; Label = "OneDrive\Online_Mods" }
)

foreach ($target in $projectNodeModules) {
    $total += Remove-Target $target.Path ("node_modules: " + $target.Label)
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
Write-Host ("  Drive C: {0} free  (+{1})" -f (Format-Size $cAfter), (Format-Size ($cAfter - $cBefore))) -ForegroundColor Cyan
Write-Host ("  Drive D: {0} free  (+{1})" -f (Format-Size $dAfter), (Format-Size ($dAfter - $dBefore))) -ForegroundColor Cyan
Write-Host ""
Write-Host "  CATATAN: Untuk restore node_modules project, jalankan:" -ForegroundColor Yellow
Write-Host "           cd [folder-project] && npm install" -ForegroundColor DarkGray
Write-Host ""
