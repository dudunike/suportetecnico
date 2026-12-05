@echo off
cd /d "%~dp0"
echo Coletando leads...
node collect.mjs
if errorlevel 1 (
  echo.
  echo Falhou. Rode "npm install" se for a primeira vez.
  pause
  exit /b
)
start "" painel.html
