FROM node:24-bookworm-slim
ENV PLAYWRIGHT_BROWSERS_PATH=/ms-playwright
RUN npm install -g @playwright/cli@0.1.25 \
    && playwright-cli install-browser --with-deps chromium \
    && rm -rf /var/lib/apt/lists/*
# The developer's numeric UID may have no home directory in the image.
ENV PLAYWRIGHT_MCP_BROWSER=chromium \
    XDG_CACHE_HOME=/tmp/playwright-cache \
    XDG_CONFIG_HOME=/tmp/playwright-config
USER node
WORKDIR /workspace
CMD ["sh"]
