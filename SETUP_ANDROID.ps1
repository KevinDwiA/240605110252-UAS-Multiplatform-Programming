$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
flutter devices
flutter run
