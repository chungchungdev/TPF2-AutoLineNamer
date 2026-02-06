<#
.SYNOPSIS
    Copies mod files to Steam Workshop staging area
.DESCRIPTION
    Finds Steam installation, locates user data folder, and copies mod files to staging area
.PARAMETER UserId
    Steam user ID (optional - will auto-detect first numeric folder if not provided)
.PARAMETER ModName
    Name of the mod folder in staging area
.EXAMPLE
    .\deploy_to_steam.ps1 -ModName "My_Awesome_Mod_1"
.EXAMPLE
    .\deploy_to_steam.ps1 -UserId "123456789" -ModName "My_Awesome_Mod_1"
#>

param(
    [Parameter(Mandatory = $false)]
    [string]$UserId,
    
    [Parameter(Mandatory = $true)]
    [string]$ModName
)

function Find-SteamFolder {
    # Common Steam installation paths
    $steamPaths = @(
        "C:\Program Files (x86)\Steam"#,
        # "C:\Program Files\Steam",
        # "D:\Steam",
        # "E:\Steam"
    )
    
    # Check registry for Steam path
    try {
        $regPath = Get-ItemProperty -Path "HKCU:\Software\Valve\Steam" -Name "SteamPath" -ErrorAction SilentlyContinue
        if ($regPath.SteamPath) {
            $steamPaths = @($regPath.SteamPath.Replace('/', '\')) + $steamPaths
        }
    }
    catch {}
    
    # Find first existing path
    foreach ($path in $steamPaths) {
        if (Test-Path $path) {
            return $path
        }
    }
    
    throw "Steam installation folder not found."
}

function Get-FirstNumericFolder {
    param([string]$Path)
    
    $folders = Get-ChildItem -Path $Path -Directory -ErrorAction SilentlyContinue | 
    Where-Object { $_.Name -match '^\d+$' } |
    Select-Object -First 1
    
    if ($folders) {
        return $folders.Name
    }
    
    throw "No numeric user folder found in $Path"
}

# Main script execution
try {
    Write-Host "Finding Steam installation..." -ForegroundColor Cyan
    $steamFolder = Find-SteamFolder
    Write-Host "Steam found at: $steamFolder" -ForegroundColor Green
    
    # Determine UserId
    $userDataPath = Join-Path $steamFolder "userdata"
    if (-not $UserId) {
        Write-Host "No UserId provided, auto-detecting..." -ForegroundColor Yellow
        $UserId = Get-FirstNumericFolder -Path $userDataPath
        Write-Host "Using UserId: $UserId" -ForegroundColor Green
    }
    
    # Build destination path
    $destinationPath = Join-Path $steamFolder "userdata\$UserId\1066780\local\staging_area\$ModName"
    Write-Host "Destination: $destinationPath" -ForegroundColor Cyan

    # Get source path (parent directory of script location)
    $scriptPath = $PSScriptRoot
    $sourcePath = Split-Path $scriptPath -Parent
    Write-Host "Source: $sourcePath" -ForegroundColor Cyan
    
    # Clear destination if it exists
    if (Test-Path $destinationPath) {
        Write-Host "Destination exists, clearing contents..." -ForegroundColor Yellow
        Remove-Item -Path "$destinationPath\*" -Recurse -Force
    }
    else {
        Write-Host "Creating destination folder..." -ForegroundColor Yellow
        New-Item -Path $destinationPath -ItemType Directory -Force | Out-Null
    }
    
    # Get current directory (source)
    $sourcePath = Get-Location
    Write-Host "Copying files from: $sourcePath" -ForegroundColor Cyan
    
    # Copy files and folders
    Write-Host "`nCopying files:" -ForegroundColor Cyan
    
    # 1. *.lua files
    Get-ChildItem -Path $sourcePath -Filter "*.lua" -File -Recurse | ForEach-Object {
        $relativePath = $_.FullName.Substring($sourcePath.Path.Length + 1)
        $destFile = Join-Path $destinationPath $relativePath
        $destDir = Split-Path $destFile -Parent
        if (-not (Test-Path $destDir)) {
            New-Item -Path $destDir -ItemType Directory -Force | Out-Null
        }
        Copy-Item -Path $_.FullName -Destination $destFile -Force
        Write-Host "  ✓ $relativePath" -ForegroundColor Gray
    }
    
    # 2. "res" folder
    if (Test-Path (Join-Path $sourcePath "res")) {
        Copy-Item -Path (Join-Path $sourcePath "res") -Destination $destinationPath -Recurse -Force
        Write-Host "  ✓ res\" -ForegroundColor Gray
    }
    
    # 3. *.tga files
    Get-ChildItem -Path $sourcePath -Filter "*.tga" -File | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination $destinationPath -Force
        Write-Host "  ✓ $($_.Name)" -ForegroundColor Gray
    }
    
    # 4. *_preview.jpg files
    Get-ChildItem -Path $sourcePath -Filter "*_preview.jpg" -File | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination $destinationPath -Force
        Write-Host "  ✓ $($_.Name)" -ForegroundColor Gray
    }
    
    # 5. workshop_fileid.txt
    if (Test-Path (Join-Path $sourcePath "workshop_fileid.txt")) {
        Copy-Item -Path (Join-Path $sourcePath "workshop_fileid.txt") -Destination $destinationPath -Force
        Write-Host "  ✓ workshop_fileid.txt" -ForegroundColor Gray
    }
    
    # 6. *.md files
    Get-ChildItem -Path $sourcePath -Filter "*.md" -File | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination $destinationPath -Force
        Write-Host "  ✓ $($_.Name)" -ForegroundColor Gray
    }
    
    # 7. LICENSE
    if (Test-Path (Join-Path $sourcePath "LICENSE")) {
        Copy-Item -Path (Join-Path $sourcePath "LICENSE") -Destination $destinationPath -Force
        Write-Host "  ✓ LICENSE" -ForegroundColor Gray
    }
    
    Write-Host "`n✓ Mod files copied successfully!" -ForegroundColor Green
    Write-Host "Destination: $destinationPath" -ForegroundColor Green
    
}
catch {
    Write-Host "`n✗ Error: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
