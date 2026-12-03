#include "rotor_kernel.cuh"

#include <cuda_runtime.h>

#include <cmath>
#include <stdexcept>
#include <string>

namespace {

constexpr float kTwoPi = 6.28318530717958647692f;
constexpr float kRpmToRadPerSec = kTwoPi / 60.0f;
constexpr int kThreadsPerBlock = 64;

void check_cuda(cudaError_t err, const char* context) {
    if (err != cudaSuccess) {
        throw std::runtime_error(std::string(context) + ": " + cudaGetErrorString(err));
    }
}

__global__ void step_rotors_kernel(float* angles_rad,
                                   const float* rpm,
                                   const float* direction,
                                   int count,
                                   float dt_seconds) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= count) return;

    float next = angles_rad[i] + direction[i] * rpm[i] * kRpmToRadPerSec * dt_seconds;
    next = fmodf(next, kTwoPi);
    if (next < 0.0f) {
        next += kTwoPi;
    }
    angles_rad[i] = next;
}

}  // namespace

CudaRotorStepper::CudaRotorStepper(const std::vector<float>& initial_angles_rad,
                                   const std::vector<float>& directions)
    : count_(static_cast<int>(initial_angles_rad.size())) {
    if (count_ <= 0 || initial_angles_rad.size() != directions.size()) {
        throw std::invalid_argument("Rotor count must be positive and match directions length.");
    }

    int device_count = 0;
    check_cuda(cudaGetDeviceCount(&device_count), "cudaGetDeviceCount");
    if (device_count <= 0) {
        throw std::runtime_error("No CUDA device visible to container.");
    }

    // Docker pins the selected GPU into the container as device 0.
    check_cuda(cudaSetDevice(0), "cudaSetDevice");
    cudaDeviceProp prop{};
    check_cuda(cudaGetDeviceProperties(&prop, 0), "cudaGetDeviceProperties");
    if (prop.major < 8 || (prop.major == 8 && prop.minor < 9)) {
        throw std::runtime_error(
            std::string("CUDA device '") + prop.name + "' has compute capability " +
            std::to_string(prop.major) + "." + std::to_string(prop.minor) +
            "; compute capability 8.9+ is required. Set DRONE_DESIGN_GPU_DEVICE in .env.");
    }
    gpu_name_ = prop.name;

    // Three small float arrays in device global memory (12 bytes per rotor).
    const size_t bytes = static_cast<size_t>(count_) * sizeof(float);
    try {
        check_cuda(cudaMalloc(&d_angles_rad_, bytes), "cudaMalloc angles");
        check_cuda(cudaMalloc(&d_rpm_, bytes), "cudaMalloc rpm");
        check_cuda(cudaMalloc(&d_direction_, bytes), "cudaMalloc direction");

        check_cuda(cudaMemcpy(d_angles_rad_, initial_angles_rad.data(), bytes, cudaMemcpyHostToDevice),
                   "cudaMemcpy initial angles");
        check_cuda(cudaMemcpy(d_direction_, directions.data(), bytes, cudaMemcpyHostToDevice),
                   "cudaMemcpy directions");
        check_cuda(cudaMemset(d_rpm_, 0, bytes), "cudaMemset rpm");
    } catch (...) {
        cudaFree(d_angles_rad_);
        cudaFree(d_rpm_);
        cudaFree(d_direction_);
        d_angles_rad_ = nullptr;
        d_rpm_ = nullptr;
        d_direction_ = nullptr;
        throw;
    }
}

CudaRotorStepper::~CudaRotorStepper() {
    cudaFree(d_angles_rad_);
    cudaFree(d_rpm_);
    cudaFree(d_direction_);
}

void CudaRotorStepper::set_rpms(const std::vector<float>& rpms) {
    if (static_cast<int>(rpms.size()) != count_) {
        throw std::invalid_argument("RPM vector length does not match rotor count.");
    }
    const size_t bytes = static_cast<size_t>(count_) * sizeof(float);
    check_cuda(cudaMemcpy(d_rpm_, rpms.data(), bytes, cudaMemcpyHostToDevice), "cudaMemcpy rpm");
}

void CudaRotorStepper::step(float dt_seconds, std::vector<float>& out_angles_rad) {
    const int blocks = (count_ + kThreadsPerBlock - 1) / kThreadsPerBlock;
    step_rotors_kernel<<<blocks, kThreadsPerBlock>>>(
        d_angles_rad_, d_rpm_, d_direction_, count_, dt_seconds);
    check_cuda(cudaGetLastError(), "step_rotors_kernel launch");

    out_angles_rad.resize(static_cast<size_t>(count_));
    const size_t bytes = static_cast<size_t>(count_) * sizeof(float);
    check_cuda(cudaMemcpy(out_angles_rad.data(), d_angles_rad_, bytes, cudaMemcpyDeviceToHost),
               "cudaMemcpy angles D2H");
}
