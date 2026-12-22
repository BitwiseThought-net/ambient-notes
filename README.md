[![Secret scan](https://github.com/BitwiseThought-net/ambient-notes/actions/workflows/secret-scan.yml/badge.svg)](https://github.com/BitwiseThought-net/ambient-notes/actions/workflows/secret-scan.yml)
[![Tests](https://github.com/BitwiseThought-net/ambient-notes/actions/workflows/tests-python.yml/badge.svg)](https://github.com/BitwiseThought-net/ambient-notes/actions/workflows/tests-python.yml)
[![Coverage](https://raw.githubusercontent.com/BitwiseThought-net/ambient-notes/refs/heads/main/badges/coverage-badge.svg)](https://github.com/BitwiseThought-net/ambient-notes/actions/workflows/tests-python.yml)
[![Tests Passing](https://raw.githubusercontent.com/BitwiseThought-net/ambient-notes/refs/heads/main/badges/tests-badge.svg)](https://github.com/BitwiseThought-net/ambient-notes/actions/workflows/tests-python.yml)

# AmbientNotes Project

Two projects:

- **app/android**: the Android app (Kotlin, Jetpack Compose).
- **service**: the optional self-hosted recognition backend (FastAPI + Docker Compose). It is an HTTP API with no web pages.

## Current limitations

Read these before installing.

- **The Android app has not been compiled or run.** Expect possible build errors.
- **The app's Settings screen is a placeholder.** It lists recognition sources and post targets, but you cannot enter credentials or a server address yet, so the installed app cannot be configured to recognize songs.
- **The service's default chain (`dejavu,ollama`) cannot match anything.** The Dejavu provider calls a `recognize_bytes` method that PyDejavu 0.1.3 does not have, there is no fingerprinting tool in this repo, and nothing supplies the lyric transcript the Ollama provider needs. Use AudD, ACRCloud or a peer (see below).
- ShazamKit is a stub. Social targets need access tokens you obtain yourself.

## Service (Docker)

The scripts install Docker if it is missing: the get.docker.com script on Linux (uses `sudo`), Homebrew on macOS, `winget` on Windows. On Windows, a new Docker Desktop install may need a restart and WSL 2.

### Build and run

Linux or macOS:

```bash
cd service
./scripts/build.sh      # build the image
./scripts/run.sh        # start the stack and wait until healthy
```

Windows (PowerShell):

```powershell
cd service
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\run.ps1
```

There is no separate install step: `run` installs and starts the containers. To include a local Ollama container, add `--with-ollama` (bash) or `-WithOllama` (PowerShell) to both commands.

### Configure

The first build or run creates `service/.env` from `.env.example` and generates `API_KEYS`. To get song matches from AudD, edit these lines:

```ini
PROVIDER_CHAIN=audd
AUDD_ENABLED=true
AUDD_API_TOKEN=your-token
```

For ACRCloud, use `PROVIDER_CHAIN=acrcloud` with `ACRCLOUD_ENABLED=true`, `ACRCLOUD_HOST`, `ACRCLOUD_ACCESS_KEY` and `ACRCLOUD_ACCESS_SECRET`. Run the run script again after any change.

Before the first start, change `DEJAVU_DB_PASSWORD` and `DEJAVU_DB_ROOT_PASSWORD`. `AMBIENT_NOTES_PORT` changes the port (default 8080).

`REQUIRE_TLS` is not enforced by the code. The service speaks plain HTTP, so put an HTTPS reverse proxy or a VPN in front of it before exposing it (see [service/docs/SECURITY.md](service/docs/SECURITY.md)). The Android app's default network rules block plain HTTP.

Check, view logs and stop (from `service/`):

```bash
curl http://localhost:8080/api/v1/health
docker compose logs -f ambient-notes-service
docker compose --profile ollama down
```

## Android app

The scripts download what is missing (JDK 17, Android SDK 34, Gradle 8.7) into `~/.ambientnotes`. No admin rights are needed for these. **Running them accepts the Android SDK licenses for you.** Expect a few GB of downloads the first time. Bash scripts support macOS and x86_64 Linux; PowerShell scripts support Windows.

### Build

```bash
cd app/android
./scripts/build.sh              # add --test to run unit tests first
```

```powershell
cd app\android
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1    # add -Test to run unit tests
```

The APK is written to `app/android/app/build/outputs/apk/debug/app-debug.apk`. For signed release builds, see [app/android/docs/BUILD.md](app/android/docs/BUILD.md).

### Install and run

On a phone (Android 8.0 or newer), enable Developer options and USB debugging, connect it, and accept the prompt. Then, from `app/android`:

```bash
./scripts/run.sh                # or: ./scripts/run.sh --emulator
```

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run.ps1      # or add -Emulator
```

The script builds, installs and launches the app. The emulator option is used only when no device is connected, and needs hardware virtualization. With several devices connected, set `ANDROID_SERIAL`.

To install without a computer, copy the APK to the phone, open it, and allow installs from that source.

### Configure

Grant the microphone and notification permissions, then turn on the listening switch. Recognition sources and targets cannot be entered in the app yet (see Current limitations). The fields they will need are described in [app/android/docs/CONFIGURATION.md](app/android/docs/CONFIGURATION.md).

## Tests and coverage

The service has **52 passing tests and 100% line coverage** (842 statements, including the test files). Dejavu is tested against a stand-in module, so this does not show the real library works. To reproduce the CI figure from the repo root:

```bash
pip install -r service/requirements-dev.txt
pytest service/ --cov=service/ --cov-report=term-missing
```

CI does not currently fail if coverage drops: the 90% floor in `service/pyproject.toml` is not read when pytest runs from the repo root.

The Android app has unit tests for its business logic; they have not been run and no coverage figure exists. Its workflow file under `app/android/.github/` is not picked up by GitHub Actions.
