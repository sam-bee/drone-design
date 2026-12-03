#pragma once

#include "physics_kernel.cuh"

#include <array>
#include <cerrno>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <cstring>
#include <fcntl.h>
#include <fstream>
#include <mutex>
#include <stdexcept>
#include <string>
#include <sys/file.h>
#include <unistd.h>
#include <vector>

#include <nlohmann/json.hpp>

struct DroneMassProperties {
    bool loaded = false;
    double mass_kg = 0.0;
    double gravity_mps2 = 9.81;
    double weight_n = 0.0;
    std::array<double, 3> cg_mm = {0.0, 0.0, 0.0};
    std::array<double, 9> inertia_kg_m2 = {0.0};
    std::vector<std::array<double, 3>> contact_points_mm;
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

    const auto& inertia = doc.at("inertiaTensorKgM2");
    if (!inertia.is_array() || inertia.size() != 3) {
        throw std::runtime_error("Invalid inertiaTensorKgM2 in mass file: " + path);
    }

    DroneMassProperties props;
    props.loaded = true;
    props.mass_kg = total_mass_g / 1000.0;
    props.gravity_mps2 = gravity_mps2;
    props.weight_n = weight_n;
    for (size_t i = 0; i < 3; ++i) {
        props.cg_mm[i] = cg.at(i).get<double>();
        const auto& row = inertia.at(i);
        if (!row.is_array() || row.size() != 3) {
            throw std::runtime_error("Invalid inertiaTensorKgM2 row in mass file: " + path);
        }
        for (size_t j = 0; j < 3; ++j) {
            const double val = row.at(j).get<double>();
            if (!std::isfinite(val)) {
                throw std::runtime_error("Non-finite inertia entry in mass file: " + path);
            }
            props.inertia_kg_m2[3 * i + j] = val;
        }
    }

    if (doc.contains("contactPointsMm")) {
        const auto& contacts = doc.at("contactPointsMm");
        if (!contacts.is_array()) {
            throw std::runtime_error("Invalid contactPointsMm in mass file: " + path);
        }
        for (const auto& pt : contacts) {
            if (!pt.is_array() || pt.size() != 3) {
                throw std::runtime_error("Invalid contact point in mass file: " + path);
            }
            std::array<double, 3> p{};
            for (size_t i = 0; i < 3; ++i) {
                p[i] = pt.at(i).get<double>();
                if (!std::isfinite(p[i])) {
                    throw std::runtime_error("Non-finite contact point in mass file: " + path);
                }
            }
            props.contact_points_mm.push_back(p);
        }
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
    std::vector<std::array<double, 3>> pivots_mm;
    std::vector<float> initial_angles_rad;
    std::vector<float> directions;  // +1.0f for CCW, -1.0f for CW
    std::vector<double> thrust_coeffs;
    std::vector<double> torque_coeffs;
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
        const auto& pivot = entry.at("pivot");
        if (!pivot.is_array() || pivot.size() != 3) {
            throw std::runtime_error("Invalid pivot for rotor " + name);
        }
        std::array<double, 3> p{};
        for (size_t i = 0; i < 3; ++i) {
            p[i] = pivot.at(i).get<double>();
            if (!std::isfinite(p[i])) {
                throw std::runtime_error("Non-finite pivot coordinate for rotor " + name);
            }
        }
        const double kt = entry.at("thrustCoeffNPerRadS2").get<double>();
        const double kq = entry.at("torqueCoeffNmPerRadS2").get<double>();
        if (!std::isfinite(kt) || kt < 0.0 || !std::isfinite(kq) || kq < 0.0) {
            throw std::runtime_error("Invalid thrust/torque coefficients for rotor " + name);
        }

        float rad = std::fmod(angle_deg * kDegToRad, kTwoPi);
        if (rad < 0.0f) rad += kTwoPi;

        cfg.names.push_back(name);
        cfg.pivots_mm.push_back(p);
        cfg.initial_angles_rad.push_back(rad);
        cfg.directions.push_back(dir == "CCW" ? 1.0f : -1.0f);
        cfg.thrust_coeffs.push_back(kt);
        cfg.torque_coeffs.push_back(kq);
    }
    return cfg;
}

