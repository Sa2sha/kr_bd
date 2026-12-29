@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "PY=.venv\Scripts\python.exe"
"%PY%" -V >nul 2>nul
if errorlevel 1 (
  python -m venv .venv
  if errorlevel 1 goto failed
)
"%PY%" -c "import flask, pyodbc, werkzeug" >nul 2>nul
if errorlevel 1 (
  "%PY%" -m pip install -r requirements.txt
  if errorlevel 1 goto failed
)
if /i "%~1"=="upgrade" (
  "%PY%" -X utf8 upgrade.py
  pause
  exit /b
)
if /i "%~1"=="password" (
  "%PY%" -X utf8 access.py
  pause
  exit /b
)
"%PY%" -X utf8 app.py --open
if not errorlevel 1 exit /b
:failed
echo Ошибка запуска. Проверьте Python и зависимости в README.md.
pause
