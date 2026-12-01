FROM alpine:latest

RUN apk add --no-cache chromium chromium-swiftshader docker-cli-compose jq nodejs npm yq-go \
    && npm install --global @playwright/cli@0.1.25

ENV PLAYWRIGHT_MCP_BROWSER=chromium \
    PLAYWRIGHT_MCP_EXECUTABLE_PATH=/usr/bin/chromium \
    HOME=/tmp

COPY --chmod=755 lint-makefile lint-compose /usr/local/bin/
WORKDIR /workspace
USER 1000:1000
CMD ["sleep", "infinity"]
