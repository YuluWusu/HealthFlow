@echo off
setlocal EnableExtensions EnableDelayedExpansion

rem ============================================================================
rem HealthFlow Cloudflare Worker - Guided Container Deploy (Docker / Podman)
rem Chay duoc bang cach click dup trong Explorer, CMD, hoac .\deploy-worker.bat
rem trong PowerShell (khong bi chan boi PowerShell ExecutionPolicy).
rem ============================================================================

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
for %%I in ("%SCRIPT_DIR%\..\..") do set "REPO_ROOT=%%~fI"

set "IMAGE_NAME=healthflow-api:latest"
set "AUTH_VOL=healthflow-cf-auth"
set "CONTAINER_CMD="
set "NO_PAUSE=0"
if /I "%~1"=="--no-pause" set "NO_PAUSE=1"

echo ============================================================================
echo  HealthFlow API Proxy - Cloudflare Worker Setup ^& Deploy
echo ============================================================================
echo.

rem --- 1. Chon container runtime: uu tien Docker, fallback Podman ---
where docker >nul 2>&1
if !errorlevel!==0 (
    docker info >nul 2>&1
    if !errorlevel!==0 (
        set "CONTAINER_CMD=docker"
        goto :runtime_ready
    )
    echo [CANH BAO] Tim thay Docker nhung Docker Desktop chua chay.
)

set "PODMAN_BIN="
where podman >nul 2>&1
if !errorlevel!==0 (
    set "PODMAN_BIN=podman"
) else if exist "%LOCALAPPDATA%\Programs\Podman\podman.exe" (
    set "PODMAN_BIN=%LOCALAPPDATA%\Programs\Podman\podman.exe"
)

if defined PODMAN_BIN (
    "%PODMAN_BIN%" info >nul 2>&1
    if !errorlevel!==0 (
        set "CONTAINER_CMD=%PODMAN_BIN%"
        goto :runtime_ready
    )
    echo [INFO] Dang thu khoi dong Podman machine...
    "%PODMAN_BIN%" machine start >nul 2>&1
    if not !errorlevel!==0 (
        "%PODMAN_BIN%" machine start podman-dev >nul 2>&1
    )
    "%PODMAN_BIN%" info >nul 2>&1
    if !errorlevel!==0 (
        set "CONTAINER_CMD=%PODMAN_BIN%"
        goto :runtime_ready
    )
    echo [CANH BAO] Tim thay Podman nhung chua khoi dong duoc Podman machine.
)

echo.
echo [LOI] Khong tim thay Docker hoac Podman dang hoat dong!
echo  - Nguoi dung Windows pho thong: cai va mo Docker Desktop roi chay lai file nay.
echo  - Hoac cai Podman va chay: podman machine start
goto :fail

:runtime_ready
echo [OK] Dang dung container runtime: %CONTAINER_CMD%
echo.

rem --- 2. Build image & chay typecheck + unit test ---
echo [1/4] Build container image (%IMAGE_NAME%)...
"%CONTAINER_CMD%" build -t "%IMAGE_NAME%" "%SCRIPT_DIR%"
if not !errorlevel!==0 (
    echo [LOI] Build container image that bai.
    goto :fail
)

echo.
echo [2/4] Chay kiem tra offline (cf workers types, tsc --noEmit, node --test)...
"%CONTAINER_CMD%" run --rm "%IMAGE_NAME%"
if not !errorlevel!==0 (
    echo [LOI] Kiem tra typecheck hoac unit tests that bai. Hay sua loi truoc khi deploy.
    goto :fail
)

rem --- 3. Xac thuc Cloudflare (luon hien menu 3 lua chon) ---
echo.
echo [3/4] Xac thuc Cloudflare...

