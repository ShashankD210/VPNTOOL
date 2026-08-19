@echo off
REM ============================================================
REM  VPNTOOL launcher for Windows
REM  Starts the VPN stack and/or BBP/VDP intake tool via Docker Compose.
REM  Requires Docker Desktop (with Compose v2) installed and running.
REM ============================================================
setlocal
set "SCRIPT_DIR=%~dp0"
pushd "%SCRIPT_DIR%"

echo ==============================================
echo  VPNTOOL launcher (Windows)
echo ==============================================

where docker >nul 2>nul
if errorlevel 1 (
    echo ERROR: docker is not installed or not on PATH.
    echo Install Docker Desktop from https://www.docker.com/products/docker-desktop/
    echo and make sure it is running before re-running this script.
    goto :end
)

docker info >nul 2>nul
if errorlevel 1 (
    echo ERROR: docker daemon is not running.
    echo Open Docker Desktop and wait until it has fully started.
    goto :end
)

docker compose version >nul 2>nul
if errorlevel 1 (
    echo ERROR: docker compose (v2) is not available.
    echo Update Docker Desktop to the latest version.
    goto :end
)

echo.
echo Which stack do you want to start?
echo   1^) VPN stack      (vpn-stack^)
echo   2^) BBP/VDP intake (bbp-vdp-program\intake-tool^)
echo   3^) Both
set /p CHOICE="Enter choice [3]: "
if "%CHOICE%"=="" set "CHOICE=3"

if "%CHOICE%"=="2" goto :bbp

echo ^>^>^> Starting VPN stack...
pushd vpn-stack
docker compose up -d
popd
if "%CHOICE%"=="1" goto :done

:bbp
echo ^>^>^> Starting BBP/VDP intake tool...
pushd bbp-vdp-program\intake-tool
docker compose up -d
popd

:done
echo.
echo Done. Verify with "docker compose ps" inside each stack directory.

:end
popd
endlocal
