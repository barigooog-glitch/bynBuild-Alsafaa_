@echo off
setlocal
set "GRADLE_VERSION=9.3.1"
set "BASE=%USERPROFILE%\.gradle\alsafa-gradle"
set "GRADLE_HOME=%BASE%\gradle-%GRADLE_VERSION%"
set "GRADLE_BIN=%GRADLE_HOME%\bin\gradle.bat"
set "ZIP=%BASE%\gradle-%GRADLE_VERSION%-bin.zip"
if not exist "%GRADLE_BIN%" (
  if not exist "%BASE%" mkdir "%BASE%"
  echo Downloading Gradle %GRADLE_VERSION%...
  powershell -NoProfile -ExecutionPolicy Bypass -Command "$ProgressPreference='SilentlyContinue'; Invoke-WebRequest 'https://services.gradle.org/distributions/gradle-%GRADLE_VERSION%-bin.zip' -OutFile '%ZIP%'; Expand-Archive -Force '%ZIP%' '%BASE%'"
  if errorlevel 1 exit /b 1
)
if not exist "%GRADLE_BIN%" (
  echo Gradle %GRADLE_VERSION% could not be installed correctly. 1>&2
  exit /b 1
)
call "%GRADLE_BIN%" -p "%~dp0" %*
exit /b %ERRORLEVEL%
