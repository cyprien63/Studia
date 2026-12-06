@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul 2>&1
rem =============================================================================
rem Studia — compilation de l'ISO depuis Windows via Docker
rem =============================================================================
rem Ce script monte le dépôt dans un conteneur Linux Debian trixie, construit
rem l'image de build si nécessaire, puis exécute ./compile.sh avec les mêmes
rem options que le script Bash. Les ISO et journaux restent dans dist/ et logs/.
rem
rem Exemples :
rem   compil.bat
rem   compil.bat --clean
rem   compil.bat --purge --verbose
rem   compil.bat --print-config
rem =============================================================================

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
set "DOCKER_DIR=%SCRIPT_DIR%\scripts\docker"
set "IMAGE_NAME=studia-builder:trixie"
set "BUILD_VOLUME=studia-build-trixie"
set "DOCKER_PLATFORM=linux/amd64"

if not exist "%SCRIPT_DIR%\compile.sh" goto :depot_invalide

where docker >nul 2>&1
if errorlevel 1 goto :docker_absent

docker info >nul 2>&1
if errorlevel 1 goto :daemon_arrete

set "DOCKER_OS="
for /f "usebackq delims=" %%I in (`docker info --format "{{.OSType}}" 2^>nul`) do set "DOCKER_OS=%%I"
if /i not "%DOCKER_OS%"=="linux" goto :mauvais_mode

echo.
echo ==^> Préparation de l'image Docker %IMAGE_NAME%...
echo     La première exécution télécharge l'image Debian et les paquets de build.
docker build --platform "%DOCKER_PLATFORM%" -f "%DOCKER_DIR%\Dockerfile" -t "%IMAGE_NAME%" "%DOCKER_DIR%"
if errorlevel 1 goto :build_image_echec

rem Transmet à compile.sh les variables STUDIA_* définies dans le terminal.
rem Les sorties par défaut dans /build/dist et /build/logs sont recopiées par
rem le point d'entrée vers /workspace/dist et /workspace/logs.
set "ENV_ARGS="
if defined STUDIA_NAME set "ENV_ARGS=%ENV_ARGS% -e STUDIA_NAME"
if defined STUDIA_VERSION set "ENV_ARGS=%ENV_ARGS% -e STUDIA_VERSION"
if defined STUDIA_IMAGE_NAME set "ENV_ARGS=%ENV_ARGS% -e STUDIA_IMAGE_NAME"
if defined STUDIA_SUITE set "ENV_ARGS=%ENV_ARGS% -e STUDIA_SUITE"
if defined STUDIA_ARCH set "ENV_ARGS=%ENV_ARGS% -e STUDIA_ARCH"
if defined STUDIA_MIRROR set "ENV_ARGS=%ENV_ARGS% -e STUDIA_MIRROR"
if defined STUDIA_SECURITY_MIRROR set "ENV_ARGS=%ENV_ARGS% -e STUDIA_SECURITY_MIRROR"
if defined STUDIA_ARCHIVE_AREAS set "ENV_ARGS=%ENV_ARGS% -e STUDIA_ARCHIVE_AREAS"
if defined STUDIA_BACKPORTS set "ENV_ARGS=%ENV_ARGS% -e STUDIA_BACKPORTS"
if defined STUDIA_BOOTLOADERS set "ENV_ARGS=%ENV_ARGS% -e STUDIA_BOOTLOADERS"
if defined STUDIA_SECURE_BOOT set "ENV_ARGS=%ENV_ARGS% -e STUDIA_SECURE_BOOT"
if defined STUDIA_APT_RECOMMENDS set "ENV_ARGS=%ENV_ARGS% -e STUDIA_APT_RECOMMENDS"
if defined STUDIA_FIRMWARE_CHROOT set "ENV_ARGS=%ENV_ARGS% -e STUDIA_FIRMWARE_CHROOT"
if defined STUDIA_FIRMWARE_BINARY set "ENV_ARGS=%ENV_ARGS% -e STUDIA_FIRMWARE_BINARY"
if defined STUDIA_IGNORE_SYSTEM_DEFAULTS set "ENV_ARGS=%ENV_ARGS% -e STUDIA_IGNORE_SYSTEM_DEFAULTS"
if defined STUDIA_SQUASHFS_COMPRESSION set "ENV_ARGS=%ENV_ARGS% -e STUDIA_SQUASHFS_COMPRESSION"
if defined STUDIA_SQUASHFS_LEVEL set "ENV_ARGS=%ENV_ARGS% -e STUDIA_SQUASHFS_LEVEL"
if defined STUDIA_BUILD_JOBS set "ENV_ARGS=%ENV_ARGS% -e STUDIA_BUILD_JOBS"
if defined STUDIA_BOOTAPPEND_LIVE set "ENV_ARGS=%ENV_ARGS% -e STUDIA_BOOTAPPEND_LIVE"
if defined STUDIA_BOOTAPPEND_FAILSAFE set "ENV_ARGS=%ENV_ARGS% -e STUDIA_BOOTAPPEND_FAILSAFE"
if defined STUDIA_ISO_VOLUME set "ENV_ARGS=%ENV_ARGS% -e STUDIA_ISO_VOLUME"
if defined STUDIA_ISO_APPLICATION set "ENV_ARGS=%ENV_ARGS% -e STUDIA_ISO_APPLICATION"
if defined STUDIA_ISO_PREPARER set "ENV_ARGS=%ENV_ARGS% -e STUDIA_ISO_PREPARER"
if defined STUDIA_ISO_PUBLISHER set "ENV_ARGS=%ENV_ARGS% -e STUDIA_ISO_PUBLISHER"
if defined STUDIA_CLEAN_MODE set "ENV_ARGS=%ENV_ARGS% -e STUDIA_CLEAN_MODE"
if defined STUDIA_SOURCE_DATE_EPOCH set "ENV_ARGS=%ENV_ARGS% -e STUDIA_SOURCE_DATE_EPOCH"

