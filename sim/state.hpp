#pragma once

#include <array>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <fstream>
#include <mutex>
#include <stdexcept>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

struct DroneMassProperties {
    bool loaded = false;
    double mass_kg = 0.0;
    double gravity_mps2 = 9.81;
    double weight_n = 0.0;
    std::array<double, 3> cg_mm = {0.0, 0.0, 0.0};
};

inline DroneMassProperties load_mass_properties(const std::string& path) {
    std::ifstream file(path);
    if (!file) {
        return {};
    }

    nlohmann::json doc;
    file >> doc;
    const double total_mass_g = doc.at("totalMassG").get<double>();
    const double gravity_mps2 = doc.at("gravityMps2").get<double>();
    const double weight_n = doc.at("weightN").get<double>();
    const auto& cg = doc.at("centerOfGravityMm");
    if (!cg.is_array() || cg.size() != 3) {
        throw std::runtime_error("Invalid centerOfGravityMm in mass file: " + path);
    }

    DroneMassProperties props;
    props.loaded = true;
    props.mass_kg = total_mass_g / 1000.0;
    props.gravity_mps2 = gravity_mps2;
    props.weight_n = weight_n;
    for (size_t i = 0; i < 3; ++i) {
        props.cg_mm[i] = cg.at(i).get<double>();
    }
    if (!std::isfinite(props.mass_kg) || props.mass_kg <= 0.0 ||
        !std::isfinite(props.weight_n) || props.weight_n <= 0.0 ||
        !std::isfinite(props.cg_mm[0]) || !std::isfinite(props.cg_mm[1]) || !std::isfinite(props.cg_mm[2])) {
        throw std::runtime_error("Non-finite or non-positive mass properties in: " + path);
    }
    return props;
}

struct RotorConfig {
    std::vector<std::string> names;
    std::vector<float> initial_angles_rad;
    std::vector<float> directions;  // +1.0f for CCW, -1.0f for CW
};

inline RotorConfig load_rotor_config(const std::string& path) {
    std::ifstream file(path);
    if (!file) {
        throw std::runtime_error("Could not open rotor manifest: " + path);
    }

    nlohmann::json doc;
    file >> doc;
    if (!doc.contains("rotors") || !doc["rotors"].is_array() || doc["rotors"].empty()) {
        throw std::runtime_error("Rotor manifest has no rotors array: " + path);
    }

    constexpr float kDegToRad = 3.14159265358979323846f / 180.0f;
    constexpr float kTwoPi = 6.28318530717958647692f;

    RotorConfig cfg;
    for (const auto& entry : doc["rotors"]) {
        const std::string name = entry.at("name").get<std::string>();
        const float angle_deg = entry.at("angleDeg").get<float>();
        const std::string dir = entry.at("direction").get<std::string>();
        if (dir != "CW" && dir != "CCW") {
            throw std::runtime_error("Invalid rotor direction for " + name + ": " + dir);
        }

        float rad = std::fmod(angle_deg * kDegToRad, kTwoPi);
        if (rad < 0.0f) rad += kTwoPi;

        cfg.names.push_back(name);
        cfg.initial_angles_rad.push_back(rad);
        cfg.directions.push_back(dir == "CCW" ? 1.0f : -1.0f);
    }
    return cfg;
}

struct SimSnapshot {
    uint64_t revision = 0;
    double time_sec = 0.0;
    bool playing = false;
    std::string gpu_name;
    std::vector<float> rpms;
    std::vector<float> angles_rad;
    DroneMassProperties mass;
};

struct SharedState {
    std::mutex mutex;
    std::condition_variable cv;

    // Commands written by the WebSocket thread, read by the CUDA sim thread.
    bool stop_requested = false;
    bool playing = false;
    bool rpms_dirty = true;
    std::vector<float> commanded_rpms;

    // Published snapshot written by the CUDA sim thread (and on command updates),
    // read by the WebSocket thread.
    SimSnapshot snapshot;

    void init(const RotorConfig& cfg,
              const DroneMassProperties& mass,
              const std::string& gpu_name,
              float default_rpm) {
        std::lock_guard<std::mutex> lock(mutex);
        commanded_rpms.assign(cfg.names.size(), default_rpm);
        rpms_dirty = true;
        snapshot.revision = 1;
        snapshot.time_sec = 0.0;
        snapshot.playing = false;
        snapshot.gpu_name = gpu_name;
        snapshot.rpms = commanded_rpms;
        snapshot.angles_rad = cfg.initial_angles_rad;
        snapshot.mass = mass;
    }

    void set_playing(bool value) {
        {
            std::lock_guard<std::mutex> lock(mutex);
            if (playing == value) return;
            playing = value;
            snapshot.playing = value;
            snapshot.revision++;
        }
        cv.notify_all();
    }

    bool set_rpm(size_t index, float rpm) {
        if (!std::isfinite(rpm) || rpm < 0.0f) return false;
        {
            std::lock_guard<std::mutex> lock(mutex);
            if (index >= commanded_rpms.size()) return false;
            commanded_rpms[index] = rpm;
            rpms_dirty = true;
            snapshot.rpms[index] = rpm;
            snapshot.revision++;
        }
        cv.notify_all();
        return true;
    }

    bool set_rpms(const std::vector<float>& rpms) {
        for (float value : rpms) {
            if (!std::isfinite(value) || value < 0.0f) return false;
        }
        {
            std::lock_guard<std::mutex> lock(mutex);
            if (rpms.size() != commanded_rpms.size()) return false;
            commanded_rpms = rpms;
            rpms_dirty = true;
            snapshot.rpms = rpms;
            snapshot.revision++;
        }
        cv.notify_all();
        return true;
    }

    void request_stop() {
        {
            std::lock_guard<std::mutex> lock(mutex);
            stop_requested = true;
        }
        cv.notify_all();
    }

    SimSnapshot read_snapshot() {
        std::lock_guard<std::mutex> lock(mutex);
        return snapshot;
    }
};
