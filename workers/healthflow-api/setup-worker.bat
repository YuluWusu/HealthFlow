@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul 2>&1

cd /d "%~dp0"
set "REPO_ROOT=%~dp0..\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"

echo ============================================================
echo   HealthFlow - Cloudflare Worker Setup ^& Deploy (cf CLI)
echo   Thu muc Worker: %CD%
echo ============================================================
echo.

where node >nul 2>&1
if errorlevel 1 goto :NO_NODE

for /f "delims=" %%V in ('node -p "process.versions.node" 2^>nul') do set "NODE_VER=%%V"
powershell -NoProfile -ExecutionPolicy Bypass -Command "if ([version]'%NODE_VER%' -lt [version]'22.6.0') { exit 1 }"
if errorlevel 1 (
  echo [LOI] Node.js hien tai la v%NODE_VER%. Can Node.js ^>= 22.6.0.
  echo       Hay cai ban LTS moi: winget install OpenJS.NodeJS.LTS
  echo       Sau do mo lai cua so CMD/PowerShell va chay lai file nay.
  goto :FAIL
)
echo [OK] Node.js v%NODE_VER%

where npm >nul 2>&1
if errorlevel 1 (
  echo [LOI] Khong tim thay npm trong PATH. Hay cai lai Node.js LTS.
  goto :FAIL
)

where cf >nul 2>&1
if errorlevel 1 (
  echo [CANH BAO] Chua cai Cloudflare CLI ^(cf^).
  set /p "INSTALL_CF=Ban co muon cai ngay bang 'npm install -g cf@latest'? [Y/N]: "
  if /I "!INSTALL_CF!"=="Y" (
    call npm install --global cf@latest
    if errorlevel 1 (
      echo [LOI] Cai dat cf that bai. Thu chay CMD/PowerShell voi quyen phu hop hoac dung Podman.
      goto :FAIL
    )
  ) else (
    echo Hay cai thu cong: npm install --global cf@latest
    goto :FAIL
  )
)
echo [OK] Da san sang Cloudflare CLI ^(cf^).
echo.

echo [1/5] Cai dat npm dependencies ^& sinh types...
call npm install
if errorlevel 1 (
  echo [LOI] npm install that bai. Kiem tra ket noi mang hoac package.json.
  goto :FAIL
)
call cf workers types >nul 2>&1
echo [OK] Dependencies san sang.
echo.

echo [2/5] Chay kiem tra TypeScript ^& Unit Tests ^(npm run check^)...
call npm run check
if errorlevel 1 (
  echo [LOI] Kiem tra typecheck/test that bai. Sua loi code truoc khi deploy.
  goto :FAIL
)
echo [OK] Typecheck ^& tat ca Worker unit tests deu PASS.
echo.

echo [3/5] Kiem tra FIREBASE_PROJECT_ID trong cloudflare.config.ts...
:CHECK_FIREBASE_ID
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$c = Get-Content 'cloudflare.config.ts' -Raw; if ($c -match 'FIREBASE_PROJECT_ID:\s*bindings\.text\(\"([^\"]*)\"\)') { if ([string]::IsNullOrWhiteSpace($Matches[1])) { exit 2 } else { Write-Host ('[OK] FIREBASE_PROJECT_ID = ' + $Matches[1]); exit 0 } } else { exit 3 }"
if errorlevel 3 (
  echo [LOI] Khong doc duoc FIREBASE_PROJECT_ID trong cloudflare.config.ts.
  echo       Kiem tra lai dong: FIREBASE_PROJECT_ID: bindings.text^("..."^)
  goto :FAIL
)
if errorlevel 2 (
  echo [THIEU CAU HINH] FIREBASE_PROJECT_ID dang de trong trong cloudflare.config.ts.
  echo                 Lay tai: Firebase Console -^> Project settings -^> General -^> Project ID.
  set "FB_PID="
  set /p "FB_PID=Nhap FIREBASE_PROJECT_ID cua ban: "
  powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$pidVal = $env:FB_PID; if ([string]::IsNullOrWhiteSpace($pidVal) -or $pidVal -notmatch '^[a-z0-9-]+$') { Write-Host '[LOI] Project ID chi gom chu thuong, so va dau gach ngang.'; exit 1 }; $c = Get-Content 'cloudflare.config.ts' -Raw; $n = [regex]::Replace($c, 'FIREBASE_PROJECT_ID:\s*bindings\.text\(\"[^\"]*\"\)', ('FIREBASE_PROJECT_ID: bindings.text(\"' + $pidVal.Trim() + '\")')); Set-Content 'cloudflare.config.ts' $n -NoNewline -Encoding UTF8"
  if errorlevel 1 goto :CHECK_FIREBASE_ID
  goto :CHECK_FIREBASE_ID
)
echo.

echo [4/5] Chon che do chay:
echo   [1] Deploy len Cloudflare ^(chay 24/24 tren cloud^)
echo   [2] Chay thu cuc bo ^(cf dev - cong 8787^)
echo   [3] Chi kiem tra dry-run ^(cf deploy --dry-run^)
set /p "MODE=Nhap lua chon (1/2/3): "

if "%MODE%"=="2" goto :LOCAL_DEV
if "%MODE%"=="3" goto :DRY_RUN_ONLY
if "%MODE%"=="1" goto :DEPLOY_CLOUD
echo [LOI] Lua chon khong hop le. Hay chon 1, 2 hoac 3.
goto :FAIL

