@echo off
rem ===========================================================================
rem  Sentinela — Inicialização com um clique
rem  Abre o Docker Desktop (se preciso), sobe banco + API e abre a interface.
rem  Nenhum comando precisa ser digitado manualmente.
rem ===========================================================================
setlocal
title Sentinela — Inicializacao
cd /d "%~dp0"

echo.
echo  ==========================================
echo    SENTINELA - iniciando servicos
echo  ==========================================
echo.

rem --- 1) Docker Desktop rodando? -------------------------------------------
docker info >nul 2>&1
if not errorlevel 1 goto docker_ok

set "DOCKER_EXE=%ProgramFiles%\Docker\Docker\Docker Desktop.exe"
if not exist "%DOCKER_EXE%" set "DOCKER_EXE=%LOCALAPPDATA%\Docker\Docker Desktop.exe"

if exist "%DOCKER_EXE%" (
    echo  Abrindo o Docker Desktop...
    start "" "%DOCKER_EXE%"
) else (
    echo  [ERRO] Docker Desktop nao encontrado. Instale o Docker e tente novamente.
    pause
    exit /b 1
)

echo  Aguardando o Docker ficar pronto...
for /l %%i in (1,1,90) do (
    docker info >nul 2>&1
    if not errorlevel 1 goto docker_ok
    timeout /t 2 /nobreak >nul
)
echo  [AVISO] O Docker nao ficou pronto a tempo. Verifique e rode de novo.
pause
exit /b 1

:docker_ok
echo  Docker: OK

rem --- 2) Sobe banco + API (idempotente) ------------------------------------
echo  Subindo banco e API...
cd /d "%~dp0projeto_api"
docker compose up -d
if errorlevel 1 (
    echo  [ERRO] Falha ao subir os containers.
    pause
    exit /b 1
)

rem --- 3) Aguarda a API responder 200 ---------------------------------------
echo  Aguardando a API responder...
for /l %%i in (1,1,90) do (
    curl.exe -f -s -o nul http://localhost:8080/telemetria/rotas 2>nul
    if not errorlevel 1 goto api_ok
    timeout /t 2 /nobreak >nul
)
echo  [AVISO] A API nao respondeu a tempo. Verifique os logs do Docker.
pause
exit /b 1

:api_ok
echo  API: OK

rem --- 4) Abre a interface (sem janela de console) --------------------------
cd /d "%~dp0projeto_interface"
echo  Abrindo a interface...
where pythonw >nul 2>&1
if errorlevel 1 (
    start "" python main.py
) else (
    start "" pythonw main.py
)

echo.
echo  Pronto! O Sentinela abriu em uma janela separada.
echo  (Esta janela pode ser fechada.)
timeout /t 3 /nobreak >nul
exit /b 0
