# openclaw-browser 项目跨对话记忆

## 记录规则

- 条目格式 `- [YYYY-MM-DD] 分类 | 内容`，写在对应分类标题下；查重优先更新旧条目。

## 决策

- [2026-12-10] 决策 | 项目目标：自建仅含 Playwright headless-shell Chromium 的 OpenClaw 网关镜像（仅 linux/amd64），GitHub Actions workflow_dispatch 手动触发，推送 GHCR；workflow 在 `.github/workflows/build-image.yml`，核心是拉 openclaw 源码后用官方 Dockerfile 传 `OPENCLAW_INSTALL_BROWSER=headless-shell` 构建。
- [2026-12-10] 决策 | 用户 NAS 网关跑在 x86-64 Docker，本地电脑用 Control UI 连管理；镜像名默认 `ghcr.io/<owner>/<repo>`，tag 规则 `<版本>-headless` + `latest-headless`，registry 缓存放 `:buildcache` 标签（mode=max）。

## 环境坑

- [2026-12-10] 环境坑 | 本机到 api.github.com 直连被网络阻断（ECONNRESET/403），raw.githubusercontent.com 和 github.com 页面可达；本机未安装 gh CLI，推送远程仓库需用户自备凭据。
- [2026-12-10] 环境坑 | 官方 `latest-browser` 是 `OPENCLAW_INSTALL_BROWSER=1`（完整版+headless shell 都装）；OpenClaw 只自动发现完整版 Chromium，headless-shell 必须显式配 `browser.profiles.shell.executablePath` + 独立 cdpPort + headless，且不能复用完整版 profile（会丢 localStorage）。

## 结论

- [2026-12-10] 结论 | openclaw 官方 GHCR 实测（2026.12.7）：latest 压缩约 641 MB，latest-browser 约 1104 MB（差 ~462 MB）；用户 NAS 现有挂载（.openclaw、.config/openclaw）不会遮蔽 `/home/node/.cache/ms-playwright`，换镜像无影响。

## 待办

- [2026-12-10] 待办 | 等用户提供 GitHub 仓库地址后完成 git push；用户改完 NAS 配置后验证 headless-shell profile 可用。

## 用户偏好

- [2026-12-10] 用户偏好 | 用户自行在 GitHub 上手动触发编译，不要配定时/自动构建。
