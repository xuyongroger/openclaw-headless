#!/bin/sh
# OpenClaw headless-shell 镜像 entrypoint 包装：
# 首次启动（executablePath 缺失或指向不存在的路径）时自动配置
# browser.profiles.shell，随后原样移交官方 docker entrypoint。
# 已配置过则完全不动，不会覆盖用户自己的修改。
SHELL_BIN=/usr/local/bin/chrome-headless-shell
APP=/app/openclaw.mjs

if [ -x "$SHELL_BIN" ]; then
  cur="$(node "$APP" config get browser.profiles.shell.executablePath 2>/dev/null | tail -n 1)"
  need=0
  if [ -z "$cur" ]; then
    need=1
  elif [ "$cur" != "$SHELL_BIN" ] && [ ! -x "$cur" ]; then
    need=1
  fi
  if [ "$need" = 1 ]; then
    node "$APP" config set browser.enabled true >/dev/null 2>&1 || true
    node "$APP" config set browser.profiles.shell.executablePath "$SHELL_BIN" >/dev/null 2>&1 || true
    node "$APP" config set browser.profiles.shell.cdpPort 18801 >/dev/null 2>&1 || true
    node "$APP" config set browser.profiles.shell.headless true >/dev/null 2>&1 || true
  fi
fi

exec tini -s -- node /app/docker-entrypoint.mjs "$@"
