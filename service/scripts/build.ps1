# Build the service image, installing Docker first if needed.
# Usage: .\scripts\build.ps1 [-WithOllama]
param([switch]$WithOllama)
. "$PSScriptRoot\common.ps1"

Initialize-Docker
Initialize-EnvFile
Invoke-Compose -Arguments 'build' -WithOllama:$WithOllama
