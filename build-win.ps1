# ConsoNance Windows Build Script
# Prerequisites:
#   - MSYS2 MinGW64 (gcc at C:\msys64\mingw64\bin)
#   - pkgconfiglite  (choco install pkgconfiglite -y)
#   - libdave v1.1.1 (run libdave_install.ps1)
#   - fix-libdave.ps1 run at least once

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $scriptDir

Write-Host "=== ConsoNance Windows Build ===" -ForegroundColor Cyan

$env:PATH            = "C:\msys64\mingw64\bin;" + [System.Environment]::GetEnvironmentVariable("PATH", "User") + ";" + $env:PATH
$env:PKG_CONFIG_PATH = [System.Environment]::GetEnvironmentVariable("PKG_CONFIG_PATH", "User")
$env:CGO_ENABLED     = "1"

# Prerequisite checks
if (-not (Get-Command "gcc" -ErrorAction SilentlyContinue)) {
    Write-Error "gcc not found. Install MSYS2 MinGW64."
}
if (-not (Get-Command "pkg-config" -ErrorAction SilentlyContinue)) {
    Write-Error "pkg-config not found. Run: choco install pkgconfiglite -y"
}

$null = & pkg-config --exists dave
if ($LASTEXITCODE -ne 0) {
    Write-Error "libdave not found. Run fix-libdave.ps1 and libdave_install.ps1 first."
}

Write-Host "gcc:        $((gcc --version)[0])"
Write-Host "pkg-config: $(pkg-config --version)"
Write-Host "libdave:    $(pkg-config --modversion dave)"

# Apply libdave patch
Write-Host ""
& "$scriptDir\fix-libdave.ps1"

# Read version
$ver     = (Select-String 'Version = ' "$scriptDir\version.go") -replace '.*Version = .(.+)..*', '$1'
$exeName = "ConsoNance-win-$ver.exe"

# Build (gopus produces harmless compiler warnings to stderr; ignore them)
Write-Host ""
Write-Host "Building $exeName..." -ForegroundColor Yellow
$ErrorActionPreference = "Continue"
go build -o $exeName . 2>$null
$buildExit = $LASTEXITCODE
$ErrorActionPreference = "Stop"
if ($buildExit -ne 0) {
    Write-Error "Build failed (exit $buildExit)."
}

# Copy libdave.dll (skip if already present and in use by a running process)
$dllSrc = "$env:LOCALAPPDATA\libdave\bin\libdave.dll"
if (Test-Path $dllSrc) {
    try {
        Copy-Item $dllSrc "libdave.dll" -Force
        Write-Host "Copied: libdave.dll"
    } catch {
        Write-Warning "libdave.dll copy skipped (file may be in use): $_"
    }
} else {
    Write-Warning "libdave.dll not found at: $dllSrc"
}

$exeSize = [Math]::Round((Get-Item $exeName).Length / 1MB, 1)
$dllSize = [Math]::Round((Get-Item "libdave.dll").Length / 1MB, 1)

Write-Host ""
Write-Host "Build complete!" -ForegroundColor Green
Write-Host "  $exeName  $exeSize MB"
Write-Host "  libdave.dll  $dllSize MB"
