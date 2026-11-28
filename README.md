# GAMMA Installer

Графический установщик S.T.A.L.K.E.R. G.A.M.M.A. для Windows (PowerShell + WinForms).

Запуск: `Установить GAMMA.cmd`. В окне выбирается диск, установка идёт в `<диск>:\STALKER GAMMA`.

## Что делает

1. Ставит зависимости (7-Zip и т.п.) в `_tools`.
2. Ждёт архивы Anomaly 1.5.3 и GAMMA RC3. Скачивать их надо в браузере: ModDB и Mediafire закрыты проверкой Cloudflare. Архивы ищутся в «Загрузках», в папке загрузок браузера, в папке установки и в корнях дисков.
3. Проверяет SHA256: хеш GAMMA берётся из API Mediafire, есть запасные значения.
4. Распаковывает Anomaly и GAMMA, делает первый запуск Anomaly.
5. Управляет G.A.M.M.A. Launcher: сам нажимает First Install Initialization и Install / Update GAMMA, ждёт конца установки модов (около 27 ГБ).
6. Копирует `modpack_patches` (exe и патчи GAMMA) в Anomaly. Лаунчер 8.6 этого не делает, без этого игра падает на `Can't open section 'head_damage_017'`. Родные exe сохраняются в `_tools\anomaly_bin_vanilla`.
7. Выключает в MCM-значениях GAMMA полупрозрачный корпус 3D-прицелов (`3d_scopes/scope_settings/shader_switcher = false`).

Шаги можно продолжать с места остановки (`installer_state.txt`), журнал пишется в `installer.log`.

После установки: Mod Organizer → справа вверху «Anomaly (DX11)» → Run.
