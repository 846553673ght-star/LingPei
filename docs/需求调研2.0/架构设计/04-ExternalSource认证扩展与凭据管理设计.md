# ExternalSource 认证扩展与凭据管理设计

> 设计日期：2026-05-03 | 设计者：系统架构师 | 版本：v1.0

---

## 1. 背景与问题定义

### 1.1 当前状态

在 G3.1 ExternalSource 元类型设计中，外部数据源认证被简化为一个占位结构，仅支持 token 和 header 两种方式，存在以下不足：

| 问题 | 影响 |
|------|------|
| 仅支持 token/header 两种认证模式 | 无法对接 OAuth2、Basic Auth、HMAC 签名等常见企业接口 |
| 凭据以明文 JSON 存储 | 数据库泄露将直接暴露第三方系统凭据 |
| 凭据硬编码到配置中 | 无法独立管理、轮换、审计凭据 |
| 无凭据生命周期管理 | 创建后无法过期、无法吊销、无变更追溯 |
| 无环境分级 | 开发/测试/生产环境必须使用不同凭据，当前只能改配置 |

### 1.2 设计目标

1. 认证模式可扩展 — 支持 6+ 种认证方式，新增认证模式不需改核心代码
2. 凭据安全存储 — 数据库加密存储
3. 凭据与配置分离 — ExternalSource 只声明"用什么凭据"，不存储凭据值
4. 凭据生命周期管理 — 创建、轮换、过期、吊销、审计全流程
5. 环境分级支持 — 同一配置在不同环境自动匹配不同凭据

---

## 2. 整体架构

### 2.1 分层模型

```
配置层 (ExternalSource)
  声明「用什么认证、用哪组凭据」，不存储凭据值本身
  auth: { type: "oauth2", credentialRef: "wechat_prod" }

凭据管理层 (Credential Manager)
  凭据的创建、存储、轮换、过期、吊销、审计
  支持环境分级、版本管理、引用计数

加密存储层 (Secret Store)
  数据库 AES-256-GCM 加密存储
  解密只在内存中临时使用，严禁序列化落盘

认证执行层 (Auth Executor)
  运行时根据配置获取凭据、完成认证握手、返回可用 Token/Header
  支持 Token 自动续期、过期重试、异常告警
```

### 2.2 核心决策

| 决策 | 选择 | 理由 |
|------|------|------|
| 凭据存储位置 | 独立表 | 凭据与配置分离、凭据可复用、独立权限管控 |
| 加密方案 | AES-256-GCM + 应用层密钥 | 不依赖外部服务即可满足基本安全需求 |
| 环境分级 | 凭据级别打标签（dev/staging/prod） | 切换环境只需改 1 个字段 |
| Token 缓存 | 应用内存缓存（Caffeine） | 避免每次同步都重复认证；支持 TTL 自动刷新 |
| 凭据引用 | 通过 credentialRef 逻辑名引用 | 解耦；更换凭据时不需要改 ExternalSource 配置 |

---

## 3. 认证类型体系

### 3.1 支持类型一览

| 类型 | code | 适用场景 | 复杂度 |
|------|------|----------|--------|
| 无认证 | `none` | 公开 API、内网直连 | 低 |
| API Key | `api_key` | 大多数 RESTful API（Header/Query） | 低 |
| Basic Auth | `basic` | 老旧系统、HTTP 基础认证 | 低 |
| 自获取 Token | `token` | 先调接口拿 Token，再调业务接口 | 中 |
| OAuth2 Client Credentials | `oauth2_cc` | 企业级 API（企微、钉钉、飞书） | 中 |
| OAuth2 Authorization Code | `oauth2_ac` | 需用户授权的场景 | 高 |
| Digest Auth | `digest` | 部分企业老旧系统（RFC 7616） | 中 |
| mTLS | `mtls` | 金融级、高安全场景 | 中 |
| 自定义 Header | `custom_header` | 特殊签名、自定义认证协议 | 中 |

### 3.2 各类型配置协议

#### none — 无认证

```json
{ "auth": { "type": "none" } }
```

#### api_key

```json
{
    "auth": {
        "type": "api_key",
        "credentialRef": "my_api_key_v1",
        "placement": "header",
        "keyName": "X-API-Key"
    }
}
```

#### basic

```json
{
    "auth": {
        "type": "basic",
        "credentialRef": "erp_basic_auth"
    }
}
```

运行时自动将 username:password 拼装为 Base64 写入 `Authorization: Basic xxx`。

#### token（自获取）

