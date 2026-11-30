#include <cuda_runtime.h>

__device__ double rotor_angle_rad = 0.0;

__global__ void advance_rotor(double speed_rad_s, double dt_s) {
    rotor_angle_rad += speed_rad_s * dt_s;
}

// The simulator supplies elapsed time and reads the angle back after the kernel finishes.
extern "C" const char* step(double speed_rad_s, double dt_s, double* angle_rad) {
    advance_rotor<<<1, 1>>>(speed_rad_s, dt_s);
    cudaError_t error = cudaGetLastError();
    if (error == cudaSuccess) {
        error = cudaMemcpyFromSymbol(angle_rad, rotor_angle_rad, sizeof(double));
    }
    return error == cudaSuccess ? nullptr : cudaGetErrorString(error);
}
