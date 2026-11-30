FROM nvidia/cuda:13.1.0-devel-ubuntu22.04 AS cuda
WORKDIR /src
COPY sim/rotor.cu .
RUN nvcc --generate-code=arch=compute_120,code=sm_120 \
    --shared --cudart=static -Xcompiler=-fPIC -o librotor.so rotor.cu

FROM golang:1.26-bookworm AS build
WORKDIR /src
COPY --from=cuda /src/librotor.so /app/librotor.so
COPY go.mod ./
COPY sim/*.go ./sim/
RUN go build -o /out/simulator ./sim

FROM debian:bookworm-slim
WORKDIR /app
COPY --from=cuda /src/librotor.so .
COPY --from=build /out/simulator /usr/local/bin/
CMD ["simulator"]