```json
{
    "auth": {
        "type": "token",
        "credentialRef": "wechat_connector",
        "tokenEndpoint": {
            "url": "https://qyapi.weixin.qq.com/cgi-bin/gettoken",
            "method": "GET",
            "tokenPath": "$.access_token",
            "expiresInPath": "$.expires_in"
        }
    }
}
```

Token 自动续期策略：首次获取后缓存到内存，TTL = expires_in - 60秒。并发场景使用 keyed locks 防止多个线程同时刷新。首次失败后最多重试 2 次（指数退避 1s/3s）。

#### oauth2_cc

```json
{
    "auth": {
        "type": "oauth2_cc",
        "credentialRef": "dingtalk_app",
        "tokenEndpoint": {
            "url": "https://oapi.dingtalk.com/gettoken",
            "method": "POST",
            "tokenPath": "$.access_token",
            "expiresInPath": "$.expires_in"
        },
        "scopes": ["all"]
    }
}
```

凭据需要包含：client_id、client_secret。遵循 OAuth2 Client Credentials 标准流程。

#### oauth2_ac（需人工授权）

```json
{
    "auth": {
        "type": "oauth2_ac",
        "credentialRef": "salesforce_connector",
        "authorizationEndpoint": {
            "url": "https://login.salesforce.com/services/oauth2/authorize",
            "redirectUri": "https://lingpei.example.com/api/v1/sync/oauth/callback",
            "responseType": "code"
        },
        "tokenEndpoint": {
            "url": "https://login.salesforce.com/services/oauth2/token",
            "method": "POST",
            "tokenPath": "$.access_token",
            "refreshTokenPath": "$.refresh_token",
            "expiresInPath": "$.expires_in"
        },
        "scopes": ["api", "refresh_token"]
    }
}
```

首次需要管理员在 UI 中点击"授权"，跳转到第三方授权页面。回调后获取 code → 交换 access_token + refresh_token。refresh_token 加密存储在凭据表，后续自动续期。

**新增 API**：

```
GET  /api/v1/sync/oauth/authorize?sourceCode=xxx    → 302 跳转第三方授权页
GET  /api/v1/sync/oauth/callback?code=xxx&state=xxx  → 回调处理，存储 tokens
GET  /api/v1/sync/oauth/status?sourceCode=xxx        → 返回当前授权状态
```

#### digest

```json
{
    "auth": {
        "type": "digest",
        "credentialRef": "old_erp_digest",
        "realm": "ERP System"
    }
}
```

后端按 RFC 7616 标准实现：先发起请求获取 401 → 解析 nonce/realm → 计算 response → 重试请求。缓存 nonce 避免每次重复 401 握手。

#### mtls

```json
{
    "auth": {
        "type": "mtls",
        "credentialRef": "bank_api_cert",
        "verifyServer": true
    }
}
```

凭据存储：客户端证书（P12/PEM）+ 私钥，加密存储在凭据表中。运行时动态构建 SSLContext。

#### custom_header

```json
{
    "auth": {
        "type": "custom_header",
        "credentialRef": "custom_sign_v1",
        "rules": [
            { "header": "X-Timestamp",   "source": "system:timestamp" },
            { "header": "X-Signature",   "source": "hmac_sha256", "fields": ["timestamp", "body"] },
            { "header": "X-App-Id",      "source": "credential:app_id" }
        ]
    }
}
```

支持以下 source 类型：

| source | 说明 | 示例 |
|--------|------|------|
| credential:{field} | 从凭据中取值 | credential:app_id |
| system:{field} | 系统运行时值 | system:timestamp |
| hmac_sha256 | HMAC-SHA256 签名 | 用 secret 对指定字段签名 |
| hmac_md5 | HMAC-MD5 签名 | 同上 |
| base64_encode | Base64 编码 | 对指定字段值编码 |
| literal:{value} | 固定值 | literal:application/json |

---

## 4. 凭据管理体系

### 4.1 凭据分类

| 类型 | code | 包含字段 | 示例 |
|------|------|----------|------|
| 用户名密码 | user_pass | username, password | 数据库账号 |
| API Key | api_key | apiKey | 第三方 API 密钥 |
| Token 对 | token_pair | accessToken, refreshToken, expiresAt | OAuth2 tokens |
| Client Credentials | client_creds | clientId, clientSecret | OAuth2 CC |
| 证书 | certificate | certData, privateKey, password, format | mTLS |
| 自定义 KV | custom_kv | fields (JSON Map) | 通用结构 |
| 环境变量引用 | env_ref | envVarName | 指向系统环境变量 |

### 4.2 凭据存储表

