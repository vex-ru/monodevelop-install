#!/usr/bin/env bash
set -euo pipefail

REPO_SLUG="vex-ru/monodevelop-install"
MONO_KEY_URL="https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x3FA7E0328081BFF6A14DA29AA6A19B38D3D831EF"
KEYRING_PATH="/usr/share/keyrings/mono-official-archive-keyring.gpg"
LIST_PATH="/etc/apt/sources.list.d/mono-official-vs.list"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { echo -e "${BLUE}[INFO]${NC} $*"; }
ok()   { echo -e "${GREEN}[OK]${NC} $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
err()  { echo -e "${RED}[ERR]${NC} $*" >&2; }

run_root() {
  if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    err "Требуются права суперпользователя (root / sudo)."
    exit 1
  fi
}

usage() {
  cat <<EOF
Установщик MonoDevelop для Linux (APT) — https://github.com/${REPO_SLUG}

Использование:
  bash install.sh [опции]

Опции:
  --uninstall   Удалить MonoDevelop и репозиторий Mono
  -h, --help    Показать эту справку
EOF
}

uninstall_monodevelop() {
  info "Удаление MonoDevelop..."
  if command -v dpkg >/dev/null 2>&1 && dpkg -s monodevelop >/dev/null 2>&1; then
    run_root apt-get remove -y monodevelop
  fi
  run_root rm -f "$LIST_PATH" "$KEYRING_PATH"
  if command -v apt-get >/dev/null 2>&1; then
    run_root apt-get update || true
  fi
  ok "MonoDevelop удалён."
}

detect_repo_family() {
  if [ ! -f /etc/os-release ]; then
    echo "ubuntu"
    return
  fi
  # shellcheck disable=SC1091
  . /etc/os-release
  local id="${ID,,}"
  local like="${ID_LIKE,,}"

  if [ "$id" = "debian" ] || [[ "$id" =~ ^astra ]]; then
    echo "debian"
  elif [ "$id" = "ubuntu" ] || [[ "$like" == *ubuntu* ]]; then
    echo "ubuntu"
  else
    echo "debian"
  fi
}

install_monodevelop() {
  if ! command -v apt-get >/dev/null 2>&1 || ! command -v dpkg >/dev/null 2>&1; then
    err "На данный момент поддерживаются только Debian/Ubuntu-совместимые системы (apt/dpkg)."
    exit 1
  fi

  info "Установка базовых утилит для подключения репозитория Mono..."
  run_root apt-get update
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
    curl ca-certificates gnupg apt-transport-https dirmngr

  info "Импорт GPG-ключа Mono Project..."
  run_root mkdir -p /usr/share/keyrings
  curl -fsSL "$MONO_KEY_URL" | run_root gpg --dearmor --yes -o "$KEYRING_PATH"
  run_root chmod 0644 "$KEYRING_PATH"

  local family
  family=$(detect_repo_family)

  if [ "$family" = "ubuntu" ]; then
    info "Подключение репозиториев Mono (vs-bionic + stable-focal)..."
    cat <<EOF | run_root tee "$LIST_PATH" >/dev/null
deb [signed-by=${KEYRING_PATH}] https://download.mono-project.com/repo/ubuntu vs-bionic main
deb [signed-by=${KEYRING_PATH}] https://download.mono-project.com/repo/ubuntu stable-focal main
EOF
  else
    info "Подключение репозиториев Mono (debian buster + stable-buster)..."
    cat <<EOF | run_root tee "$LIST_PATH" >/dev/null
deb [signed-by=${KEYRING_PATH}] https://download.mono-project.com/repo/debian buster main
deb [signed-by=${KEYRING_PATH}] https://download.mono-project.com/repo/debian stable-buster main
EOF
  fi

  info "Обновление списков пакетов и установка MonoDevelop..."
  run_root apt-get update
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y monodevelop

  ok "MonoDevelop успешно установлен!"
  echo -e "Запуск из терминала: ${GREEN}monodevelop${NC} или через меню приложений."
}

main() {
  local mode="install"
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --uninstall) mode="uninstall" ;;
      -h|--help)   usage; exit 0 ;;
      *) err "Неизвестный аргумент: $1"; usage; exit 1 ;;
    esac
    shift
  done

  if [ "$mode" = "uninstall" ]; then
    uninstall_monodevelop
  else
    install_monodevelop
  fi
}

main "$@"