inline PhysicsBodyConfig build_physics_config(const RotorConfig& rotors, const DroneMassProperties& mass) {
    if (!mass.loaded) {
        throw std::runtime_error("Cannot build rigid-body physics config without model.mass.json.");
    }

    PhysicsBodyConfig cfg;
    cfg.mass_kg = mass.mass_kg;
    cfg.gravity_mps2 = mass.gravity_mps2;
    for (size_t a = 0; a < 3; ++a) {
        cfg.cg_cad_m[a] = mass.cg_mm[a] / 1000.0;
    }
    cfg.inertia_kg_m2 = mass.inertia_kg_m2;

    cfg.rotors.reserve(rotors.names.size());
    for (size_t i = 0; i < rotors.names.size(); ++i) {
        PhysicsRotorSpec r;
        for (size_t a = 0; a < 3; ++a) {
            r.pivot_cad_m[a] = rotors.pivots_mm[i][a] / 1000.0;
        }
        r.initial_angle_rad = static_cast<double>(rotors.initial_angles_rad[i]);
        r.direction = static_cast<double>(rotors.directions[i]);
        r.k_thrust = rotors.thrust_coeffs[i];
        r.k_torque = rotors.torque_coeffs[i];
        cfg.rotors.push_back(r);
    }

    cfg.contact_points_cad_m.reserve(mass.contact_points_mm.size());
    for (const auto& pt : mass.contact_points_mm) {
        cfg.contact_points_cad_m.push_back({pt[0] / 1000.0, pt[1] / 1000.0, pt[2] / 1000.0});
    }
    return cfg;
}

struct CompiledManifests {
    RotorConfig rotors;
    DroneMassProperties mass;
};

// Take a shared flock on the compiled directory matching cad/export-design.sh's
// exclusive flock so startup cannot combine files from two different CAD revisions.
inline CompiledManifests load_compiled_manifests(const std::string& compiled_dir,
                                                 const std::string& rotor_file = "model.rotors.json",
                                                 const std::string& mass_file = "model.mass.json") {
    const int dir_fd = ::open(compiled_dir.c_str(), O_RDONLY | O_DIRECTORY);
    if (dir_fd < 0) {
        throw std::runtime_error("Could not open compiled directory " + compiled_dir +
                                 ": " + std::strerror(errno));
    }
    struct FdGuard {
        int fd;
        ~FdGuard() { ::close(fd); }
    } guard{dir_fd};

    while (::flock(dir_fd, LOCK_SH) < 0) {
        if (errno != EINTR) {
            throw std::runtime_error("Could not acquire shared lock on " + compiled_dir +
                                     ": " + std::strerror(errno));
        }
    }

    CompiledManifests manifests;
    manifests.rotors = load_rotor_config(compiled_dir + "/" + rotor_file);
    manifests.mass = load_mass_properties(compiled_dir + "/" + mass_file);
    if (!manifests.mass.loaded) {
        throw std::runtime_error("Missing compiled mass manifest: " + compiled_dir + "/" + mass_file);
    }
    return manifests;
}

struct SimSnapshot {
    uint64_t revision = 0;
    double time_sec = 0.0;
    bool playing = false;
    std::string gpu_name;
    // Rotor RPMs actually applied to produce this completed step's forces, pose and angles.
    std::vector<float> rpms;
    // Pending commanded RPMs queued for the next physics step, kept separate from rpms
    // so incoming commands cannot contradict a completed step's telemetry.
    std::vector<float> commanded_rpms;
    std::vector<float> angles_rad;
    DroneMassProperties mass;
    std::array<double, 3> pos_origin_mm = {0.0, 0.0, 0.0};
    std::array<double, 3> pos_cg_mm = {0.0, 0.0, 0.0};
    std::array<double, 4> quat = {1.0, 0.0, 0.0, 0.0};
    std::array<double, 3> vel_cg_mps = {0.0, 0.0, 0.0};
    std::array<double, 3> omega_body_rad_s = {0.0, 0.0, 0.0};
    double thrust_total_n = 0.0;
    double ground_reaction_n = 0.0;
    bool in_ground_contact = false;
};