```sql
CREATE TABLE lp_credential (
    id                VARCHAR(32)  PRIMARY KEY,
    name              VARCHAR(200) NOT NULL,
    ref_code          VARCHAR(100) NOT NULL COMMENT '凭据引用标识',
    type              VARCHAR(32)  NOT NULL,
    encrypted_data    BLOB         NOT NULL COMMENT 'AES-256-GCM 加密',
    encryption_key_id VARCHAR(32)  NOT NULL DEFAULT 'master',
    env_tag           VARCHAR(32)  DEFAULT 'prod' COMMENT 'dev|staging|prod',
    status            VARCHAR(20)  NOT NULL DEFAULT 'active' COMMENT 'active|expired|revoked|rotated',
    version           INT          NOT NULL DEFAULT 1,
    expires_at        DATETIME     COMMENT '过期时间',
    ref_count         INT          NOT NULL DEFAULT 0 COMMENT '被引用次数',
    created_by        VARCHAR(32)  NOT NULL,
    created_at        DATETIME     NOT NULL,
    updated_at        DATETIME,
    revoked_at        DATETIME,
    revoked_reason    VARCHAR(500),
    UNIQUE KEY uk_ref_code_env (ref_code, env_tag),
    KEY idx_status (status), KEY idx_expires (expires_at)
);
```

### 4.3 加密存储方案

**AES-256-GCM 加密流程**：

```
应用启动时从环境变量读取 masterKey
加密：masterKey + 随机 IV(12B) → AES-256-GCM 加密凭据 JSON
输出：Base64( IV(12B) + ciphertext + GCM_Tag(16B) ) → 存入 encrypted_data
解密：Base64 解码 → 分离 IV/ciphertext/Tag → 解密 → 使用完立即清空内存
```

**密钥管理**：

| 级别 | 方案 | 说明 |
|------|------|------|
| 默认 | application.yml 配置 masterKey | 私有化部署，满足基本安全 |
| 推荐 | 环境变量 `LINGPEI_CREDENTIAL_MASTER_KEY` | 密钥不出现在配置文件中 |
| 企业级 | 对接 Vault / AWS KMS / 阿里云 KMS | 外部 KMS 管理密钥 |

**内存安全**：使用 char[] 而非 String 存储凭据明文，使用后立即 Arrays.fill() 清除。

### 4.4 凭据生命周期

```
状态流转：
  不存在 → active → expired（自动过期）
                 → revoked（手动吊销）
                 → rotated（轮换，新版本 active）
```

| 操作 | 触发条件 | 行为 |
|------|----------|------|
| 创建 | 管理员新增 | 加密存储，version=1 |
| 轮换 | 管理员手动 | 创建新版本（version+1），旧版本标记 rotated |
| 过期 | expires_at 到达 | 状态变为 expired，同步引擎跳过并告警 |
| 吊销 | 安全事件 | 状态变为 revoked，立即停止引用它的同步 |

**到期前提醒**：30 天（站内通知）→ 7 天（+邮件）→ 1 天（高优先级告警）→ 当天（同步跳过）

### 4.5 引用计数与删除保护

凭据被 ExternalSource 引用时 ref_count > 0，禁止删除。删除时返回具体引用列表。

### 4.6 审计日志

```sql
CREATE TABLE lp_credential_access_log (
    id              BIGINT       PRIMARY KEY AUTO_INCREMENT,
    credential_id   VARCHAR(32)  NOT NULL,
    operation       VARCHAR(20)  NOT NULL COMMENT 'decrypt|rotate|revoke|create|update',
    source_code     VARCHAR(100) COMMENT '调用方',
    operated_by     VARCHAR(32),
    success         TINYINT(1)   NOT NULL DEFAULT 1,
    fail_reason     VARCHAR(500),
    operated_at     DATETIME     NOT NULL,
    KEY idx_credential (credential_id),
    KEY idx_operated_at (operated_at)
);
```

---

## 5. ExternalSource 配置协议更新

新的 ExternalSource 使用 auth 结构替换旧的 authType/authConfig：

```json
{
    "configType": "ExternalSource",
    "code": "wechat_user_sync",
    "body": {
        "targetEntity": "user",
        "auth": {
            "type": "oauth2_cc",
            "credentialRef": "wechat_prod",
            "tokenEndpoint": {
                "url": "https://qyapi.weixin.qq.com/cgi-bin/gettoken",
                "method": "GET",
                "tokenPath": "$.access_token",
                "expiresInPath": "$.expires_in"
            },
            "tokenPlacement": {
                "type": "query",
                "paramName": "access_token"
            }
        },
        "fieldMapping": [ ... ],
        "syncStrategy": { ... },
        "readOnly": true,
        "refOnly": true,
        "syncActions": {
            "onEachRecord": {
                "type": "syncAction",
                "steps": [
                    {
                        "type": "findOrCreateUser",
                        "matchField": "phone",
                        "userMapping": {
                            "phone": "{{record.phone}}",
                            "name": "{{record.name}}",
                            "source": "external:hr"
                        }
                    }
                ]
            }
        }
    }
}
```

