FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends openscad python3 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /workspace
ENTRYPOINT ["python3", "/workspace/cad/compile.py"]
