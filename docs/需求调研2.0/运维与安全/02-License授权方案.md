# License 授权方案

> 设计日期：2026-05-03 | 版本：v1.0

---

## 1. 授权模型

### 1.1 授权维度

| 维度 | 说明 | 示例 |
|------|------|------|
| 活跃功能数上限 | 可同时发布的最大功能数 | 基础版 10 个 |
| 活跃用户数上限 | 可同时活跃的最大用户数 | 基础版 50 人 |
| 有效期 | License 有效时间范围 | 2026-01-01 ~ 2026-12-31 |
| 授权模式 | 永久 / 按年 / 按月 | 按年订阅 |

### 1.2 客户分级

| 版本 | 功能数 | 用户数 | 有效期 | 定价模式 |
|------|--------|--------|--------|---------|
| 基础版 | 10 | 50 | 按年 | 年费 |
| 专业版 | 50 | 200 | 按年 | 年费 |
| 企业版 | 不限 | 不限 | 按年 | 年费 + 定制 |

### 1.3 授权流程

```
客户购买 → 我们签发 License 文件 → 客户上传到系统 → 系统验证 → 生效

License 到期前 30 天 → 系统告警 → 客户续费 → 新 License 覆盖
License 到期后 → 已有功能正常运行，不能新建/发布新功能
```

## 2. 技术方案

### 2.1 架构设计

```
签发端（我们内部）                    验证端（客户服务器）
┌─────────────────┐                ┌─────────────────────┐
│ License 生成工具  │                │ 启动时：             │
│ 1. 收集机器指纹   │   License     │ 1. 读取 License 文件 │
│ 2. 写入授权信息   │   文件        │ 2. 验证签名         │
│ 3. RSA 私钥签名   │ ──────────→  │ 3. 验证有效期       │
│ 4. 输出文件       │                │ 4. 验证机器指纹     │
└─────────────────┘                │ 5. 加载到内存       │
                                   │                     │
                                   │ 运行时：             │
                                   │ - 每个请求检查配额   │
                                   │ - 每天检查有效期     │
                                   └─────────────────────┘
```

### 2.2 License 文件格式

```json
{
    "licenseId": "LICS20260503001",
    "customer": "XX科技有限公司",
    "issuedAt": "2026-05-03T00:00:00Z",
    "expiresAt": "2027-05-03T00:00:00Z",
    "limits": {
        "maxActiveFunctions": 50,
        "maxActiveUsers": 200
    },
    "fingerprint": {
        "cpuSerial": "BFEBFBFF000906E9",
        "macAddress": "00-1A-2B-3C-4D-5E",
        "machineId": "550e8400-e29b-41d4-a716-446655440000"
    },
    "signature": "Base64(RSA-SHA256(licenseContent))"
}
```

### 2.3 加密与签名

| 算法 | 用途 | 密钥管理 |
|------|------|---------|
| RSA-2048 | License 签名 | 私钥：签发端保管；公钥：内置在应用代码中 |
| SHA-256 | 摘要 | 对 License 内容做摘要后签名 |

### 2.4 机器指纹采集

```java
public class MachineFingerprint {
    public static String collect() {
        // CPU 序列号
        String cpuSerial = getCpuSerial();
        // MAC 地址（取第一张非虚拟网卡）
        String mac = getMacAddress();
        // 机器 UUID（/etc/machine-id 或 C:\Windows\system\UUID）
        String machineId = getMachineId();
        // 组合后 SHA-256
        return sha256(cpuSerial + "|" + mac + "|" + machineId);
    }
}
```

### 2.5 验证流程

```java
public class LicenseValidator {
    public LicenseStatus validate(String licenseContent) {
        // 1. 解析 JSON
        License license = parse(licenseContent);
        // 2. 验证签名（内置公钥）
        if (!verifySignature(license)) return INVALID_SIGNATURE;
        // 3. 验证有效期
        if (isExpired(license)) return EXPIRED;
        // 4. 验证机器指纹
        String currentFingerprint = MachineFingerprint.collect();
        if (!currentFingerprint.equals(license.fingerprint)) return FINGERPRINT_MISMATCH;
        // 5. 加载配额到内存
        loadQuota(license.limits);
        return VALID;
    }
}
```

## 3. 数据库设计

```sql
-- License 信息表
CREATE TABLE lp_license (
    id              VARCHAR(32) PRIMARY KEY,
    license_id      VARCHAR(50) NOT NULL UNIQUE COMMENT 'License 编号',
    customer        VARCHAR(200) NOT NULL,
    issued_at       DATETIME NOT NULL,
    expires_at      DATETIME NOT NULL,
    max_functions   INT NOT NULL DEFAULT 10,
    max_users       INT NOT NULL DEFAULT 50,
    fingerprint     VARCHAR(500),
    raw_content     TEXT NOT NULL COMMENT 'License 文件原始内容',
    status          VARCHAR(20) NOT NULL DEFAULT 'active' COMMENT 'active|expired|revoked',
    created_at      DATETIME NOT NULL,
    updated_at      DATETIME,
    KEY idx_expires (expires_at)
);
```

## 4. API

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | /api/v1/license/upload | 上传 License 文件 |
| GET | /api/v1/license/status | 查看当前 License 状态 |
| GET | /api/v1/license/fingerprint | 获取本机机器指纹 |
| POST | /api/v1/license/validate | 手动触发 License 验证 |

## 5. 到期策略

| 时间点 | 行为 |
|--------|------|
| 到期前 30 天 | 登录时提示"License 将于 X 天后到期" |
| 到期前 7 天 | 每日提示 + 系统通知管理员 |
| 到期后 | 已有功能正常运行，不能新建/发布新功能，AI 对话提示 License 已到期 |
| 到期后 30 天 | 功能标记为只读，不可新增数据 |

## 6. 防破解措施

| 措施 | 说明 |
|------|------|
| 公钥硬编码 | RSA 公钥编译在代码中，不存储在配置文件 |
| 定期验证 | 每天凌晨校验一次 License 有效期 |
| 运行时校验 | 发布功能和新增用户时校验配额 |
| 代码混淆 | 核心 License 校验逻辑做混淆处理 |
| 完整性检查 | 应用启动时校验自身文件完整性 |
