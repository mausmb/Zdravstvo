@echo off
setlocal
cd /d "%~dp0"

:: Nastavitev Windows Credential Manager (GCM) in UTF-8 konzole
git config --global credential.helper manager >nul 2>&1
chcp 65001 >nul
title ROS Web Zdravstvo - Git Commit in Push

set "REPO_URL=https://github.com/ros-d-o-o/Zdravstvo.git"
set "DEFAULT_BRANCH=main"
set "NO_PAUSE=0"

if /i "%~1"=="--nopause" set "NO_PAUSE=1"
if /i "%~2"=="--nopause" set "NO_PAUSE=1"
if /i "%~3"=="--nopause" set "NO_PAUSE=1"

if exist ".git" (
    for /f "delims=" %%B in ('git branch --show-current 2^>nul') do (
        if not "%%B"=="" set "DEFAULT_BRANCH=%%B"
    )
)

echo ========================================================
echo   ROS Web Zdravstvo + RosZisBridge - Git Commit ^& Push
echo   Mapa:        %~dp0
echo   Repozitorij: %REPO_URL%
echo ========================================================
echo.

if exist ".git" (
    echo Lokalno razpolozljive veje ^(branches^):
    git branch --list
    echo.
)

set "BRANCH=%DEFAULT_BRANCH%"
if "%NO_PAUSE%"=="1" goto :AFTER_BRANCH_PROMPT
set "INPUT_BRANCH="
set /p INPUT_BRANCH="Vnesite vejo / branch (Enter za privzeto [%DEFAULT_BRANCH%]): "
if not "%INPUT_BRANCH%"=="" set "BRANCH=%INPUT_BRANCH%"
:AFTER_BRANCH_PROMPT

if not exist ".git" (
    echo Inicializacija Git repozitorija ^(veja %BRANCH%^)...
    git init -b %BRANCH%
)

:: Ohrani izvorne kodne tabele (CP1250 za Delphi brez BOM / UTF-8 za Web)
git config core.autocrlf false

git remote get-url origin >nul 2>&1
if errorlevel 1 (
    git remote add origin %REPO_URL%
) else (
    git remote set-url origin %REPO_URL%
)

git symbolic-ref -q HEAD >nul 2>&1
git checkout %BRANCH% >nul 2>&1
if errorlevel 1 (
    git checkout -B %BRANCH% >nul 2>&1
)

echo.
echo Aktivna veja: %BRANCH%
echo Trenutno stanje repozitorija:
echo --------------------------------------------------------
git status -s
echo --------------------------------------------------------
echo.

if not "%~1"=="" if /i not "%~1"=="--nopause" (
    set "COMMIT_MSG=%~1"
    goto :DO_COMMIT
)

set "COMMIT_MSG="
if "%NO_PAUSE%"=="1" goto :AFTER_MSG_PROMPT
set /p COMMIT_MSG="Vnesite opis sprememb (Enter za privzeto): "
:AFTER_MSG_PROMPT
if "%COMMIT_MSG%"=="" set "COMMIT_MSG=Posodobitev ROS Web Zdravstvo + RosZisBridge (%DATE% %TIME:~0,8%)"

:DO_COMMIT
echo.
echo [1/3] Dodajanje izvorne kode z dvojno varovalko ^(brez /Delphi, /IKLIB, bin, .p12, config.json^)...
git add -A -- . ":!Delphi" ":!delphi" ":!IKLIB" ":!iklib" ":!RosZisBridge/bin" ":!config/config.json" ":!config/sessions" ":!sessions"
git reset HEAD -- Delphi delphi IKLIB iklib RosZisBridge/bin config/config.json config/sessions sessions .env >nul 2>&1

echo.
echo [2/3] Belezenje sprememb ^(git commit^)...
git diff --cached --quiet
if errorlevel 1 (
    git commit -m "%COMMIT_MSG%"
) else (
    echo Ni novih lokalnih sprememb za commit. Preverjam sinhronizacijo z GitHub...
)

echo.
echo [3/3] Posiljanje na GitHub ^(git push -u origin %BRANCH%^)...
git push -u origin %BRANCH%

echo.
echo ========================================================
if %ERRORLEVEL% EQU 0 (
    echo   [USPEH] Spremembe so uspesno poslane na GitHub ^(%BRANCH%^)!
) else (
    echo   [OPOZORILO/NAPAKA] Prislo je do tezave pri posiljanju.
)
echo ========================================================
echo.

if "%NO_PAUSE%"=="0" pause
endlocal
