@echo off
rem conhost keeps the console fully hidden even when Windows Terminal is the default
start "" /min conhost.exe powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0ghost-input-tracker.ps1"
