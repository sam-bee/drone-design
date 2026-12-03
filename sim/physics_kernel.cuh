#pragma once

#include <array>
#include <string>
#include <vector>

struct PhysicsRotorSpec {
    std::array<double, 3> pivot_cad_m = {0.0, 0.0, 0.0};
    double initial_angle_rad = 0.0;
    double direction = 1.0;  // +1.0 for CCW, -1.0 for CW about +Z
    double k_thrust = 0.0;   // N / (rad/s)^2
    double k_torque = 0.0;   // N*m / (rad/s)^2
};

struct PhysicsBodyConfig {
    double mass_kg = 0.0;
    double gravity_mps2 = 9.81;
    std::array<double, 3> cg_cad_m = {0.0, 0.0, 0.0};
    // 3x3 row-major symmetric inertia tensor about the CG in CAD/body axes (kg*m^2).
    std::array<double, 9> inertia_kg_m2 = {0.0};
    std::vector<PhysicsRotorSpec> rotors;
    std::vector<std::array<double, 3>> contact_points_cad_m;

    double ground_z_m = 0.0;
    // Negative values select mass-scaled defaults inside CudaPhysicsEngine.
    double ground_stiffness_n_per_m = -1.0;
    double ground_damping_n_s_per_m = -1.0;
    double ground_friction_coeff = 0.8;
    double ground_tangential_damping_n_s_per_m = -1.0;
    double air_linear_damping = -1.0;
    double air_angular_damping = -1.0;
};

struct RigidBodyState {
    double time_sec = 0.0;
    std::array<double, 3> pos_cg_m = {0.0, 0.0, 0.0};
    std::array<double, 3> pos_origin_m = {0.0, 0.0, 0.0};
    std::array<double, 3> vel_cg_mps = {0.0, 0.0, 0.0};
    // Unit quaternion [w, x, y, z] rotating body frame -> world frame.
    std::array<double, 4> quat = {1.0, 0.0, 0.0, 0.0};
    std::array<double, 3> omega_body_rad_s = {0.0, 0.0, 0.0};
    std::array<double, 3> force_world_n = {0.0, 0.0, 0.0};
    std::array<double, 3> torque_body_nm = {0.0, 0.0, 0.0};
    std::array<double, 3> ground_force_world_n = {0.0, 0.0, 0.0};
    double thrust_total_n = 0.0;
    bool in_ground_contact = false;
    std::vector<float> rotor_angles_rad;
};

struct DevicePhysicsConfig;
struct DevicePhysicsState;
struct DevicePhysicsRotor;

class CudaPhysicsEngine {
public:
    explicit CudaPhysicsEngine(const PhysicsBodyConfig& cfg);
    ~CudaPhysicsEngine();

    CudaPhysicsEngine(const CudaPhysicsEngine&) = delete;
    CudaPhysicsEngine& operator=(const CudaPhysicsEngine&) = delete;

    void set_rpms(const std::vector<float>& rpms);
    void reset();
    void set_pose(const std::array<double, 3>& pos_cg_m,
                  const std::array<double, 3>& vel_cg_mps,
                  const std::array<double, 4>& quat,
                  const std::array<double, 3>& omega_body_rad_s);
    void read_state(RigidBodyState& out_state) const;
    void step(double dt_seconds, int substeps, RigidBodyState& out_state);

    const std::string& gpu_name() const { return gpu_name_; }
    int rotor_count() const { return rotor_count_; }

private:
    void copy_state_to_host(RigidBodyState& out_state) const;

    int rotor_count_ = 0;
    int contact_count_ = 0;
    std::string gpu_name_;
    std::array<double, 3> initial_cg_cad_m_ = {0.0, 0.0, 0.0};
    std::vector<double> initial_rotor_angles_rad_;

    DevicePhysicsConfig* d_config_ = nullptr;
    DevicePhysicsState* d_state_ = nullptr;
    DevicePhysicsRotor* d_rotors_ = nullptr;
    double* d_rotor_angles_ = nullptr;
    double* d_rotor_rpms_ = nullptr;
    double* d_contacts_ = nullptr;  // 3 doubles per contact point (offset from CG in body frame)
};
