#include <cuda_runtime.h>
#include "motion.h"

static const char* message(cudaError_t result) {
    return result == cudaSuccess ? nullptr : cudaGetErrorString(result);
}

const char* allocate_motion(Motion** motions, size_t count) {
    if (count == 0) return nullptr;
    return message(cudaMallocManaged(motions, count * sizeof(Motion)));
}

void free_motion(Motion* motions) {
    cudaFree(motions);
}

__global__ void advance(Motion* motions, size_t count, double dt_s) {
    for (size_t i = threadIdx.x; i < count; i += blockDim.x) {
        motions[i].angle += motions[i].speed * dt_s;
    }
}

const char* step(Motion* motions, size_t count, double dt_s) {
    advance<<<1, 128>>>(motions, count, dt_s);
    cudaError_t result = cudaGetLastError();
    return message(result == cudaSuccess ? cudaDeviceSynchronize() : result);
}
