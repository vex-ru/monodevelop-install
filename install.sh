#!/usr/bin/env bash
set -euo pipefail

REPO_SLUG="vex-ru/monodevelop-install"
MONO_KEY_URL="https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x3FA7E0328081BFF6A14DA29AA6A19B38D3D831EF"
KEYRING_PATH="/usr/share/keyrings/mono-official-archive-keyring.gpg"
LIST_PATH="/etc/apt/sources.list.d/mono-official-vs.list"
OPT_DIR="/opt/monodevelop"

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
  --isolated    Принудительно установить изолированно в ${OPT_DIR}
  --uninstall   Удалить MonoDevelop и репозиторий Mono
  -h, --help    Показать эту справку
EOF
}

uninstall_monodevelop() {
  info "Удаление MonoDevelop..."
  if command -v dpkg >/dev/null 2>&1 && dpkg -s monodevelop >/dev/null 2>&1; then
    run_root apt-get remove -y monodevelop
  fi

  if [ -d "$OPT_DIR" ]; then
    run_root rm -rf "$OPT_DIR"
  fi
  if [ -f /usr/bin/monodevelop ] && grep -q "$OPT_DIR" /usr/bin/monodevelop 2>/dev/null; then
    run_root rm -f /usr/bin/monodevelop
  fi
  if [ -f /usr/share/applications/monodevelop.desktop ] && grep -q "$OPT_DIR" /usr/share/applications/monodevelop.desktop 2>/dev/null; then
    run_root rm -f /usr/share/applications/monodevelop.desktop
  fi

  run_root rm -f "$LIST_PATH" "$KEYRING_PATH"
  if command -v apt-get >/dev/null 2>&1; then
    run_root apt-get update || true
  fi
  if command -v update-desktop-database >/dev/null 2>&1; then
    run_root update-desktop-database -q /usr/share/applications || true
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

install_isolated_bundle() {
  info "Установка системного Mono и GTK2, затем изолированная распаковка MonoDevelop в ${OPT_DIR}..."

  local base_pkgs=(
    curl ca-certificates python3 pkg-config
    mono-runtime mono-devel xterm
    libcairo2 libfontconfig1 libpango-1.0-0 libpangocairo-1.0-0
    shared-mime-info desktop-file-utils hicolor-icon-theme
  )

  for opt_pkg in mono-complete mono-libraries libgtk2.0-0t64 libgtk2.0-0 libgdk-pixbuf-2.0-0 libgdk-pixbuf2.0-0 adwaita-icon-theme; do
    if apt-cache show "$opt_pkg" >/dev/null 2>&1; then
      base_pkgs+=("$opt_pkg")
    fi
  done

  # Если mono-complete/mono-libraries в базовых репах конфликтуют, временно убираем Mono repo на момент установки системных пакетов
  run_root rm -f "$LIST_PATH"
  run_root apt-get update
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "${base_pkgs[@]}"

  local arch
  arch=$(dpkg --print-architecture)
  _CLEANUP_DIR=$(mktemp -d /tmp/monodevelop-iso.XXXXXX)
  local tmp_dir="$_CLEANUP_DIR"

  info "Разрешение и скачивание пакетов MonoDevelop + зависимостей GTK2/CIL..."
  run_root rm -rf "$OPT_DIR"
  run_root mkdir -p "$OPT_DIR"

  python3 - "$arch" "$tmp_dir" <<'PYEOF'
import gzip, os, re, subprocess, sys, urllib.request

arch = sys.argv[1]
tmp_dir = sys.argv[2]

SOURCES = [
    ("https://download.mono-project.com/repo/ubuntu/", f"https://download.mono-project.com/repo/ubuntu/dists/vs-bionic/main/binary-{arch}/Packages.gz"),
    ("https://download.mono-project.com/repo/ubuntu/", f"https://download.mono-project.com/repo/ubuntu/dists/stable-focal/main/binary-{arch}/Packages.gz"),
    ("http://archive.ubuntu.com/ubuntu/", f"http://archive.ubuntu.com/ubuntu/dists/bionic/main/binary-{arch}/Packages.gz"),
    ("http://archive.ubuntu.com/ubuntu/", f"http://archive.ubuntu.com/ubuntu/dists/bionic/universe/binary-{arch}/Packages.gz"),
    ("http://archive.ubuntu.com/ubuntu/", f"http://archive.ubuntu.com/ubuntu/dists/bionic-updates/main/binary-{arch}/Packages.gz"),
    ("http://archive.ubuntu.com/ubuntu/", f"http://archive.ubuntu.com/ubuntu/dists/bionic-updates/universe/binary-{arch}/Packages.gz"),
]

# Загружаем уже установленные пакеты и их Provides из системы
installed = set()
out = subprocess.check_output(["dpkg-query", "-W", "-f=${Package}\t${Provides}\t${Status}\n"], text=True)
for line in out.splitlines():
    parts = line.split("\t")
    if len(parts) < 3 or "install ok installed" not in parts[2]:
        continue
    installed.add(parts[0].strip())
    for prov in parts[1].split(","):
        pname = prov.strip().split()[0] if prov.strip() else ""
        if pname:
            installed.add(pname)

# Загружаем индексы Packages.gz
repo_pkgs = {}
provides_map = {}

for base_url, idx_url in SOURCES:
    print("Fetching index:", idx_url)
    try:
        req = urllib.request.Request(idx_url, headers={"User-Agent": "curl/8.0"})
        with urllib.request.urlopen(req, timeout=60) as resp:
            raw = gzip.decompress(resp.read()).decode("utf-8", errors="ignore")
    except Exception as e:
        print("Warning: failed to fetch", idx_url, e)
        continue

    for stanza in raw.strip().split("\n\n"):
        pkg = {}
        cur_k = None
        for line in stanza.splitlines():
            if line.startswith((" ", "\t")) and cur_k:
                pkg[cur_k] += " " + line.strip()
            elif ":" in line:
                k, v = line.split(":", 1)
                cur_k = k.strip()
                pkg[cur_k] = v.strip()
        name = pkg.get("Package")
        filename = pkg.get("Filename")
        if not name or not filename:
            continue
        pkg["_url"] = base_url + filename
        # Сохраняем самую первую (или приоритетную) версию
        if name not in repo_pkgs:
            repo_pkgs[name] = pkg
        for prov in pkg.get("Provides", "").split(","):
            pname = prov.strip().split()[0] if prov.strip() else ""
            if pname:
                provides_map.setdefault(pname, name)

def parse_deps(dep_str):
    groups = []
    for part in dep_str.split(","):
        part = part.strip()
        if not part:
            continue
        alts = []
        for alt in part.split("|"):
            name = alt.strip().split()[0].split(":")[0]
            if name:
                alts.append(name)
        if alts:
            groups.append(alts)
    return groups

queue = ["monodevelop"]
seen = set()
to_download = []

# Пакеты базовой системы, которые не нужно дублировать в /opt
skip_system = {
    "libc6", "libc-bin", "libgcc1", "libgcc-s1", "libstdc++6",
    "zlib1g", "libglib2.0-0", "libgtk2.0-0", "libcairo2", "libpango-1.0-0",
    "libpangocairo-1.0-0", "libfontconfig1", "libgdk-pixbuf2.0-0", "libx11-6",
    "libxext6", "libxrender1", "libexpat1", "libffi6", "libffi7", "libffi8",
    "debconf", "dpkg", "perl", "perl-base", "bash", "coreutils", "findutils",
    "sed", "grep", "gzip", "tar", "xz-utils", "adduser", "lsb-base",
    "mono-runtime", "mono-runtime-sgen", "mono-runtime-common", "mono-devel",
    "xterm", "x-terminal-emulator", "pkg-config", "shared-mime-info",
    "hicolor-icon-theme", "libfreetype6", "libpng16-16", "libbz2-1.0",
    "libsqlite3-0", "liblzma5", "libpcre3", "libssl1.1", "libssl3",
}

while queue:
    pkg_name = queue.pop(0)
    if pkg_name in seen:
        continue
    seen.add(pkg_name)

    if pkg_name in installed or pkg_name in skip_system:
        continue

    real_name = pkg_name if pkg_name in repo_pkgs else provides_map.get(pkg_name)
    if not real_name or real_name in seen and real_name != pkg_name:
        continue
    if real_name in installed or real_name in skip_system:
        continue

    seen.add(real_name)
    info = repo_pkgs[real_name]
    to_download.append((real_name, info["_url"]))

    deps_raw = ", ".join(filter(None, [info.get("Pre-Depends", ""), info.get("Depends", "")]))
    for alts in parse_deps(deps_raw):
        # Если какая-то альтернатива уже установлена в системе — пропускаем всю группу
        if any((a in installed or a in skip_system) for a in alts):
            continue
        chosen = None
        for a in alts:
            if a in repo_pkgs or a in provides_map:
                chosen = a
                break
        if chosen and chosen not in seen:
            queue.append(chosen)

print(f"Downloading and unpacking {len(to_download)} packages into {tmp_dir}...")
for i, (name, url) in enumerate(to_download, 1):
    deb_path = os.path.join(tmp_dir, f"{i:03d}_{name}.deb")
    print(f"  [{i}/{len(to_download)}] {name}")
    req = urllib.request.Request(url, headers={"User-Agent": "curl/8.0"})
    with urllib.request.urlopen(req, timeout=120) as resp, open(deb_path, "wb") as f:
        f.write(resp.read())
PYEOF

  for deb in "$tmp_dir"/*.deb; do
    [ -f "$deb" ] || continue
    run_root dpkg-deb -x "$deb" "$OPT_DIR"
  done

  # Гарантируем правильный поиск libX11 / libgtk-x11 / libglade-2.0 / Mono GAC
  local multiarch_dir
  multiarch_dir=$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null || echo "x86_64-linux-gnu")

  run_root tee /usr/bin/monodevelop >/dev/null <<EOF
#!/usr/bin/env bash
export MONO_GAC_PREFIX="${OPT_DIR}/usr:\${MONO_GAC_PREFIX:-}"
export MONO_PATH="${OPT_DIR}/usr/lib/monodevelop/bin:${OPT_DIR}/usr/lib/monodevelop/AddIns:\${MONO_PATH:-}"
export LD_LIBRARY_PATH="${OPT_DIR}/usr/lib:${OPT_DIR}/usr/lib/${multiarch_dir}:${OPT_DIR}/lib/${multiarch_dir}:${OPT_DIR}/usr/lib/monodevelop/bin:\${LD_LIBRARY_PATH:-}"
export PKG_CONFIG_PATH="${OPT_DIR}/usr/lib/pkgconfig:${OPT_DIR}/usr/share/pkgconfig:\${PKG_CONFIG_PATH:-}"
export XDG_DATA_DIRS="${OPT_DIR}/usr/share:\${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
export PATH="${OPT_DIR}/usr/bin:\$PATH"
exec mono "${OPT_DIR}/usr/lib/monodevelop/bin/MonoDevelop.exe" "\$@"
EOF
  run_root chmod 0755 /usr/bin/monodevelop

  # Копируем иконки и ярлык для меню приложений
  if [ -d "$OPT_DIR/usr/share/icons/hicolor" ]; then
    run_root cp -a "$OPT_DIR/usr/share/icons/hicolor/." /usr/share/icons/hicolor/ || true
  fi
  run_root mkdir -p /usr/share/applications
  run_root tee /usr/share/applications/monodevelop.desktop >/dev/null <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=MonoDevelop
Comment=Integrated Development Environment for Mono and .NET
Comment[ru]=Среда разработки MonoDevelop (C# / .NET / Mono)
Exec=/usr/bin/monodevelop %F
Icon=monodevelop
Categories=Development;IDE;
Terminal=false
StartupNotify=true
EOF

  if command -v update-desktop-database >/dev/null 2>&1; then
    run_root update-desktop-database -q /usr/share/applications || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    run_root gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
  fi

  ok "MonoDevelop успешно установлен изолированно в ${OPT_DIR}!"
  echo -e "Запуск из терминала: ${GREEN}monodevelop${NC} или через меню приложений."
}

install_monodevelop() {
  local force_isolated="${1:-false}"

  if ! command -v apt-get >/dev/null 2>&1 || ! command -v dpkg >/dev/null 2>&1; then
    err "Поддерживаются Debian/Ubuntu-совместимые системы (apt/dpkg)."
    exit 1
  fi

  if [ "$force_isolated" = "true" ]; then
    install_isolated_bundle
    return
  fi

  info "Установка базовых утилит и проверка нативного репозитория Mono..."
  run_root apt-get update
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
    curl ca-certificates gnupg apt-transport-https dirmngr

  run_root mkdir -p /usr/share/keyrings
  curl -fsSL "$MONO_KEY_URL" | run_root gpg --dearmor --yes -o "$KEYRING_PATH"
  run_root chmod 0644 "$KEYRING_PATH"

  local family
  family=$(detect_repo_family)

  if [ "$family" = "ubuntu" ]; then
    cat <<EOF | run_root tee "$LIST_PATH" >/dev/null
deb [signed-by=${KEYRING_PATH}] https://download.mono-project.com/repo/ubuntu vs-bionic main
deb [signed-by=${KEYRING_PATH}] https://download.mono-project.com/repo/ubuntu stable-focal main
EOF
  else
    cat <<EOF | run_root tee "$LIST_PATH" >/dev/null
deb [signed-by=${KEYRING_PATH}] https://download.mono-project.com/repo/debian buster main
deb [signed-by=${KEYRING_PATH}] https://download.mono-project.com/repo/debian stable-buster main
EOF
  fi

  run_root apt-get update || true
  if run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y monodevelop; then
    ok "MonoDevelop успешно установлен нативно!"
    echo -e "Запуск из терминала: ${GREEN}monodevelop${NC} или через меню приложений."
  else
    warn "Нативная установка невозможна (в вашей ОС удалены старые библиотеки вроде libglade2-0 / gtk-sharp2)."
    warn "Переключаемся на изолированную установку в ${OPT_DIR}..."
    install_isolated_bundle
  fi
}

main() {
  local mode="install"
  local force_isolated="false"

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --isolated)  force_isolated="true" ;;
      --uninstall) mode="uninstall" ;;
      -h|--help)   usage; exit 0 ;;
      *) err "Неизвестный аргумент: $1"; usage; exit 1 ;;
    esac
    shift
  done

  if [ "$mode" = "uninstall" ]; then
    uninstall_monodevelop
  else
    install_monodevelop "$force_isolated"
  fi
}

main "$@"