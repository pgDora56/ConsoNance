.PHONY: build-win fix-libdave dist clean deploy-docs

BINARY_NAME = ConsoNance
VERSION = $(shell powershell -Command "Select-String 'Version = ' version.go | ForEach-Object { $$_ -replace '.*\"(.+)\".*','$$1' }")

# Windows: ビルド + libdave.dll コピー
# 前提: MSYS2 MinGW64, pkgconfiglite, libdave が必要 (README 参照)
build-win:
	powershell -ExecutionPolicy Bypass -File build-win.ps1

# libdave のクロス CRT ヒープバグを修正する
# (MinGW の C.free() → DLL 付属の daveFree() に置き換え)
fix-libdave:
	powershell -ExecutionPolicy Bypass -File fix-libdave.ps1

# 配布用 zip を生成
dist: build-win
	powershell -ExecutionPolicy Bypass -Command "& { $$ver = (Get-Content version.go | Select-String 'Version = ') -replace '.*Version = .(.+)..*','$$1'; $$exe = 'ConsoNance-win-' + $$ver + '.exe'; $$zip = 'ConsoNance-v' + $$ver + '-windows-x64.zip'; Compress-Archive -Force -Path $$exe,libdave.dll,LICENSE,NOTICE -DestinationPath $$zip; Write-Host \"Created: $$zip\" }"

# ビルド成果物を削除
clean:
	powershell -Command "Remove-Item -ErrorAction SilentlyContinue ConsoNance-win-*.exe, libdave.dll, ConsoNance-v*-windows-x64.zip"

# ドキュメントのデプロイ
deploy-docs:
	rsync -avz --delete docs/ nance:/deploy/consonance/docs/
