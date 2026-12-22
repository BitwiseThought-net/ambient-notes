# Shared by build.ps1 and run.ps1. Dot-sourced, not executed. Windows only.
$ErrorActionPreference = 'Stop'
$ServiceDir = Split-Path -Parent $PSScriptRoot
Set-Location $ServiceDir

function Test-Docker {
    $ErrorActionPreference = 'Continue'
    try { docker info 2>&1 | Out-Null; return ($LASTEXITCODE -eq 0) } catch { return $false }
}

function Install-Docker {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'winget not found. Install "App Installer" from the Microsoft Store, then re-run.'
    }
    Write-Host 'Installing Docker Desktop (Windows may ask for permission).'
    winget install --exact --id Docker.DockerDesktop --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { throw 'Docker Desktop install failed.' }
    $env:Path = "$env:ProgramFiles\Docker\Docker\resources\bin;$env:Path"
}

function Initialize-Docker {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Install-Docker }
    if (Test-Docker) { return }
    $app = "$env:ProgramFiles\Docker\Docker\Docker Desktop.exe"
    if (Test-Path $app) { Start-Process $app }
    Write-Host 'Waiting for Docker to start...'
    for ($i = 0; $i -lt 90; $i++) {
        if (Test-Docker) { return }
        Start-Sleep -Seconds 2
    }
    throw 'Docker is not running. A new install may need a restart, WSL 2 (wsl --install) or a first launch of Docker Desktop. Then re-run.'
}

function Initialize-EnvFile {
    if (-not (Test-Path .env)) { Copy-Item .env.example .env }
    $path = Join-Path $ServiceDir '.env'
    $text = [IO.File]::ReadAllText($path)
    $pattern = '(?m)^API_KEYS=(replace-with-a-long-random-string)?[ \t]*(?=\r?$)'
    if ($text -match $pattern) {
        $bytes = New-Object byte[] 32
        [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
        $key = -join ($bytes | ForEach-Object { $_.ToString('x2') })
        [IO.File]::WriteAllText($path, ($text -replace $pattern, "API_KEYS=$key"))
        Write-Host 'Generated an API key and saved it in service\.env'
    }
}

function Invoke-Compose {
    param([string[]]$Arguments, [switch]$WithOllama)
    $all = @('compose')
    if ($WithOllama) { $all += '--profile', 'ollama' }
    & docker @all @Arguments
    if ($LASTEXITCODE -ne 0) { throw "docker compose $($Arguments -join ' ') failed." }
}
