-- ============================================
-- LingPei 灵配 - 数据库表结构初始化
-- 数据库: lingpei
-- 字符集: utf8mb4
-- 版本: v1.0
-- ============================================
-- 执行时机：首次部署或数据库重建
-- 幂等性：支持重复执行（使用 DROP TABLE IF EXISTS）
-- 包含表：sys_user, sys_role, sys_user_role, sys_permission, sys_role_permission
-- ============================================

USE lingpei;

-- ============================================
-- 1. 系统用户表
-- ============================================
DROP TABLE IF EXISTS sys_user;
CREATE TABLE `sys_user` (
    `id`         VARCHAR(32)  NOT NULL COMMENT '主键ID',
    `username`   VARCHAR(50)  NOT NULL COMMENT '用户名',
    `password`   VARCHAR(200) NOT NULL COMMENT '密码(BCrypt)',
    `real_name`  VARCHAR(50)  DEFAULT NULL COMMENT '真实姓名',
    `email`      VARCHAR(100) DEFAULT NULL COMMENT '邮箱',
    `phone`      VARCHAR(20)  DEFAULT NULL COMMENT '手机号',
    `avatar`     VARCHAR(500) DEFAULT NULL COMMENT '头像URL',
    `status`     TINYINT      DEFAULT 1 COMMENT '状态 0=禁用 1=启用',
    `ext_json`   JSON         DEFAULT NULL COMMENT '扩展字段',
    `created_by` VARCHAR(32)  DEFAULT NULL COMMENT '创建人',
    `created_at` DATETIME     DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    `updated_by` VARCHAR(32)  DEFAULT NULL COMMENT '更新人',
    `updated_at` DATETIME     DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    `deleted`    TINYINT      DEFAULT 0 COMMENT '逻辑删除 0=未删 1=已删',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_username` (`username`),
    KEY `idx_deleted` (`deleted`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='系统用户';

-- ============================================
-- 2. 系统角色表
-- ============================================
DROP TABLE IF EXISTS sys_role;
CREATE TABLE `sys_role` (
    `id`          VARCHAR(32)  NOT NULL COMMENT '主键ID',
    `role_code`   VARCHAR(50)  NOT NULL COMMENT '角色编码',
    `role_name`   VARCHAR(50)  NOT NULL COMMENT '角色名称',
    `description` VARCHAR(255) DEFAULT NULL COMMENT '角色描述',
    `is_system`   TINYINT      DEFAULT 0 COMMENT '是否系统内置 0=否 1=是',
    `sort_order`  INT          DEFAULT 0 COMMENT '排序号',
    `status`      TINYINT      DEFAULT 1 COMMENT '状态 0=禁用 1=启用',
    `created_by`  VARCHAR(32)  DEFAULT NULL COMMENT '创建人',
    `created_at`  DATETIME     DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    `updated_by`  VARCHAR(32)  DEFAULT NULL COMMENT '更新人',
    `updated_at`  DATETIME     DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    `deleted`     TINYINT      DEFAULT 0 COMMENT '逻辑删除 0=未删 1=已删',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_role_code` (`role_code`),
    KEY `idx_deleted` (`deleted`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='系统角色';

-- ============================================
-- 3. 用户角色关联表
-- ============================================
DROP TABLE IF EXISTS sys_user_role;
CREATE TABLE `sys_user_role` (
    `id`      VARCHAR(32) NOT NULL COMMENT '主键ID',
    `user_id` VARCHAR(32) NOT NULL COMMENT '用户ID',
    `role_id` VARCHAR(32) NOT NULL COMMENT '角色ID',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_user_role` (`user_id`, `role_id`),
    KEY `idx_role_id` (`role_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='用户角色关联';

-- ============================================
-- 4. 权限表
-- ============================================
DROP TABLE IF EXISTS sys_permission;
CREATE TABLE `sys_permission` (
    `id`         VARCHAR(32)  NOT NULL COMMENT '主键ID',
    `perm_code`  VARCHAR(100) NOT NULL COMMENT '权限编码',
    `perm_name`  VARCHAR(50)  NOT NULL COMMENT '权限名称',
    `parent_id`  VARCHAR(32)  DEFAULT NULL COMMENT '父权限ID',
    `type`       VARCHAR(20)  DEFAULT 'button' COMMENT '类型 menu=菜单 button=按钮',
    `path`       VARCHAR(200) DEFAULT NULL COMMENT '路由路径',
    `icon`       VARCHAR(50)  DEFAULT NULL COMMENT '图标',
    `sort_order` INT          DEFAULT 0 COMMENT '排序号',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_perm_code` (`perm_code`),
    KEY `idx_parent_id` (`parent_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='系统权限';

-- ============================================
-- 5. 角色权限关联表
-- ============================================
DROP TABLE IF EXISTS sys_role_permission;
CREATE TABLE `sys_role_permission` (
    `id`            VARCHAR(32) NOT NULL COMMENT '主键ID',
    `role_id`       VARCHAR(32) NOT NULL COMMENT '角色ID',
    `permission_id` VARCHAR(32) NOT NULL COMMENT '权限ID',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_role_perm` (`role_id`, `permission_id`),
    KEY `idx_permission_id` (`permission_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='角色权限关联';

-- ============================================
-- 预置数据
-- ============================================

-- 2.1 系统管理员角色
INSERT INTO `sys_role` (`id`, `role_code`, `role_name`, `description`, `is_system`, `sort_order`, `status`)
VALUES ('00000000000000000000000000000001', 'ADMIN', '系统管理员', '系统内置超级管理员角色，拥有全部权限', 1, 1, 1);

-- 2.2 权限数据
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `path`, `icon`, `sort_order`)
VALUES ('00000000000000000000000000000010', 'sys:manage', '系统管理', NULL, 'menu', '/system', 'setting', 1);

INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `path`, `icon`, `sort_order`)
VALUES ('00000000000000000000000000000011', 'sys:user:manage', '用户管理', '00000000000000000000000000000010', 'menu', '/system/users', 'user', 1);

INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('00000000000000000000000000000012', 'sys:user:list', '查询用户', '00000000000000000000000000000011', 'button', 1);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('00000000000000000000000000000013', 'sys:user:create', '新增用户', '00000000000000000000000000000011', 'button', 2);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('00000000000000000000000000000014', 'sys:user:update', '修改用户', '00000000000000000000000000000011', 'button', 3);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('00000000000000000000000000000015', 'sys:user:delete', '删除用户', '00000000000000000000000000000011', 'button', 4);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('00000000000000000000000000000016', 'sys:user:reset-pwd', '重置密码', '00000000000000000000000000000011', 'button', 5);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('00000000000000000000000000000017', 'sys:user:status', '状态切换', '00000000000000000000000000000011', 'button', 6);

INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `path`, `icon`, `sort_order`)
VALUES ('00000000000000000000000000000018', 'sys:role:manage', '角色管理', '00000000000000000000000000000010', 'menu', '/system/roles', 'role', 2);

INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('00000000000000000000000000000019', 'sys:role:list', '查询角色', '00000000000000000000000000000018', 'button', 1);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('0000000000000000000000000000001a', 'sys:role:create', '新增角色', '00000000000000000000000000000018', 'button', 2);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('0000000000000000000000000000001b', 'sys:role:update', '修改角色', '00000000000000000000000000000018', 'button', 3);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('0000000000000000000000000000001c', 'sys:role:delete', '删除角色', '00000000000000000000000000000018', 'button', 4);
INSERT INTO `sys_permission` (`id`, `perm_code`, `perm_name`, `parent_id`, `type`, `sort_order`)
VALUES ('0000000000000000000000000000001d', 'sys:role:user-list', '角色用户列表', '00000000000000000000000000000018', 'button', 5);

-- 管理员角色关联所有权限
INSERT INTO `sys_role_permission` (`id`, `role_id`, `permission_id`)
SELECT REPLACE(UUID(), '-', ''), '00000000000000000000000000000001', `id`
FROM `sys_permission`;

-- ============================================
-- 验证结果
-- ============================================
SELECT 'Tables created and preset data initialized!' AS result;
SHOW TABLES;
