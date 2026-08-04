Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Resolve-CodexLaunchDirectory {
    $command = Get-Command codex -ErrorAction SilentlyContinue
    if ($command -and $command.Source) {
        return Split-Path -Parent $command.Source
    }

    $extensionRoots = @(
        "C:\Users\admin\.vscode\extensions",
        (Join-Path $env:USERPROFILE ".vscode\extensions")
    ) | Select-Object -Unique

    $candidates = foreach ($root in $extensionRoots) {
        if (-not (Test-Path -LiteralPath $root)) {
            continue
        }
        Get-ChildItem -LiteralPath $root -Directory -Filter "openai.chatgpt-*" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTimeUtc -Descending |
            ForEach-Object {
                $codexPath = Join-Path $_.FullName "bin\windows-x86_64\codex.exe"
                if (Test-Path -LiteralPath $codexPath) {
                    Get-Item -LiteralPath $codexPath
                }
            }
    }

    $latest = $candidates | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    if ($latest) {
        return $latest.DirectoryName
    }

    throw "Unable to resolve codex.exe from PATH or VS Code extension directories."
}

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ExePath = Join-Path $RepoRoot "target\release\telecodex.exe"
$EnvPath = Join-Path $RepoRoot ".env"
$ConfigPath = Join-Path $RepoRoot "telecodex.toml"
$TmpPath = Join-Path $RepoRoot "tmp"
$MsvcRoot = Join-Path $RepoRoot ".msvc-kit\VC\Tools\MSVC\14.44.35207"
$SdkRoot = "C:\Program Files (x86)\Windows Kits\10"
$SdkVersion = "10.0.26100.0"

if (-not (Test-Path -LiteralPath $ExePath)) {
    throw "telecodex.exe not found: $ExePath"
}
if (-not (Test-Path -LiteralPath $ConfigPath)) {
    throw "telecodex config not found: $ConfigPath"
}

New-Item -ItemType Directory -Force -Path $TmpPath | Out-Null

if (Test-Path -LiteralPath $EnvPath) {
    Get-Content -LiteralPath $EnvPath | ForEach-Object {
        if ($_ -match '^\s*$' -or $_ -match '^\s*#') {
            return
        }
        $parts = $_ -split '=', 2
        if ($parts.Count -eq 2) {
            [System.Environment]::SetEnvironmentVariable($parts[0].Trim(), $parts[1].Trim(), "Process")
        }
    }
}

if (-not [System.Environment]::GetEnvironmentVariable("TELEGRAM_BOT_TOKEN", "Process")) {
    $userToken = [System.Environment]::GetEnvironmentVariable("TELEGRAM_BOT_TOKEN", "User")
    if ($userToken) {
        [System.Environment]::SetEnvironmentVariable("TELEGRAM_BOT_TOKEN", $userToken, "Process")
    }
}

$RustBin = "C:\Users\admin\.rustup\toolchains\1.85.0-x86_64-pc-windows-msvc\bin"
$CodexBin = Resolve-CodexLaunchDirectory
[System.Environment]::SetEnvironmentVariable("VCToolsInstallDir", $MsvcRoot, "Process")
[System.Environment]::SetEnvironmentVariable("VCINSTALLDIR", (Join-Path $RepoRoot ".msvc-kit\VC\") , "Process")
[System.Environment]::SetEnvironmentVariable("WindowsSdkDir", "$SdkRoot\", "Process")
[System.Environment]::SetEnvironmentVariable("WindowsSDKVersion", "$SdkVersion\", "Process")
[System.Environment]::SetEnvironmentVariable("WindowsSdkBinPath", "$SdkRoot\bin\$SdkVersion\", "Process")
[System.Environment]::SetEnvironmentVariable(
    "INCLUDE",
    "$MsvcRoot\include;$SdkRoot\Include\$SdkVersion\ucrt;$SdkRoot\Include\$SdkVersion\shared;$SdkRoot\Include\$SdkVersion\um;$SdkRoot\Include\$SdkVersion\winrt;$SdkRoot\Include\$SdkVersion\cppwinrt",
    "Process"
)
[System.Environment]::SetEnvironmentVariable(
    "LIB",
    "$MsvcRoot\lib\x64;$SdkRoot\Lib\$SdkVersion\ucrt\x64;$SdkRoot\Lib\$SdkVersion\um\x64",
    "Process"
)
$env:PATH = "$CodexBin;$RustBin;$MsvcRoot\bin\Hostx64\x64;$SdkRoot\bin\$SdkVersion\x64;$env:PATH"
[System.Environment]::SetEnvironmentVariable("RUSTC", "$RustBin\rustc.exe", "Process")
[System.Environment]::SetEnvironmentVariable("CARGO", "$RustBin\cargo.exe", "Process")
[System.Environment]::SetEnvironmentVariable("RUSTDOC", "$RustBin\rustdoc.exe", "Process")

Set-Location -LiteralPath $RepoRoot
& $ExePath $ConfigPath
