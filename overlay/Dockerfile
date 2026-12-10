# OpenClaw headless-shell 最终镜像 overlay 层：
# 1) 把 Playwright headless-shell 的真实路径（版本目录会变）软链到固定路径
#    /usr/local/bin/chrome-headless-shell，executablePath 从此不随版本漂移；
# 2) 用自带 entrypoint 在首次启动时自动写入 browser.profiles.shell 配置。
ARG BASE
FROM ${BASE}

USER root
RUN set -eu; \
    shell="$(find /home/node/.cache/ms-playwright -type f -name chrome-headless-shell | head -n 1)"; \
    test -n "$shell"; \
    ln -sf "$shell" /usr/local/bin/chrome-headless-shell; \
    test -x "$shell"
COPY headless-entrypoint.sh /usr/local/bin/headless-entrypoint.sh
RUN chmod 0755 /usr/local/bin/headless-entrypoint.sh
USER node

ENTRYPOINT ["/usr/local/bin/headless-entrypoint.sh"]
