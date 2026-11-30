# Paseo Custom Docker Image

[![Build and push image](https://github.com/ibrother/paseo/actions/workflows/docker-publish.yml/badge.svg)](https://github.com/ibrother/paseo/actions/workflows/docker-publish.yml)
[![Check upstream release](https://github.com/ibrother/paseo/actions/workflows/check-upstream.yml/badge.svg)](https://github.com/ibrother/paseo/actions/workflows/check-upstream.yml)
[![GitHub tag](https://img.shields.io/github/v/tag/ibrother/paseo?sort=semver&label=version)](https://github.com/ibrother/paseo/tags)
[![Platforms](https://img.shields.io/badge/platforms-linux%2Famd64%20%7C%20linux%2Farm64-blue)](https://github.com/ibrother/paseo/pkgs/container/paseo)
[![License](https://img.shields.io/badge/license-Apache--2.0-green)](./LICENSE)

基于官方 [`ghcr.io/getpaseo/paseo`](https://paseo.sh/docs/docker) 定制的增强镜像：保持镜像层极简，首次启动时在后台异步将 `mise`、常用现代开发 CLI 与主流 AI Agent CLI 安装到 `/home/paseo` 持久化卷中，实现**秒级启动、跨升级持久化、运行时随时在线更新**。

**镜像地址**：`ghcr.io/ibrother/paseo:latest`（也提供与上游一致的版本号标签，如 `ghcr.io/ibrother/paseo:0.18.2`）

---

## 核心特性

- **自动同步上游版本**：GitHub Actions 每日巡检 `ghcr.io/getpaseo/paseo` 最新正式版，自动打 tag 并在原生 `amd64` / `arm64` runner 上构建多架构镜像（无需 QEMU）。
- **极简底座 + 异步冷启动引导**：仅将基础 `apt` 工具打进镜像；`mise` 与 Agent CLI 在首次启动时通过 `tini` 托管的双 fork 后台进程异步安装（零僵尸进程、不阻塞 Paseo Web UI 启动）。
- **全量持久化 + 在线自更新**：所有工具与 Agent CLI 均安装在非 root 用户 `paseo` 可写的 `/home/paseo` 目录内，既随卷持久化，又可直接通过 Paseo UI 的 **Update** 按钮或终端命令原地更新，无 `/usr/local` 权限报错。
- **幂等与防并发**：使用 `flock` 防止重启重叠执行，按组件维护独立的 `.done` 状态标记；单个工具网络失败不影响其余工具并在下次启动自动重试，已完成的组件绝不覆盖用户的手动增删改。
- **Shell 与 PATH 兼容**：预设 `NPM_CONFIG_PREFIX` 及用户级 `PATH`，同步写入 `/etc/profile.d/paseo-path.sh` 确保 `sh -lc` / `bash -l` 生效，且将 `mise/shims` 置于系统路径之后，避免 `ast-grep` 的 `sg` 覆盖 `/usr/bin/sg`。

---

## 预装与自动初始化软件

### 1. 镜像内置层（`apt`，不可变）

除上游镜像自带的 Paseo Daemon / CLI / Web UI、Node.js、git、`tini`、`gosu` 外，额外预装：

| 软件包 | 说明 |
| :--- | :--- |
| `ca-certificates` | HTTPS 根证书 |
| `curl` | HTTP 下载与健康检查 |
| `python3` | Python 运行环境 |
| `sqlite3` | SQLite CLI |
| `tree` | 目录树查看 |

### 2. `mise` 管理的开发 CLI（首次启动异步装入 `~/.local/share/mise`）

`mise` 本体安装至 `~/.local/bin/mise`，首次启动时在 `~/.config/mise/config.toml` 生成以下默认清单并自动安装（共 14 个，全部默认 `latest`）：

| 类别 | 工具 | 说明 |
| :--- | :--- | :--- |
| 搜索与代码分析 | `ripgrep` (`rg`)、`fd`、`ast-grep`、`github:boyter/scc` | 高速文本/文件搜索、AST 结构搜索重构、代码统计 |
| 文本与结构化数据 | `jq`、`yq`、`sd`、`duckdb` | JSON/YAML 处理、现代替换、本地 SQL 分析 |
| 开发与质量检查 | `gh`、`uv`、`ruff`、`shellcheck` | GitHub CLI、Python 包管理与 Lint、Shell 静态检查 |
| 安全与 Agent 增效 | `gitleaks`、`rtk` | 密钥泄露扫描、命令输出压缩节省 Token |

> 调用 `ast-grep` 时请直接使用 `ast-grep` 命令（不要使用 `sg`，系统默认保留 `/usr/bin/sg`）。

### 3. AI Agent CLI（首次启动异步装入用户目录，独立于 `mise`）

不经过 `mise` 安装，以确保各 CLI 自带更新命令和 Paseo UI 的一键更新均可原生生效：

| Agent CLI | 安装来源 | 安装路径 |
| :--- | :--- | :--- |
| **Antigravity (`agy`)** | 官方脚本 `antigravity.google/cli/install.sh` | `~/.local/bin/agy` |
| **Codex (`codex`)** | `npm install -g @openai/codex` | `~/.local/npm-global/bin/codex` |
| **Claude Code (`claude`)** | `npm install -g @anthropic-ai/claude-code` | `~/.local/npm-global/bin/claude` |
| **Pi (`pi`)** | `npm install -g --ignore-scripts @earendil-works/pi-coding-agent` | `~/.local/npm-global/bin/pi` |

---

## 快速开始

### Docker

```bash
docker run -d --name paseo \
  --restart unless-stopped \
  -p 6767:6767 \
  -e PASEO_PASSWORD="change-me" \
  -v paseo-home:/home/paseo \
  -v "$PWD/workspace:/workspace" \
  ghcr.io/ibrother/paseo:latest
```

启动后访问 `http://localhost:6767`。

### Docker Compose

创建 `compose.yaml`：

```yaml
services:
  paseo:
    image: ghcr.io/ibrother/paseo:latest
    container_name: paseo
    restart: unless-stopped
    ports:
      - "6767:6767"
    environment:
      PASEO_PASSWORD: "change-me"
      # 通过域名/反向代理访问时取消注释并填写允许的 Host：
      # PASEO_HOSTNAMES: "paseo.example.com,.lan"
      # 如不需要首次启动自动安装 mise 与 Agent CLI，可设为 false：
      # PASEO_BOOTSTRAP_HOME_TOOLS: "true"
    volumes:
      - paseo-home:/home/paseo
      - ./workspace:/workspace

volumes:
  paseo-home:
```

启动：

```bash
docker compose up -d
```

### Kubernetes

Paseo 是有状态单实例守护进程，推荐使用 `StatefulSet` + `PVC` 部署：

```yaml
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: paseo
spec:
  serviceName: paseo
  replicas: 1
  selector:
    matchLabels:
      app: paseo
  template:
    metadata:
      labels:
        app: paseo
    spec:
      containers:
        - name: paseo
          image: ghcr.io/ibrother/paseo:latest
          imagePullPolicy: Always
          ports:
            - name: http
              containerPort: 6767
          env:
            - name: PASEO_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: paseo-secret
                  key: password
            # 通过 Ingress / 反代域名访问时设置：
            - name: PASEO_HOSTNAMES
              value: "paseo.example.com"
          readinessProbe:
            httpGet:
              path: /api/health
              port: http
            initialDelaySeconds: 10
            periodSeconds: 10
          volumeMounts:
            - name: paseo-home
              mountPath: /home/paseo
            - name: workspace
              mountPath: /workspace
  volumeClaimTemplates:
    - metadata:
        name: paseo-home
      spec:
        accessModes: ["ReadWriteOnce"]
        resources:
          requests:
            storage: 20Gi
    - metadata:
        name: workspace
      spec:
        accessModes: ["ReadWriteOnce"]
        resources:
          requests:
            storage: 50Gi
---
apiVersion: v1
kind: Service
metadata:
  name: paseo
spec:
  selector:
    app: paseo
  ports:
    - name: http
      port: 6767
      targetPort: http
```

> 提前创建密码 Secret：`kubectl create secret generic paseo-secret --from-literal=password='change-me'`。如使用反代（Nginx / Caddy / Ingress），请确保转发 WebSocket `Upgrade` / `Connection` 请求头。

### 常用环境变量

| 变量 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `PASEO_PASSWORD` | 空 | 控制面访问密码（暴露到局域网或公网时务必设置） |
| `PASEO_HOSTNAMES` | 空 | 允许访问的域名列表（逗号分隔，如 `paseo.example.com,.lan`） |
| `PASEO_BOOTSTRAP_HOME_TOOLS` | `true` | 设为 `false` 可禁用启动时的后台工具自动安装 |
| `NPM_CONFIG_PREFIX` | `/home/paseo/.local/npm-global` | 全局 npm 包安装目录（已预置，确保 `paseo` 用户可写） |

### 首次启动检查与登录认证

1. **查看后台初始化进度**（首次空卷启动约耗时 1~2 分钟，后续重启秒级跳过）：

   ```bash
   docker exec -it --user paseo paseo tail -f /home/paseo/.local/state/bootstrap-home-tools.log
   ```

2. **在容器内登录各 Agent CLI**（登录凭据保存在 `/home/paseo` 卷内）：

   ```bash
   docker exec -it --user paseo paseo agy
   docker exec -it --user paseo paseo claude
   docker exec -it --user paseo paseo codex
   ```

3. 首次后台安装完成后，在 Paseo Web UI 打开 **Settings → Providers** 点击 **Refresh** 即可识别全部已安装的 Agent CLI。

---

## 持久化目录与日常变更 / 更新

### 目录结构（全部位于 `/home/paseo` 卷内）

| 路径 | 内容 |
| :--- | :--- |
| `/home/paseo/.paseo/` | Paseo 配置、会话记录、worktrees、daemon 日志 |
| `/home/paseo/.config/mise/config.toml` | `mise` 全局工具清单（可自由编辑，重启不会被覆盖） |
| `/home/paseo/.local/share/mise/` | `mise` 安装的工具版本与 shims |
| `/home/paseo/.local/bin/` | `mise`、`agy` 等用户级二进制 |
| `/home/paseo/.local/npm-global/` | `claude`、`codex`、`pi` 等全局 npm 包 |
| `/home/paseo/.local/state/paseo-bootstrap/` | 各组件初始化完成标记（`*.done`）与锁文件 |
| `/home/paseo/.local/state/bootstrap-home-tools.log` | 后台初始化日志 |

### 变更与更新 `mise` 管理的工具

在 Paseo 终端或 `docker exec -it --user paseo paseo bash` 中直接操作：

```bash
# 新增工具（自动写入 ~/.config/mise/config.toml 并持久化）
mise use -g bat@latest delta@latest

# 卸载不需要的工具
mise unuse -g duckdb

# 升级全部 mise 管理的工具
mise upgrade

# 升级 mise 本体
mise self-update
```

也可以直接编辑 `/home/paseo/.config/mise/config.toml`，保存后执行 `mise install && mise reshim` 即可。

### 变更与更新 Agent CLI

- **Paseo UI 更新**：在 **Settings → Providers** 中直接对 `Claude`、`Codex`、`Pi` 点击 **Update**（因已安装在用户可写的 `~/.local/npm-global`，会直接原地升级）。
- **终端更新**：

  ```bash
  agy update                  # Antigravity（运行时也会自动后台更新）
  claude update               # 或 npm install -g @anthropic-ai/claude-code@latest
  codex update                # 或 npm install -g @openai/codex@latest
  pi update --self            # 或 npm install -g --ignore-scripts @earendil-works/pi-coding-agent@latest
  ```

- **卸载某个默认 Agent CLI**：直接删除二进制或 `npm uninstall -g <pkg>` 即可。由于对应 `~/.local/state/paseo-bootstrap/<name>.done` 标记保留，容器重启不会重新装回。

### 重新触发单组件引导

如需重新运行某个组件的初始安装，删除对应标记文件后手动执行（或重启容器）：

```bash
rm -f ~/.local/state/paseo-bootstrap/mise.done   # 可选: mise / agy / codex / claude / pi
paseo-bootstrap-home-tools
```

### 升级 Paseo 镜像

直接拉取最新镜像并重建容器即可，`/home/paseo` 卷内的配置、插件、登录态、`mise` 工具和 Agent CLI 都会完整保留：

```bash
docker compose pull && docker compose up -d
# 或 Kubernetes:
kubectl rollout restart statefulset/paseo
```

---

## 许可证

本项目基于 [Apache-2.0](./LICENSE) 协议开源。
