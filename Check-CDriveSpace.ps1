# C:\ Drive Disk Usage Analyzer (Read-Only - Does not delete anything)
$ErrorActionPreference = 'SilentlyContinue'

function Format-Size([double]$bytes) {
    if ($bytes -ge 1GB) { return "{0:N2} GB" -f ($bytes / 1GB) }
    if ($bytes -ge 1MB) { return "{0:N2} MB" -f ($bytes / 1MB) }
    return "{0:N2} KB" -f ($bytes / 1KB)
}

function Get-FolderSize($path) {
    $sum = (Get-ChildItem -LiteralPath $path -Recurse -File -Force -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum).Sum
    if (-not $sum) { return 0 }
    return [double]$sum
}

Clear-Host
Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host "  C: Drive Space Breakdown (Read-Only Audit)" -ForegroundColor Cyan
Write-Host "=========================================================" -ForegroundColor Cyan

# 1. Drive Summary
$drive = Get-PSDrive C
$total = ($drive.Used + $drive.Free)
Write-Host ("Total: {0} | Used: {1} | Free: {2}`n" -f (Format-Size $total), (Format-Size $drive.Used), (Format-Size $drive.Free)) -ForegroundColor Yellow

# 2. Top-level folders on C:\
Write-Host "[1/4] Scanning top-level folders in C:\ (this may take 1-2 minutes)..." -ForegroundColor Green
$topFolders = Get-ChildItem -LiteralPath "C:\" -Directory -Force | ForEach-Object {
    [PSCustomObject]@{
        Folder = $_.FullName
        SizeGB = [math]::Round((Get-FolderSize $_.FullName) / 1GB, 2)
    }
} | Sort-Object SizeGB -Descending | Select-Object -First 15
$topFolders | Format-Table -AutoSize

# 3. Breakdown inside your User Profile (including hidden AppData & .ollama)
Write-Host "[2/4] Scanning your User Profile ($env:USERPROFILE)..." -ForegroundColor Green
$userFolders = Get-ChildItem -LiteralPath $env:USERPROFILE -Directory -Force | ForEach-Object {
    [PSCustomObject]@{
        Folder = $_.Name
        SizeGB = [math]::Round((Get-FolderSize $_.FullName) / 1GB, 2)
    }
} | Sort-Object SizeGB -Descending | Select-Object -First 15
$userFolders | Format-Table -AutoSize

# 4. Known Space Hogs on Windows (System, Temp, Ollama)
Write-Host "[3/4] Checking common hidden space hogs..." -ForegroundColor Green
$checks = @(
    "C:\hiberfil.sys",
    "C:\pagefile.sys",
    "$env:USERPROFILE\.ollama",
    "$env:USERPROFILE\AppData\Local\Temp",
    "C:\Windows\Temp",
    "C:\Windows\SoftwareDistribution\Download"
)
$hogResults = foreach ($item in $checks) {
    if (Test-Path -LiteralPath $item) {
        $obj = Get-Item -LiteralPath $item -Force
        $bytes = if ($obj.PSIsContainer) { Get-FolderSize $item } else { $obj.Length }
        [PSCustomObject]@{
            Path   = $item
            SizeGB = [math]::Round($bytes / 1GB, 2)
        }
    }
}
$hogResults | Format-Table -AutoSize

# 5. Top 20 Largest Individual Files inside your User Profile
Write-Host "[4/4] Finding top 20 largest files in $env:USERPROFILE..." -ForegroundColor Green
$bigFiles = Get-ChildItem -LiteralPath $env:USERPROFILE -Recurse -File -Force -ErrorAction SilentlyContinue |
    Sort-Object Length -Descending |
    Select-Object -First 20 |
    ForEach-Object {
        [PSCustomObject]@{
            SizeGB = [math]::Round($_.Length / 1GB, 2)
            File   = $_.FullName
        }
    }
$bigFiles | Format-Table -AutoSize

Write-Host "Done! Review the tables above to see what is using your C: drive." -ForegroundColor Cyan