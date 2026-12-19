@echo off
rem Installs Ethics and Civics Classic with MagicCat's multiplayer fixes and puts it in the active launcher playset.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
pause
