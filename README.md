# MonoDevelop — установка в Linux одной командой

[![Test Install](https://github.com/vex-ru/monodevelop-install/actions/workflows/test-install.yml/badge.svg)](https://github.com/vex-ru/monodevelop-install/actions/workflows/test-install.yml)
[![Лицензия скриптов: MIT](https://img.shields.io/badge/%D0%A1%D0%BA%D1%80%D0%B8%D0%BF%D1%82%D1%8B-MIT-blue.svg)](LICENSE)
[![Лицензия MonoDevelop: LGPLv2/MIT](https://img.shields.io/badge/MonoDevelop-LGPLv2%20%2F%20MIT-green.svg)](https://github.com/mono/monodevelop)

Установка **MonoDevelop IDE** из официального APT-репозитория Mono Project (`download.mono-project.com`) одной командой.

> ⚡️ **Установка одной командой:**
> ```bash
> curl -fsSL https://raw.githubusercontent.com/vex-ru/monodevelop-install/main/install.sh | bash
> ```

---

## ⚠️ Примечание о совместимости

Проект [`mono/monodevelop`](https://github.com/mono/monodevelop) заархивирован в 2021 году, а Flatpak-сервер `sdk.gnome.org` отключён.
Поэтому данный установщик использует официальный APT-репозиторий `download.mono-project.com` (`vs-bionic` + `stable-focal` для Ubuntu/Zorin и `buster` для Astra Linux/Debian).

> На новейших системах (Ubuntu 24.04/26.04, Debian 12+) часть устаревших GTK2/GConf-зависимостей MonoDevelop может отсутствовать в системных репозиториях — актуальный статус по каждой ОС отображается в бейдже **Test Install** во вкладке **Actions**.

---

## 📦 Установка, запуск и удаление

### Установка
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/monodevelop-install/main/install.sh | bash
```

### Запуск
```bash
monodevelop
```

### Удаление
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/monodevelop-install/main/install.sh | bash -s -- --uninstall
```
