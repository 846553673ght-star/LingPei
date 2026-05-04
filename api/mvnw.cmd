@REM Maven Wrapper for Windows
@REM Ensure Java 17+ is installed

@setlocal EnableDelayedExpansion

@REM Check if JAVA_HOME is set
if not "%JAVA_HOME%"=="" goto check_java

@REM Try to find java.exe from PATH
where java >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: java.exe not found in PATH. Please install JDK 17+ and add it to PATH.
    exit /b 1
)

@REM Use java directly from PATH
set JAVA_CMD=java
goto run_maven

:check_java
if exist "%JAVA_HOME%\bin\java.exe" (
    set JAVA_CMD=%JAVA_HOME%\bin\java.exe
    goto run_maven
)

echo ERROR: JAVA_HOME is set but java.exe not found at %JAVA_HOME%\bin\java.exe
exit /b 1

:run_maven
set JAVA_OPTS=-Dfile.encoding=UTF-8 -Dconsole.encoding=UTF-8 -Dsun.jnu.encoding=UTF-8
%JAVA_CMD% %JAVA_OPTS% -jar "%~dp0\.mvn\wrapper\maven-wrapper.jar" %*
