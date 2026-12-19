# openclaw-headless

为 [OpenClaw](https://github.com/openclaw/openclaw) 构建**仅含 Playwright headless-shell Chromium**（无头壳，不含完整版 Chromium）的 Docker 网关镜像，仅 `linux/amd64`（x86-64），由 GitHub Actions **手动触发**编译并推送到 GHCR。

## 和官方镜像的区别

| 镜像 | 浏览器 | 说明 |
|---|---|---|
| `ghcr.io/openclaw/openclaw:latest` | 无浏览器 | 官方默认镜像 |
| `ghcr.io/openclaw/openclaw:latest-browser` | 完整版 + headless shell 都装 | 官方 browser 变体（构建参数 `OPENCLAW_INSTALL_BROWSER=1`），压缩体积约比默认大 460 MB |
| **本项目** | **仅 headless shell** | 构建参数 `OPENCLAW_INSTALL_BROWSER=headless-shell`，比官方 `-browser` 再省约 100 MB 以上 |

## ⚠️ 使用前必须知道的两件事

1. **OpenClaw 只会自动发现完整版 Chromium**（官方文档明确说明），headless-shell 必须显式指定 `executablePath`。本项目的镜像已内置自动处理：overlay 层把无头壳软链到固定路径 `/usr/local/bin/chrome-headless-shell`，并在容器首次启动时自动写入**全局** `browser.executablePath`（作用于默认 profile）及配套的 `headless`/`noSandbox`（见下文「NAS 端配置」），正常情况下**无需任何手动配置，也无需在 UI 里选 profile**。
2. **headless shell 的固有限制**：无法开有头窗口、不支持 Chrome 扩展。控制 UI 的 Browser 面板可以正常用（无头渲染快照）。如果你之后需要扩展或有头模式，改回官方 `-browser` 镜像（注意：切换浏览器发行版会丢弃浏览器 profile 的 localStorage）。

## 快速开始

### 1. 部署本仓库

在 GitHub 上新建一个空仓库（建议**公开仓库**，名字随意，例如 `openclaw-headless`），把本项目推上去：

```bash
git init -b main   # 若尚未初始化
git add -A
git commit -m "init openclaw headless-shell image builder"
git remote add origin https://github.com/<你的用户名>/<仓库名>.git
git push -u origin main
```

> 公开仓库首次用 Actions 推送的 GHCR 包默认为公开，NAS 可直接匿名拉取；
> 私有仓库产生的包是私有的，NAS 需要 `docker login ghcr.io`。

### 2. 手动触发构建

仓库 **Actions** → **Build headless-shell image** → **Run workflow**：

| 输入 | 默认 | 说明 |
|---|---|---|
| `version` | `latest` | `latest` = 自动取 openclaw 最新发布版并顺带更新镜像 `latest` 标签；也可填具体 tag（如 `v2026.12.7`）/分支/commit |
| `extra_apt_packages` | 空 | 可选，往镜像里追加 Debian 包（对应 Dockerfile 的 `OPENCLAW_IMAGE_APT_PACKAGES`） |
| `push` | ✅ | 取消勾选则只构建验证、不推送 |

构建分两段：先用 openclaw 官方 Dockerfile 构建基础镜像（`OPENCLAW_INSTALL_BROWSER=headless-shell` 只装无头壳；`OPENCLAW_EXTENSIONS=diagnostics-otel,codex` 与官方默认镜像捆绑的插件保持一致），再叠加 `overlay/` 层——它提供固定软链 `/usr/local/bin/chrome-headless-shell`（不随 Playwright 版本目录漂移）和一个自动写入浏览器配置的 entrypoint 包装。

产出镜像 tag：

- `<版本号>-headless`（如 `2026.12.7-headless`）
- `latest`（仅当 `version=latest` 时更新）

构建走 openclaw 官方 Dockerfile 的多阶段流程，GitHub Runner（16 GB 内存）足够；带缓存约 15–30 分钟，首次冷缓存可能需要更久。缓存存放在同仓库的 `:buildcache` 标签里，重复构建可显著加速。

可选：在仓库 **Settings → Secrets and variables → Actions → Variables** 里新建变量 `IMAGE_NAME`，可自定义镜像完整名（默认为 `ghcr.io/<用户名>/<仓库名>`）。

### 3. NAS 端使用

compose 里换镜像即可，原有卷挂载保持不变（`/home/node/.openclaw`、`/home/node/.config/openclaw` 之类的状态挂载都没问题，但**不要**挂载 `/home/node/.cache`，会遮蔽镜像内置浏览器）：

```yaml
services:
  openclaw-gateway:
    image: ghcr.io/<你的用户名>/<仓库名>:latest
    # ...其余配置不变
```

```bash
docker compose pull openclaw-gateway openclaw-cli
docker compose up -d openclaw-gateway
```

### 4. NAS 端配置：无需手动操作（镜像自动完成）

镜像自带的 entrypoint 在**每次容器启动时**检查全局 `browser.executablePath`（作用于默认 profile `openclaw`，Control UI 无需选 profile）：

- 缺失或指向不存在的路径 → 自动写入：`browser.enabled=true`、`browser.executablePath=/usr/local/bin/chrome-headless-shell`（镜像内固定软链）、`browser.headless=true`、`browser.noSandbox=true`（容器内 Chromium 沙箱受 seccomp/userns 限制，不关沙箱起不来）；
- 已正常配置 → 完全不动，你自己的修改不会被覆盖；
- 升级镜像后 Playwright 版本目录变化也无影响，软链在每次构建时重新解析，配置里的固定路径始终有效。

同规格还有一个 **SSH 恢复配置自举**：若容器内 `/home/node/.openclaw/secrets/` 下存在 `instabox_ssh_config` 与 `instabox_known_hosts`，**每次启动都会强制同步**（`cp -f`）到 `~/.ssh/config`、`~/.ssh/known_hosts` 并设置 700/600 权限——secrets 里的正本永远是权威，运行时副本被改坏重启即自愈；未挂载 secrets 则跳过，失败仅告警不阻断启动。配套纪律只有一条：要改 SSH 配置就改 secrets 正本，不要手改 `~/.ssh` 下的副本（下次重启会被覆盖回去）。

换完镜像只需确认一次性生效（重启后查看）：

```bash
docker compose logs openclaw-gateway --since 5m
docker compose exec openclaw-cli config get browser.executablePath
# 期望输出：/usr/local/bin/chrome-headless-shell
```

想自定义路径或其他浏览器参数随时手动覆盖，自动配置不会夺回控制权：

```bash
docker compose exec openclaw-cli config set browser.executablePath "/usr/local/bin/chrome-headless-shell"
```

> 兜底说明：如果状态卷是完全空白的全新安装（onboarding 之前），自动配置的 `config set` 可能不生效，属正常现象——完成 onboarding 后再重启一次容器即可自动补配。

## 已知限制

- 仅构建 `linux/amd64`，不支持 ARM（NAS 若是 ARM 请改用官方 `-browser` 或自行加 QEMU 多架构）。
- headless shell 无有头模式、无扩展支持；管理浏览器默认就是 headless，日常使用无影响。
- 浏览器与 OpenClaw 版本绑定在同一镜像内，升级 OpenClaw 请重新触发构建。
- 镜像 entrypoint 被替换为自动配置包装（内部仍原样执行官方 `tini + docker-entrypoint.mjs`），如果你在 compose 里自定义了 `entrypoint`，自动配置会被跳过，需自行 `config set`。
