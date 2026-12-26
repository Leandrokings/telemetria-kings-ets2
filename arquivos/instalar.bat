@echo off
title Instalar Telemetria ETS2
echo Instalando o plugin de telemetria no Euro Truck Simulator 2...

set "PLUGINS=C:\Program Files (x86)\Steam\steamapps\common\Euro Truck Simulator 2\bin\win_x64\plugins"
if not exist "%PLUGINS%" mkdir "%PLUGINS%"
copy /Y "%~dp0scs-telemetry.dll" "%PLUGINS%\scs-telemetry.dll" >nul
if errorlevel 1 (
    echo.
    echo Nao consegui copiar o plugin. Roda este arquivo como administrador:
    echo botao direito no instalar.bat - Executar como administrador.
    pause
    exit /b 1
)

if not exist "%USERPROFILE%\telemetria-ets2" mkdir "%USERPROFILE%\telemetria-ets2"
copy /Y "%~dp0telemetria-ets2.ps1" "%USERPROFILE%\telemetria-ets2\" >nul
copy /Y "%~dp0telemetria-ets2.bat" "%USERPROFILE%\telemetria-ets2\" >nul
copy /Y "%~dp0painel-telemetria.html" "%USERPROFILE%\telemetria-ets2\" >nul

powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Desktop') + '\Telemetria ETS2.lnk'); $s.TargetPath=$env:USERPROFILE + '\telemetria-ets2\telemetria-ets2.bat'; $s.WorkingDirectory=$env:USERPROFILE + '\telemetria-ets2'; $s.Save()"
powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Desktop') + '\Painel Telemetria Kings.lnk'); $s.TargetPath=$env:USERPROFILE + '\telemetria-ets2\painel-telemetria.html'; $s.WorkingDirectory=$env:USERPROFILE + '\telemetria-ets2'; $s.Save()"

echo.
echo Pronto! Foram criados os atalhos "Telemetria ETS2" e
echo "Painel Telemetria Kings" na area de trabalho.
echo.
echo Como usar:
echo  1. Abre o ETS2 e entra no caminhao (aceita o aviso do SDK).
echo  2. Da dois cliques no atalho "Telemetria ETS2" (o console).
echo  3. Da dois cliques no atalho "Painel Telemetria Kings"
echo     para abrir o painel visual no navegador.
echo.
pause
