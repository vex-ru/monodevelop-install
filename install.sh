#!/usr/bin/env bash
set -euo pipefail

REPO_SLUG="vex-ru/monodevelop-install"
FLATPAK_REF_URL="https://download.mono-project.com/repo/monodevelop.flatpakref"
GNOME_REPO_URL="https://sdk.gnome.org/gnome.flatpakrepo"
FLATHUB_REPO_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
MONO_KEY_URL="https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x3FA7E0328081BFF6A14DA29AA6A19B38D3D831EF"

_CLEANUP_DIR=""
cleanup() {
  if [ -n "${_CLEANUP_DIR:-}" ] && [ -d "$_CLEANUP_DIR" ]; then
    rm -rf "$_CLEANUP_DIR"
  fi
}
trap cleanup EXIT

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
Установщик MonoDevelop для Linux — https://github.com/${REPO_SLUG}

Использование:
  bash install.sh [опции]

Опции:
  --flatpak     Принудительно установить через Flatpak (даже на Debian 10 / Astra 1.7)
  --uninstall   Удалить MonoDevelop
  -h, --help    Показать эту справку
EOF
}

is_buster_or_astra17() {
  if [ ! -f /etc/os-release ]; then
    return 1
  fi
  # shellcheck disable=SC1091
  . /etc/os-release
  local id="${ID,,}"
  local ver="${VERSION_ID:-}"
  local codename="${VERSION_CODENAME:-}"

  if [ "$codename" = "buster" ]; then
    return 0
  fi
  if [[ "$id" =~ ^astra ]] && [[ "$ver" =~ ^(1\.7|2\.12) ]]; then
    return 0
  fi
  return 1
}

uninstall_monodevelop() {
  info "Удаление MonoDevelop..."

  if command -v flatpak >/dev/null 2>&1; then
    if flatpak info com.xamarin.MonoDevelop >/dev/null 2>&1; then
      run_root flatpak uninstall -y com.xamarin.MonoDevelop || true
    fi
  fi

  if command -v dpkg >/dev/null 2>&1 && dpkg -s monodevelop >/dev/null 2>&1; then
    run_root apt-get remove -y monodevelop
  fi

  if [ -f /usr/bin/monodevelop ] && grep -q "com.xamarin.MonoDevelop" /usr/bin/monodevelop 2>/dev/null; then
    run_root rm -f /usr/bin/monodevelop
  fi

  run_root rm -f /etc/apt/sources.list.d/mono-official-vs.list \
    /usr/share/keyrings/mono-official-archive-keyring.gpg

  ok "MonoDevelop удалён."
}

install_native_buster() {
  info "Обнаружена Debian 10 / Astra Linux 1.7 — установка нативного пакета MonoDevelop..."
  run_root apt-get update
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
    curl ca-certificates gnupg apt-transport-https dirmngr

  run_root mkdir -p /usr/share/keyrings
  curl -fsSL "$MONO_KEY_URL" \
    | run_root gpg --dearmor --yes -o /usr/share/keyrings/mono-official-archive-keyring.gpg
  run_root chmod 0644 /usr/share/keyrings/mono-official-archive-keyring.gpg

  echo "deb [signed-by=/usr/share/keyrings/mono-official-archive-keyring.gpg] https://download.mono-project.com/repo/debian buster main" \
    | run_root tee /etc/apt/sources.list.d/mono-official-vs.list >/dev/null

  run_root apt-get update
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y monodevelop

  ok "MonoDevelop установлен из официального репозитория Mono!"
  echo -e "Запуск: ${GREEN}monodevelop${NC} или через меню приложений."
}

install_flatpak_and_mono() {
  local os_id=""
  if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    os_id="${ID,,}"
  fi

  info "Установка Flatpak и среды Mono для вашей ОС..."

  if [ "$os_id" = "altlinux" ] || { command -v apt-get >/dev/null 2>&1 && command -v rpm >/dev/null 2>&1; }; then
    run_root apt-get update
    run_root apt-get install -y flatpak mono-complete curl ca-certificates || \
      run_root apt-get install -y flatpak mono-devel curl ca-certificates
  elif command -v apt-get >/dev/null 2>&1 && command -v dpkg >/dev/null 2>&1; then
    run_root apt-get update
    local mono_pkg="mono-complete"
    if apt-cache show mono-libraries >/dev/null 2>&1 && ! apt-cache show mono-complete >/dev/null 2>&1; then
      mono_pkg="mono-libraries"
    fi
    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
      flatpak mono-runtime mono-devel "$mono_pkg" curl ca-certificates
  elif command -v dnf >/dev/null 2>&1; then
    local pkgs=(flatpak mono-core mono-devel ca-certificates)
    command -v curl >/dev/null 2>&1 || pkgs+=(curl)
    run_root dnf install -y "${pkgs[@]}"
  elif command -v pacman >/dev/null 2>&1; then
    run_root pacman -Sy --noconfirm --needed flatpak mono curl ca-certificates
  else
    err "Не найден поддерживаемый пакетный менеджер (apt-get / dnf / pacman)."
    exit 1
  fi

  info "Подключение Flatpak-репозиториев и установка MonoDevelop..."
  run_root flatpak remote-add --if-not-exists gnome "$GNOME_REPO_URL" || true
  run_root flatpak remote-add --if-not-exists flathub "$FLATHUB_REPO_URL" || true
  run_root flatpak install -y --from "$FLATPAK_REF_URL"

  info "Создание команды запуска /usr/bin/monodevelop..."
  run_root tee /usr/bin/monodevelop >/dev/null <<'EOF'
#!/usr/bin/env bash
exec flatpak run com.xamarin.MonoDevelop "$@"
EOF
  run_root chmod 0755 /usr/bin/monodevelop

  ok "MonoDevelop (Flatpak) успешно установлен!"
  echo -e "Запуск из терминала: ${GREEN}monodevelop${NC} (или ${GREEN}flatpak run com.xamarin.MonoDevelop${NC})."
}

main() {
  local mode="auto"
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --flatpak)   mode="flatpak" ;;
      --uninstall) mode="uninstall" ;;
      -h|--help)   usage; exit 0 ;;
      *) err "Неизвестный аргумент: $1"; usage; exit 1 ;;
    esac
    shift
  done

  if [ "$mode" = "uninstall" ]; then
    uninstall_monodevelop
    return
  fi

  if [ "$mode" = "auto" ] && is_buster_or_astra17; then
    install_native_buster
  else
    install_flatpak_and_mono
  fi
}

main "$@"