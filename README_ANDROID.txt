ТЕЛЕПУЗТОПИЯ — игра на Android-телефоне (APK)
=============================================

Что нужно от телефона
- Android 5 или новее с 64-битным процессором. Это почти все телефоны, выпущенные с 2017 года.
- Около 150 МБ свободного места.

КАК ПОСТАВИТЬ НА ТЕЛЕФОН

Способ 1. Просто скинуть файл
1. Перекинь APK на телефон: кабелем в папку «Download», через облако или мессенджер.
2. Открой файл на телефоне (приложение «Файлы» или «Загрузки»).
3. Телефон спросит, можно ли этому приложению устанавливать программы. Разреши, вернись и нажми «Установить».
4. Иконка «Телепузтопия» появится среди приложений. Игра всегда открывается горизонтально.

Способ 2. По кабелю (отладка по USB)
1. На телефоне: «Настройки» -> «О телефоне» -> семь раз нажми «Номер сборки». Появится меню «Для разработчиков».
2. В меню «Для разработчиков» включи «Отладка по USB».
3. Подключи телефон кабелем к компьютеру и на телефоне разреши отладку для этого компьютера.
4. Дальше одно из двух:
   - в Godot справа вверху появится значок Android (Remote Deploy). Нажми его, и игра соберётся, встанет на телефон
     и запустится. Это отладочная сборка, она подписана другим ключом (см. «Обновления»);
   - или поставь готовый файл командой
     & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r telepuztopia-1.0-1.apk

ОБНОВЛЕНИЯ И КЛЮЧ ПОДПИСИ
- Новый APK ставится поверх старого, а сохранения остаются, если оба файла подписаны одним и тем же ключом.
- Ключ Телепузтопии лежит вне проекта: C:\Users\HomePC\.android\telepuztopia\
  (release.keystore — сам ключ, release.txt — его пароль). Сохрани копию этой папки в надёжном месте.
  Без этого ключа телефон не примет обновление: придётся удалить игру, и прогресс на телефоне пропадёт.
- Пароль от ключа не клади ни в проект, ни в репозиторий.
- Отладочная сборка из Godot (способ 2) подписана ключом отладки. Если на телефоне уже стоит игра с другим ключом,
  сначала удали её с телефона. Godot пишет об этом так: «Could not install to device».

КАК СОБРАТЬ APK САМОМУ (Windows)
На этом компьютере всё уже установлено и настроено: шаги 1-4 нужны только на новом компьютере.

1. Java (OpenJDK 17). Скачай Temurin 17 (JDK, Windows x64) с https://adoptium.net/temurin/releases/?version=17
   и установи. Здесь он стоит в C:\Users\HomePC\AppData\Local\Programs\Temurin\jdk-17.0.21.1+2
2. Android SDK. На https://developer.android.com/studio внизу страницы скачай «Command line tools only» для Windows.
   Распакуй так, чтобы получился файл %LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat.
   Потом в PowerShell (подставь свою папку JDK):
     $env:JAVA_HOME = "C:\путь\к\jdk-17"
     & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --sdk_root="$env:LOCALAPPDATA\Android\Sdk" "platform-tools" "build-tools;34.0.0" "platforms;android-34" "cmdline-tools;latest"
   На вопросы о лицензиях ответь y. Пакеты "cmake;3.10.2.4988404" и "ndk;23.2.8568313" со страницы Godot
   «Exporting for Android» нужны только для сборки через Gradle. Нам они не нужны.
   Здесь SDK стоит в C:\Users\HomePC\AppData\Local\Android\Sdk
3. Godot 4.3: Editor -> Editor Settings -> Export -> Android:
   Java SDK Path = папка JDK 17, Android SDK Path = папка Android SDK.
4. Шаблоны экспорта: Editor -> Manage Export Templates -> Download and Install.
   Здесь стоят только шаблоны для Android. Чтобы поставить полный набор (например, для сборки под Windows),
   нажми там Uninstall, а потом Download and Install.
5. Ключ для релизной сборки уже создан (папка выше). Чтобы Godot брал его сам, один раз выполни в PowerShell
   и перезапусти Godot (пароль попадёт только в переменные Windows твоей учётной записи, в проект — нет):
     $kv = @{}; Get-Content "$env:USERPROFILE\.android\telepuztopia\release.txt" | Where-Object { $_ -match '^(\w+)=(.+)$' } | ForEach-Object { $kv[$Matches[1]] = $Matches[2] }
     [Environment]::SetEnvironmentVariable('GODOT_ANDROID_KEYSTORE_RELEASE_PATH', $kv['keystore'], 'User')
     [Environment]::SetEnvironmentVariable('GODOT_ANDROID_KEYSTORE_RELEASE_USER', $kv['alias'], 'User')
     [Environment]::SetEnvironmentVariable('GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD', $kv['password'], 'User')
   Поля Keystore -> Release в пресете оставь пустыми. Если вписать пароль прямо в окно экспорта, Godot сохранит
   его в .godot\export_credentials.cfg внутри папки проекта. В git и в архив этот файл не попадает, но с
   переменными надёжнее.
   Свой новый ключ делается так (пароль только из латинских букв и цифр):
     keytool -v -genkey -keystore telepuztopia.keystore -alias telepuztopia -keyalg RSA -validity 10000
   Новый ключ = новая подпись: старую игру с телефона придётся удалить.
6. Сборка: Project -> Export -> Android -> перед каждой новой сборкой увеличь Version -> Code на 1 ->
   Export Project -> сними галочку «Export With Debug» -> имя файла .apk -> Save.
   Или одной командой из папки проекта (нужен полный репозиторий: папки .tools в архиве нет):
     powershell -NoProfile -ExecutionPolicy Bypass -File .tools\build_apk.ps1 -Bump
   Команда сама увеличит код версии, соберёт, подпишет и проверит APK. Готовый файл появится в папке builds.

ПРОВЕРКА НА ТЕЛЕФОНЕ
- Игра ставится и открывается горизонтально. Ничего не залезает под вырез камеры и системные панели.
- Весь текст читается без увеличения, каждая кнопка уверенно нажимается пальцем.
- «Назад» (кнопка или жест) закрывает подсказку или окно, потом возвращает на прошлый экран.
  На главном экране спрашивает «Выйти?». Случайно игра не закрывается.
- Сверни игру и вернись: прогресс на месте, бой продолжается с того же места.
- Бой и раскрытие в Лаборатории идут плавно. За 10 минут игры телефон не перегревается.
  Если греется, включи в настройках «Экономия батареи» или поставь графику пониже.
