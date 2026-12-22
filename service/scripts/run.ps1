# Build if needed, start the stack and wait until it is healthy.
# Usage: .\scripts\run.ps1 [-WithOllama]
param([switch]$WithOllama)
. "$PSScriptRoot\common.ps1"

Initialize-Docker
Initialize-EnvFile
Invoke-Compose -Arguments 'up', '-d', '--build' -WithOllama:$WithOllama

Write-Host 'Waiting for the service to become healthy...'
for ($i = 0; $i -lt 60; $i++) {
    $address = docker compose port ambient-notes-service 8080
    if ($address) {
        $port = ($address -split ':')[-1]
        try {
            Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 -Uri "http://localhost:$port/api/v1/health" | Out-Null
            Write-Host "Service is up on port $port. Your API key is API_KEYS in service\.env"
            exit 0
        } catch { }
    }
    Start-Sleep -Seconds 2
}
throw 'Not healthy in time. Check: docker compose logs ambient-notes-service'
