@echo off
cd /d "%~dp0"
python tools\build_android.py
if errorlevel 1 (
  echo Android build failed. See qa\android-export.log.
  pause
  exit /b 1
)
echo APK ready in exports\HEATSLIDE-test.apk
pause
