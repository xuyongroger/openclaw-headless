# openclaw-headless

为 [OpenClaw](https://github.com/openclaw/openclaw) 构建**仅含 Playwright headless-shell Chromium**（无头壳，不含完整版 Chromium）的 Docker 网关镜像，仅 `linux/amd64`（x86-64），由 GitHub Actions **手动触发**编译并推送到 GHCR。

## 和官方镜像的区别

| 镜像 | 浏览器 | 说明 |
|---|---|---|
| `ghcr.io/openclaw/openclaw:latest` | 无浏览器 | 官方默认镜像 |
| `ghcr.io/openclaw/openclaw:latest-browser` | 完整版 + headless shell 都装 | 官方 browser 变体（构建参数 `OPENCLAW_INSTALL_BROWSER=1`），压缩体积约比默认大 460 MB |
| **本项目** | **仅 headless shell** | 构建参数 `OPENCLAW_INSTALL_BROWSER=headless-shell`，比官方 `-browser` 再省约 100 MB 以上 |

## ⚠️ 使用前必须知道的两件事

1. **OpenClaw 只会自动发现完整版 Chromium**（官方文档明确说明）。headless-shell 镜像必须手动配置一个专用 managed profile：`browser.profiles.shell.executablePath` 指向无头壳二进制，单独 `cdpPort`，并保持 headless。见下文「NAS 端配置」。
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
| `version` | `latest` | `latest` = 自动取 openclaw 最新发布版并顺带更新 `latest-headless`；也可填具体 tag（如 `v2026.12.7`）/分支/commit |
| `extra_apt_packages` | 空 | 可选，往镜像里追加 Debian 包（对应 Dockerfile 的 `OPENCLAW_IMAGE_APT_PACKAGES`） |
| `push` | ✅ | 取消勾选则只构建验证、不推送 |

产出镜像 tag：

- `<版本号>-headless`（如 `2026.12.7-headless`）
- `latest-headless`（仅当 `version=latest` 时更新）

构建走 openclaw 官方 Dockerfile 的多阶段流程，GitHub Runner（16 GB 内存）足够；带缓存约 15–30 分钟，首次冷缓存可能需要更久。缓存存放在同仓库的 `:buildcache` 标签里，重复构建可显著加速。

可选：在仓库 **Settings → Secrets and variables → Actions → Variables** 里新建变量 `IMAGE_NAME`，可自定义镜像完整名（默认为 `ghcr.io/<用户名>/<仓库名>`）。

### 3. NAS 端使用

compose 里换镜像即可，原有卷挂载保持不变（`/home/node/.openclaw`、`/home/node/.config/openclaw` 之类的状态挂载都没问题，但**不要**挂载 `/home/node/.cache`，会遮蔽镜像内置浏览器）：

```yaml
services:
  openclaw-gateway:
    image: ghcr.io/<你的用户名>/<仓库名>:latest-headless
    # ...其余配置不变
```

```bash
docker compose pull openclaw-gateway openclaw-cli
docker compose up -d openclaw-gateway
```

### 4. NAS 端配置（headless-shell 必做）

先在容器里找到无头壳二进制路径（版本号目录会随 Playwright 更新变化）：

```bash
docker exec openclaw-gateway find /home/node/.cache/ms-playwright \
  -type f -name chrome-headless-shell
# 典型输出：
# /home/node/.cache/ms-playwright/chromium_headless_shell-XXXX/chrome-headless-shell-linux/chrome-headless-shell
```

把该路径配到一个**专用的 headless profile**（不要复用完整版的 profile）：

```bash
docker compose exec openclaw-cli config set browser.enabled true
docker compose exec openclaw-cli config set browser.profiles.shell.executablePath \
  "/home/node/.cache/ms-playwright/chromium_headless_shell-XXXX/chrome-headless-shell-linux/chrome-headless-shell"
docker compose exec openclaw-cli config set browser.profiles.shell.cdpPort 18801
docker compose exec openclaw-cli config set browser.profiles.shell.headless true
```

或在 `openclaw.json` 里等价配置：

```json
{
  "browser": {
    "enabled": true,
    "profiles": {
      "shell": {
        "executablePath": "/home/node/.cache/ms-playwright/chromium_headless_shell-XXXX/chrome-headless-shell-linux/chrome-headless-shell",
        "cdpPort": 18801,
        "headless": true
      }
    }
  }
}
```

之后启动浏览器时选择 `shell` 这个 profile。升级镜像后 Playwright revision 变了的话，重新执行 `find` 并更新 `executablePath` 即可（也可以先只升级配置、再升级镜像，避免启动报错）。

## 已知限制

- 仅构建 `linux/amd64`，不支持 ARM（NAS 若是 ARM 请改用官方 `-browser` 或自行加 QEMU 多架构）。
- headless shell 无有头模式、无扩展支持；管理浏览器默认就是 headless，日常使用无影响。
- 浏览器与 OpenClaw 版本绑定在同一镜像内，升级 OpenClaw 请重新触发构建。
