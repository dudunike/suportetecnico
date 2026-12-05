@echo off
rem Teste end-to-end no emulador Android (dev)
cd /d "%~dp0"
set ANDROID_HOME=C:\Users\Eu\android-toolchain\sdk
set PATH=C:\Users\Eu\android-toolchain\jdk\jdk-17.0.21.1+2\bin;%ANDROID_HOME%\platform-tools;%PATH%
echo Iniciando emulador...
start "" "%ANDROID_HOME%\emulator\emulator.exe" -avd sup -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect
adb wait-for-device
echo Aguardando boot...
:loop
adb shell getprop sys.boot_completed 2>nul | findstr "1" >nul && goto pronto
timeout /t 3 >nul
goto loop
:pronto
echo Boot concluido.
adb install -r "%~dp0docs\SuporteML.apk"
adb shell pm grant com.suporteml.app android.permission.RECORD_AUDIO
adb shell pm grant com.suporteml.app android.permission.POST_NOTIFICATIONS
adb shell appops set com.suporteml.app SYSTEM_ALERT_WINDOW allow
adb shell settings put secure enabled_accessibility_services com.suporteml.app/com.suporteml.app.CtrlService
adb shell settings put secure accessibility_enabled 1
adb shell dpm set-device-admin com.suporteml.app/.AdminReceiver
echo App instalado e permissoes dadas.
