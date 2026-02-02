# Build full project with Nightly structure
$ErrorActionPreference = "Stop"

# Paths
$PublishDir = "publish"
$LampacCsproj = "Lampac/Lampac.csproj"
$CloudflareCsproj = "Build/cloudflare/Lampac.csproj"
$BackupCsproj = "Lampac/Lampac.csproj.bak"

# Cleanup previous build
if (Test-Path $PublishDir) {
    Remove-Item -Recurse -Force $PublishDir
}
New-Item -ItemType Directory -Force -Path $PublishDir | Out-Null

# 1. Swap Lampac.csproj
Write-Host "Swapping Lampac.csproj..." -ForegroundColor Cyan
if (Test-Path $CloudflareCsproj) {
    Copy-Item $LampacCsproj $BackupCsproj -Force
    Copy-Item $CloudflareCsproj $LampacCsproj -Force
} else {
    Write-Warning "Build/cloudflare/Lampac.csproj not found. Using default."
}

try {
    # 2. Publish Lampac
    Write-Host "Building Lampac..." -ForegroundColor Green
    dotnet publish Lampac -c Release -o $PublishDir
}
finally {
    # Restore original csproj
    if (Test-Path $BackupCsproj) {
        Move-Item $BackupCsproj $LampacCsproj -Force
    }
}

# 3. Create runtimes/references structure
$RefsDir = "$PublishDir/runtimes/references"
New-Item -ItemType Directory -Force -Path $RefsDir | Out-Null

# Move all DLLs except Lampac.dll to references
Get-ChildItem -Path $PublishDir -Filter "*.dll" | Where-Object { $_.Name -ne "Lampac.dll" } | ForEach-Object {
    Move-Item -Path $_.FullName -Destination $RefsDir
}

# Move pdb if exists
if (Test-Path "$PublishDir/Shared.pdb") {
    Move-Item "$PublishDir/Shared.pdb" "$RefsDir/Shared.pdb"
}

# Move language folders if they exist
$Langs = @("cs", "de", "es", "fr", "it", "ja", "ko", "pl", "pt-BR", "ru", "tr", "zh-Hans", "zh-Hant")
foreach ($lang in $Langs) {
    if (Test-Path "$PublishDir/$lang") {
        Move-Item "$PublishDir/$lang" $RefsDir
    }
}

# Remove unused runtimes folders (optional clean up to match nightlies.sh)
Get-ChildItem -Path "$PublishDir/runtimes" -Directory | Where-Object { $_.Name -ne "references" } | ForEach-Object {
    Remove-Item -Recurse -Force $_.FullName
}

# 4. Build Modules
$ModulesDir = "$PublishDir/module"
New-Item -ItemType Directory -Force -Path $ModulesDir | Out-Null
$Modules = @("DLNA", "JacRed", "Merchant", "Online", "Catalog", "SISI", "TorrServer", "Tracks")

foreach ($mod in $Modules) {
    Write-Host "Building Module: $mod..." -ForegroundColor Cyan
    $TempDir = "$PublishDir/temp_$mod"
    dotnet publish $mod -c Release -o $TempDir
    
    if (Test-Path "$TempDir/$mod.dll") {
        Copy-Item "$TempDir/$mod.dll" $ModulesDir
    } else {
        Write-Error "Failed to build $mod"
    }
    Remove-Item -Recurse -Force $TempDir
}

# 5. Copy BaseModule source
Write-Host "Copying BaseModule..." -ForegroundColor Cyan
$BaseModDir = "$PublishDir/basemod"
New-Item -ItemType Directory -Force -Path $BaseModDir | Out-Null
# Copy content of BaseModule/Controllers into publish/basemod/Controllers
if (Test-Path "BaseModule/Controllers") {
    $DestControllers = "$BaseModDir/Controllers"
    New-Item -ItemType Directory -Force -Path $DestControllers | Out-Null
    Copy-Item "BaseModule/Controllers/*" $DestControllers -Recurse -Force
}

# 6. Download cloudflare.zip for default configs
Write-Host "Downloading cloudflare.zip (default configs)..." -ForegroundColor Cyan
$ZipUrl = "https://lampac.sh/update/cloudflare.zip"
$ZipFile = "$PublishDir/cloudflare.zip"

try {
    Invoke-WebRequest -Uri $ZipUrl -OutFile $ZipFile -UseBasicParsing
    
    # Extract
    Expand-Archive -Path $ZipFile -DestinationPath $PublishDir -Force
    Remove-Item -Force $ZipFile
    Write-Host "Configs extracted." -ForegroundColor Green
}
catch {
    Write-Warning "Failed to download/extract cloudflare.zip. Default configs (init.conf, example.conf) will be missing."
    Write-Warning $_.Exception.Message
}

# 7. Create update.sh from nightlies_update.sh
if (Test-Path "Build/cloudflare/nightlies_update.sh") {
    Copy-Item "Build/cloudflare/nightlies_update.sh" "$PublishDir/update.sh" -Force
}

Write-Host "Build Complete!" -ForegroundColor Green
Write-Host "Output directory: $PublishDir"