struct SharedState {
    std::mutex mutex;
    std::condition_variable cv;

    // Pending command inbox written by the WebSocket thread, consumed by the CUDA physics thread.
    bool stop_requested = false;
    bool playing_requested = false;
    bool playing_dirty = false;
    bool rpms_dirty = false;
    bool reset_requested = false;
    std::vector<float> commanded_rpms;

    // Completed-step snapshot owned exclusively by the CUDA physics thread after init().
    // The WebSocket thread only reads snapshots via read_snapshot().
    SimSnapshot snapshot;

    void init(const RotorConfig& cfg,
              const DroneMassProperties& mass,
              const std::string& gpu_name,
              float default_rpm) {
        std::lock_guard<std::mutex> lock(mutex);
        stop_requested = false;
        playing_requested = false;
        playing_dirty = false;
        rpms_dirty = false;
        reset_requested = false;
        commanded_rpms.assign(cfg.names.size(), default_rpm);

        snapshot.revision = 1;
        snapshot.time_sec = 0.0;
        snapshot.playing = false;
        snapshot.gpu_name = gpu_name;
        snapshot.rpms.assign(cfg.names.size(), 0.0f);
        snapshot.commanded_rpms = commanded_rpms;
        snapshot.angles_rad = cfg.initial_angles_rad;
        snapshot.mass = mass;
        snapshot.pos_origin_mm = {0.0, 0.0, 0.0};
        snapshot.pos_cg_mm = mass.cg_mm;
        snapshot.quat = {1.0, 0.0, 0.0, 0.0};
        snapshot.vel_cg_mps = {0.0, 0.0, 0.0};
        snapshot.omega_body_rad_s = {0.0, 0.0, 0.0};
        snapshot.thrust_total_n = 0.0;
        snapshot.ground_reaction_n = 0.0;
        snapshot.in_ground_contact = false;
    }

    // Called exclusively by the CUDA physics thread after a completed step or reset.
    void publish_step(const RigidBodyState& body,
                      const std::vector<float>& applied_rpms,
                      bool is_playing) {
        std::lock_guard<std::mutex> lock(mutex);
        snapshot.playing = is_playing;
        snapshot.time_sec = body.time_sec;
        snapshot.rpms = applied_rpms;
        snapshot.commanded_rpms = commanded_rpms;
        snapshot.angles_rad = body.rotor_angles_rad;
        for (size_t a = 0; a < 3; ++a) {
            snapshot.pos_origin_mm[a] = body.pos_origin_m[a] * 1000.0;
            snapshot.pos_cg_mm[a] = body.pos_cg_m[a] * 1000.0;
            snapshot.vel_cg_mps[a] = body.vel_cg_mps[a];
            snapshot.omega_body_rad_s[a] = body.omega_body_rad_s[a];
        }
        snapshot.quat = body.quat;
        snapshot.thrust_total_n = body.thrust_total_n;
        snapshot.ground_reaction_n = body.ground_force_world_n[2];
        snapshot.in_ground_contact = body.in_ground_contact;
        snapshot.revision++;
    }

    // Called exclusively by the CUDA physics thread when paused or when pending commands
    // change without advancing physics, keeping completed-step forces/pose/rpms intact.
    void publish_control_state(bool is_playing) {
        std::lock_guard<std::mutex> lock(mutex);
        if (snapshot.playing == is_playing && snapshot.commanded_rpms == commanded_rpms) {
            return;
        }
        snapshot.playing = is_playing;
        snapshot.commanded_rpms = commanded_rpms;
        snapshot.revision++;
    }

    void set_playing(bool value) {
        {
            std::lock_guard<std::mutex> lock(mutex);
            if (playing_requested == value) return;
            playing_requested = value;
            playing_dirty = true;
        }
        cv.notify_all();
    }

    void request_reset() {
        {
            std::lock_guard<std::mutex> lock(mutex);
            reset_requested = true;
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
