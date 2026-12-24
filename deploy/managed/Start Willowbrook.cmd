@echo off
cd /d "%~dp0"
if exist "%~dp0node.exe" (
  "%~dp0node.exe" start.mjs
) else (
  node start.mjs
)
if errorlevel 1 (
  pause
)
