$sdkFolder = Join-Path (Split-Path $PSScriptRoot -Parent) '.toolchain'
if (Test-Path -LiteralPath "$sdkFolder\flutter\bin\flutter.bat") {
  $env:Path = "$sdkFolder\git\cmd;$sdkFolder\flutter\bin;$sdkFolder\node;" + $env:Path
  $env:PUB_CACHE = "$sdkFolder\pub"
}
