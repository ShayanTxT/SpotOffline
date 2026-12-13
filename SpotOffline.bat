@echo off
setlocal
set "DIR=%~dp0"
if exist "%DIR%.venv\Scripts\pythonw.exe" (
    start "" "%DIR%.venv\Scripts\pythonw.exe" "%DIR%main.py"
) else (
    where pyw >nul 2>&1
    if %errorlevel%==0 (
        start "" pyw -3 "%DIR%main.py"
    ) else (
        start "" pythonw "%DIR%main.py"
    )
)
