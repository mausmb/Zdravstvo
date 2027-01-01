@echo off
setlocal
cd /d "%~dp0"

git config --global credential.helper manager >nul 2>&1
chcp 65001 >nul
title ROS Web Zdravstvo - Git Pull

set "REPO_URL=https://github.com/ros-d-o-o/Zdravstvo.git"
set "BRANCH=main"

if exist ".git" (
    for /f "delims=" %%B in ('git branch --show-current 2^>nul') do (
        if not "%%B"=="" set "BRANCH=%%B"
    )
)

echo ========================================================
echo   ROS Web Zdravstvo - Git Pull iz %REPO_URL% (%BRANCH%)
echo ========================================================
git pull origin %BRANCH%

if /i not "%~1"=="--nopause" pause
endlocal
