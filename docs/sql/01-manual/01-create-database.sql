-- ============================================
-- 创建数据库
-- ============================================
-- 执行时机：首次部署或数据库重置
-- 幂等性：支持重复执行
-- ============================================

CREATE DATABASE IF NOT EXISTS lingpei
    DEFAULT CHARACTER SET utf8mb4
    DEFAULT COLLATE utf8mb4_unicode_ci;

SELECT 'Database created successfully!' AS result;
