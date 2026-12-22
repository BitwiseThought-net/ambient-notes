# Shared by build.sh and run.sh. Sourced, not executed.
# Installs what is missing into ~/.ambientnotes (no admin rights needed).
ANDROID_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLS="${AMBIENTNOTES_TOOLS:-$HOME/.ambientnotes}"
GRADLE_VERSION=8.7
CMDLINE_TOOLS_BUILD=11076708
export ANDROID_HOME="${ANDROID_HOME:-$TOOLS/android-sdk}"

die() { echo "ERROR: $*" >&2; exit 1; }

case "$(uname -s)" in
  Linux)  OS=linux; SDK_OS=linux ;;
  Darwin) OS=mac;   SDK_OS=mac ;;
  *) die "Unsupported OS. On Windows use the .ps1 scripts." ;;
esac
case "$(uname -m)" in
  x86_64|amd64)  ARCH=x64;     ABI=x86_64 ;;
  arm64|aarch64) ARCH=aarch64; ABI=arm64-v8a ;;
  *) die "Unsupported CPU: $(uname -m)" ;;
esac
[[ $OS == linux && $ARCH == aarch64 ]] && die "Google does not ship Android build tools for ARM64 Linux."

install_packages() {
  local sudo=""
  [[ $(id -u) -ne 0 ]] && sudo=sudo
  if   command -v apt-get >/dev/null; then $sudo apt-get update && $sudo apt-get install -y "$@"
  elif command -v dnf     >/dev/null; then $sudo dnf install -y "$@"
  elif command -v pacman  >/dev/null; then $sudo pacman -Sy --noconfirm "$@"
  else die "Please install: $*"
  fi
}

fetch() { echo "Downloading $1"; curl -fL --retry 3 -o "$2" "$1"; }

# Gradle 8.7 runs on JDK 17 to 21.
jdk_ok() {
  local v
  v=$("$1" -version 2>&1 | sed -nE 's/^javac ([0-9]+).*/\1/p')
  [[ -n $v ]] && (( v >= 17 && v <= 21 ))
}

ensure_jdk() {
  local javac=""
  if [[ -n ${JAVA_HOME:-} ]] && jdk_ok "$JAVA_HOME/bin/javac"; then return; fi
  javac=$(find "$TOOLS/jdk" -type f -path '*/bin/javac' 2>/dev/null | head -n1 || true)
  if [[ -z $javac ]]; then
    mkdir -p "$TOOLS/jdk"
    fetch "https://api.adoptium.net/v3/binary/latest/17/ga/$OS/$ARCH/jdk/hotspot/normal/eclipse" "$TOOLS/jdk.tar.gz"
    tar -xzf "$TOOLS/jdk.tar.gz" -C "$TOOLS/jdk"
    rm "$TOOLS/jdk.tar.gz"
    javac=$(find "$TOOLS/jdk" -type f -path '*/bin/javac' | head -n1)
  fi
  export JAVA_HOME="${javac%/bin/javac}"
}

sdk_install() { "$SDKMANAGER" --sdk_root="$ANDROID_HOME" "$@"; }

ensure_sdk() {
  SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
  if [[ ! -x $SDKMANAGER ]]; then
    mkdir -p "$ANDROID_HOME/cmdline-tools" "$TOOLS"
    fetch "https://dl.google.com/android/repository/commandlinetools-${SDK_OS}-${CMDLINE_TOOLS_BUILD}_latest.zip" "$TOOLS/cmdline.zip"
    rm -rf "$TOOLS/cmdline-tmp"
    unzip -q "$TOOLS/cmdline.zip" -d "$TOOLS/cmdline-tmp"
    rm -rf "$ANDROID_HOME/cmdline-tools/latest"
    mv "$TOOLS/cmdline-tmp/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
    rm -rf "$TOOLS/cmdline.zip" "$TOOLS/cmdline-tmp"
  fi
  echo "Accepting the Android SDK licenses (required to install the SDK)."
  # 'yes' exits non-zero when the pipe closes, so pipefail is off here.
  (set +o pipefail; yes | sdk_install --licenses >/dev/null)
  sdk_install "platform-tools" "platforms;android-34" "build-tools;34.0.0"
  export PATH="$ANDROID_HOME/platform-tools:$PATH"
}

ensure_gradle() {
  GRADLE="$TOOLS/gradle-$GRADLE_VERSION/bin/gradle"
  if [[ ! -x $GRADLE ]]; then
    mkdir -p "$TOOLS"
    fetch "https://services.gradle.org/distributions/gradle-$GRADLE_VERSION-bin.zip" "$TOOLS/gradle.zip"
    unzip -qo "$TOOLS/gradle.zip" -d "$TOOLS"
    rm "$TOOLS/gradle.zip"
  fi
}

ensure_prerequisites() {
  for cmd in curl unzip tar; do
    command -v "$cmd" >/dev/null || install_packages "$cmd"
  done
  ensure_jdk
  ensure_sdk
  ensure_gradle
}
