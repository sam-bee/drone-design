FROM nvidia/cuda:12.8.0-devel-ubuntu24.04 AS build
RUN apt-get update \
    && apt-get install -y --no-install-recommends libboost-dev nlohmann-json3-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
COPY rotor_kernel.cuh rotor_kernel.cu state.hpp ws_server.hpp ws_server.cpp main.cpp test_rotor_kernel.cu ./

RUN nvcc -O2 -std=c++20 \
        -gencode=arch=compute_89,code=sm_89 \
        -gencode=arch=compute_120,code=sm_120 \
        -c rotor_kernel.cu -o rotor_kernel.o \
    && g++ -O2 -std=c++20 -Wall -Wextra -c ws_server.cpp -o ws_server.o \
    && g++ -O2 -std=c++20 -Wall -Wextra -c main.cpp -o main.o \
    && nvcc -O2 -std=c++20 \
        -gencode=arch=compute_89,code=sm_89 \
        -gencode=arch=compute_120,code=sm_120 \
        rotor_kernel.o ws_server.o main.o -o /usr/local/bin/drone-sim -lpthread \
    && nvcc -O2 -std=c++20 \
        -gencode=arch=compute_89,code=sm_89 \
        -gencode=arch=compute_120,code=sm_120 \
        rotor_kernel.o test_rotor_kernel.cu -o /usr/local/bin/test-rotor-kernel

FROM nvidia/cuda:12.8.0-runtime-ubuntu24.04
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        cuda-nsight-compute-12-8 \
        cuda-nsight-systems-12-8 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /usr/local/bin/drone-sim /usr/local/bin/test-rotor-kernel /usr/local/bin/
EXPOSE 8091
CMD ["/usr/local/bin/drone-sim"]
