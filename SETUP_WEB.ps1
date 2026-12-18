$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
dart run sqflite_common_ffi_web:setup
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
flutter run -d chrome --web-port=8080
