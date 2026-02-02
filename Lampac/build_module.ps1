# Build single module
param (
    [Parameter(Mandatory=$true)]
    [string]$ModuleName,
    [string]$OutputDir = "module_build"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ModuleName)) {
    Write-Error "Module directory '$ModuleName' not found!"
}

Write-Host "Building Module: $ModuleName..." -ForegroundColor Cyan

if (Test-Path $OutputDir) {
    Remove-Item -Recurse -Force $OutputDir
}

dotnet publish $ModuleName -c Release -o $OutputDir

Write-Host "Build Complete!" -ForegroundColor Green
Write-Host "DLL Location: $OutputDir/$ModuleName.dll"
