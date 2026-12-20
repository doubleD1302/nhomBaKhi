@echo off
setlocal
title HakiJob Demo 1.2.0
powershell.exe -NoProfile -File "%~dp0tools\Start-Demo.ps1" %*
pause
endlocal
