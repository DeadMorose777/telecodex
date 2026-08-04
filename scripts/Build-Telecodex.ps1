Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$MsvcToolsRoot = Join-Path $RepoRoot ".msvc-kit\VC\Tools\MSVC"
$SdkRoot = "C:\Program Files (x86)\Windows Kits\10"
$Cargo = (Get-Command cargo -ErrorAction Stop).Source
$RustBin = Split-Path -Parent $Cargo
$MsvcRoot = Get-ChildItem -LiteralPath $MsvcToolsRoot -Directory -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending |
    Select-Object -First 1 -ExpandProperty FullName
$SdkVersion = Get-ChildItem -LiteralPath (Join-Path $SdkRoot "Include") -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName "um\Windows.h") } |
    Sort-Object Name -Descending |
    Select-Object -First 1 -ExpandProperty Name

if (-not $MsvcRoot) {
    throw "MSVC toolchain not found below: $MsvcToolsRoot"
}
if (-not $SdkVersion) {
    throw "Windows SDK not found below: $SdkRoot"
}
$RequiredPaths = @(
    "$MsvcRoot\include",
    "$MsvcRoot\lib\x64",
    "$MsvcRoot\bin\Hostx64\x64",
    "$SdkRoot\Include\$SdkVersion\ucrt",
    "$SdkRoot\Include\$SdkVersion\shared",
    "$SdkRoot\Include\$SdkVersion\um",
    "$SdkRoot\Lib\$SdkVersion\ucrt\x64",
    "$SdkRoot\Lib\$SdkVersion\um\x64",
    "$SdkRoot\bin\$SdkVersion\x64",
    "$RustBin\rustc.exe"
)
foreach ($Path in $RequiredPaths) {
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Required build path not found: $Path"
    }
}

$env:VCToolsInstallDir = $MsvcRoot
$env:VCINSTALLDIR = Join-Path $RepoRoot ".msvc-kit\VC\"
$env:WindowsSdkDir = "$SdkRoot\"
$env:WindowsSDKVersion = "$SdkVersion\"
$env:WindowsSdkBinPath = "$SdkRoot\bin\$SdkVersion\"
$env:INCLUDE = "$MsvcRoot\include;$SdkRoot\Include\$SdkVersion\ucrt;$SdkRoot\Include\$SdkVersion\shared;$SdkRoot\Include\$SdkVersion\um;$SdkRoot\Include\$SdkVersion\winrt;$SdkRoot\Include\$SdkVersion\cppwinrt"
$env:LIB = "$MsvcRoot\lib\x64;$SdkRoot\Lib\$SdkVersion\ucrt\x64;$SdkRoot\Lib\$SdkVersion\um\x64"
$env:PATH = "$RustBin;$MsvcRoot\bin\Hostx64\x64;$SdkRoot\bin\$SdkVersion\x64;$env:PATH"
$env:RUSTC = "$RustBin\rustc.exe"
$env:CARGO = $Cargo

Set-Location -LiteralPath $RepoRoot
& $Cargo build --release
