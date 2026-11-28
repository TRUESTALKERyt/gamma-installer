# GAMMA Installer

Простой установщик оригинальной сборки G.A.M.M.A.

Запуск: `Установить GAMMA.cmd`. В окне выбирается диск, установка идёт в `<диск>:\STALKER GAMMA`.

## Что делает

1. Скачивает оригинальные архивы Anomaly 1.5.3 и GAMMA RC3. Тебе нужно нажать всего 2 кнопки на разных сайтах
2. Проверяет SHA256: хеш GAMMA берётся из API Mediafire, есть запасные значения.
3. Распаковывает Anomaly и GAMMA, делает первый запуск Anomaly.
4. Управляет G.A.M.M.A. Launcher: First Install Initialization и Install / Update GAMMA.
5. Копирует `modpack_patches` (exe и патчи GAMMA) в Anomaly. Лаунчер 8.6 этого не делает, без этого игра падает на `Can't open section 'head_damage_017'`. Родные exe сохраняются в `_tools\anomaly_bin_vanilla`.
6. Выключает в MCM-значениях GAMMA полупрозрачный корпус 3D-прицелов (`3d_scopes/scope_settings/shader_switcher = false`).

Шаги можно продолжать с места остановки (`installer_state.txt`), журнал пишется в `installer.log`.

После установки: запустить Mod Organizer → «Anomaly (DX11)» → Run.
