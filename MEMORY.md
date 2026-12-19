# openclaw-browser 项目跨对话记忆

## 记录规则

- 条目格式 `- [YYYY-MM-DD] 分类 | 内容`，写在对应分类标题下；查重优先更新旧条目。

## 决策

- [2026-12-10] 决策 | 项目目标：自建仅含 Playwright headless-shell Chromium 的 OpenClaw 网关镜像（仅 linux/amd64），GitHub Actions workflow_dispatch 手动触发，推送 GHCR；workflow 在 `.github/workflows/build-image.yml`，核心是拉 openclaw 源码后用官方 Dockerfile 传 `OPENCLAW_INSTALL_BROWSER=headless-shell` 构建。
- [2026-12-19] 决策 | entrypoint 追加 SSH 自举（用户按 NAS 侧 agent 建议，当日二版定稿）：**每次启动强制同步**（`cp -f`）`/home/node/.openclaw/secrets/instabox_ssh_config`+`instabox_known_hosts` → `~/.ssh/config`/`known_hosts` 并 chmod 700/600；secrets 正本为权威、运行时副本被改坏重启自愈；未挂载 secrets 跳过、失败仅告警不阻断；纪律=只改正本不手改副本（commits be61d56→8faf366）。
- [2026-12-10] 决策 | 用户 NAS 网关跑在 x86-64 Docker，本地电脑用 Control UI 连管理；镜像名默认 `ghcr.io/<owner>/<repo>`，tag 规则 `<版本>-headless` + 滚动标签 `latest`（2026-12-11 起由 `latest-headless` 改为 `latest`，用户 compose 已同步），registry 缓存放 `:buildcache` 标签（mode=max）。
- [2026-12-10] 决策 | executablePath 自动化：两段式构建，基础镜像（buildx load 本地）后叠 `overlay/Dockerfile`——构建时软链 headless-shell 到固定路径 `/usr/local/bin/chrome-headless-shell`；`headless-entrypoint.sh` 在 Gateway 启动前检查后 config set，已有配置不覆盖。overlay 构建用 `docker build`（buildx docker-container 驱动看不到本地镜像）。
- [2026-12-11] 决策 | 自动配置改用**全局键**（用户实测纠正）：`browser.executablePath`（默认 profile "openclaw" 直接生效，UI 无需选 profile；`profiles.shell` 方案没人选就没用）+ `browser.headless=true` + `browser.noSandbox=true`（必写，容器 seccomp/userns 限制下不关沙箱浏览器必崩）+ `browser.enabled=true`。官方文档证实全局 executablePath 覆盖自动发现、noSandbox 是 browser 顶层键。

## 环境坑

- [2026-12-13] 环境坑 | RUN#7（2026.12.10）失败非源码问题：构建全跑完，最后 buildx 向 GHCR PUT layer blob 网络中断（error writing layer blob）。处理=直接重新 dispatch，缓存全热很快；判断方法：job steps 里失败步骤是 "Build base image" 且日志末尾是 blobs/upload PUT 报错。另：runs/jobs API 输出大时 PowerShell 控制台打印异常，落盘 JSON 再 read 更稳（字段是 jobs 不是 workflow_jobs）。
- [2026-12-10] 环境坑 | 网络对 GitHub 时通时断（偶发 ECONNRESET/403），失败重试即可；本机未装 gh CLI，但远端仓库已建好：https://github.com/xuyongroger/openclaw-headless（公开，main 已推送）。
- [2026-12-10] 环境坑 | 官方 `latest-browser` 是 `OPENCLAW_INSTALL_BROWSER=1`（完整版+headless shell 都装）；OpenClaw 只自动发现完整版 Chromium，headless-shell 必须显式配 `browser.profiles.shell.executablePath` + 独立 cdpPort + headless，且不能复用完整版 profile（会丢 localStorage）。
- [2026-12-10] 环境坑 | 官方镜像构建还传了 `OPENCLAW_EXTENSIONS=diagnostics-otel,codex`（Dockerfile 默认值是空，漏传会静默少插件、体积还不异常）；已补进 workflow。首build（缺插件版）大小 640MB 恰与官方 latest 相同，插件缺失就是这样被体积巧合掩盖的。
- [2026-12-10] 环境坑 | workflow_dispatch 用文件路径 `/workflows/build-image.yml/dispatches` 返回 404，改用工作流数字 ID（当前 448468872）成功；该 ID 可在 GET /actions/workflows 里查。
- [2026-12-10] 环境坑 | GitHub 凭据存在 Windows 凭据管理器 `git:https://github.com`（GCM），推送/建仓用 `git credential fill` + REST API 即可完成，无需 gh CLI；GH API 偶发连接重置，重试即可。

## 结论

- [2026-12-10] 结论 | openclaw 官方 GHCR 实测（2026.12.7）：latest 压缩约 641 MB，latest-browser 约 1104 MB（差 ~462 MB）；用户 NAS 现有挂载（.openclaw、.config/openclaw）不会遮蔽 `/home/node/.cache/ms-playwright`，换镜像无影响。
- [2026-12-19] 结论 | 本项目的"同步上游"= 直接用 `version=latest` 触发构建（workflow 运行时现拉 openclaw 源码，仓库本身无需同步）；#1~#6、#8~#13 成功（#7 因 GHCR 推送网络中断失败，#8 重跑成功），当前 GHCR `latest` = `2026.12.16-headless`（digest f52fd6c0，= RUN#13：含 SSH 强制同步 entrypoint），`2026.12.14-headless` 留作回滚点。另：Playwright 1.64.1 debian13 依赖清单自带 fonts-wqy-zenhei，无头壳中文不会豆腐块。
- [2026-12-11] 结论 | 清理 openclaw 旧配置键用官方 `config unset <path>`（如 `config unset browser.profiles`），运行中 Gateway 会自动热应用，不用手动编辑配置文件。仓库存储的 PAT 无 GHCR packages 写权限（补打标签 403），需要推包时走 Actions（其自带令牌有权限）。

## 待办

- [2026-12-11] 待办 | NAS 端 RUN#5 镜像验收通过（executablePath/noSandbox 均由 entrypoint 自动写入，旧 browser.profiles 已 unset，需 restart gateway 落地）；剩用户在 Control UI 实际用浏览器（如网页截图）做最终实测。
- [2026-12-11] 待办 | 若用户后续要重建镜像，可顺带在 `extra_apt_packages` 填 `fonts-noto-cjk` 提升中文截图质感（已自带 fonts-wqy-zenhei 兜底，非必须）。

## 用户偏好

- [2026-12-10] 用户偏好 | 用户自行在 GitHub 上手动触发编译，不要配定时/自动构建。
