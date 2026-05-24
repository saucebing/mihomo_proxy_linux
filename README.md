# Mihomo Docker 代理

基于 [mihomo](https://github.com/MetaCubeX/mihomo) 的 Docker 部署，配合 WgetCloud 等机场订阅使用。

## 项目结构

```
mihomo/
├── docker-compose.yaml       # mihomo + metacubexd 面板
├── subscribe.env             # 订阅链接（本地配置，勿提交）
├── subscribe.env.example     # 配置模板
├── .gitignore
├── config/
│   ├── config.yaml           # 本地固定配置（端口、API、规则）
│   └── providers/
│       └── subscribe.yaml    # curl 下载的节点（勿提交）
└── scripts/
    └── update.sh             # 一键更新节点
```

## 设计说明

| 文件 | 作用 |
|------|------|
| `config/config.yaml` | 固定配置：7890 代理、9090 API、secret、分流规则 |
| `config/providers/subscribe.yaml` | 机场节点，由脚本更新 |
| `subscribe.env` | 订阅链接和 UA，链接过期只改这里 |
| `scripts/update.sh` | 拉取订阅 → 写入节点文件 → 重启 mihomo |

`config/config.yaml` 与节点文件分离：本地端口、API 密钥、分流规则保持不变，仅通过脚本更新节点列表。

## 前置要求

- Docker & Docker Compose
- 机场订阅链接（WgetCloud 等，拉取时需使用 Clash 客户端 User-Agent）

> **说明**：部分服务器 IP 会被 Cloudflare 拦截，无法直接拉取订阅。请在能正常访问订阅的网络（如本地电脑）执行 `update.sh`，或将生成的 `config/providers/subscribe.yaml` 同步到服务器。

## 首次部署

```bash
cp subscribe.env.example subscribe.env
# 编辑 subscribe.env，填入机场面板复制的订阅链接
./scripts/update.sh
docker-compose up -d
```

## 日常使用

### 更新节点

订阅链接有时效，过期后从机场面板重新复制链接，更新 `subscribe.env` 再执行：

```bash
./scripts/update.sh
```

### 启动 / 停止服务

```bash
docker-compose up -d      # 启动
docker-compose down       # 停止
docker-compose restart    # 重启
```

### 查看日志

```bash
docker logs -f mihomo
```

### Web 管理面板

浏览器访问 `http://<服务器IP>:9097`（metacubexd），首次进入需填写 API 连接信息：

| 项 | 值 |
|----|-----|
| API Endpoint | `http://<服务器IP>:9090`（远程访问时填服务器公网/内网 IP，本机访问填 `http://127.0.0.1:9090`） |
| Secret | 见 `config/config.yaml` 中的 `secret` |

> **注意**：metacubexd 是纯前端页面，API 请求由**你的浏览器**直接发往 mihomo，不经过 metacubexd 容器。因此 **不要填** `host.docker.internal`，那个地址只在 Docker 容器内部有效，浏览器无法解析。

`config/config.yaml` 中已启用 CORS，允许跨端口访问：

```yaml
external-controller-cors:
  allow-origins:
    - "*"
  allow-private-network: true
```

修改配置后需重启 mihomo：`docker-compose restart mihomo`

**验证 API 是否可达**（在服务器上执行）：

```bash
curl -H "Authorization: Bearer Priority;314" http://127.0.0.1:9090/version
```

应返回 mihomo 版本信息。若此处失败，说明 mihomo 未运行或 API 未监听。

## subscribe.env 配置

```bash
# 从机场面板复制订阅链接（链接通常有时效，过期后重新复制即可）
SUB_URL=https://your-subdomain.wgetcloud.online/link/your-token

# WgetCloud 要求使用 Clash 客户端 UA 拉取
UA=clash-verge/2.5.1
```

也可手动拉取验证：

```bash
curl -o config/providers/subscribe.yaml \
  "$(grep SUB_URL subscribe.env | cut -d= -f2)" \
  -A clash-verge/2.5.1
```

## 默认端口

| 服务 | 端口 | 说明 |
|------|------|------|
| 混合代理 (HTTP/SOCKS) | 7890 | 客户端代理地址 |
| RESTful API | 9090 | mihomo 控制接口 |
| Web 面板 | 9097 | metacubexd 管理界面 |

## 常见问题

### 面板显示 "Failed to connect to the backend"

1. **API 地址填错** → 应填 `http://<服务器IP>:9090`，不是 `host.docker.internal`
2. **mihomo 未运行** → `docker ps` 确认容器状态，`docker logs mihomo` 查看报错
3. **CORS 跨域被拦截** → 确认 `config/config.yaml` 含 `external-controller-cors` 配置，重启 mihomo
4. **防火墙未放行 9090** → 云服务器安全组需开放 9090 端口（9097 和 9090 是两个不同端口）
5. **Secret 不匹配** → 与 `config/config.yaml` 中 `secret` 完全一致

浏览器按 F12 打开开发者工具 → Console，若看到 CORS 相关报错，即为跨域问题，按上面第 3 步处理。

### 403 Forbidden

- 订阅链接已过期 → 从机场面板重新复制，更新 `subscribe.env`
- 服务器 IP 被 Cloudflare 拦截 → 在本地执行 `update.sh` 后同步 `subscribe.yaml` 到服务器

### 节点加载失败

确认 `config/providers/subscribe.yaml` 内容为 YAML 格式（以 `proxies:` 等字段开头），而非 HTML 错误页。

### 链接时效

订阅链接通常只有几分钟有效，**仅用于下载节点**。下载保存到本地后，链接过期不影响已有节点的正常使用；需要更新节点列表时再重新拉取即可。

## 安全提醒

- `subscribe.env` 和 `subscribe.yaml` 含敏感信息，已加入 `.gitignore`，请勿提交到公开仓库
- 若订阅链接或 API secret 曾泄露，请在机场后台重置订阅链接，并修改 `config/config.yaml` 中的 `secret`
