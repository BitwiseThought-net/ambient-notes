# Shared by build.ps1 and run.ps1. Dot-sourced, not executed. Windows only.
# Installs what is missing into %USERPROFILE%\.ambientnotes (no admin rights needed).
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$AndroidDir = Split-Path -Parent $PSScriptRoot
$Tools = if ($env:AMBIENTNOTES_TOOLS) { $env:AMBIENTNOTES_TOOLS } else { Join-Path $env:USERPROFILE '.ambientnotes' }
$GradleVersion = '8.7'
$CmdlineToolsBuild = '11076708'
if (-not $env:ANDROID_HOME) { $env:ANDROID_HOME = Join-Path $Tools 'android-sdk' }

function Get-Zip($Url, $Destination) {
    New-Item -ItemType Directory -Force -Path $Tools | Out-Null
    $zip = Join-Path $Tools 'download.zip'
    Write-Host "Downloading $Url"
    Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $Destination -Force
    Remove-Item $zip
}

function Assert-LastExit($What) {
    if ($LASTEXITCODE -ne 0) { throw "$What failed (exit code $LASTEXITCODE)." }
}

# Gradle 8.7 runs on JDK 17 to 21.
function Test-Jdk($JdkHome) {
    $javac = Join-Path $JdkHome 'bin\javac.exe'
    if (-not (Test-Path $javac)) { return $false }
    $ErrorActionPreference = 'Continue'
    try { $out = "$(& $javac -version 2>&1)" } catch { return $false }
    if ($out -match 'javac (\d+)') { return ([int]$Matches[1] -ge 17 -and [int]$Matches[1] -le 21) }
    return $false
}

function Install-Jdk {
    if ($env:JAVA_HOME -and (Test-Jdk $env:JAVA_HOME)) { return }
    $dir = Join-Path $Tools 'jdk'
    if (-not (Test-Path "$dir\*\bin\javac.exe")) {
        Get-Zip 'https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jdk/hotspot/normal/eclipse' $dir
    }
    $env:JAVA_HOME = (Get-ChildItem $dir -Directory | Select-Object -First 1).FullName
}

function Invoke-SdkManager {
    & $script:SdkManager "--sdk_root=$env:ANDROID_HOME" @args
    Assert-LastExit 'sdkmanager'
}

function Install-Sdk {
    $latest = Join-Path $env:ANDROID_HOME 'cmdline-tools\latest'
    $script:SdkManager = Join-Path $latest 'bin\sdkmanager.bat'
    if (-not (Test-Path $script:SdkManager)) {
        $tmp = Join-Path $Tools 'cmdline-tmp'
        Get-Zip "https://dl.google.com/android/repository/commandlinetools-win-${CmdlineToolsBuild}_latest.zip" $tmp
        New-Item -ItemType Directory -Force -Path (Split-Path $latest) | Out-Null
        if (Test-Path $latest) { Remove-Item -Recurse -Force $latest }
        Move-Item (Join-Path $tmp 'cmdline-tools') $latest
        Remove-Item -Recurse -Force $tmp
    }
    Write-Host 'Accepting the Android SDK licenses (required to install the SDK).'
    (1..100 | ForEach-Object { 'y' }) | & $script:SdkManager "--sdk_root=$env:ANDROID_HOME" --licenses | Out-Null
    Invoke-SdkManager 'platform-tools' 'platforms;android-34' 'build-tools;34.0.0'
    $env:Path = "$env:ANDROID_HOME\platform-tools;$env:Path"
}

function Install-Gradle {
    $script:Gradle = Join-Path $Tools "gradle-$GradleVersion\bin\gradle.bat"
    if (-not (Test-Path $script:Gradle)) {
        Get-Zip "https://services.gradle.org/distributions/gradle-$GradleVersion-bin.zip" $Tools
    }
}

function Install-Prerequisites {
    Install-Jdk
    Install-Sdk
    Install-Gradle
}
