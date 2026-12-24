@echo off
setlocal
cd /d "%~dp0"
echo Close the Willowbrook server before resetting your owner password.
if exist "%~dp0node.exe" (
  "%~dp0node.exe" start.mjs --recover
) else (
  node start.mjs --recover
)
if errorlevel 1 pause
