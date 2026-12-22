# Shared by build.sh and run.sh. Sourced, not executed.
cd "$(dirname "${BASH_SOURCE[0]}")/.."

die() { echo "ERROR: $*" >&2; exit 1; }
SUDO=""
[[ $(id -u) -ne 0 ]] && SUDO=sudo

install_docker() {
  case "$(uname -s)" in
    Linux)
      command -v curl >/dev/null || { $SUDO apt-get update && $SUDO apt-get install -y curl; } \
        || die "Please install curl and re-run."
      echo "Installing Docker with the official script from get.docker.com (needs sudo)."
      curl -fsSL https://get.docker.com | $SUDO sh
      ;;
    Darwin)
      if ! command -v brew >/dev/null; then
        echo "Installing Homebrew first."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
          [[ -x $b ]] && eval "$("$b" shellenv)"
        done
      fi
      brew install --cask docker
      ;;
    *) die "Unsupported OS. On Windows use the .ps1 scripts." ;;
  esac
}

ensure_docker() {
  command -v docker >/dev/null || install_docker
  DOCKER=(docker)
  if ! docker info >/dev/null 2>&1; then
    if [[ $(uname -s) == Darwin ]]; then
      open -a Docker
    elif command -v systemctl >/dev/null; then
      $SUDO systemctl start docker || true
    fi
    echo "Waiting for Docker to start..."
    for _ in $(seq 1 60); do
      if docker info >/dev/null 2>&1; then break; fi
      # A fresh Linux install has not added you to the 'docker' group yet.
      if [[ -n $SUDO ]] && $SUDO docker info >/dev/null 2>&1; then DOCKER=(sudo docker); break; fi
      sleep 2
    done
    "${DOCKER[@]}" info >/dev/null 2>&1 || die "Docker is not running. Start it and re-run."
  fi
  if ! "${DOCKER[@]}" compose version >/dev/null 2>&1; then
    [[ $(uname -s) == Linux ]] && install_docker
    "${DOCKER[@]}" compose version >/dev/null 2>&1 || die "The Docker Compose plugin is missing."
  fi
}

ensure_env() {
  [[ -f .env ]] || cp .env.example .env
  if grep -qE '^API_KEYS=(replace-with-a-long-random-string)?[[:space:]]*$' .env; then
    local key
    key=$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')
    sed -i.bak "s/^API_KEYS=.*/API_KEYS=${key}/" .env && rm -f .env.bak
    echo "Generated an API key and saved it in service/.env"
  fi
}

compose() {
  local profile=()
  [[ ${WITH_OLLAMA:-false} == true ]] && profile=(--profile ollama)
  "${DOCKER[@]}" compose ${profile[@]+"${profile[@]}"} "$@"
}

parse_args() {
  WITH_OLLAMA=false
  case "${1:-}" in
    "") ;;
    --with-ollama) WITH_OLLAMA=true ;;
    *) die "Usage: $(basename "$0") [--with-ollama]" ;;
  esac
}
