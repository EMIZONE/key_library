@echo off
rem Wrapper so the release script also runs when PowerShell script execution
rem is disabled on the machine (default on many Windows installs).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0release.ps1" %*
exit /b %ERRORLEVEL%
