Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PidPath = Join-Path $RepoRoot "run\telecodex.pid"
$StdoutPath = Join-Path $RepoRoot "logs\telecodex.stdout.log"
$StderrPath = Join-Path $RepoRoot "logs\telecodex.stderr.log"
$RunnerProcess = @(Get-CimInstance Win32_Process | Where-Object {
    $_.CommandLine -and $_.Name -ieq "powershell.exe" -and $_.CommandLine -like "*$RepoRoot*Run-Telecodex.ps1*"
} | Select-Object -First 1)

function ConvertTo-ProcessId([string]$Value) {
    $parsed = 0
    if ([int]::TryParse($Value, [ref]$parsed) -and $parsed -gt 0) {
        return $parsed
    }
    return $null
}

if (-not (Test-Path -LiteralPath $PidPath)) {
    if (-not $RunnerProcess) {
        Write-Output "Status: stopped"
        exit 0
    }
}

$PidValue = if (Test-Path -LiteralPath $PidPath) { (Get-Content -LiteralPath $PidPath -Raw).Trim() } else { "" }
$Process = $null
if ($PidValue) {
    $ParsedPid = ConvertTo-ProcessId $PidValue
    if ($ParsedPid) {
        $TrackedRunner = Get-CimInstance Win32_Process -Filter "ProcessId = $ParsedPid" -ErrorAction SilentlyContinue
        if ($TrackedRunner -and $TrackedRunner.Name -ieq "powershell.exe" -and $TrackedRunner.CommandLine -like "*$RepoRoot*Run-Telecodex.ps1*") {
            $Process = Get-Process -Id $ParsedPid -ErrorAction SilentlyContinue
        }
    }
}

if (-not $Process) {
    if ($RunnerProcess) {
        $Process = Get-Process -Id ([int]$RunnerProcess.ProcessId) -ErrorAction SilentlyContinue
    }
}

if (-not $Process) {
    if (-not $PidValue -and -not $RunnerProcess) {
        Write-Output "Status: stopped"
        exit 0
    }
    Write-Output "Status: stale pid file"
    exit 0
}

Write-Output "Status: running"
Write-Output "PID: $($Process.Id)"
Write-Output "Started: $($Process.StartTime.ToString('s'))"
Write-Output "Stdout: $StdoutPath"
Write-Output "Stderr: $StderrPath"
