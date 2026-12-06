@echo off
title Personalizar app de suporte
cd /d "%~dp0"
echo ================================================
echo  PERSONALIZAR O APLICATIVO
echo ================================================
echo.
set /p NOME=Nome do negocio (ex: Assistencia Prime): 
set /p LOGO=Logo (1 ou 2 letras ou emoji, ex: AP): 
set /p COR=Cor principal em HEX (Enter = azul #3483FA): 
if "%COR%"=="" set COR=#3483FA
echo.
set /p ESCURO=Cor escura em HEX (Enter = #0B2447): 
if "%ESCURO%"=="" set ESCURO=#0B2447
echo.
set /p IMG=Caminho da imagem da logo (PNG/JPG, Enter = usar as letras): 
echo.
echo Gerando e publicando...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0personalizar.ps1" -Name "%NOME%" -Logo "%LOGO%" -Accent "%COR%" -Dark "%ESCURO%" -LogoFile "%IMG%"
echo.
pause
