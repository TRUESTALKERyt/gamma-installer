<#
  Установщик S.T.A.L.K.E.R. G.A.M.M.A. (по официальной вики:
  https://github.com/Grokitach/Stalker_GAMMA/wiki/Installing-GAMMA)

  Пользователь выбирает диск — дальше всё по шагам:
    1. компоненты Windows (.NET 3.5, VC++ x64, DirectX) и исключение в Защитнике
    2. архивы Anomaly 1.5.3 и GAMMA RC3 — ModDB и Mediafire закрыты проверкой Cloudflare,
       поэтому страницы открываются в браузере, а скрипт ждёт файлы в «Загрузках»
    3. проверка SHA256, распаковка 7-Zip
    4. первый запуск Anomaly (закрывается сам)
    5. G.A.M.M.A. Launcher: First Install Initialization -> Install / Update GAMMA
  Сделанные шаги пишутся в installer_state.txt — повторный запуск продолжает с места обрыва.
#>

$ErrorActionPreference = 'Stop'

# --- права администратора (нужны для .NET 3.5, VC++, DirectX, Защитника) ---
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`""
    return
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$S = [hashtable]::Synchronized(@{
    Root = ''; Defender = $true
    Title = 'Выберите диск и нажмите «Установить»'; Detail = ''
    Step = 0; Overall = 0
    Log = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'
    Cancel = $false; Done = $false; Error = $null; Running = $false
})

# ======================================================================
#  Рабочий поток
# ======================================================================
$worker = {
    $ErrorActionPreference = 'Stop'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    $Root = $S.Root
    $A = Join-Path $Root 'Anomaly'
    $G = Join-Path $Root 'GAMMA'
    $T = Join-Path $Root '_tools'
    $stateFile = Join-Path $Root 'installer_state.txt'
    $logFile = Join-Path $Root 'installer.log'
    $P = @{ Base = 0; W = 0; Launcher = $null }

    $HashAnomaly = 'E564D9110E673EACFA5604B0837F6E6208EAE4CD46CD5682326ED59F931527AE'
    # 27.11.2026: архив GAMMA RC3 на Mediafire перезалили (13.05.2026) — сумма меняется вместе с ним,
    # поэтому её берём из API папки Mediafire (поле hash = SHA256), а зашитые — запасные
    $HashGamma   = @('00A554364EE6881F16D1080F75D92175E4B19FE372265ECA211DE7478FDCC037',
                     '2CEDA1782B0B7737747C16974F1FE014BC1915CAF1B08A1CBA71E7950485192D')
    $PageAnomaly = 'https://www.moddb.com/mods/stalker-anomaly/downloads/stalker-anomaly-153'
    $PageGamma   = 'https://www.mediafire.com/folder/agyul0e6fbban/STALKER_GAMMA'
    $ModsSizeGB  = 27   # по вики: моды, которые качает лаунчер

    function Log([string]$m) {
        $line = '[{0:HH:mm:ss}] {1}' -f (Get-Date), $m
        $S.Log.Enqueue($line)
        try { Add-Content -LiteralPath $logFile -Value $line -Encoding UTF8 } catch {}
    }
    function Check-Cancel { if ($S.Cancel) { throw 'Отменено пользователем' } }
    function Set-Step([double]$pct) {
        $pct = [Math]::Max(0, [Math]::Min(100, $pct))
        $S.Step = [int]$pct
        $S.Overall = [int]($P.Base + $P.W * $pct / 100)
    }
    function Is-Done($id) { (Test-Path -LiteralPath $stateFile) -and ((Get-Content -LiteralPath $stateFile) -contains $id) }
    function Mark-Done($id) { Add-Content -LiteralPath $stateFile -Value $id }

    function Get-SmallFile([string]$url, [string]$dest) {
        $wc = New-Object Net.WebClient
        $wc.Headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
        $wc.DownloadFile($url, $dest)
    }

    # --- 7-Zip: установленный или портативный 7zr.exe (только .7z — нам хватает) ---
    function Get-7z {
        foreach ($p in "$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe") {
            if ($p -and (Test-Path -LiteralPath $p)) { return $p }
        }
        $p = Join-Path $T '7zr.exe'
        if (-not (Test-Path -LiteralPath $p)) { Log 'Скачиваю 7zr.exe с 7-zip.org'; Get-SmallFile 'https://www.7-zip.org/a/7zr.exe' $p }
        $p
    }

    function Expand-7z([string]$arch, [string]$dest, [string]$label) {
        New-Item -ItemType Directory -Force -Path $dest | Out-Null
        $psi = New-Object Diagnostics.ProcessStartInfo (Get-7z), "x `"$arch`" -o`"$dest`" -y -bsp1 -bso0 -bse1"
        $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.CreateNoWindow = $true
        $proc = [Diagnostics.Process]::Start($psi)
        $buf = New-Object char[] 4096; $tail = ''
        while (($n = $proc.StandardOutput.Read($buf, 0, $buf.Length)) -gt 0) {
            $tail += [string]::new($buf, 0, $n)
            if ($tail.Length -gt 4000) { $tail = $tail.Substring($tail.Length - 4000) }
            $m = [regex]::Matches($tail, '(\d+)%(?: \d+)?(?: - ([^\b\r\n]*))?')
            if ($m.Count) {
                $last = $m[$m.Count - 1]
                Set-Step ([int]$last.Groups[1].Value)
                $S.Detail = '{0}: {1}%   {2}' -f $label, $last.Groups[1].Value, $last.Groups[2].Value.Trim()
            }
            if ($S.Cancel) { try { $proc.Kill() } catch {}; throw 'Отменено пользователем' }
        }
        $proc.WaitForExit()
        if ($proc.ExitCode -ne 0) { throw "7-Zip завершился с кодом $($proc.ExitCode) ($label). $($tail -replace '[\b]', '')" }
    }

    # Если архив распаковался во вложенную папку — поднимаем содержимое на уровень выше.
    function Lift-Root([string]$dir, [string]$marker) {
        if (Test-Path -LiteralPath (Join-Path $dir $marker)) { return }
        $sub = Get-ChildItem -LiteralPath $dir -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName $marker) } | Select-Object -First 1
        if (-not $sub) { throw "После распаковки в $dir не найден $marker" }
        Get-ChildItem -LiteralPath $sub.FullName -Force | Move-Item -Destination $dir
        Remove-Item -LiteralPath $sub.FullName -Force
    }

    # --- поиск скачанных браузером архивов ---
    # 27.11.2026: браузер сохранил архивы в корень D:\, а искали только в «Загрузках» — установщик
    # ждал вечно. Теперь: «Загрузки», папки загрузок браузеров (Chromium-семейство и Firefox),
    # папка установки и её _downloads, корни всех локальных дисков.
    function Get-BrowserDownloadDirs {
        $out = @()
        $prefs = @(
            "$env:LOCALAPPDATA\Google\Chrome\User Data\*\Preferences",
            "$env:LOCALAPPDATA\Microsoft\Edge\User Data\*\Preferences",
            "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\*\Preferences",
            "$env:LOCALAPPDATA\Yandex\YandexBrowser\User Data\*\Preferences",
            "$env:APPDATA\Opera Software\Opera Stable\Preferences",
            "$env:APPDATA\Opera Software\Opera Stable\*\Preferences",
            "$env:APPDATA\Opera Software\Opera GX Stable\Preferences",
            "$env:APPDATA\Opera Software\Opera GX Stable\*\Preferences")
        foreach ($p in $prefs) {
            foreach ($f in Get-ChildItem -Path $p -File -ErrorAction SilentlyContinue) {
                try {
                    $j = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ($j.download.default_directory) { $out += $j.download.default_directory }
                    if ($j.savefile.default_directory) { $out += $j.savefile.default_directory }
                } catch {}
            }
        }
        foreach ($f in Get-ChildItem -Path "$env:APPDATA\Mozilla\Firefox\Profiles\*\prefs.js" -File -ErrorAction SilentlyContinue) {
            $m = Select-String -LiteralPath $f.FullName -Pattern 'user_pref\("browser\.download\.dir",\s*"(.+)"\);' | Select-Object -First 1
            if ($m) { $out += ($m.Matches[0].Groups[1].Value -replace '\\\\', '\') }
        }
        $out
    }
    function Get-DownloadDirs {
        if ($script:dlDirs) { return $script:dlDirs }
        $dirs = @()
        try {
            $raw = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders').'{374DE290-123F-4565-9164-39C4925E467B}'
            if ($raw) { $dirs += [Environment]::ExpandEnvironmentVariables($raw) }
        } catch {}
        $dirs += Join-Path $env:USERPROFILE 'Downloads'
        $dirs += Get-BrowserDownloadDirs
        $dirs += $Root
        $dirs += Join-Path $Root '_downloads'
        $dirs += Split-Path $Root
        $dirs += [IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | ForEach-Object { $_.Name }
        $script:dlDirs = @($dirs | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | ForEach-Object { $_.TrimEnd('\') + '\' } | Select-Object -Unique)
        Log ('Ищу архивы в: ' + ($script:dlDirs -join ', '))
        $script:dlDirs
    }
    function Find-Archive([string]$pattern) {
        foreach ($d in Get-DownloadDirs) {
            $f = Get-ChildItem -LiteralPath $d -File -Filter *.7z -ErrorAction SilentlyContinue |
                 Where-Object { $_.Name -match $pattern -and $_.Length -gt 1GB } |
                 Sort-Object LastWriteTime -Descending | Select-Object -First 1
            if ($f) {
                # Firefox держит пустой файл с итоговым именем, пока качает .part
                if (Test-Path -LiteralPath ($f.FullName + '.part')) { continue }
                try { $fs = [IO.File]::Open($f.FullName, 'Open', 'Read', 'None'); $fs.Close(); return $f.FullName } catch {}
            }
        }
        $null
    }
    function Get-PartialBytes {
        $sum = 0
        foreach ($d in Get-DownloadDirs) {
            Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue |
                Where-Object { $_.Extension -in '.crdownload', '.part', '.opdownload', '.partial', '.download' -and $_.LastWriteTime -gt (Get-Date).AddMinutes(-2) } |
                ForEach-Object { $sum += $_.Length }
        }
        $sum
    }

    # --- UI Automation для G.A.M.M.A. Launcher ---
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $AE = [Windows.Automation.AutomationElement]
    if (-not ('GammaInst.U32' -as [type])) {
        Add-Type -Namespace GammaInst -Name U32 -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
'@
    }
    function Get-Windows([int]$procId) {
        $c = New-Object Windows.Automation.PropertyCondition ($AE::ProcessIdProperty, $procId)
        try { @($AE::RootElement.FindAll([Windows.Automation.TreeScope]::Children, $c)) } catch { @() }
    }
    function Get-Texts($win) {
        $out = New-Object Collections.Generic.List[string]
        try {
            foreach ($e in $win.FindAll([Windows.Automation.TreeScope]::Subtree, [Windows.Automation.Condition]::TrueCondition)) {
                if ($e.Current.Name) { $out.Add($e.Current.Name) }
                $vp = $null
                if ($e.TryGetCurrentPattern([Windows.Automation.ValuePattern]::Pattern, [ref]$vp) -and $vp.Current.Value) { $out.Add($vp.Current.Value) }
            }
        } catch {}
        $out
    }
    # 27.11.2026: в лаунчере v8.6 кнопки нарисованы сами (WindowsForms10.BUTTON без шаблона Invoke) —
    # UIA видит их как Pane. Ищем по имени среди любых элементов (сначала настоящие кнопки),
    # нажимаем Invoke, а если его нет — BM_CLICK прямо в окно кнопки.
    function Find-Button($win, [string]$text) {
        try {
            $hit = $null
            foreach ($b in $win.FindAll([Windows.Automation.TreeScope]::Descendants, [Windows.Automation.Condition]::TrueCondition)) {
                if ($b.Current.Name -notlike "*$text*") { continue }
                if ($b.Current.ControlType -eq [Windows.Automation.ControlType]::Button -or $b.Current.ClassName -like '*BUTTON*') { return $b }
                if (-not $hit -and $b.Current.Name.Length -le $text.Length + 20) { $hit = $b }
            }
            return $hit
        } catch {}
        $null
    }
    function Press($btn) {
        $pat = $null
        if ($btn.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern, [ref]$pat)) { $pat.Invoke(); return }
        $h = [IntPtr]$btn.Current.NativeWindowHandle
        if ($h -eq [IntPtr]::Zero) { throw "Кнопку «$($btn.Current.Name)» нельзя нажать" }
        [GammaInst.U32]::PostMessage($h, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null   # BM_CLICK
    }
    # Стандартные окна-сообщения лаунчера (#32770): пишем текст в журнал и жмём OK/Да.
    function Dismiss-Dialogs([int]$procId) {
        $all = ''
        foreach ($w in Get-Windows $procId) {
            try { if ($w.Current.ClassName -ne '#32770') { continue } } catch { continue }
            $txt = (Get-Texts $w) -join ' | '
            $all += $txt + "`n"
            Log "Сообщение лаунчера: $txt"
            foreach ($name in 'OK', 'ОК', 'Yes', 'Да') { $b = Find-Button $w $name; if ($b) { try { Press $b } catch {}; break } }
        }
        $all
    }
    function Get-LauncherWindow {
        $exe = Join-Path $G ".Grok's Modpack Installer\G.A.M.M.A. Launcher.exe"
        if (-not (Test-Path -LiteralPath $exe)) { throw "Не найден $exe" }
        if (-not $P.Launcher -or $P.Launcher.HasExited) {   # уже открыт с прошлого запуска — берём его
            $P.Launcher = Get-Process 'G.A.M.M.A. Launcher' -ErrorAction SilentlyContinue |
                Where-Object { try { $_.Path -eq $exe } catch { $false } } | Select-Object -First 1
            if ($P.Launcher) { Log 'G.A.M.M.A. Launcher уже открыт' }
        }
        if (-not $P.Launcher -or $P.Launcher.HasExited) {
            Log 'Запускаю G.A.M.M.A. Launcher'
            $P.Launcher = Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe) -PassThru
        }
        for ($i = 0; $i -lt 120; $i++) {
            Check-Cancel
            $P.Launcher.Refresh()
            if ($P.Launcher.MainWindowHandle -ne [IntPtr]::Zero) {
                Start-Sleep -Seconds 3   # даём окну дорисоваться
                [GammaInst.U32]::SetForegroundWindow($P.Launcher.MainWindowHandle) | Out-Null
                return $AE::FromHandle($P.Launcher.MainWindowHandle)
            }
            if ($P.Launcher.HasExited) { throw 'G.A.M.M.A. Launcher закрылся сразу после запуска' }
            Start-Sleep -Milliseconds 500
        }
        throw 'Окно G.A.M.M.A. Launcher не появилось за минуту'
    }
    # 27.11.2026: MainWindowHandle лаунчера — окно с заголовком-путём к exe, а кнопки живут в другом
    # окне процесса («STALKER GAMMA Launcher»). Ищем кнопку во всех окнах процесса и ждём её до минуты.
    function Find-LauncherButton([string[]]$texts) {
        Get-LauncherWindow | Out-Null
        for ($i = 0; $i -lt 60; $i++) {
            Check-Cancel
            foreach ($w in Get-Windows $P.Launcher.Id) {
                foreach ($t in $texts) { $b = Find-Button $w $t; if ($b) { return $b } }
            }
            Start-Sleep -Seconds 1
        }
        $names = (Get-Windows $P.Launcher.Id | ForEach-Object { try { $_.Current.Name } catch {} }) -join ' | '
        Log "Окна лаунчера: $names"
        $null
    }
    # Путь к игре для MO2 — тогда он не спрашивает папку Anomaly
    function Set-MO2GamePath {
        $ini = Join-Path $G 'ModOrganizer.ini'
        $val = 'gamePath=@ByteArray(' + ($A -replace '\\', '\\') + ')'
        $lines = New-Object Collections.Generic.List[string]
        if (Test-Path -LiteralPath $ini) { foreach ($l in [IO.File]::ReadAllLines($ini)) { $lines.Add($l) } }
        $gi = -1; $idx = -1
        for ($k = 0; $k -lt $lines.Count; $k++) {
            if ($lines[$k].Trim() -eq '[General]') { $gi = $k }
            if ($lines[$k] -like 'gamePath=*') { $idx = $k }
        }
        if ($idx -ge 0) { $lines[$idx] = $val }
        elseif ($gi -ge 0) { $lines.Insert($gi + 1, $val) }
        else { $lines.Insert(0, $val); $lines.Insert(0, '[General]') }
        [IO.File]::WriteAllLines($ini, $lines, (New-Object Text.UTF8Encoding $false))
    }
    function Get-MO2 { Get-Process ModOrganizer -ErrorAction SilentlyContinue | Where-Object { try { $_.Path -like "$G\*" } catch { $false } } }

    # ==================================================================
    #  Шаги
    # ==================================================================
    $steps = @(
        @{ Id = 'deps'; W = 4; Name = 'Компоненты Windows'; Run = {
            if ($S.Defender) {
                try { Add-MpPreference -ExclusionPath $Root; Log "Защитник Windows: папка $Root добавлена в исключения" }
                catch { Log "Защитник Windows: исключение не добавлено ($($_.Exception.Message))" }
            }
            $S.Detail = 'Проверка .NET Framework 3.5'
            $netFail = { param($why)
                Log ".NET Framework 3.5: $why"
                throw (".NET Framework 3.5 не включился, а он нужен лаунчеру GAMMA.`n`n" +
                       "Обычно так бывает, когда выключен Центр обновления Windows или стоит урезанная сборка Windows.`n`n" +
                       "Что сделать:`n" +
                       "1. Включите Центр обновления Windows и запустите установщик снова — он продолжит с этого места.`n" +
                       "2. Или включите вручную: Пуск → «Включение или отключение компонентов Windows» → отметьте «.NET Framework 3.5» → ОК, потом снова запустите установщик.`n`n" +
                       "Причина: $why")
            }
            try { $nf = (Get-WindowsOptionalFeature -Online -FeatureName NetFx3).State }
            catch { & $netFail $_.Exception.Message }
            if ($nf -ne 'Enabled') {
                $S.Detail = 'Включение .NET Framework 3.5 через Центр обновления (может занять несколько минут)'
                Log $S.Detail
                try { Enable-WindowsOptionalFeature -Online -FeatureName NetFx3 -All -NoRestart | Out-Null }
                catch { & $netFail $_.Exception.Message }
                if ((Get-WindowsOptionalFeature -Online -FeatureName NetFx3).State -ne 'Enabled') { & $netFail 'компонент так и остался выключен' }
                Log '.NET Framework 3.5 включён'
            } else { Log '.NET Framework 3.5 уже включён' }
            Set-Step 35

            $vc = @('HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\X64',
                    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\X64') |
                  ForEach-Object { Get-ItemProperty $_ -ErrorAction SilentlyContinue } | Where-Object { $_.Installed -eq 1 }
            if (-not $vc) {
                $S.Detail = 'Установка Visual C++ Redistributable x64'; Log $S.Detail
                $f = Join-Path $T 'vc_redist.x64.exe'
                Get-SmallFile 'https://aka.ms/vc14/vc_redist.x64.exe' $f
                Start-Process $f -ArgumentList '/install /quiet /norestart' -Wait
            } else { Log 'Visual C++ Redistributable x64 уже установлен' }
            Set-Step 70

            if (-not (Test-Path "$env:WINDIR\System32\d3dx11_43.dll") -or -not (Test-Path "$env:WINDIR\System32\d3dx9_43.dll")) {
                $S.Detail = 'Установка DirectX (End-User Runtime)'; Log $S.Detail
                $f = Join-Path $T 'dxwebsetup.exe'
                Get-SmallFile 'https://download.microsoft.com/download/1/7/1/1718CCC4-6315-4D8E-9543-8E28A4E18C4C/dxwebsetup.exe' $f
                Start-Process $f -ArgumentList '/Q' -Wait
            } else { Log 'DirectX (d3dx9/d3dx11) уже установлен' }
            Set-Step 100
        } },

        @{ Id = 'archives'; W = 25; Name = 'Скачивание архивов Anomaly 1.5.3 и GAMMA RC3'; Run = {
            $needA = -not (Find-Archive '^Anomaly-1\.5\.3.*\.7z$')
            $needG = -not (Find-Archive '^GAMMA[ _.-]?RC3.*\.7z$')
            $expected = 0
            if ($needA) {
                Log "Открываю страницу Anomaly 1.5.3 на ModDB — нажмите Download: $PageAnomaly"
                Start-Process $PageAnomaly; $expected += 9.6GB
            }
            if ($needG) {
                $gUrl = $PageGamma; $gSize = 12.3GB
                try {   # API папки Mediafire отвечает без проверки — берём прямую страницу файла и размер
                    $wc = New-Object Net.WebClient; $wc.Headers['User-Agent'] = 'Mozilla/5.0'
                    $j = $wc.DownloadString('https://www.mediafire.com/api/1.4/folder/get_content.php?folder_key=agyul0e6fbban&content_type=files&response_format=json') | ConvertFrom-Json
                    $f = $j.response.folder_content.files | Where-Object { $_.filename -match 'RC3' -and $_.filename -like '*.7z' } | Select-Object -First 1
                    if ($f) { $gUrl = $f.links.normal_download; $gSize = [double]$f.size; $script:HashGamma = @($f.hash.ToUpper()) + $HashGamma }
                } catch {}
                Log "Открываю страницу GAMMA RC3 на Mediafire — нажмите Download: $gUrl"
                Start-Process $gUrl; $expected += $gSize
            }
            while ($true) {
                Check-Cancel
                $fa = Find-Archive '^Anomaly-1\.5\.3.*\.7z$'
                $fg = Find-Archive '^GAMMA[ _.-]?RC3.*\.7z$'
                if ($fa -and $fg) { Log "Anomaly: $fa"; Log "GAMMA: $fg"; break }
                $got = Get-PartialBytes
                if ($needA -and $fa) { $got += 9.6GB }
                if ($needG -and $fg) { $got += 12.3GB }
                if ($expected -gt 0) { Set-Step ([Math]::Min(99, 100.0 * $got / $expected)) }
                $wait = @(); if (-not $fa) { $wait += 'Anomaly 1.5.3' }; if (-not $fg) { $wait += 'GAMMA RC3' }
                $S.Detail = 'Нажмите Download на открывшихся страницах браузера. Жду: {0}   (скачано {1:N2} из ≈{2:N1} ГБ)' -f ($wait -join ', '), ($got / 1GB), ($expected / 1GB)
                Start-Sleep -Seconds 3
            }
            Set-Step 100
        } },

        @{ Id = 'verify'; W = 4; Name = 'Проверка контрольных сумм'; Run = {
            try {   # свежая сумма GAMMA с Mediafire (шаг скачивания мог быть пропущен — архив уже лежал)
                $j = Invoke-RestMethod 'https://www.mediafire.com/api/1.4/folder/get_content.php?folder_key=agyul0e6fbban&content_type=files&response_format=json'
                $mf = $j.response.folder_content.files | Where-Object { $_.filename -match 'RC3' -and $_.filename -like '*.7z' } | Select-Object -First 1
                if ($mf.hash) { $script:HashGamma = @($mf.hash.ToUpper()) + $HashGamma }
            } catch { Log "Mediafire не ответил, сверяю GAMMA по сохранённым суммам ($($_.Exception.Message))" }
            foreach ($x in @(@{ N = 'Anomaly 1.5.3'; P = '^Anomaly-1\.5\.3.*\.7z$'; H = @($HashAnomaly); S = 0 },
                             @{ N = 'GAMMA RC3';     P = '^GAMMA[ _.-]?RC3.*\.7z$'; H = @($HashGamma); S = 50 })) {
                Check-Cancel
                $f = Find-Archive $x.P
                $S.Detail = "SHA256: $($x.N) — $f"; Set-Step $x.S
                $h = (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash
                if ($x.H -notcontains $h) { throw "Контрольная сумма $($x.N) не совпала ($h). Файл $f повреждён или это другая версия — удалите его и запустите установку снова." }
                Log "$($x.N): SHA256 совпадает"
            }
            Set-Step 100
        } },

        @{ Id = 'extract_anomaly'; W = 7; Name = 'Распаковка Anomaly 1.5.3'; Run = {
            Expand-7z (Find-Archive '^Anomaly-1\.5\.3.*\.7z$') $A 'Anomaly'
            Lift-Root $A 'AnomalyLauncher.exe'
        } },

        @{ Id = 'extract_gamma'; W = 8; Name = 'Распаковка GAMMA RC3'; Run = {
            Expand-7z (Find-Archive '^GAMMA[ _.-]?RC3.*\.7z$') $G 'GAMMA'
            Lift-Root $G ".Grok's Modpack Installer"
        } },

        @{ Id = 'firstrun'; W = 3; Name = 'Первый запуск Anomaly'; Run = {
            $exe = Join-Path $A 'bin\AnomalyDX11.exe'
            if (-not (Test-Path -LiteralPath $exe)) { throw "Не найден $exe" }
            $S.Detail = 'Игра запустится до главного меню и закроется сама — ничего не нажимайте'
            Log $S.Detail
            $proc = Start-Process -FilePath $exe -WorkingDirectory $A -PassThru
            $shown = $null; $t0 = Get-Date
            while (-not $proc.HasExited) {
                Check-Cancel
                $proc.Refresh()
                if (-not $shown -and $proc.MainWindowHandle -ne [IntPtr]::Zero) { $shown = Get-Date }
                $el = ((Get-Date) - $t0).TotalSeconds
                Set-Step ([Math]::Min(95, $el / 1.2))
                if ($shown -and ((Get-Date) - $shown).TotalSeconds -ge 60) { break }
                if ($el -ge 240) { break }
                Start-Sleep -Seconds 1
            }
            if (-not $proc.HasExited) {
                $proc.CloseMainWindow() | Out-Null
                if (-not $proc.WaitForExit(20000)) { $proc.Kill() }
            }
            if (Test-Path -LiteralPath (Join-Path $A 'appdata')) { Log 'Anomaly создала appdata — первый запуск прошёл' }
            else { Log 'Внимание: папка Anomaly\appdata не появилась' }
        } },

        @{ Id = 'init'; W = 3; Name = 'GAMMA: First Install Initialization'; Run = {
            Set-MO2GamePath
            $btn = Find-LauncherButton @('First Install')
            if (-not $btn) { throw 'В лаунчере не найдена кнопка «First Install Initialization»' }
            Log 'Нажимаю First Install Initialization'
            Press $btn
            $S.Detail = 'Инициализация… (Mod Organizer откроется и закроется сам)'
            for ($i = 0; $i -lt 180; $i++) {
                Check-Cancel
                Set-Step ($i / 1.8)
                Dismiss-Dialogs $P.Launcher.Id | Out-Null
                $mo = Get-MO2
                if ($mo) {
                    Start-Sleep -Seconds 8
                    Set-MO2GamePath
                    foreach ($m in $mo) { try { $m.CloseMainWindow() | Out-Null; if (-not $m.WaitForExit(8000)) { $m.Kill() } } catch {} }
                    Log "Mod Organizer: игра указана как $A"
                    break
                }
                Start-Sleep -Seconds 1
            }
            Set-MO2GamePath
            Start-Sleep -Seconds 5
            Dismiss-Dialogs $P.Launcher.Id | Out-Null
        } },

        @{ Id = 'mods'; W = 46; Name = 'GAMMA: Install / Update GAMMA (моды)'; Run = {
            $btn = Find-LauncherButton @('Install / Update', 'Update GAMMA')
            if (-not $btn) { throw 'В лаунчере не найдена кнопка «Install / Update GAMMA»' }
            Log 'Нажимаю Install / Update GAMMA'
            Press $btn
            $dl = Join-Path $G 'downloads'
            $lastLine = ''
            while ($true) {
                Check-Cancel
                if ($P.Launcher.HasExited) { throw 'G.A.M.M.A. Launcher закрылся раньше, чем закончил установку. Запустите установщик снова — он продолжит с этого шага.' }
                $txt = Dismiss-Dialogs $P.Launcher.Id
                $texts = @()
                foreach ($w in Get-Windows $P.Launcher.Id) { $texts += Get-Texts $w }
                $joined = ($texts -join "`n") + $txt
                # лаунчер 8.6 «Installation finished» не пишет: последние строки — копирование modlist.txt и просьба о поддержке
                if ($joined -match 'Installation finished|Want to support the author|Buy me a coffee') { Log 'Лаунчер: установка модов закончена'; break }
                # самый длинный текст в окне — журнал лаунчера; последняя строка = что ставится сейчас
                $logText = $texts | Sort-Object Length -Descending | Select-Object -First 1
                if ($logText) {
                    $line = ($logText -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 1)
                    if ($line) { $line = $line.Trim() }
                    if ($line -and $line -ne $lastLine) { $lastLine = $line; Log "Лаунчер: $lastLine" }
                }
                $size = 0
                if (Test-Path -LiteralPath $dl) { $size = (Get-ChildItem -LiteralPath $dl -File -Recurse -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum }
                Set-Step ([Math]::Min(99, 100.0 * $size / ($ModsSizeGB * 1GB)))
                $S.Detail = '{0}   ·   скачано модов {1:N1} из ≈{2} ГБ' -f $lastLine, ($size / 1GB), $ModsSizeGB
                Start-Sleep -Seconds 4
            }
            Set-Step 100
        } },

        # 28.11.2026: лаунчер 8.6 не скопировал modpack_patches в Anomaly — оставались родные exe 2024 года,
        # и игра падала на «Can't open section 'head_damage_017'». Копируем сами, родные exe сохраняем в _tools
        @{ Id = 'patches'; W = 1; Name = 'GAMMA: свои exe и патчи в Anomaly'; Run = {
            $src = Join-Path $G ".Grok's Modpack Installer\resources\Stalker_GAMMA\G.A.M.M.A\modpack_patches"
            if (-not (Test-Path -LiteralPath $src)) { throw "Не найдена папка $src" }
            robocopy (Join-Path $A 'bin') (Join-Path $T 'anomaly_bin_vanilla') *.exe *.dll /NFL /NDL /NJH /NJS /NP | Out-Null
            robocopy $src $A /E /NFL /NDL /NJH /NJS /NP | Out-Null
            if ($LASTEXITCODE -ge 8) { throw "Не удалось скопировать патчи GAMMA в Anomaly (robocopy $LASTEXITCODE)" }
            Log 'Свои exe и патчи GAMMA скопированы в Anomaly'
        } },

        # 28.11.2026: новая версия 3D-прицелов по умолчанию делает корпус прицела полупрозрачным при
        # прицеливании (3d_scopes/scope_settings/shader_switcher) — выключаем в MCM-значениях GAMMA
        @{ Id = 'tweaks'; W = 1; Name = 'GAMMA: настройки (непрозрачный корпус прицела)'; Run = {
            $mcm = Get-ChildItem -LiteralPath (Join-Path $G 'mods') -Directory -Filter 'G.A.M.M.A. MCM values*' -ErrorAction SilentlyContinue |
                ForEach-Object { Join-Path $_.FullName 'gamedata\configs\axr_options.ltx' } |
                Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
            if (-not $mcm) { Log 'MCM-значения GAMMA не найдены — настройку прицела пропускаю'; return }
            $c = Get-Content -LiteralPath $mcm
            $key = '3d_scopes/scope_settings/shader_switcher'
            if ($c -match "^\s*$([regex]::Escape($key))\s*=") { $c = $c -replace "^(\s*$([regex]::Escape($key))\s*=\s*).*$", '${1}false' }
            else {
                # ключа нет — кладём сразу под [mcm] (в файле несколько секций, в конец нельзя)
                $i = [array]::IndexOf([string[]]$c, '[mcm]')
                if ($i -lt 0) { $c += '[mcm]'; $i = $c.Count - 1 }
                $c = @($c[0..$i]) + "    $key = false" + @(if ($i + 1 -lt $c.Count) { $c[($i + 1)..($c.Count - 1)] })
            }
            Set-Content -LiteralPath $mcm -Value $c -Encoding ASCII
            Log 'MCM: корпус 3D-прицелов непрозрачный (shader_switcher = false)'
        } }
    )

    try {
        New-Item -ItemType Directory -Force -Path $Root, $T | Out-Null
        Log "Папка установки: $Root"
        foreach ($st in $steps) {
            $P.W = $st.W; $S.Title = $st.Name; $S.Detail = ''; Set-Step 0
            if (Is-Done $st.Id) { Log "Уже сделано: $($st.Name)" }
            else {
                Log "=== $($st.Name)"
                & $st.Run
                Mark-Done $st.Id
            }
            Set-Step 100
            $P.Base += $st.W
        }
        $S.Overall = 100
        $S.Title = 'Готово! GAMMA установлена'
        $S.Detail = 'Откройте Mod Organizer, справа вверху выберите «Anomaly (DX11)» и нажмите Run'
        Log $S.Title
        $S.Done = $true
    } catch {
        $S.Error = $_.Exception.Message
        Log "ОШИБКА: $($S.Error)"
    } finally {
        $S.Running = $false
    }
}

# ======================================================================
#  Окно
# ======================================================================
$font = New-Object Drawing.Font ('Segoe UI', 9)
$form = New-Object Windows.Forms.Form
$form.Text = 'Установка S.T.A.L.K.E.R. G.A.M.M.A.'
$form.ClientSize = New-Object Drawing.Size (640, 520)
$form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false
$form.StartPosition = 'CenterScreen'; $form.Font = $font

function New-Ctl($type, $x, $y, $w, $h, $text) {
    $c = New-Object "Windows.Forms.$type"
    $c.Location = New-Object Drawing.Point ($x, $y); $c.Size = New-Object Drawing.Size ($w, $h)
    if ($text) { $c.Text = $text }
    $form.Controls.Add($c); $c
}

New-Ctl Label 16 18 140 20 'Диск для установки:' | Out-Null
$cbDrive = New-Ctl ComboBox 160 15 330 24 $null
$cbDrive.DropDownStyle = 'DropDownList'
$btnInstall = New-Ctl Button 504 13 120 28 'Установить'
$lblPath = New-Ctl Label 16 48 608 20 ''
$lblPath.ForeColor = [Drawing.Color]::DimGray
$chkDef = New-Ctl CheckBox 16 70 608 22 'Добавить папку установки в исключения Защитника Windows (советует вики GAMMA)'
$chkDef.Checked = $true

$lblTitle = New-Ctl Label 16 104 608 22 $S.Title
$lblTitle.Font = New-Object Drawing.Font ('Segoe UI', 10, [Drawing.FontStyle]::Bold)
$lblDetail = New-Ctl Label 16 128 608 36 ''
New-Ctl Label 16 170 90 20 'Текущий шаг:' | Out-Null
$pbStep = New-Ctl ProgressBar 110 168 450 20 $null
$lblStep = New-Ctl Label 568 170 60 20 '0%'
New-Ctl Label 16 198 90 20 'Всего:' | Out-Null
$pbAll = New-Ctl ProgressBar 110 196 450 20 $null
$lblAll = New-Ctl Label 568 198 60 20 '0%'

$tbLog = New-Ctl TextBox 16 228 608 240 $null
$tbLog.Multiline = $true; $tbLog.ReadOnly = $true; $tbLog.ScrollBars = 'Vertical'
$tbLog.Font = New-Object Drawing.Font ('Consolas', 8.5)

$btnMO = New-Ctl Button 16 478 220 30 'Открыть Mod Organizer'
$btnMO.Enabled = $false
$btnCancel = New-Ctl Button 504 478 120 30 'Отмена'
$btnCancel.Enabled = $false

# --- диски ---
$Drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady })
$sysDrive = $env:SystemDrive + '\'
foreach ($d in $Drives) {
    [void]$cbDrive.Items.Add(('{0}  {1}  — свободно {2:N0} ГБ из {3:N0} ГБ' -f $d.Name, $d.VolumeLabel, ($d.AvailableFreeSpace / 1GB), ($d.TotalSize / 1GB)))
}
$best = $Drives | Where-Object { $_.Name -ne $sysDrive } | Sort-Object AvailableFreeSpace -Descending | Select-Object -First 1
if (-not $best) { $best = $Drives | Select-Object -First 1 }
if ($best) { $cbDrive.SelectedIndex = [array]::IndexOf($Drives, $best) }

function Get-RootFor($drive) { Join-Path $drive.Name 'STALKER GAMMA' }
$updatePath = {
    if ($cbDrive.SelectedIndex -lt 0) { return }
    $root = Get-RootFor $Drives[$cbDrive.SelectedIndex]
    $msg = "Будет создано: $root\Anomaly  и  $root\GAMMA  (нужно ≈150 ГБ)"
    if (Test-Path -LiteralPath (Join-Path $root 'installer_state.txt')) { $msg += '  — продолжу прерванную установку' }
    $lblPath.Text = $msg
}
$cbDrive.Add_SelectedIndexChanged($updatePath)
& $updatePath

$script:ps = $null
$btnInstall.Add_Click({
    if ($cbDrive.SelectedIndex -lt 0) { return }
    $d = $Drives[$cbDrive.SelectedIndex]
    $root = Get-RootFor $d
    $resume = Test-Path -LiteralPath (Join-Path $root 'installer_state.txt')
    if (-not $resume -and $d.AvailableFreeSpace -lt 150GB) {
        [Windows.Forms.MessageBox]::Show("На диске $($d.Name) свободно $([int]($d.AvailableFreeSpace / 1GB)) ГБ, а GAMMA нужно не меньше 150 ГБ.", 'Мало места', 'OK', 'Warning') | Out-Null
        return
    }
    $S.Root = $root; $S.Defender = $chkDef.Checked
    $S.Cancel = $false; $S.Done = $false; $S.Error = $null; $S.Running = $true; $S.Overall = 0; $S.Step = 0
    $cbDrive.Enabled = $false; $chkDef.Enabled = $false; $btnInstall.Enabled = $false; $btnCancel.Enabled = $true

    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'; $rs.Open()
    $rs.SessionStateProxy.SetVariable('S', $S)
    $script:ps = [powershell]::Create(); $script:ps.Runspace = $rs
    [void]$script:ps.AddScript($worker)
    [void]$script:ps.BeginInvoke()
})

$btnCancel.Add_Click({
    if ([Windows.Forms.MessageBox]::Show('Прервать установку? Потом её можно продолжить с того же места.', 'Отмена', 'YesNo', 'Question') -eq 'Yes') {
        $S.Cancel = $true; $btnCancel.Enabled = $false
    }
})
$btnMO.Add_Click({ Start-Process (Join-Path $S.Root 'GAMMA\ModOrganizer.exe') -WorkingDirectory (Join-Path $S.Root 'GAMMA') })

$form.Add_FormClosing({
    if ($S.Running) {
        if ([Windows.Forms.MessageBox]::Show('Установка идёт. Закрыть окно и прервать её?', 'Выход', 'YesNo', 'Warning') -ne 'Yes') { $_.Cancel = $true; return }
        $S.Cancel = $true
    }
})

$script:wasRunning = $false
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 300
$timer.Add_Tick({
    $lblTitle.Text = $S.Title
    $lblDetail.Text = $S.Detail
    $pbStep.Value = [Math]::Min(100, $S.Step); $lblStep.Text = "$($S.Step)%"
    $pbAll.Value = [Math]::Min(100, $S.Overall); $lblAll.Text = "$($S.Overall)%"
    $m = $null
    while ($S.Log.TryDequeue([ref]$m)) { $tbLog.AppendText($m + "`r`n") }
    if ($S.Running) { $script:wasRunning = $true }
    elseif ($script:wasRunning) {
        $script:wasRunning = $false
        $btnCancel.Enabled = $false
        if ($S.Done) {
            $btnMO.Enabled = $true
            [Windows.Forms.MessageBox]::Show("GAMMA установлена в $($S.Root).`n`nОткройте Mod Organizer, справа вверху выберите «Anomaly (DX11)» и нажмите Run.", 'Готово', 'OK', 'Information') | Out-Null
        } else {
            $lblTitle.Text = 'Установка остановлена'; $S.Title = $lblTitle.Text
            $btnInstall.Text = 'Продолжить'; $btnInstall.Enabled = $true
            $cbDrive.Enabled = $true; $chkDef.Enabled = $true
            if ($S.Error -and -not $S.Cancel) { [Windows.Forms.MessageBox]::Show($S.Error, 'Ошибка установки', 'OK', 'Error') | Out-Null }
        }
    }
})
$timer.Start()

try { [void]$form.ShowDialog() }
catch { [Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Установщик GAMMA', 'OK', 'Error') | Out-Null }
