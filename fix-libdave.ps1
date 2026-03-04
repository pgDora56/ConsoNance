# fix-libdave.ps1
# libdave Go bindings cross-CRT heap bug fix.
#
# Problem:
#   github.com/disgoorg/godave/libdave@v0.1.0 utils.go uses MinGW C.free()
#   to release memory allocated by MSVC malloc() inside libdave.dll,
#   causing heap corruption and process crash.
#
# Fix:
#   Replace C.free() with C.daveFree() (the DLL's own free function).
#
# Note:
#   This modifies the Go module cache directly.
#   Re-run this script after 'go clean -modcache'.

$ErrorActionPreference = "Stop"

$gopath = (go env GOPATH)
$utilsPath = "$gopath\pkg\mod\github.com\disgoorg\godave\libdave@v0.1.0\utils.go"

if (-not (Test-Path $utilsPath)) {
    Write-Error "utils.go not found: $utilsPath. Run 'go mod download' first."
    exit 1
}

$content = [System.IO.File]::ReadAllText($utilsPath)

if ($content.Contains("C.daveFree")) {
    Write-Host "fix-libdave: already patched." -ForegroundColor Green
    exit 0
}

Write-Host "fix-libdave: patching $utilsPath ..."

attrib -r $utilsPath

$cgoLine = '// #cgo pkg-config: dave' + [System.Environment]::NewLine
$includeLine = '// #include "dave.h"' + [System.Environment]::NewLine
$oldHeader = '// #include <stdlib.h>'
$newHeader = $cgoLine + $includeLine + $oldHeader

$fixed = $content.Replace($oldHeader, $newHeader)
$fixed = $fixed.Replace('C.free(unsafe.Pointer(cArray))', 'C.daveFree(unsafe.Pointer(cArray))')

if ($fixed -eq $content) {
    Write-Warning "Pattern not found. utils.go format may have changed."
    exit 1
}

[System.IO.File]::WriteAllText($utilsPath, $fixed)
Write-Host "fix-libdave: done." -ForegroundColor Green
