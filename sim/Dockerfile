FROM nvidia/cuda:13.1.0-devel-ubuntu22.04 AS cuda
WORKDIR /src
COPY sim/motion.cu sim/motion.h ./
RUN nvcc --generate-code=arch=compute_120,code=sm_120 \
    --shared --cudart=static -Xcompiler=-fPIC -o libmotion.so motion.cu

FROM golang:1.26-bookworm AS build
WORKDIR /src
COPY --from=cuda /src/libmotion.so /app/libmotion.so
COPY go.mod ./
COPY sim/*.go sim/motion.h ./sim/
RUN go build -o /out/simulator ./sim

FROM build AS test-build
RUN go test -c -o /out/sim.test ./sim

FROM debian:bookworm-slim AS runtime
WORKDIR /app
COPY --from=cuda /src/libmotion.so .
COPY --from=build /out/simulator /usr/local/bin/
CMD ["simulator"]

FROM runtime AS test
COPY --from=test-build /out/sim.test /usr/local/bin/
CMD ["sim.test", "-test.v"]

FROM runtime