rem Proxy éventuel : Docker ne transmet pas automatiquement ces variables.
if defined http_proxy set "ENV_ARGS=%ENV_ARGS% -e http_proxy"
if defined https_proxy set "ENV_ARGS=%ENV_ARGS% -e https_proxy"
if defined no_proxy set "ENV_ARGS=%ENV_ARGS% -e no_proxy"
if defined HTTP_PROXY set "ENV_ARGS=%ENV_ARGS% -e HTTP_PROXY"
if defined HTTPS_PROXY set "ENV_ARGS=%ENV_ARGS% -e HTTPS_PROXY"
if defined NO_PROXY set "ENV_ARGS=%ENV_ARGS% -e NO_PROXY"

rem La copie de travail dans le conteneur n'embarque pas .git : on calcule
rem SOURCE_DATE_EPOCH depuis le dernier commit Git de l'hôte, quand c'est possible.
if defined SOURCE_DATE_EPOCH goto :source_date_ok
for /f "usebackq delims=" %%I in (`git -C "%SCRIPT_DIR%" log -1 --format=%%ct 2^>nul`) do set "SOURCE_DATE_EPOCH=%%I"
:source_date_ok
if defined SOURCE_DATE_EPOCH set "ENV_ARGS=%ENV_ARGS% -e SOURCE_DATE_EPOCH"

echo.
echo ==^> Démarrage du conteneur de build...
echo     Dépôt   : "%SCRIPT_DIR%"
echo     Sorties : dist\ et logs\
echo.
docker run --rm --init --privileged --platform "%DOCKER_PLATFORM%" ^
  -v "%SCRIPT_DIR%:/workspace" ^
  -v "%BUILD_VOLUME%:/build" ^
  -w /workspace ^
  -e HOME=/root ^
  %ENV_ARGS% ^
  "%IMAGE_NAME%" ./compile.sh %*
set "BUILD_RC=%ERRORLEVEL%"

if not "%BUILD_RC%"=="0" goto :build_echec

exit /b 0

:depot_invalide
echo.
echo [erreur] compile.sh est introuvable.
echo          Lancez compil.bat depuis la racine du dépôt Studia.
exit /b 1

:docker_absent
echo.
echo [erreur] Docker est introuvable dans le PATH.
echo          Installez Docker Desktop puis rouvrez ce terminal :
echo          https://www.docker.com/products/docker-desktop/
exit /b 1

:daemon_arrete
echo.
echo [erreur] Docker est installé mais le daemon ne répond pas.
echo          Démarrez Docker Desktop, attendez le statut Engine running,
echo          puis relancez compil.bat.
exit /b 1

:mauvais_mode
echo.
echo [erreur] Docker Desktop n'est pas en mode conteneurs Linux.
echo          Studia se compile dans une image Debian : basculez Docker Desktop
echo          sur Linux containers via l'icône Docker, puis relancez compil.bat.
exit /b 1

:build_image_echec
echo.
echo [erreur] La préparation de l'image Docker a échoué.
echo          Vérifiez la connexion réseau et l'espace disque, puis relancez.
exit /b 1

:build_echec
echo.
echo [erreur] La compilation a échoué. Code : %BUILD_RC%.
if "%BUILD_RC%"=="125" echo [erreur] Docker n'a pas pu démarrer le conteneur. Vérifiez le partage de fichiers Docker Desktop.
echo          Consultez les journaux dans logs\ et docs\depannage.md.
exit /b %BUILD_RC%