### 同步后操作链（G3.7）

支持三个时机：

| 时机 | 触发 | 用途 |
|------|------|------|
| onEachRecord | 每处理一条记录后 | 创建用户、数据转换、记录映射关系 |
| onBatchComplete | 一批（一次同步）完成后 | 清理临时数据、汇总统计 |
| onSyncComplete | 整个同步任务完成后 | 发送通知、触发下游同步 |

内置的操作类型：

| operation | 用途 | 说明 |
|-----------|------|------|
| findOrCreateUser | 根据字段匹配用户，不存在则创建 | matchField 支持 phone/email/account |
| updateRefData | 更新关联数据 | 同步后更新关联表 |
| sendNotification | 发送通知 | 通知管理员同步结果 |
| logRecord | 记录同步日志 | 自定义日志 |

**findOrCreateUser 详细设计**：

```json
{
    "type": "findOrCreateUser",
    "matchField": "phone",
    "matchStrategy": "exact",
    "updateIfExists": true,
    "userMapping": {
        "phone": "{{record.phone}}",
        "name": "{{record.name}}",
        "email": "{{record.email}}",
        "source": "external:hr"
    },
    "defaultPassword": "welcome123",
    "forceResetPassword": true,
    "defaultRoles": ["staff"],
    "onConflict": "update"  // skip | update | error
}
```

---

## 6. Auth Executor 运行时设计

执行流程：

```
sync(sourceCode):
  1. 加载 ExternalSource 配置
  2. 定位 credentialRef，从 Credential Manager 获取凭据
  3. Auth Executor 获取有效 Token/Header
     ├── 缓存命中且有效 → 直接返回
     ├── 未命中 → 执行认证握手 → 缓存 Token
     └── 过期 → 自动刷新（OAuth2 使用 refresh_token）
  4. 使用认证信息调用数据拉取 API
  5. 如果 401 → 清除缓存 Token，重试步骤 3（最多 2 次）
  6. 仍 401 → 告警"凭据可能已失效"，跳过同步
  7. 数据转换 + 合并写入 + 执行 syncActions
  8. 记录同步日志
```

**认证器 SPI 架构**：新增认证类型只需注册新的 Authenticator bean，不需改核心代码。

---

## 7. 凭据管理 API

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | /api/v1/credentials | 创建凭据（密文传输，加密存储） |
| GET | /api/v1/credentials | 列表查询（脱敏，不返回凭据值） |
| GET | /api/v1/credentials/{id} | 查询单个凭据元数据 |
| PUT | /api/v1/credentials/{id}/rotate | 轮换凭据 |
| POST | /api/v1/credentials/{id}/revoke | 吊销凭据 |
| GET | /api/v1/credentials/{id}/history | 版本历史 |
| GET | /api/v1/credentials/ref/{refCode}?env=prod | 按 refCode 查询 |
| POST | /api/v1/sync/test-auth | 测试认证配置 |
| GET | /api/v1/credentials/health | 凭据健康检查 |

**安全约束**：创建/更新凭据必须 HTTPS；凭据值在 API 日志中自动脱敏；凭据值永不返回给前端。

---

## 8. 实施建议

### 实施顺序

```
第一批：凭据基础设施
  ├── 表结构 + 加密工具类 + Credential Manager
  └── 凭据 CRUD API

第二批：Auth Executor 核心
  ├── Authenticator SPI 框架
  ├── none / api_key / basic / token 四种基础认证器
  └── ExternalSource 协议更新

第三批：高级认证
  ├── OAuth2 CC + AC、Digest、mTLS、Custom Header
  └── 认证测试 API

第四批：凭据管理增强
  ├── 到期提醒、健康检查、引用计数保护
  └── 版本历史管理

第五批：前端管理界面
  ├── 凭据管理页面 + ExternalSource 认证配置区域
  └── 凭据健康看板
```

### 向后兼容

旧格式 `authConfig.credentials` 在第一批仍可读取。第二批自动检测旧格式并创建对应的 env_ref 凭据。三个版本后标记旧格式为 deprecated，最终移除。

---

*本设计与 G3.1~G3.6（ExternalSource 元类型及同步引擎）配合使用，是 ExternalSource 体系的安全基础层。*
