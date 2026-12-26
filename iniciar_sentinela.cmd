@echo off
rem ===========================================================================
rem  Sentinela — Inicialização (sem digitar comandos)
rem  Abre o Docker (se preciso), sobe banco + API e abre a interface.
rem  Progresso e erros são gravados em logs\iniciar_sentinela.log.
rem  Pode ser executado diretamente ou, para não exibir janela, pelo
rem  iniciar_sentinela.vbs (atalho "Sentinela" na Área de Trabalho).
rem ===========================================================================
setlocal
set "RAIZ=%~dp0"
set "LOG=%RAIZ%logs\iniciar_sentinela.log"
if not exist "%RAIZ%logs" mkdir "%RAIZ%logs" 2>nul
> "%LOG%" echo %date% %time% — iniciando Sentinela

rem --- 1) Docker Desktop rodando? -------------------------------------------
docker info >nul 2>&1
if not errorlevel 1 goto docker_ok

set "DOCKER_EXE=%ProgramFiles%\Docker\Docker\Docker Desktop.exe"
if not exist "%DOCKER_EXE%" set "DOCKER_EXE=%LOCALAPPDATA%\Docker\Docker Desktop.exe"

if exist "%DOCKER_EXE%" (
    >> "%LOG%" echo Abrindo o Docker Desktop...
    start "" "%DOCKER_EXE%"
) else (
    >> "%LOG%" echo ERRO: Docker Desktop nao encontrado. Instale o Docker.
    exit /b 1
)

>> "%LOG%" echo Aguardando o Docker ficar pronto...
for /l %%i in (1,1,90) do (
    docker info >nul 2>&1
    if not errorlevel 1 goto docker_ok
    timeout /t 2 /nobreak >nul
)
>> "%LOG%" echo ERRO: o Docker nao ficou pronto a tempo.
exit /b 1

:docker_ok
>> "%LOG%" echo Docker: OK

rem --- 2) Sobe banco + API (idempotente) ------------------------------------
>> "%LOG%" echo Subindo banco e API...
cd /d "%RAIZ%projeto_api"
docker compose up -d >> "%LOG%" 2>&1
if errorlevel 1 (
    >> "%LOG%" echo ERRO: falha ao subir os containers.
    exit /b 1
)

rem --- 3) Aguarda a API responder 200 ---------------------------------------
>> "%LOG%" echo Aguardando a API responder...
for /l %%i in (1,1,90) do (
    curl.exe -f -s -o nul http://localhost:8080/telemetria/rotas 2>nul
    if not errorlevel 1 goto api_ok
    timeout /t 2 /nobreak >nul
)
>> "%LOG%" echo ERRO: a API nao respondeu a tempo. Veja: docker compose logs api
exit /b 1

:api_ok
>> "%LOG%" echo API: OK

rem --- 4) Abre a interface (sem janela de console) --------------------------
cd /d "%RAIZ%projeto_interface"

rem Descobre o pythonw.exe que DE FATO tem as dependências da interface.
rem "where python" pode listar vários Pythons (anaconda, stub da Store,
rem outra instalação). Testamos cada um e ficamos com o primeiro que
rem conseguir importar customtkinter/tkintermapview.
set "PYW="
for /f "delims=" %%P in ('where python 2^>nul') do (
    if not defined PYW (
        "%%~dpPpython.exe" -c "import customtkinter, tkintermapview" >nul 2>&1
        if not errorlevel 1 set "PYW=%%~dpPpythonw.exe"
    )
)

if defined PYW (
    start "" "%PYW%" main.py
    >> "%LOG%" echo Interface iniciada.
) else (
    >> "%LOG%" echo ERRO: nenhum Python com customtkinter/tkintermapview encontrado.
    >> "%LOG%" echo Instale as dependencias:  pip install customtkinter tkintermapview
    exit /b 1
)
exit /b 0
