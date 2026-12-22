# Build the debug APK, installing any missing prerequisites first.
# Usage: .\scripts\build.ps1 [-Test]
param([switch]$Test)
. "$PSScriptRoot\common.ps1"

Install-Prerequisites
$tasks = @('assembleDebug')
if ($Test) { $tasks = @('testDebugUnitTest', 'assembleDebug') }
& $Gradle -p $AndroidDir @tasks
Assert-LastExit 'Gradle build'
Write-Host "APK: $AndroidDir\app\build\outputs\apk\debug\app-debug.apk"
