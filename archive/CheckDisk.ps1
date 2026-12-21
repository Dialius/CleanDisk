$c = Get-PSDrive C
$d = Get-PSDrive D
Write-Host ("Drive C: Free=" + [math]::Round($c.Free/1GB,2) + " GB  |  Used=" + [math]::Round($c.Used/1GB,2) + " GB  |  Total=" + [math]::Round(($c.Free+$c.Used)/1GB,2) + " GB")
Write-Host ("Drive D: Free=" + [math]::Round($d.Free/1GB,2) + " GB  |  Used=" + [math]::Round($d.Used/1GB,2) + " GB  |  Total=" + [math]::Round(($d.Free+$d.Used)/1GB,2) + " GB")
