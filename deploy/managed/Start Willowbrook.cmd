@echo off
cd /d "%~dp0"
if exist "%~dp0node.exe" (
  "%~dp0node.exe" start.mjs
) else (
  node start.mjs
)
if errorlevel 1 (
  echo Willowbrook could not start. Check that Node.js 24 is installed and the server is not already running.
  pause
)
