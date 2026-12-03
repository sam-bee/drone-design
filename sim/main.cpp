#include "rotor_kernel.cuh"
#include "state.hpp"
#include "ws_server.hpp"

#include <atomic>
#include <chrono>
#include <csignal>
#include <iostream>
#include <thread>
#include <vector>

namespace {

constexpr const char* kRotorManifestPath = "/compiled/model.rotors.json";
constexpr const char* kMassManifestPath = "/compiled/model.mass.json";
constexpr uint16_t kWebSocketPort = 8091;
constexpr float kDefaultRpm = 30.0f;
constexpr double kStepSec = 1.0 / 200.0;

std::atomic<bool> g_signal_received{false};

void handle_signal(int) {
    g_signal_received.store(true);
}

}  // namespace

int main() {
    std::signal(SIGINT, handle_signal);
    std::signal(SIGTERM, handle_signal);

    try {
        const RotorConfig cfg = load_rotor_config(kRotorManifestPath);
        const DroneMassProperties mass = load_mass_properties(kMassManifestPath);
        CudaRotorStepper stepper(cfg.initial_angles_rad, cfg.directions);

        SharedState state;
        state.init(cfg, mass, stepper.gpu_name(), kDefaultRpm);

        std::cout << "CUDA simulator ready on " << stepper.gpu_name()
                  << " (" << cfg.names.size() << " rotors";
        if (mass.loaded) {
            std::cout << ", " << (mass.mass_kg * 1000.0) << " g / " << mass.weight_n
                      << " N, CG=[" << mass.cg_mm[0] << ", " << mass.cg_mm[1] << ", "
                      << mass.cg_mm[2] << "] mm";
        }
        std::cout << "), WebSocket on port " << kWebSocketPort << std::endl;

        WebSocketServer ws_server(state, kWebSocketPort);
        std::thread ws_thread([&ws_server]() {
            ws_server.run();
        });

        using Clock = std::chrono::steady_clock;
        constexpr auto kStepDuration = std::chrono::microseconds(5000);  // 200 Hz

        std::vector<float> rpms(cfg.names.size(), kDefaultRpm);
        std::vector<float> angles(cfg.initial_angles_rad);
        bool was_playing = false;
        auto next_tick = Clock::now();

        while (!g_signal_received.load()) {
            bool playing = false;
            bool rpms_dirty = false;
            {
                std::unique_lock<std::mutex> lock(state.mutex);
                if (!state.playing && !state.stop_requested) {
                    state.cv.wait_for(lock, std::chrono::milliseconds(100), [&]() {
                        return state.playing || state.stop_requested || g_signal_received.load();
                    });
                }
                if (state.stop_requested || g_signal_received.load()) break;
                playing = state.playing;
                rpms_dirty = state.rpms_dirty;
                if (rpms_dirty) {
                    rpms = state.commanded_rpms;
                    state.rpms_dirty = false;
                }
            }

            if (rpms_dirty) {
                stepper.set_rpms(rpms);
            }

            if (!playing) {
                was_playing = false;
                continue;
            }

            if (!was_playing) {
                next_tick = Clock::now();
                was_playing = true;
            }

            stepper.step(static_cast<float>(kStepSec), angles);

            {
                std::lock_guard<std::mutex> lock(state.mutex);
                state.snapshot.time_sec += kStepSec;
                state.snapshot.angles_rad = angles;
                state.snapshot.revision++;
            }

            next_tick += kStepDuration;
            const auto now = Clock::now();
            if (next_tick > now) {
                std::this_thread::sleep_until(next_tick);
            } else if (now - next_tick > std::chrono::milliseconds(50)) {
                next_tick = now;
            }
        }

        state.request_stop();
        ws_server.stop();
        ws_thread.join();
        return 0;
    } catch (const std::exception& ex) {
        std::cerr << "sim error: " << ex.what() << std::endl;
        return 1;
    }
}
