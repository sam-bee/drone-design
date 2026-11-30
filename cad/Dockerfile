FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends openscad nodejs \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /workspace
ENTRYPOINT ["node", "/workspace/cad/compile.mjs"]
