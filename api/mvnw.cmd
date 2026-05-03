@REM Maven Wrapper for Windows
@REM 使用前请确保已安装 Java 17+

@if "%MAVEN_HOME%"=="" set MAVEN_HOME=%~dp0\..\.mvn\wrapper
@if exist "%JAVA_HOME%\bin\java.exe" goto init
echo ERROR: JAVA_HOME is not set. Please set JAVA_HOME to your JDK 17+ installation path.
exit /b 1

:init
"%JAVA_HOME%\bin\java.exe" -jar "%~dp0\..\.mvn\wrapper\maven-wrapper.jar" %*
