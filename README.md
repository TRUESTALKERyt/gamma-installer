# GAMMA Installer

Простой установщик оригинальной сборки G.A.M.M.A.

Неофициальный установщик: ставит оригинальную сборку по [официальной инструкции](https://github.com/Grokitach/Stalker_GAMMA/wiki/Installing-GAMMA), ничего не меняя, кроме пунктов 5 и 6 ниже.

## Как скачать и запустить

1. Откройте [Releases](https://github.com/TRUESTALKERyt/gamma-installer/releases/latest) и скачайте `gamma-installer-vX.Y.zip`.
2. Распакуйте архив в любую папку (не запускайте прямо из архива).
3. Запустите `Установить GAMMA.cmd`. Если Windows SmartScreen предупредит — «Подробнее» → «Выполнить в любом случае». Затем согласитесь на права администратора (нужны для .NET 3.5, VC++, DirectX и исключения в Защитнике).
4. Выберите диск — установка идёт в `<диск>:\STALKER GAMMA`. Места нужно много (архивы + распакованная сборка) — берите диск с запасом.

Когда откроются страницы ModDB и Mediafire, нажмите на них «Download» — сайты закрыты проверкой Cloudflare, поэтому скачивание архивов идёт через браузер. Дальше установщик сам найдёт файлы и продолжит.

## Что делает

1. Скачивает оригинальные архивы Anomaly 1.5.3 и GAMMA RC3. Тебе нужно нажать всего 2 кнопки на разных сайтах
2. Проверяет SHA256: хеш GAMMA берётся из API Mediafire, есть запасные значения.
3. Распаковывает Anomaly и GAMMA, делает первый запуск Anomaly.
4. Управляет G.A.M.M.A. Launcher: First Install Initialization и Install / Update GAMMA.
5. Копирует `modpack_patches` (exe и патчи GAMMA) в Anomaly. Лаунчер 8.6 этого не делает, без этого игра падает на `Can't open section 'head_damage_017'`. Родные exe сохраняются в `_tools\anomaly_bin_vanilla`.
6. Выключает в MCM-значениях GAMMA полупрозрачный корпус 3D-прицелов (`3d_scopes/scope_settings/shader_switcher = false`).

Шаги можно продолжать с места остановки (`installer_state.txt`), журнал пишется в `installer.log`.

После установки: запустить Mod Organizer → «Anomaly (DX11)» → Run.
