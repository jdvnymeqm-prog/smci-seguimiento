@echo off
chcp 65001 >nul
title Plataforma de Proyectos - Instalar descarga semanal de Google Drive
set "D=%LOCALAPPDATA%\PlataformaProyectos"
if not exist "%D%" mkdir "%D%"
echo Descargando el programa...
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol='Tls12'; Invoke-WebRequest -UseBasicParsing 'https://smci-seguimiento.vercel.app/descargas/PlataformaDeProyectos.ps1' -OutFile ($env:LOCALAPPDATA + '\PlataformaProyectos\PlataformaDeProyectos.ps1')"
if errorlevel 1 ( echo No se pudo descargar. Revise la conexion a internet. & pause & exit /b 1 )
powershell -NoProfile -ExecutionPolicy Bypass -File "%D%\PlataformaDeProyectos.ps1" -Instalar
echo.
pause
