# openclaw-browser 项目跨对话记忆

## 记录规则

- 条目格式 `- [YYYY-MM-DD] 分类 | 内容`，写在对应分类标题下；查重优先更新旧条目。

## 决策

- [2026-12-10] 决策 | 项目目标：自建仅含 Playwright headless-shell Chromium 的 OpenClaw 网关镜像（仅 linux/amd64），GitHub Actions workflow_dispatch 手动触发，推送 GHCR；workflow 在 `.github/workflows/build-image.yml`，核心是拉 openclaw 源码后用官方 Dockerfile 传 `OPENCLAW_INSTALL_BROWSER=headless-shell` 构建。
- [2026-12-10] 决策 | 用户 NAS 网关跑在 x86-64 Docker，本地电脑用 Control UI 连管理；镜像名默认 `ghcr.io/<owner>/<repo>`，tag 规则 `<版本>-headless` + `latest-headless`，registry 缓存放 `:buildcache` 标签（mode=max）。
- [2026-12-10] 决策 | executablePath 自动化：两段式构建，基础镜像（buildx load 本地）后叠 `overlay/Dockerfile`——构建时软链 headless-shell 到固定路径 `/usr/local/bin/chrome-headless-shell`；`headless-entrypoint.sh` 在 Gateway 启动前检查 `browser.profiles.shell.executablePath`，缺失/失效才 config set（软链路径、cdpPort=18801、headless、browser.enabled），已有配置不覆盖。overlay 构建用 `docker build`（buildx docker-container 驱动看不到本地镜像）。

## 环境坑

- [2026-12-10] 环境坑 | 网络对 GitHub 时通时断（偶发 ECONNRESET/403），失败重试即可；本机未装 gh CLI，但远端仓库已建好：https://github.com/xuyongroger/openclaw-headless（公开，main 已推送）。
- [2026-12-10] 环境坑 | 官方 `latest-browser` 是 `OPENCLAW_INSTALL_BROWSER=1`（完整版+headless shell 都装）；OpenClaw 只自动发现完整版 Chromium，headless-shell 必须显式配 `browser.profiles.shell.executablePath` + 独立 cdpPort + headless，且不能复用完整版 profile（会丢 localStorage）。
- [2026-12-10] 环境坑 | 官方镜像构建还传了 `OPENCLAW_EXTENSIONS=diagnostics-otel,codex`（Dockerfile 默认值是空，漏传会静默少插件、体积还不异常）；已补进 workflow。首build（缺插件版）大小 640MB 恰与官方 latest 相同，插件缺失就是这样被体积巧合掩盖的。
- [2026-12-10] 环境坑 | workflow_dispatch 用文件路径 `/workflows/build-image.yml/dispatches` 返回 404，改用工作流数字 ID（当前 448468872）成功；该 ID 可在 GET /actions/workflows 里查。
- [2026-12-10] 环境坑 | GitHub 凭据存在 Windows 凭据管理器 `git:https://github.com`（GCM），推送/建仓用 `git credential fill` + REST API 即可完成，无需 gh CLI；GH API 偶发连接重置，重试即可。

## 结论

- [2026-12-10] 结论 | openclaw 官方 GHCR 实测（2026.12.7）：latest 压缩约 641 MB，latest-browser 约 1104 MB（差 ~462 MB）；用户 NAS 现有挂载（.openclaw、.config/openclaw）不会遮蔽 `/home/node/.cache/ms-playwright`，换镜像无影响。

## 待办

- [2026-12-10] 待办 | 用户改完 NAS 配置后验证 headless-shell profile 可用；首次触发 Actions 构建确认 GHCR 推送正常。

## 用户偏好

- [2026-12-10] 用户偏好 | 用户自行在 GitHub 上手动触发编译，不要配定时/自动构建。
