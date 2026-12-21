# ScanAdobe.ps1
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

$adobePaths = @(
    "C:\Program Files\Adobe",
    "C:\Program Files (x86)\Adobe",
    "C:\Program Files\Common Files\Adobe",
    "C:\Program Files (x86)\Common Files\Adobe",
    "C:\ProgramData\Adobe",
    "C:\Users\$env:USERNAME\AppData\Local\Adobe",
    "C:\Users\$env:USERNAME\AppData\Roaming\Adobe",
    "D:\APPS\Adobe" # Berdasarkan temuan node_modules sebelumnya
)

Write-Host "=== SCAN FOLDER ADOBE ===" -ForegroundColor Cyan
$totalAdobe = [long]0

foreach ($path in $adobePaths) {
    if (Test-Path $path) {
        $sz = Get-FolderSize $path
        $totalAdobe += $sz
        Write-Host ("  {0,8}  {1}" -f (Format-Size $sz), $path)
        
        # Cari tahu subfolder apa saja di dalamnya (satu tingkat di bawahnya)
        $subDirs = Get-ChildItem $path -Directory -ErrorAction SilentlyContinue
        foreach ($sd in $subDirs) {
            $subSz = Get-FolderSize $sd.FullName
            if ($subSz -gt 10MB) {
                Write-Host ("    --> {0,8}  {1}" -f (Format-Size $subSz), $sd.Name) -ForegroundColor DarkGray
            }
        }
    }
}

Write-Host ""
Write-Host ("Total Ukuran Folder Adobe: " + (Format-Size $totalAdobe)) -ForegroundColor Yellow
