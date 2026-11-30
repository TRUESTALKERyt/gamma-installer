# GAMMA Installer

<p align="center">
  <img src="images/banner.jpg" alt="GAMMA Easy Installer" width="100%">
</p>
<p align="center">
  <img src="images/art1.jpg" alt="G.A.M.M.A." width="49%">
  <img src="images/art2.jpg" alt="G.A.M.M.A." width="49%">
</p>

Простой установщик оригинальной сборки G.A.M.M.A.

Устанавливает оригинальную сборку по [официальной инструкции](https://github.com/Grokitach/Stalker_GAMMA/wiki/Installing-GAMMA), ничего не меняя, кроме пунктов 5 и 6 ниже.

## Требования

- Windows 10 или 11 (64-бит). Ничего ставить заранее не нужно: .NET Framework 3.5, Visual C++ x64 и DirectX установщик поставит сам.
- Права администратора (окно попросит их при запуске) и интернет.
- Около 150 ГБ свободного места на выбранном диске.

## Как скачать и запустить

1. Откройте [Releases](https://github.com/TRUESTALKERyt/gamma-installer/releases/latest) и скачайте `gamma-installer-vX.Y.zip`.
2. Распакуйте архив в любую папку (не запускайте прямо из архива).
3. Запустите `Установить GAMMA.cmd` (или `Install GAMMA.cmd` — это тот же установщик). Язык окна переключается флагами справа вверху. Если Windows SmartScreen предупредит — «Подробнее» → «Выполнить в любом случае».
4. Выберите диск. Установка идёт в `<диск>:\STALKER GAMMA`. Необходимо ~ 150гб свободного места

Когда откроются страницы ModDB и Mediafire, нажмите на них «Download» — сайты закрыты проверкой Cloudflare, поэтому скачивание архивов идёт через браузер. Дальше установщик сам найдёт файлы и продолжит.

## Что делает

1. Скачивает оригинальные архивы Anomaly 1.5.3 и GAMMA RC3. Тебе нужно нажать всего 2 кнопки на разных сайтах
2. Проверяет SHA256: хеш GAMMA берётся из API Mediafire, есть запасные значения.
3. Распаковывает Anomaly и GAMMA, делает первый запуск Anomaly.
4. Управляет G.A.M.M.A. Launcher: First Install Initialization и Install / Update GAMMA.
5. Копирует `modpack_patches` (exe и патчи GAMMA) в Anomaly. Лаунчер 8.6 этого не делает, без этого игра падает на `Can't open section 'head_damage_017'`. Родные exe сохраняются в `_tools\anomaly_bin_vanilla`.
6. Выключает в MCM-значениях GAMMA полупрозрачный корпус 3D-прицелов (`3d_scopes/scope_settings/shader_switcher = false`).

После установки: запустить Mod Organizer → «Anomaly (DX11)» → Run.

---

# GAMMA Installer (English)

An Easy installer for the original S.T.A.L.K.E.R. G.A.M.M.A. modpack.

Installs the original modpack by the [official guide](https://github.com/Grokitach/Stalker_GAMMA/wiki/Installing-GAMMA), changing nothing except steps 5 and 6 below. The window is in English and Russian — switch with the flags at the top right.

## Requirements

- Windows 10 or 11 (64-bit). Nothing to install beforehand: the installer sets up .NET Framework 3.5, Visual C++ x64 and DirectX by itself.
- Administrator rights (the window asks for them at start) and an internet connection.
- About 150 GB free on the chosen drive.

## Download and run

1. Open [Releases](https://github.com/TRUESTALKERyt/gamma-installer/releases/latest) and download `gamma-installer-vX.Y.zip`.
2. Unpack it into any folder (don't run it from inside the archive).
3. Run `Install GAMMA.cmd` (or `Установить GAMMA.cmd` — the same installer). If Windows SmartScreen warns, choose «More info» → «Run anyway».
4. Pick a drive. GAMMA goes to `<drive>:\STALKER GAMMA`. About 150 GB of free space is needed.

When the ModDB and Mediafire pages open, press «Download» on them. Both sites are behind a Cloudflare check, so the browser downloads the archives. The installer then finds the files by itself and carries on.

## What it does

1. Downloads the original Anomaly 1.5.3 and GAMMA RC3 archives. You press just two buttons on two websites.
2. Checks SHA256. The GAMMA hash comes from the Mediafire API, with fallback values.
3. Unpacks Anomaly and GAMMA and makes the first Anomaly run.
4. Drives the G.A.M.M.A. Launcher: First Install Initialization and Install / Update GAMMA.
5. Copies `modpack_patches` (GAMMA exes and patches) into Anomaly. Launcher 8.6 doesn't do it, and without it the game crashes with `Can't open section 'head_damage_017'`. The original exes are kept in `_tools\anomaly_bin_vanilla`.
6. Turns off the translucent 3D scope body in GAMMA's MCM values (`3d_scopes/scope_settings/shader_switcher = false`).

After install: open Mod Organizer → «Anomaly (DX11)» → Run.
