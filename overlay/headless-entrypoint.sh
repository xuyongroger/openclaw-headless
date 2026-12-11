#!/bin/sh
# OpenClaw headless-shell 镜像 entrypoint 包装：
# 首次启动（browser.executablePath 缺失或指向不存在的路径）时自动配置
# 全局 browser 键（作用于默认 profile "openclaw"），随后原样移交官方
# docker entrypoint。已配置过则完全不动，不会覆盖用户自己的修改。
#
# 说明：
# - 用全局 browser.executablePath 而非某个 profile 的 executablePath：
#   默认 profile 直接生效，Control UI 无需手动选 profile。
# - browser.noSandbox=true 必须写：容器 seccomp/无 userns 环境下
#   Chromium 沙箱起不来，缺这个参数浏览器必崩。
# - headless 显式置 true：无头壳没有有头模式。
SHELL_BIN=/usr/local/bin/chrome-headless-shell
APP=/app/openclaw.mjs

if [ -x "$SHELL_BIN" ]; then
  cur="$(node "$APP" config get browser.executablePath 2>/dev/null | tail -n 1)"
  need=0
  if [ -z "$cur" ]; then
    need=1
  elif [ "$cur" != "$SHELL_BIN" ] && [ ! -x "$cur" ]; then
    need=1
  fi
  if [ "$need" = 1 ]; then
    node "$APP" config set browser.enabled true >/dev/null 2>&1 || true
    node "$APP" config set browser.executablePath "$SHELL_BIN" >/dev/null 2>&1 || true
    node "$APP" config set browser.headless true >/dev/null 2>&1 || true
    node "$APP" config set browser.noSandbox true >/dev/null 2>&1 || true
  fi
fi

exec tini -s -- node /app/docker-entrypoint.mjs "$@"
