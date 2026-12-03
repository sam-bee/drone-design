#include "physics_kernel.cuh"
#include "state.hpp"

#include <atomic>
#include <chrono>
#include <cmath>
#include <iostream>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

namespace {

constexpr double kTwoPi = 6.28318530717958647692;
constexpr double kDegToRad = 3.14159265358979323846 / 180.0;
constexpr double kRadPerSecToRpm = 60.0 / kTwoPi;

double wrap_rad(double angle) {
    double r = std::fmod(angle, kTwoPi);
    return r < 0.0 ? r + kTwoPi : r;
}

double angular_diff(double a, double b) {
    double d = std::fabs(wrap_rad(a) - wrap_rad(b));
    return d > kTwoPi * 0.5 ? kTwoPi - d : d;
}

void check(bool cond, const std::string& msg) {
    if (!cond) {
        throw std::runtime_error("Physics test failed: " + msg);
    }
}

void check_near(double actual, double expected, double tol, const std::string& label) {
    if (std::fabs(actual - expected) > tol) {
        throw std::runtime_error(
            "Physics test failed (" + label + "): got " + std::to_string(actual) +
            ", expected " + std::to_string(expected) + " (+/-" + std::to_string(tol) + ")");
    }
}

PhysicsBodyConfig make_unit_body(double mass_kg, double ixx, double iyy, double izz) {
    PhysicsBodyConfig cfg;
    cfg.mass_kg = mass_kg;
    cfg.gravity_mps2 = 9.81;
    cfg.cg_cad_m = {0.0, 0.0, 0.05};
    cfg.inertia_kg_m2 = {
        ixx, 0.0, 0.0,
        0.0, iyy, 0.0,
        0.0, 0.0, izz,
    };
    cfg.contact_points_cad_m = {
        {-0.05, -0.05, 0.0},
        {-0.05,  0.05, 0.0},
        { 0.05, -0.05, 0.0},
        { 0.05,  0.05, 0.0},
    };
    cfg.air_linear_damping = 0.0;
    cfg.air_angular_damping = 0.0;
    return cfg;
}

void test_rotor_angles() {
    PhysicsBodyConfig cfg = make_unit_body(1.0, 0.01, 0.01, 0.02);
    const std::vector<double> init_deg = {0.0, 60.0, 120.0, 180.0, 240.0, 300.0};
    const std::vector<double> dirs = {1.0, -1.0, 1.0, -1.0, 1.0, -1.0};
    for (size_t i = 0; i < 6; ++i) {
        PhysicsRotorSpec r;
        r.pivot_cad_m = {0.0, 0.0, 0.05};
        r.initial_angle_rad = init_deg[i] * kDegToRad;
        r.direction = dirs[i];
        r.k_thrust = 0.0;
        r.k_torque = 0.0;
        cfg.rotors.push_back(r);
    }

    CudaPhysicsEngine engine(cfg);
    std::cout << "Running CUDA 6-DOF physics tests on " << engine.gpu_name() << std::endl;

    engine.set_rpms({0.0f, 7.5f, 0.0f, 0.0f, 20.0f, 0.0f});
    RigidBodyState st;
    for (int i = 0; i < 100; ++i) {
        engine.step(0.005, 10, st);
    }

    const std::vector<double> expected_deg = {0.0, 37.5, 120.0, 180.0, 300.0, 300.0};
    for (size_t i = 0; i < expected_deg.size(); ++i) {
        const double diff = angular_diff(st.rotor_angles_rad[i], expected_deg[i] * kDegToRad);
        check(diff < 1e-4, "Rotor " + std::to_string(i) + " angle diff " + std::to_string(diff));
    }
}

void test_v01_gravity_hover_and_ground() {
    // V01a: Gravity-only free fall from z = 5 m matches z0 - 0.5*g*t^2.
    PhysicsBodyConfig cfg = make_unit_body(1.0, 0.01, 0.01, 0.02);
    PhysicsRotorSpec r1;
    r1.pivot_cad_m = {0.0, 0.0, 0.05};  // thrust line through CG
    r1.direction = 1.0;
    r1.k_thrust = 1e-5;
    r1.k_torque = 0.0;
    cfg.rotors.push_back(r1);

    CudaPhysicsEngine engine(cfg);
    engine.set_pose({0.0, 0.0, 5.0}, {0.0, 0.0, 0.0}, {1.0, 0.0, 0.0, 0.0}, {0.0, 0.0, 0.0});
    engine.set_rpms({0.0f});

    RigidBodyState st;
    for (int i = 0; i < 100; ++i) {
        engine.step(0.005, 10, st);  // 0.5 s total
    }
    const double t = 0.5;
    check_near(st.pos_cg_m[2], 5.0 - 0.5 * 9.81 * t * t, 1e-9, "V01a free-fall z");
    check_near(st.vel_cg_mps[2], -9.81 * t, 1e-9, "V01a free-fall vz");
    check(!st.in_ground_contact, "V01a should not be in ground contact at high altitude");

    // V01b: Upward thrust equal to weight (9.81 N) through CG gives zero acceleration.
    const float hover_rpm = static_cast<float>(std::sqrt(9.81 / r1.k_thrust) * kRadPerSecToRpm);
    engine.reset();
    engine.set_pose({0.0, 0.0, 5.0}, {0.0, 0.0, 0.0}, {1.0, 0.0, 0.0, 0.0}, {0.0, 0.0, 0.0});
    engine.set_rpms({hover_rpm});
    for (int i = 0; i < 100; ++i) {
        engine.step(0.005, 10, st);
    }
    check_near(st.thrust_total_n, 9.81, 1e-3, "V01b hover thrust");
    check_near(st.pos_cg_m[2], 5.0, 1e-4, "V01b hover altitude");
    check_near(st.vel_cg_mps[2], 0.0, 1e-4, "V01b hover vz");

    // V01c: Drop from 0.5 m with horizontal drift; ground contact arrests fall, balances weight,
    // and ground friction damps horizontal sliding.
    engine.reset();
    engine.set_pose({0.0, 0.0, 0.55}, {0.4, -0.3, 0.0}, {1.0, 0.0, 0.0, 0.0}, {0.0, 0.0, 0.0});
    engine.set_rpms({0.0f});
    for (int i = 0; i < 240; ++i) {
        engine.step(0.005, 10, st);  // 1.2 s total
    }
    check(st.in_ground_contact, "V01c body should rest on ground after drop");
    check_near(st.ground_force_world_n[2], 9.81, 0.05, "V01c ground reaction equals weight");
    check(std::fabs(st.pos_origin_m[2]) < 1e-3, "V01c static penetration should be sub-millimetre");
    check(std::fabs(st.vel_cg_mps[2]) < 1e-3, "V01c vertical velocity should settle near zero");
    check(std::hypot(st.vel_cg_mps[0], st.vel_cg_mps[1]) < 1e-2,
          "V01c ground friction should damp horizontal sliding");
}

void test_v02_off_centre_moment() {
    // V02: Apply F = (0, 0, 2) N at r = (0.3, 0, 0) m from CG -> M = (0, -0.6, 0) N*m,
    // initial angular acceleration alpha_y = -0.6 / I_yy.
    constexpr double kIyy = 0.02;
    PhysicsBodyConfig cfg = make_unit_body(1.0, 0.01, kIyy, 0.03);
    cfg.gravity_mps2 = 0.0;
    PhysicsRotorSpec r;
    r.pivot_cad_m = {0.3, 0.0, 0.05};
    r.direction = 1.0;
    r.k_thrust = 1e-5;
    r.k_torque = 0.0;
    cfg.rotors.push_back(r);

    CudaPhysicsEngine engine(cfg);
    engine.set_pose({0.0, 0.0, 5.0}, {0.0, 0.0, 0.0}, {1.0, 0.0, 0.0, 0.0}, {0.0, 0.0, 0.0});
    const float rpm = static_cast<float>(std::sqrt(2.0 / r.k_thrust) * kRadPerSecToRpm);
    engine.set_rpms({rpm});

    RigidBodyState st;
    constexpr double kDt = 0.005;
    engine.step(kDt, 10, st);
    check_near(st.torque_body_nm[0], 0.0, 1e-6, "V02 tau_x");
    check_near(st.torque_body_nm[1], -0.6, 1e-3, "V02 tau_y");
    check_near(st.torque_body_nm[2], 0.0, 1e-6, "V02 tau_z");
    check_near(st.omega_body_rad_s[1] / kDt, -0.6 / kIyy, 0.1, "V02 alpha_y");
}

void test_v04_reaction_torque() {
    // V04: Opposite-handed rotors at equal RPM cancel reaction torque;
    // unbalanced CCW spins body CW (-Z) and unbalanced CW spins body CCW (+Z).
    constexpr double kIzz = 0.02;
    constexpr double kQ = 1e-7;
    PhysicsBodyConfig cfg = make_unit_body(1.0, 0.01, 0.01, kIzz);
    cfg.gravity_mps2 = 0.0;

    PhysicsRotorSpec ccw;
    ccw.pivot_cad_m = {0.0, 0.0, 0.05};
    ccw.direction = 1.0;
    ccw.k_thrust = 0.0;
    ccw.k_torque = kQ;

    PhysicsRotorSpec cw = ccw;
    cw.direction = -1.0;
    cfg.rotors = {ccw, cw};

    CudaPhysicsEngine engine(cfg);
    engine.set_pose({0.0, 0.0, 5.0}, {0.0, 0.0, 0.0}, {1.0, 0.0, 0.0, 0.0}, {0.0, 0.0, 0.0});

    // Equal RPM -> exact torque cancellation.
    engine.set_rpms({10000.0f, 10000.0f});
    RigidBodyState st;
    engine.step(0.05, 50, st);
    check_near(st.torque_body_nm[2], 0.0, 1e-12, "V04 cancelled yaw torque");
    check_near(st.omega_body_rad_s[2], 0.0, 1e-12, "V04 cancelled yaw rate");

    // Only CCW spinning -> negative (-Z, CW) body reaction torque.
    const double omega_rotor = 10000.0 * kTwoPi / 60.0;
    const double expected_tau = -kQ * omega_rotor * omega_rotor;
    engine.reset();
    engine.set_pose({0.0, 0.0, 5.0}, {0.0, 0.0, 0.0}, {1.0, 0.0, 0.0, 0.0}, {0.0, 0.0, 0.0});
    engine.set_rpms({10000.0f, 0.0f});
    engine.step(0.05, 50, st);
    check_near(st.torque_body_nm[2], expected_tau, 1e-6, "V04 CCW reaction torque");
    check_near(st.omega_body_rad_s[2], (expected_tau / kIzz) * 0.05, 1e-5, "V04 CCW yaw rate");

    // Only CW spinning -> positive (+Z, CCW) body reaction torque.
    engine.reset();
    engine.set_pose({0.0, 0.0, 5.0}, {0.0, 0.0, 0.0}, {1.0, 0.0, 0.0, 0.0}, {0.0, 0.0, 0.0});
    engine.set_rpms({0.0f, 10000.0f});
    engine.step(0.05, 50, st);
    check_near(st.torque_body_nm[2], -expected_tau, 1e-6, "V04 CW reaction torque");
    check_near(st.omega_body_rad_s[2], (-expected_tau / kIzz) * 0.05, 1e-5, "V04 CW yaw rate");
}

void test_manifest_lock() {
    // Verify load_compiled_manifests takes a shared flock on /compiled matching
    // cad/export-design.sh's exclusive lock so concurrent exports cannot mix revisions.
    const int lock_fd = ::open("/compiled", O_RDONLY | O_DIRECTORY);
    check(lock_fd >= 0, "Could not open /compiled to test shared flock");
    check(::flock(lock_fd, LOCK_EX) == 0, "Could not acquire exclusive flock on /compiled");

    std::atomic<bool> started{false};
    std::atomic<bool> finished{false};
    CompiledManifests loaded;
    std::exception_ptr worker_err;
    std::thread reader([&]() {
        started.store(true);
        try {
            loaded = load_compiled_manifests("/compiled");
        } catch (...) {
            worker_err = std::current_exception();
        }
        finished.store(true);
    });

    while (!started.load()) {
        std::this_thread::sleep_for(std::chrono::milliseconds(5));
    }
    std::this_thread::sleep_for(std::chrono::milliseconds(60));
    check(!finished.load(), "load_compiled_manifests did not wait for exclusive /compiled flock");

    ::close(lock_fd);
    reader.join();
    if (worker_err) std::rethrow_exception(worker_err);
    check(finished.load(), "load_compiled_manifests did not finish after flock release");
    check(!loaded.rotors.names.empty() && loaded.mass.loaded,
          "Locked manifest read returned incomplete manifests");
}

void test_exported_hexacopter_physics() {
    const CompiledManifests manifests = load_compiled_manifests("/compiled");
    const RotorConfig& rotors = manifests.rotors;
    const DroneMassProperties& mass = manifests.mass;

    PhysicsBodyConfig cfg = build_physics_config(rotors, mass);
    CudaPhysicsEngine engine(cfg);

    // 1. At low preview RPM (30 RPM), aircraft rests stably on the ground on its landing feet.
    engine.set_rpms(std::vector<float>(rotors.names.size(), 30.0f));
    RigidBodyState st;
    for (int i = 0; i < 60; ++i) {
        engine.step(0.005, 10, st);  // 0.3 s
    }
    check(st.in_ground_contact, "Resting hexacopter should stay in ground contact at 30 RPM");
    check_near(st.ground_force_world_n[2], mass.weight_n, 0.05, "Resting hexacopter ground reaction");
    check(std::fabs(st.pos_origin_m[2]) < 1e-3, "Resting hexacopter should not sink into ground");

    // 2. Compute hover RPM directly from exported weight and thrust coefficients, then spin
    //    at 1.15x hover RPM and verify liftoff and exact CG-offset pitch/roll moment.
    double sum_kt = 0.0;
    for (double kt : rotors.thrust_coeffs) sum_kt += kt;
    const double hover_rpm = std::sqrt(mass.weight_n / sum_kt) * kRadPerSecToRpm;
    const float climb_rpm = static_cast<float>(hover_rpm * 1.15);

    engine.reset();
    engine.set_rpms(std::vector<float>(rotors.names.size(), climb_rpm));
    engine.step(0.005, 10, st);
    check(st.thrust_total_n > mass.weight_n, "1.15x hover RPM must exceed aircraft weight");

    // Compute exact expected net body thrust moment from rotor pivots relative to exported CG.
    double expected_tau_x = 0.0;
    double expected_tau_y = 0.0;
    const double omega_climb = static_cast<double>(climb_rpm) * kTwoPi / 60.0;
    for (size_t i = 0; i < rotors.names.size(); ++i) {
        const double t_i = rotors.thrust_coeffs[i] * omega_climb * omega_climb;
        const double rx = (rotors.pivots_mm[i][0] - mass.cg_mm[0]) / 1000.0;
        const double ry = (rotors.pivots_mm[i][1] - mass.cg_mm[1]) / 1000.0;
        expected_tau_x += ry * t_i;
        expected_tau_y -= rx * t_i;
    }
    check_near(st.torque_body_nm[0], expected_tau_x, 1e-4, "Exported hexacopter uniform-thrust tau_x");
    check_near(st.torque_body_nm[1], expected_tau_y, 1e-4, "Exported hexacopter uniform-thrust tau_y");

    for (int i = 0; i < 39; ++i) {
        engine.step(0.005, 10, st);  // 0.2 s total
    }
    check(!st.in_ground_contact, "Hexacopter should lift off ground at 1.15x hover RPM");
    check(st.pos_cg_m[2] > mass.cg_mm[2] / 1000.0 + 0.01, "Hexacopter CG should climb during liftoff");
}

}  // namespace

int main() {
    try {
        test_rotor_angles();
        test_v01_gravity_hover_and_ground();
        test_v02_off_centre_moment();
        test_v04_reaction_torque();
        test_manifest_lock();
        test_exported_hexacopter_physics();
        std::cout << "All CUDA 6-DOF physics tests passed." << std::endl;
        return 0;
    } catch (const std::exception& ex) {
        std::cerr << ex.what() << std::endl;
        return 1;
    }
}
