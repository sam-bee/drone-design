#pragma once

#include <string>
#include <vector>

class CudaRotorStepper {
public:
    // Allocates device global memory for rotor angles, commanded RPMs, and
    // spin directions (+1.0f for CCW, -1.0f for CW). Requires compute capability >= 8.9.
    CudaRotorStepper(const std::vector<float>& initial_angles_rad,
                     const std::vector<float>& directions);
    ~CudaRotorStepper();

    CudaRotorStepper(const CudaRotorStepper&) = delete;
    CudaRotorStepper& operator=(const CudaRotorStepper&) = delete;

    void set_rpms(const std::vector<float>& rpms);
    void step(float dt_seconds, std::vector<float>& out_angles_rad);

    const std::string& gpu_name() const { return gpu_name_; }
    int count() const { return count_; }

private:
    int count_ = 0;
    float* d_angles_rad_ = nullptr;
    float* d_rpm_ = nullptr;
    float* d_direction_ = nullptr;
    std::string gpu_name_;
};
