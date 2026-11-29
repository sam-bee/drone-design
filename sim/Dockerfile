FROM nvidia/cuda:13.1.0-devel-ubuntu22.04 AS build
WORKDIR /src
COPY rotor.cu .
RUN nvcc --generate-code=arch=compute_120,code=sm_120 \
    --shared --cudart=static -Xcompiler=-fPIC -o rotor.so rotor.cu

FROM python:3.12-slim-bookworm
WORKDIR /app
COPY --from=build /src/rotor.so .
COPY server.py .
CMD ["python", "-u", "server.py"]
