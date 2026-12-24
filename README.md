# MonoDevelop — установка в Linux одной командой

[![Test Install](https://github.com/vex-ru/monodevelop-install/actions/workflows/test-install.yml/badge.svg)](https://github.com/vex-ru/monodevelop-install/actions/workflows/test-install.yml)
[![Лицензия скриптов: MIT](https://img.shields.io/badge/%D0%A1%D0%BA%D1%80%D0%B8%D0%BF%D1%82%D1%8B-MIT-blue.svg)](LICENSE)
[![Лицензия MonoDevelop: LGPLv2/MIT](https://img.shields.io/badge/MonoDevelop-LGPLv2%20%2F%20MIT-green.svg)](https://github.com/mono/monodevelop)
![Совместимость](https://img.shields.io/badge/OS-Ubuntu%20%7C%20Zorin%20OS%20%7C%20Astra%20Linux%20%7C%20Fedora%20%7C%20ALT%20%7C%20Arch-brightgreen)

Установка **MonoDevelop IDE** для C# / .NET (Mono) в Linux одной командой.

> ⚡️ **Установите MonoDevelop одной командой в терминале Linux:**
> ```bash
> curl -fsSL https://raw.githubusercontent.com/vex-ru/monodevelop-install/main/install.sh | bash
> ```

---

## ⚠️ Важное примечание о статусе проекта

Оригинальный проект [`mono/monodevelop`](https://github.com/mono/monodevelop) **заархивирован в октябре 2021 года** и больше не развивается.
Поскольку старый `.deb`-пакет зависит от удалённой из современных систем библиотеки `gtk-sharp2` (GTK 2), скрипт автоматически выбирает оптимальный способ установки:

- На **Astra Linux 1.7 / Debian 10** — ставит нативный пакет `monodevelop` из официального репозитория Mono (`buster`).
- На **Ubuntu 22/24/26, Zorin OS 17/18, Astra Linux 1.8, Fedora, ALT Linux и Arch** — ставит **Flatpak-версию** (со встроенными устаревшими GTK2-зависимостями) вместе с системным компилятором `mono`.

> 💡 Для новых проектов на современном .NET 8/9/10 официальный сайт `monodevelop.com` рекомендует **Visual Studio Code + C# DevKit** или **JetBrains Rider**.

---

## 🐧 Поддерживаемые операционные системы

| Дистрибутив | Версии | Способ установки |
|---|---|---|
| **Ubuntu** | 22.04 LTS, 24.04 LTS, 26.04 LTS | Flatpak + системный Mono |
| **Zorin OS** | 17, 18 | Flatpak + системный Mono |
| **Astra Linux** | 1.7 (Debian 10) | Нативный APT (`mono-project`) |
| **Astra Linux** | 1.8 (Debian 12) | Flatpak + системный Mono |
| **Fedora / ALT Linux / Arch** | Актуальные версии | Flatpak + системный Mono |

---

## 📦 Установка, запуск и удаление

### Установка
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/monodevelop-install/main/install.sh | bash
```

Принудительная установка через Flatpak (на любой ОС):
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/monodevelop-install/main/install.sh | bash -s -- --flatpak
```

### Запуск
Из меню приложений («MonoDevelop») или из терминала:
```bash
monodevelop
```

### Удаление
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/monodevelop-install/main/install.sh | bash -s -- --uninstall
```

---

## 📜 Лицензия

- **MonoDevelop**: LGPLv2 / MIT ([`mono/monodevelop`](https://github.com/mono/monodevelop)).
- **Скрипт установки**: MIT ([LICENSE](LICENSE)).
