@echo off
chcp 65001 >nul
echo ============================================
echo LingPei 灵配 - 数据库重置脚本
echo ============================================
echo.

set DB_USER=root
set DB_PASS=Root@1234567
set DB_NAME=lingpei

echo [1/3] Dropping old database...
mysql -u %DB_USER% -p%DB_PASS% -e "DROP DATABASE IF EXISTS %DB_NAME%;"
if errorlevel 1 (
    echo ERROR: Failed to drop database!
    pause
    exit /b 1
)
echo SUCCESS: Database dropped

echo.
echo [2/3] Creating database and tables...
mysql -u %DB_USER% -p%DB_PASS% < 01-create-database.sql
if errorlevel 1 (
    echo ERROR: Failed to create database!
    pause
    exit /b 1
)

mysql -u %DB_USER% -p%DB_PASS% %DB_NAME% < 02-create-tables.sql
if errorlevel 1 (
    echo ERROR: Failed to create tables!
    pause
    exit /b 1
)
echo SUCCESS: Tables created

echo.
echo [3/3] Verifying database...
mysql -u %DB_USER% -p%DB_PASS% %DB_NAME% -e "SELECT 'Tables' as item, COUNT(*) as count FROM information_schema.tables WHERE table_schema = '%DB_NAME%';"
echo SUCCESS: Verification complete

echo.
echo ============================================
echo SUCCESS: Database reset completed!
echo ============================================
echo.
echo Next step: Start application to auto-initialize admin user
echo   Run: ..\..\api\mvnw.cmd spring-boot:run
echo.
echo Default login credentials:
echo   - admin / 1 （由 DataInitializer 自动创建）
echo.

pause