:auth_menu
set "HAS_SAVED_AUTH=0"
if defined CLOUDFLARE_API_TOKEN (
    echo [TRANG THAI] Phat hien bien moi truong CLOUDFLARE_API_TOKEN trong phien hien tai.
    set "HAS_SAVED_AUTH=1"
) else (
    "%CONTAINER_CMD%" run --rm ^
        -v "%AUTH_VOL%:/cf-home" ^
        -e HOME=/cf-home ^
        -e XDG_CONFIG_HOME=/cf-home/.config ^
        "%IMAGE_NAME%" node -e "const {spawnSync}=require('node:child_process');const r=spawnSync('cf',['auth','whoami'],{encoding:'utf8'});let ok=false;try{ok=JSON.parse(r.stdout||'{}').authenticated===true;}catch{}process.exit(ok?0:1);" >nul 2>&1
    if !errorlevel!==0 (
        echo [TRANG THAI] Da co phien dang nhap OAuth luu tu lan truoc.
        set "HAS_SAVED_AUTH=1"
    ) else (
        echo [TRANG THAI] Chua co phien dang nhap nao duoc luu.
    )
)

echo.
echo Chon thao tac xac thuc Cloudflare:
echo   [1] Tiep tuc voi auth hien tai
echo   [2] Nhap CLOUDFLARE_API_TOKEN ^(va Account ID^)
echo   [3] Auth moi qua trinh duyet Web ^(cf auth login^)
set "AUTH_CHOICE="
if "!HAS_SAVED_AUTH!"=="1" (
    set /p "AUTH_CHOICE=Nhap lua chon [1/2/3, mac dinh 1]: "
    if not defined AUTH_CHOICE set "AUTH_CHOICE=1"
) else (
    set /p "AUTH_CHOICE=Nhap lua chon [1/2/3, mac dinh 3]: "
    if not defined AUTH_CHOICE set "AUTH_CHOICE=3"
)

if "!AUTH_CHOICE!"=="1" goto :verify_current_auth
if "!AUTH_CHOICE!"=="2" goto :prompt_api_token
if "!AUTH_CHOICE!"=="3" goto :new_oauth_login

echo [SAI] Chi nhap 1, 2 hoac 3. Vui long chon lai.
goto :auth_menu

:verify_current_auth
if defined CLOUDFLARE_API_TOKEN (
    echo [INFO] Dang kiem tra CLOUDFLARE_API_TOKEN voi Cloudflare API...
    "%CONTAINER_CMD%" run --rm ^
        -e CLOUDFLARE_API_TOKEN ^
        -e CLOUDFLARE_ACCOUNT_ID ^
        "%IMAGE_NAME%" node -e "const {spawnSync}=require('node:child_process');const cmd=process.env.CLOUDFLARE_ACCOUNT_ID?['workers','list']:['accounts','list'];const r=spawnSync('cf',cmd,{encoding:'utf8'});let ok=r.status===0;try{const j=JSON.parse(r.stdout||'{}');if(j.error)ok=false;}catch{}if(!ok){console.error(r.stderr||r.stdout||'Token verification failed');process.exit(1);}process.exit(0);"
    if not !errorlevel!==0 (
        echo [SAI] CLOUDFLARE_API_TOKEN khong hop le, het han, hoac thieu quyen Workers!
        echo       Quyen can thiet: template "Edit Cloudflare Workers" ^(Account: Workers Scripts: Edit + Account Settings: Read^).
        set "CLOUDFLARE_API_TOKEN="
        set "CLOUDFLARE_ACCOUNT_ID="
        goto :auth_menu
    )
    echo [OK] Da xac thuc thanh cong bang CLOUDFLARE_API_TOKEN.
    goto :run_wizard
)

"%CONTAINER_CMD%" run --rm ^
    -v "%AUTH_VOL%:/cf-home" ^
    -e HOME=/cf-home ^
    -e XDG_CONFIG_HOME=/cf-home/.config ^
    "%IMAGE_NAME%" node -e "const {spawnSync}=require('node:child_process');const r=spawnSync('cf',['auth','whoami'],{encoding:'utf8'});let ok=false;try{ok=JSON.parse(r.stdout||'{}').authenticated===true;}catch{}process.exit(ok?0:1);" >nul 2>&1
