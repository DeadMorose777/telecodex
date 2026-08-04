Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$RunDir = Join-Path $RepoRoot "run"
$LogDir = Join-Path $RepoRoot "logs"
$PidPath = Join-Path $RunDir "telecodex.pid"
$StdoutPath = Join-Path $LogDir "telecodex.stdout.log"
$StderrPath = Join-Path $LogDir "telecodex.stderr.log"
$Runner = Join-Path $PSScriptRoot "Run-Telecodex.ps1"
$StartupAttempts = 3

function ConvertTo-ProcessId([string]$Value) {
    $parsed = 0
    if ([int]::TryParse($Value, [ref]$parsed) -and $parsed -gt 0) {
        return $parsed
    }
    return $null
}

function Get-TelecodexRunnerById([int]$ProcessId) {
    $candidate = Get-CimInstance Win32_Process -Filter "ProcessId = $ProcessId" -ErrorAction SilentlyContinue
    if ($candidate -and $candidate.Name -ieq "powershell.exe" -and $candidate.CommandLine -like "*$RepoRoot*Run-Telecodex.ps1*") {
        return $candidate
    }
    return $null
}

function Get-StartupLogTail {
    $lines = @()
    if (Test-Path -LiteralPath $StderrPath) {
        $lines += Get-Content -LiteralPath $StderrPath -Tail 40
    }
    return ($lines -join "`n").Trim()
}

function Is-TransientStartupFailure([string]$logTail) {
    if (-not $logTail) {
        return $false
    }
    return $logTail -match 'telegram getMe failed' -or
        $logTail -match 'operation timed out' -or
        $logTail -match 'tls handshake eof' -or
        $logTail -match 'connection reset'
}

New-Item -ItemType Directory -Force -Path $RunDir | Out-Null
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot "target\release\telecodex.exe"))) {
    & (Join-Path $PSScriptRoot "Build-Telecodex.ps1")
}

if (Test-Path -LiteralPath $PidPath) {
    $ExistingPid = (Get-Content -LiteralPath $PidPath -Raw).Trim()
    $ExistingProcessId = ConvertTo-ProcessId $ExistingPid
    if ($ExistingProcessId) {
        $Existing = Get-TelecodexRunnerById $ExistingProcessId
        if ($Existing) {
            Write-Output "Telecodex already running with PID $ExistingPid"
            exit 0
        }
    }
    Remove-Item -LiteralPath $PidPath -Force
}

$StaleTargets = @(Get-CimInstance Win32_Process | Where-Object {
    $_.CommandLine -and (
        ($_.Name -ieq "telecodex.exe" -and $_.CommandLine -like "*$RepoRoot*target\\release\\telecodex.exe*") -or
        ($_.Name -ieq "powershell.exe" -and $_.CommandLine -like "*$RepoRoot*Run-Telecodex.ps1*")
    )
})

foreach ($Target in $StaleTargets) {
    Stop-Process -Id $Target.ProcessId -Force -ErrorAction SilentlyContinue
}

if ($StaleTargets.Count -gt 0) {
    Start-Sleep -Seconds 1
}

for ($Attempt = 1; $Attempt -le $StartupAttempts; $Attempt++) {
    Remove-Item -LiteralPath $StdoutPath, $StderrPath -Force -ErrorAction SilentlyContinue
    $Process = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" `
        -ArgumentList @("-NoProfile", "-ExecutionPolicy", "RemoteSigned", "-File", $Runner) `
        -WorkingDirectory $RepoRoot `
        -RedirectStandardOutput $StdoutPath `
        -RedirectStandardError $StderrPath `
        -PassThru

    Start-Sleep -Seconds 6
    $Running = Get-Process -Id $Process.Id -ErrorAction SilentlyContinue
    if ($Running) {
        Set-Content -LiteralPath $PidPath -Value $Process.Id -NoNewline
        Write-Output "Telecodex started with PID $($Process.Id)"
        exit 0
    }

    $LogTail = Get-StartupLogTail
    if ($Attempt -lt $StartupAttempts -and (Is-TransientStartupFailure $LogTail)) {
        Write-Output "Telecodex start attempt $Attempt failed with transient Telegram error. Retrying..."
        Start-Sleep -Seconds (2 * $Attempt)
        continue
    }

    Write-Output "Telecodex failed to start."
    if ($LogTail) {
        Write-Output $LogTail
    }
    exit 1
}

Write-Output "Telecodex failed to start."
exit 1
