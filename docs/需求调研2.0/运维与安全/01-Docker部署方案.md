# Docker 部署方案

> 设计日期：2026-05-03 | 版本：v1.0

---

## 1. 部署架构

```
                        ┌──────────────┐
                        │   Nginx      │
                        │  (反向代理)   │
                        │  SSL 终止    │
                        └──────┬───────┘
                               │
              ┌────────────────┼────────────────┐
              │                │                │
              ▼                ▼                ▼
      ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
      │  LingPei API  │ │  LingPei API  │ │  MySQL 8.0   │
      │  (实例 1)     │ │  (实例 2)     │ │  (主)        │
      │  :8080        │ │  :8080        │ └──────────────┘
      └──────────────┘ └──────────────┘         │
              │                │                ▼
              └────────────────┘        ┌──────────────┐
                                        │  Redis 7     │
                                        └──────────────┘
```

## 2. Docker Compose 编排

```yaml
# docker-compose.yml
version: "3.8"

services:
  mysql:
    image: mysql:8.0
    environment:
      MYSQL_ROOT_PASSWORD: ${DB_PASSWORD:-root}
      MYSQL_DATABASE: lingpei
      MYSQL_CHARACTER_SET_SERVER: utf8mb4
      MYSQL_COLLATION_SERVER: utf8mb4_unicode_ci
    volumes:
      - mysql_data:/var/lib/mysql
    ports:
      - "3306:3306"
    healthcheck:
      test: ["CMD", "mysqladmin", "ping", "-h", "localhost"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7-alpine
    volumes:
      - redis_data:/data
    ports:
      - "6379:6379"
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  api:
    build:
      context: ./api
      dockerfile: Dockerfile
    environment:
      SPRING_DATASOURCE_URL: jdbc:mysql://mysql:3306/lingpei?useUnicode=true&characterEncoding=utf-8&serverTimezone=Asia/Shanghai
      SPRING_DATASOURCE_USERNAME: root
      SPRING_DATASOURCE_PASSWORD: ${DB_PASSWORD:-root}
      SPRING_DATA_REDIS_HOST: redis
      LINGPEI_CREDENTIAL_MASTER_KEY: ${CREDENTIAL_KEY}
    depends_on:
      mysql:
        condition: service_healthy
      redis:
        condition: service_healthy
    ports:
      - "8080:8080"
    volumes:
      - uploads:/app/uploads

  web:
    build:
      context: ./web
      dockerfile: Dockerfile
    ports:
      - "3000:80"
    depends_on:
      - api

  nginx:
    image: nginx:1.25-alpine
    volumes:
      - ./nginx.conf:/etc/nginx/conf.d/default.conf
    ports:
      - "80:80"
      - "443:443"
    depends_on:
      - web
      - api

volumes:
  mysql_data:
  redis_data:
  uploads:
```

## 3. Dockerfile

### 后端 Dockerfile

```dockerfile
# api/Dockerfile
FROM eclipse-temurin:17-jre-alpine

WORKDIR /app

COPY target/lingpei-api-*.jar app.jar

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "app.jar"]
```

### 前端 Dockerfile

```dockerfile
# web/Dockerfile
FROM node:20-alpine AS build

WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM nginx:1.25-alpine
COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx-default.conf /etc/nginx/conf.d/default.conf

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
```

## 4. Nginx 配置

```nginx
# nginx.conf
server {
    listen 80;
    server_name _;

    # 前端静态资源
    location / {
        proxy_pass http://web:80;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    # API 后端
    location /api/ {
        proxy_pass http://api:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

        # SSE 支持（不缓冲）
        proxy_buffering off;
        proxy_cache off;
        proxy_read_timeout 300s;
    }
}
```

## 5. 环境配置

| 文件 | 用途 |
|------|------|
| `.env` | 环境变量（DB 密码、Key 等，不进版本库） |
| `.env.example` | 环境变量模板（进版本库） |
| `docker-compose.yml` | 标准编排 |
| `docker-compose.override.yml` | 开发环境覆盖（挂载源码热重载） |

### .env.example

```bash
# 数据库密码
DB_PASSWORD=root

# 凭据加密主密钥（AES-256-GCM）
CREDENTIAL_KEY=your-32-byte-key-here

# AI 模型配置（可选，客户自配）
AI_API_KEY=
AI_MODEL=deepseek
```

## 6. 部署流程

### 首次部署

```bash
# 1. 克隆项目
git clone <repo-url> lingpei
cd lingpei

# 2. 配置环境变量
cp .env.example .env
vi .env   # 修改密码和密钥

# 3. 后端构建（需 Maven + JDK 17）
cd api
mvn clean package -DskipTests
cd ..

# 4. 启动
docker-compose up -d

# 5. 查看启动日志
docker-compose logs -f
```

### 升级部署

```bash
# 1. 拉取新版本
git pull

# 2. 重新构建后端
cd api && mvn clean package -DskipTests && cd ..

# 3. 重新构建并启动（仅变更的服务）
docker-compose up -d --build api web

# 4. 验证
curl http://localhost/api/v1/health
```

### 回滚

```bash
# 回滚到上一个版本
docker-compose down api web
git checkout <previous-tag>
cd api && mvn clean package -DskipTests && cd ..
docker-compose up -d --build api web
```

## 7. 数据持久化

| 数据 | 存储位置 | 备份策略 |
|------|---------|---------|
| MySQL 数据 | `mysql_data` volume | 每日 mysqldump |
| Redis 数据 | `redis_data` volume | RDB 快照 |
| 上传文件 | `uploads` volume | 定期归档 |

## 8. 系统要求

| 资源 | 最低配置 | 推荐配置 |
|------|---------|---------|
| CPU | 2 核 | 4 核 |
| 内存 | 4 GB | 8 GB |
| 磁盘 | 20 GB | 50 GB |
| Docker | 24+ | 24+ |
| Docker Compose | 2.20+ | 2.20+ |
| 操作系统 | Linux (Ubuntu 22.04 / CentOS 7+) | Linux |