if not !errorlevel!==0 (
    echo [SAI] Chua co phien auth nao hop le. Hay chon [2] nhap API Token hoac [3] Auth moi.
    goto :auth_menu
)
echo [OK] Tiep tuc voi phien OAuth hien tai.
goto :run_wizard

:prompt_api_token
set "CF_TOKEN_INPUT="
set /p "CF_TOKEN_INPUT=Nhap CLOUDFLARE_API_TOKEN: "
if not defined CF_TOKEN_INPUT (
    echo [SAI] CLOUDFLARE_API_TOKEN khong duoc de trong!
    goto :auth_menu
)
set "CF_TOKEN_INPUT=!CF_TOKEN_INPUT: =!"
if "!CF_TOKEN_INPUT!"=="" (
    echo [SAI] CLOUDFLARE_API_TOKEN khong duoc de trong!
    goto :auth_menu
)
set "CLOUDFLARE_API_TOKEN=!CF_TOKEN_INPUT!"
set "CF_ACC_INPUT="
set /p "CF_ACC_INPUT=Nhap CLOUDFLARE_ACCOUNT_ID (Enter de bo qua neu chi co 1 account): "
if defined CF_ACC_INPUT (
    set "CF_ACC_INPUT=!CF_ACC_INPUT: =!"
    if not "!CF_ACC_INPUT!"=="" (
        set "CLOUDFLARE_ACCOUNT_ID=!CF_ACC_INPUT!"
    ) else (
        set "CLOUDFLARE_ACCOUNT_ID="
    )
) else (
    set "CLOUDFLARE_ACCOUNT_ID="
)
goto :verify_current_auth

:new_oauth_login
set "CLOUDFLARE_API_TOKEN="
set "CLOUDFLARE_ACCOUNT_ID="
echo.
echo Dang mo trinh duyet toi: https://dash.cloudflare.com/oauth2/device/verify
echo Hay nhap ma xac nhan hien ben duoi vao trang web va bam Allow.
start "" "https://dash.cloudflare.com/oauth2/device/verify"
"%CONTAINER_CMD%" run --rm -it ^
    -v "%AUTH_VOL%:/cf-home" ^
    -e HOME=/cf-home ^
    -e XDG_CONFIG_HOME=/cf-home/.config ^
    "%IMAGE_NAME%" cf auth login --force --no-browser --no-use-keyring
if not !errorlevel!==0 (
    echo [SAI] Dang nhap OAuth chua thanh cong. Thu lai...
    goto :auth_menu
)
goto :verify_current_auth

rem --- 4. Chay wizard cau hinh FIREBASE_PROJECT_ID, secrets, deploy & test live ---
:run_wizard
echo.
echo [4/4] Khoi chay wizard cau hinh ^& deploy Cloudflare Worker...
"%CONTAINER_CMD%" run --rm -it ^
    -v "%AUTH_VOL%:/cf-home" ^
    -v "%REPO_ROOT%:/repo" ^
    -e HOME=/cf-home ^
    -e XDG_CONFIG_HOME=/cf-home/.config ^
    -e CLOUDFLARE_API_TOKEN ^
    -e CLOUDFLARE_ACCOUNT_ID ^
    "%IMAGE_NAME%" node /app/scripts/deploy-wizard.mjs
if not !errorlevel!==0 (
    echo.
    echo [LOI] Qua trinh cau hinh hoac deploy chua hoan tat. Xem thong bao loi ben tren.
    goto :fail
)

echo.
echo [THANH CONG] Da hoan tat!
if "%NO_PAUSE%"=="0" pause
exit /b 0

:fail
echo.
if "%NO_PAUSE%"=="0" pause
exit /b 1
