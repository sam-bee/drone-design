#include "physics_kernel.cuh"
#include "state.hpp"
#include "ws_server.hpp"

#include <atomic>
#include <chrono>
#include <csignal>
#include <iostream>
#include <thread>
#include <vector>

namespace {

constexpr const char* kCompiledDir = "/compiled";
constexpr uint16_t kWebSocketPort = 8091;
constexpr float kDefaultRpm = 30.0f;
constexpr double kStepSec = 1.0 / 200.0;
constexpr int kPhysicsSubsteps = 10;

std::atomic<bool> g_signal_received{false};

void handle_signal(int) {
    g_signal_received.store(true);
}

}  // namespace

int main() {
    std::signal(SIGINT, handle_signal);
    std::signal(SIGTERM, handle_signal);

    try {
        const CompiledManifests manifests = load_compiled_manifests(kCompiledDir);
        const RotorConfig& cfg = manifests.rotors;
        const DroneMassProperties& mass = manifests.mass;
        const PhysicsBodyConfig phys_cfg = build_physics_config(cfg, mass);
        CudaPhysicsEngine engine(phys_cfg);

        SharedState state;
        state.init(cfg, mass, engine.gpu_name(), kDefaultRpm);

        std::cout << "CUDA 6-DOF simulator ready on " << engine.gpu_name()
                  << " (" << cfg.names.size() << " rotors, "
                  << (mass.mass_kg * 1000.0) << " g / " << mass.weight_n
                  << " N, CG=[" << mass.cg_mm[0] << ", " << mass.cg_mm[1] << ", "
                  << mass.cg_mm[2] << "] mm, I_diag=["
                  << mass.inertia_kg_m2[0] << ", " << mass.inertia_kg_m2[4] << ", "
                  << mass.inertia_kg_m2[8] << "] kg*m^2), WebSocket on port "
                  << kWebSocketPort << std::endl;

        WebSocketServer ws_server(state, kWebSocketPort);
        std::thread ws_thread([&ws_server]() {
            ws_server.run();
        });

        using Clock = std::chrono::steady_clock;
        constexpr auto kStepDuration = std::chrono::microseconds(5000);  // 200 Hz

        std::vector<float> rpms(cfg.names.size(), kDefaultRpm);
        const std::vector<float> zero_rpms(cfg.names.size(), 0.0f);
        engine.set_rpms(rpms);

        RigidBodyState body_state;
        bool was_playing = false;
        auto next_tick = Clock::now();

        while (!g_signal_received.load()) {
            bool playing = false;
            bool playing_dirty = false;
            bool rpms_dirty = false;
            bool do_reset = false;
            {
                std::unique_lock<std::mutex> lock(state.mutex);
                const auto has_work = [&]() {
                    return state.playing_requested || state.playing_dirty ||
                           state.rpms_dirty || state.reset_requested ||
                           state.stop_requested || g_signal_received.load();
                };
                if (!has_work()) {
                    state.cv.wait_for(lock, std::chrono::milliseconds(100), has_work);
                }
                if (state.stop_requested || g_signal_received.load()) break;
                playing = state.playing_requested;
                playing_dirty = state.playing_dirty;
                state.playing_dirty = false;
                rpms_dirty = state.rpms_dirty;
                do_reset = state.reset_requested;
                if (rpms_dirty) {
                    rpms = state.commanded_rpms;
                    state.rpms_dirty = false;
                }
                if (do_reset) {
                    state.reset_requested = false;
                }
            }

            if (rpms_dirty) {
                engine.set_rpms(rpms);
            }

            if (do_reset) {
                engine.reset();
                engine.read_state(body_state);
                state.publish_step(body_state, zero_rpms, playing);
                was_playing = playing;
                next_tick = Clock::now() + kStepDuration;
                if (playing) {
                    std::unique_lock<std::mutex> lock(state.mutex);
                    state.cv.wait_until(lock, next_tick, [&]() {
                        return !state.playing_requested || state.reset_requested ||
                               state.stop_requested || g_signal_received.load();
                    });
                }
                continue;
            }

            if (!playing) {
                if (was_playing || playing_dirty || rpms_dirty) {
                    state.publish_control_state(false);
                }
                was_playing = false;
                continue;
            }

            if (!was_playing) {
                next_tick = Clock::now();
                was_playing = true;
            }

            engine.step(kStepSec, kPhysicsSubsteps, body_state);
            state.publish_step(body_state, rpms, true);

            next_tick += kStepDuration;
            const auto now = Clock::now();
            if (next_tick > now) {
                std::unique_lock<std::mutex> lock(state.mutex);
                state.cv.wait_until(lock, next_tick, [&]() {
                    return !state.playing_requested || state.reset_requested ||
                           state.stop_requested || g_signal_received.load();
                });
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
