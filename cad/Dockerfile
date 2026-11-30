FROM golang:1.26-bookworm AS build
WORKDIR /src
COPY go.mod ./
COPY cad/*.go ./cad/
RUN CGO_ENABLED=0 go build -o /out/compile-design ./cad

FROM debian:bookworm-slim AS openscad
RUN apt-get update \
    && apt-get install -y --no-install-recommends openscad \
    && rm -rf /var/lib/apt/lists/*

FROM build AS test-build
RUN CGO_ENABLED=0 go test -c -o /out/cad.test ./cad

FROM openscad AS test
WORKDIR /workspace/cad
COPY --from=test-build /out/cad.test /usr/local/bin/cad.test
COPY formal /workspace/formal
ENTRYPOINT ["cad.test", "-test.v"]

FROM openscad
WORKDIR /workspace
COPY --from=build /out/compile-design /usr/local/bin/
ENTRYPOINT ["compile-design"]
