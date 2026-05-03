# Flyway 数据库迁移方案

> 设计日期：2026-05-03 | 版本：v1.0

---

## 1. 选型决策

直接使用 Spring Boot 内置的 Flyway 自动配置，不引入其他迁移工具。

**理由**：
- Spring Boot 3.x 原生支持 Flyway，零配置即可集成
- 与 MyBatis-Plus 兼容，迁移脚本在应用启动前自动执行
- 开发团队熟悉 SQL，学习成本低
- 无需额外维护迁移工具

## 2. 集成配置

### 2.1 依赖

```xml
<!-- pom.xml 已包含，spring-boot-starter-parent 已管理 Flyway -->
<dependency>
    <groupId>org.flywaydb</groupId>
    <artifactId>flyway-core</artifactId>
</dependency>
<dependency>
    <groupId>org.flywaydb</groupId>
    <artifactId>flyway-mysql</artifactId>
</dependency>
```

### 2.2 配置

```yaml
# application.yml
spring:
  flyway:
    enabled: true
    locations: classpath:db/migration
    baseline-on-migrate: true
    baseline-version: 0
    validate-on-migrate: true
    out-of-order: false
```

## 3. 命名规范

```
V{version}__{description}.sql

示例：
V1_0_0__init_meta_tables.sql
V1_0_1__add_tenant_quota.sql
V1_1_0__add_sub_entity.sql
```

| 规则 | 说明 |
|------|------|
| 版本号 | 主版本_次版本_修订号，对应 Phase_Sprint_修订 |
| 分隔符 | 版本号后接两个下划线 `__` |
| 描述 | 英文单词下划线分隔，简明扼要 |
| 文件名 | 全小写 |

## 4. 迁移脚本清单（Phase 0）

| 脚本 | 内容 | 对应 Sprint |
|------|------|-------------|
| V1_0_0__init_meta_tables.sql | lp_meta_type、lp_meta_entity、lp_meta_field、lp_meta_dependency、lp_meta_version | 0-1 |
| V1_0_1__init_security_tables.sql | lp_user、lp_role、lp_user_role（用户权限表） | 0-0 |
| V1_0_2__init_tenant_config.sql | lp_tenant_quota、lp_tenant_config | 0-1 |
| V1_1_0__add_operation_log.sql | lp_operation_log | 0-4 |
| V1_1_1__add_sub_entity.sql | lp_meta_sub_entity | 1-0 |

## 5. 开发流程

| 步骤 | 说明 |
|------|------|
| 1 | 每个 Sprint 开始前，评估是否需要新增迁移脚本 |
| 2 | 在 `resources/db/migration/` 目录下创建脚本文件 |
| 3 | 本地开发时 Flyway 自动执行迁移 |
| 4 | 提交代码时一并提交迁移脚本 |
| 5 | Code Review 检查脚本的幂等性和兼容性 |

## 6. 回滚策略

Flyway 不支持自动回滚。需要回滚时：

1. 编写补偿脚本（如 `V1_0_0__undo__init_meta_tables.sql`）
2. 手动执行补偿脚本
3. 使用 `flyway repair` 修复元数据表

**禁止**：删除已有迁移脚本或修改已执行过的脚本内容。
