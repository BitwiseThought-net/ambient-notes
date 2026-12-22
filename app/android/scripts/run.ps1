# Build, install and launch the app on a connected phone or an emulator.
# Usage: .\scripts\run.ps1 [-Emulator]
param([switch]$Emulator)
. "$PSScriptRoot\common.ps1"

& "$PSScriptRoot\build.ps1"
Install-Prerequisites

function Test-Device { [bool](adb devices | Select-String '\sdevice$') }

if (-not (Test-Device)) {
    if (-not $Emulator) { throw 'No device found. Connect a phone with USB debugging on, or use -Emulator.' }
    $image = 'system-images;android-34;google_apis;x86_64'
    Invoke-SdkManager 'emulator' $image
    $emu = Join-Path $env:ANDROID_HOME 'emulator\emulator.exe'
    if (-not (& $emu -list-avds | Select-String -SimpleMatch 'ambientnotes')) {
        'no' | & "$env:ANDROID_HOME\cmdline-tools\latest\bin\avdmanager.bat" create avd -n ambientnotes -k $image
        Assert-LastExit 'avdmanager'
    }
    Start-Process -FilePath $emu -ArgumentList '-avd', 'ambientnotes'
    Write-Host 'Waiting for the emulator...'
    adb wait-for-device
    for ($i = 0; $i -lt 150; $i++) {
        if ("$(adb shell getprop sys.boot_completed)".Trim() -eq '1') { break }
        Start-Sleep -Seconds 2
    }
}

adb install -r "$AndroidDir\app\build\outputs\apk\debug\app-debug.apk"
Assert-LastExit 'adb install'
adb shell am start -n com.ambientnotes.app.debug/com.ambientnotes.app.MainActivity
Assert-LastExit 'App launch'
