#include "rotor_kernel.cuh"

#include <cmath>
#include <iostream>
#include <stdexcept>
#include <vector>

namespace {

constexpr float kTwoPi = 6.28318530717958647692f;
constexpr float kDegToRad = 3.14159265358979323846f / 180.0f;

float wrap_rad(float angle) {
    float r = std::fmod(angle, kTwoPi);
    return r < 0.0f ? r + kTwoPi : r;
}

float angular_diff(float a, float b) {
    float d = std::fabs(wrap_rad(a) - wrap_rad(b));
    return d > kTwoPi * 0.5f ? kTwoPi - d : d;
}

}  // namespace

int main() {
    // Hexa X layout: alternating CCW (+1) and CW (-1), initial angles 0..300 deg.
    const std::vector<float> initial_deg = {0.0f, 60.0f, 120.0f, 180.0f, 240.0f, 300.0f};
    const std::vector<float> directions = {1.0f, -1.0f, 1.0f, -1.0f, 1.0f, -1.0f};
    std::vector<float> initial_rad;
    for (float deg : initial_deg) initial_rad.push_back(deg * kDegToRad);

    CudaRotorStepper stepper(initial_rad, directions);
    std::cout << "Running on-device rotor kernel test on " << stepper.gpu_name() << std::endl;

    // Match the acceptance case: rotor 1 at 7.5 RPM CW (-22.5 deg in 0.5 s),
    // rotor 4 at 20 RPM CCW (+60 deg in 0.5 s), remaining four at 0 RPM.
    const std::vector<float> rpms = {0.0f, 7.5f, 0.0f, 0.0f, 20.0f, 0.0f};
    stepper.set_rpms(rpms);

    std::vector<float> angles;
    constexpr int kSteps = 100;
    constexpr float kDt = 0.005f;  // 0.5 s total
    for (int step = 0; step < kSteps; ++step) {
        stepper.step(kDt, angles);
    }

    const std::vector<float> expected_deg = {0.0f, 37.5f, 120.0f, 180.0f, 300.0f, 300.0f};
    for (size_t i = 0; i < expected_deg.size(); ++i) {
        const float expected = wrap_rad(expected_deg[i] * kDegToRad);
        const float diff = angular_diff(angles[i], expected);
        if (diff > 1e-4f) {
            std::cerr << "Rotor " << i << " mismatch: got " << angles[i]
                      << " rad, expected " << expected << " rad (diff " << diff << ")" << std::endl;
            return 1;
        }
    }

    std::cout << "CUDA rotor kernel test passed." << std::endl;
    return 0;
}
