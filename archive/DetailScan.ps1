# DetailScan.ps1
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

Write-Host "=== SCAN DETAIL ANDROID SDK SYSTEM IMAGES ===" -ForegroundColor Cyan
$sdkPath = "D:\Android_Data\Sdk\system-images"
if (Test-Path $sdkPath) {
    # Scan all directories inside system-images
    $images = Get-ChildItem $sdkPath -Recurse -Directory -Depth 3 -ErrorAction SilentlyContinue
    # We want to list the leaf folders (where system.img usually resides)
    $leafDirs = Get-ChildItem $sdkPath -Recurse -Filter "system.img" -ErrorAction SilentlyContinue | ForEach-Object { $_.DirectoryName } | Unique
    if ($leafDirs) {
        foreach ($dir in $leafDirs) {
            $sz = Get-FolderSize $dir
            $relative = $dir.Substring($sdkPath.Length + 1)
            Write-Host ("  {0,8}  {1}" -f (Format-Size $sz), $relative)
        }
    } else {
        Write-Host "  Tidak ada system.img yang terdeteksi."
    }
} else {
    Write-Host "  Path D:\Android_Data\Sdk\system-images tidak ditemukan."
}

Write-Host ""
Write-Host "=== SCAN DETAIL NODE_MODULES AKTIF / LAINNYA ===" -ForegroundColor Green

# List node_modules yang tersisa setelah pembersihan sebelumnya
$nmC = Get-ChildItem "C:\Users\$env:USERNAME" -Filter "node_modules" -Recurse -Directory -Force -ErrorAction SilentlyContinue
$nmD = Get-ChildItem "D:\" -Filter "node_modules" -Recurse -Directory -Force -ErrorAction SilentlyContinue
$allNm = @($nmC) + @($nmD) | Where-Object { $_ -ne $null }

$totalSize = [long]0
$activeList = @()

foreach ($nm in $allNm) {
    # Lewati folder node_modules yang ada di dalam node_modules lain (sub-dependencies)
    if ($nm.FullName -match "node_modules.*node_modules") { continue }
    
    $sz = Get-FolderSize $nm.FullName
    if ($sz -gt 5MB) {
        $totalSize += $sz
        $activeList += [PSCustomObject]@{
            Size = $sz
            Path = $nm.FullName
        }
    }
}

$activeList | Sort-Object Size -Descending | ForEach-Object {
    Write-Host ("  {0,8}  {1}" -f (Format-Size $_.Size), $_.Path)
}

Write-Host ""
Write-Host ("Total Ukuran node_modules Aktif: " + (Format-Size $totalSize)) -ForegroundColor Yellow
