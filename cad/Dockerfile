FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends openscad \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /workspace
ENTRYPOINT ["openscad", "--hardwarnings", "--export-format", "asciistl"]
