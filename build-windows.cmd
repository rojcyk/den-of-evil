@echo off
setlocal
rem Use Windows PowerShell for this build only. Leave the user's settings alone.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "%~dp0build-windows.ps1" %*
exit /b %errorlevel%