:LOCAL_DEV
if not exist ".dev.vars" (
  copy ".dev.vars.example" ".dev.vars" >nul
  echo [THONG BAO] Da tao file .dev.vars tu .dev.vars.example.
)
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$v = Get-Content '.dev.vars' -Raw; if ($v -match 'replace-with-your-') { Write-Host '[CHUA DIEN KEY] Hay mo file workers\healthflow-api\.dev.vars va dien GEMINI_API_KEY, USDA_API_KEY, FIREBASE_PROJECT_ID that truoc khi chay cf dev.'; exit 1 }"
if errorlevel 1 goto :FAIL
echo Dang khoi chay cf dev tai http://127.0.0.1:8787 ...
call cf dev
goto :DONE

:DRY_RUN_ONLY
call cf deploy --dry-run
if errorlevel 1 (
  echo [GOI Y] Neu bao chua dang nhap Cloudflare, hay chay: cf auth login
  goto :FAIL
)
goto :DONE

:DEPLOY_CLOUD
echo.
echo [5/5] Kiem tra dang nhap ^& Dry-run deploy...
call cf deploy --dry-run
if errorlevel 1 (
  echo [CAN DANG NHAP] Chua xac thuc Cloudflare hoac cau hinh sai.
  set /p "DO_LOGIN=Mo trinh duyet dang nhap Cloudflare CLI ngay ^(cf auth login^)? [Y/N]: "
  if /I not "!DO_LOGIN!"=="Y" goto :FAIL
  call cf auth login
  if errorlevel 1 goto :FAIL
  call cf deploy --dry-run
  if errorlevel 1 (
    echo [LOI] cf deploy --dry-run van that bai. Kiem tra thong bao loi o tren.
    goto :FAIL
  )
)

echo.
echo Dang deploy Worker len Cloudflare...
call cf deploy
if errorlevel 1 (
  echo [LOI] cf deploy that bai.
  goto :FAIL
)

echo.
echo --- Nap Secrets len Cloudflare ^(khong luu vao Git^) ---
echo Luu y: Neu phien ban cf beta ghi de secret cu khi cap nhat le,
echo hay kiem tra lai ca 2 key trong Cloudflare Dashboard -^> Variables and Secrets.
set /p "SET_SECRETS=Ban co muon nhap GEMINI_API_KEY va USDA_API_KEY ngay bay gio? [Y/N]: "
if /I "!SET_SECRETS!"=="Y" (
  call cf workers secrets update GEMINI_API_KEY --worker healthflow-api
  if errorlevel 1 echo [CANH BAO] Cap nhat GEMINI_API_KEY that bai.
  call cf workers secrets update USDA_API_KEY --worker healthflow-api
  if errorlevel 1 echo [CANH BAO] Cap nhat USDA_API_KEY that bai.
)

echo.
set "WORKER_URL="
set /p "WORKER_URL=Dan URL Worker vua deploy (vd https://healthflow-api.xxx.workers.dev, de trong de bo qua): "
if "%WORKER_URL%"=="" goto :DONE

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$u = $env:WORKER_URL.Trim().TrimEnd('/'); " ^
  "if ($u -notmatch '^https://[a-zA-Z0-9.-]+$') { Write-Host '[LOI] URL phai bat dau bang https://'; exit 1 }; " ^
  "Write-Host 'Dang test /health...'; $r1 = Invoke-WebRequest -UseBasicParsing ($u + '/health'); Write-Host ('  /health -> HTTP ' + $r1.StatusCode); " ^
  "Write-Host 'Dang test /api/v1/usda/foods/search...'; $r2 = Invoke-WebRequest -UseBasicParsing ($u + '/api/v1/usda/foods/search?query=rice&pageSize=3'); Write-Host ('  /usda -> HTTP ' + $r2.StatusCode); " ^
  "$envPath = Join-Path $env:REPO_ROOT '.env.local.json'; " ^
  "$obj = if (Test-Path $envPath) { Get-Content $envPath -Raw | ConvertFrom-Json } else { [pscustomobject]@{ HEALTHFLOW_API_BASE_URL = ''; GOOGLE_WEB_CLIENT_ID = '' } }; " ^
  "$obj.HEALTHFLOW_API_BASE_URL = $u; " ^
  "$obj | ConvertTo-Json | Set-Content $envPath -Encoding UTF8; " ^
  "Write-Host ('[OK] Da ghi HEALTHFLOW_API_BASE_URL vao ' + $envPath)"
if errorlevel 1 goto :FAIL
echo.
echo De chay app Flutter voi Worker nay:
echo   flutter run --dart-define-from-file=.env.local.json
goto :DONE

:NO_NODE
echo [THIEU NODE.JS] May ban chua cai Node.js ^>= 22.6.0.
where podman >nul 2>&1
if not errorlevel 1 (
  echo [GOI Y] May ban co san Podman. Ban co the:
  echo   1^) Cai Node.js nhanh: winget install OpenJS.NodeJS.LTS
  echo      Sau do mo lai CMD/PowerShell va chay lai setup-worker.bat
  echo   2^) Hoac chay bang Podman container:
  echo      podman machine start
  echo      podman build -t localhost/healthflow-api:latest .
  echo      podman run --rm localhost/healthflow-api:latest
) else (
  echo Hay cai Node.js LTS tai https://nodejs.org hoac chay:
  echo   winget install OpenJS.NodeJS.LTS
)
goto :FAIL

:DONE
echo.
echo Hoan tat!
pause
exit /b 0

:FAIL
echo.
echo Vui long thuc hien theo huong dan o tren roi chay lai setup-worker.bat.
pause
exit /b 1
