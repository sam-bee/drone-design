#include "physics_kernel.cuh"

#include <cuda_runtime.h>

#include <cmath>
#include <cstring>
#include <stdexcept>
#include <string>
#include <vector>

struct DevicePhysicsConfig {
    double mass_kg;
    double inv_mass_kg;
    double gravity_mps2;
    double cg_cad_m[3];
    double inertia[9];
    double inertia_inv[9];
    double ground_z_m;
    double ground_k;
    double ground_c;
    double ground_mu;
    double ground_ct;
    double air_lin_damping;
    double air_ang_damping;
    int rotor_count;
    int contact_count;
};

struct DevicePhysicsState {
    double time_sec;
    double pos_cg[3];
    double pos_origin[3];
    double vel_cg[3];
    double quat[4];       // [w, x, y, z], body -> world
    double omega_body[3];
    double force_world[3];
    double torque_body[3];
    double ground_force[3];
    double thrust_total;
    int in_contact;
};

struct DevicePhysicsRotor {
    double offset_from_cg[3];  // body frame, metres
    double direction;          // +1 CCW, -1 CW
    double k_thrust;           // N / (rad/s)^2
    double k_torque;           // N*m / (rad/s)^2
};

namespace {

constexpr double kTwoPi = 6.28318530717958647692;
constexpr double kRpmToRadPerSec = kTwoPi / 60.0;
constexpr int kBlockThreads = 32;

using DeviceConfig = DevicePhysicsConfig;
using DeviceState = DevicePhysicsState;
using DeviceRotor = DevicePhysicsRotor;

void check_cuda(cudaError_t err, const char* context) {
    if (err != cudaSuccess) {
        throw std::runtime_error(std::string(context) + ": " + cudaGetErrorString(err));
    }
}

void invert_symmetric_3x3(const std::array<double, 9>& m, double out_inv[9]) {
    const double a = m[0], b = m[1], c = m[2];
    const double d = m[3], e = m[4], f = m[5];
    const double g = m[6], h = m[7], k = m[8];

    if (std::fabs(b - d) > 1e-9 || std::fabs(c - g) > 1e-9 || std::fabs(f - h) > 1e-9) {
        throw std::invalid_argument("Inertia tensor must be symmetric.");
    }

    const double det2 = a * e - b * d;
    const double c00 = e * k - f * h;
    const double c01 = -(d * k - f * g);
    const double c02 = d * h - e * g;
    const double det = a * c00 + b * c01 + c * c02;

    if (!std::isfinite(det) || a <= 0.0 || det2 <= 0.0 || det <= 1e-18) {
        throw std::invalid_argument("Inertia tensor must be strictly positive definite.");
    }

    const double inv_det = 1.0 / det;
    out_inv[0] = c00 * inv_det;
    out_inv[1] = -(b * k - c * h) * inv_det;
    out_inv[2] = (b * f - c * e) * inv_det;
    out_inv[3] = c01 * inv_det;
    out_inv[4] = (a * k - c * g) * inv_det;
    out_inv[5] = -(a * f - c * d) * inv_det;
    out_inv[6] = c02 * inv_det;
    out_inv[7] = -(a * h - b * g) * inv_det;
    out_inv[8] = (a * e - b * d) * inv_det;
}

__device__ inline void quat_to_rot(const double q[4], double r[9]) {
    const double w = q[0], x = q[1], y = q[2], z = q[3];
    const double xx = x * x, yy = y * y, zz = z * z;
    const double xy = x * y, xz = x * z, yz = y * z;
    const double wx = w * x, wy = w * y, wz = w * z;

    r[0] = 1.0 - 2.0 * (yy + zz);
    r[1] = 2.0 * (xy - wz);
    r[2] = 2.0 * (xz + wy);
    r[3] = 2.0 * (xy + wz);
    r[4] = 1.0 - 2.0 * (xx + zz);
    r[5] = 2.0 * (yz - wx);
    r[6] = 2.0 * (xz - wy);
    r[7] = 2.0 * (yz + wx);
    r[8] = 1.0 - 2.0 * (xx + yy);
}

__device__ inline void mat3_mul_vec(const double m[9], const double v[3], double out[3]) {
    out[0] = m[0] * v[0] + m[1] * v[1] + m[2] * v[2];
    out[1] = m[3] * v[0] + m[4] * v[1] + m[5] * v[2];
    out[2] = m[6] * v[0] + m[7] * v[1] + m[8] * v[2];
}

__device__ inline void mat3_mul_transpose_vec(const double m[9], const double v[3], double out[3]) {
    out[0] = m[0] * v[0] + m[3] * v[1] + m[6] * v[2];
    out[1] = m[1] * v[0] + m[4] * v[1] + m[7] * v[2];
    out[2] = m[2] * v[0] + m[5] * v[1] + m[8] * v[2];
}

__device__ inline void cross3(const double a[3], const double b[3], double out[3]) {
    out[0] = a[1] * b[2] - a[2] * b[1];
    out[1] = a[2] * b[0] - a[0] * b[2];
    out[2] = a[0] * b[1] - a[1] * b[0];
}

__device__ inline void quat_mul(const double a[4], const double b[4], double out[4]) {
    out[0] = a[0] * b[0] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3];
    out[1] = a[0] * b[1] + a[1] * b[0] + a[2] * b[3] - a[3] * b[2];
    out[2] = a[0] * b[2] - a[1] * b[3] + a[2] * b[0] + a[3] * b[1];
    out[3] = a[0] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[0];
}

__device__ inline void quat_integrate(const double q[4], const double omega_body[3], double dt, double out[4]) {
    const double dx = omega_body[0] * dt;
    const double dy = omega_body[1] * dt;
    const double dz = omega_body[2] * dt;
    const double angle = sqrt(dx * dx + dy * dy + dz * dz);

    double dq[4];
    if (angle < 1e-12) {
        dq[0] = 1.0;
        dq[1] = 0.5 * dx;
        dq[2] = 0.5 * dy;
        dq[3] = 0.5 * dz;
    } else {
        const double half = 0.5 * angle;
        const double s = sin(half) / angle;
        dq[0] = cos(half);
        dq[1] = dx * s;
        dq[2] = dy * s;
        dq[3] = dz * s;
    }

    double q_next[4];
    quat_mul(q, dq, q_next);
    const double inv_norm = rsqrt(q_next[0] * q_next[0] + q_next[1] * q_next[1] +
                                  q_next[2] * q_next[2] + q_next[3] * q_next[3]);
    out[0] = q_next[0] * inv_norm;
    out[1] = q_next[1] * inv_norm;
    out[2] = q_next[2] * inv_norm;
    out[3] = q_next[3] * inv_norm;
}

__device__ inline void compute_angular_accel(const DeviceConfig& cfg,
                                             const double omega_b[3],
                                             const double tau_b[3],
                                             double alpha_b[3]) {
    double i_omega[3];
    mat3_mul_vec(cfg.inertia, omega_b, i_omega);
    double gyro[3];
    cross3(omega_b, i_omega, gyro);
    double rhs[3] = {tau_b[0] - gyro[0], tau_b[1] - gyro[1], tau_b[2] - gyro[2]};
    mat3_mul_vec(cfg.inertia_inv, rhs, alpha_b);
}

struct SharedScratch {
    double fx[kBlockThreads];
    double fy[kBlockThreads];
    double fz[kBlockThreads];
    double tx[kBlockThreads];
    double ty[kBlockThreads];
    double tz[kBlockThreads];
    double gx[kBlockThreads];
    double gy[kBlockThreads];
    double gz[kBlockThreads];
    double thrust[kBlockThreads];
    int contact[kBlockThreads];
};

__device__ void evaluate_wrench(int tid,
                                const DeviceConfig& cfg,
                                const DeviceRotor* rotors,
                                const double* rotor_rpms,
                                const double* contacts,
                                const double pos_cg[3],
                                const double vel_cg[3],
                                const double quat[4],
                                const double omega_body[3],
                                SharedScratch& scratch) {
    double r[9];
    quat_to_rot(quat, r);

    double omega_w[3];
    mat3_mul_vec(r, omega_body, omega_w);

    double fx = 0.0, fy = 0.0, fz = 0.0;
    double tx = 0.0, ty = 0.0, tz = 0.0;
    double gx = 0.0, gy = 0.0, gz = 0.0;
    double thrust = 0.0;
    int contact = 0;

    // Parallel rotor thrust and aerodynamic reaction torque contributions.
    for (int i = tid; i < cfg.rotor_count; i += kBlockThreads) {
        const DeviceRotor& rotor = rotors[i];
        const double omega = rotor_rpms[i] * kRpmToRadPerSec;
        const double omega2 = omega * omega;
        const double t_n = rotor.k_thrust * omega2;
        const double q_react = -rotor.direction * rotor.k_torque * omega2;

        // Thrust points along body +Z: R * [0, 0, T]^T is column 2 of R scaled by T.
        fx += r[2] * t_n;
        fy += r[5] * t_n;
        fz += r[8] * t_n;
        thrust += t_n;

        // Thrust moment about CG in body frame: r_b x [0, 0, T]^T = [r_y*T, -r_x*T, 0].
        tx += rotor.offset_from_cg[1] * t_n;
        ty -= rotor.offset_from_cg[0] * t_n;
        tz += q_react;
    }

    // Parallel ground contact points against flat ground z = ground_z_m.
    for (int k = tid; k < cfg.contact_count; k += kBlockThreads) {
        const double r_b[3] = {contacts[3 * k], contacts[3 * k + 1], contacts[3 * k + 2]};
        double r_w[3];
        mat3_mul_vec(r, r_b, r_w);

        const double pz = pos_cg[2] + r_w[2];
        const double depth = cfg.ground_z_m - pz;
        if (depth > 0.0) {
            contact = 1;
            double rot_vel[3];
            cross3(omega_w, r_w, rot_vel);
            const double vx = vel_cg[0] + rot_vel[0];
            const double vy = vel_cg[1] + rot_vel[1];
            const double vz = vel_cg[2] + rot_vel[2];

            const double fn = cfg.ground_k * depth - cfg.ground_c * vz;
            if (fn > 0.0) {
                const double v_tan = hypot(vx, vy);
                const double f_tan_raw = cfg.ground_ct * v_tan;
                const double f_tan_max = cfg.ground_mu * fn;
                const double scale = (f_tan_raw > f_tan_max && f_tan_raw > 0.0)
                                         ? (f_tan_max / f_tan_raw)
                                         : 1.0;

                const double f_w[3] = {
                    -cfg.ground_ct * vx * scale,
                    -cfg.ground_ct * vy * scale,
                    fn,
                };
                fx += f_w[0];
                fy += f_w[1];
                fz += f_w[2];
                gx += f_w[0];
                gy += f_w[1];
                gz += f_w[2];

                double f_b[3];
                mat3_mul_transpose_vec(r, f_w, f_b);
                double tau_c[3];
                cross3(r_b, f_b, tau_c);
                tx += tau_c[0];
                ty += tau_c[1];
                tz += tau_c[2];
            }
        }
    }

    // Gravity and body/air damping added once by thread 0.
    if (tid == 0) {
        fz -= cfg.mass_kg * cfg.gravity_mps2;
        fx -= cfg.air_lin_damping * vel_cg[0];
        fy -= cfg.air_lin_damping * vel_cg[1];
        fz -= cfg.air_lin_damping * vel_cg[2];
        tx -= cfg.air_ang_damping * omega_body[0];
        ty -= cfg.air_ang_damping * omega_body[1];
        tz -= cfg.air_ang_damping * omega_body[2];
    }

    scratch.fx[tid] = fx;
    scratch.fy[tid] = fy;
    scratch.fz[tid] = fz;
    scratch.tx[tid] = tx;
    scratch.ty[tid] = ty;
    scratch.tz[tid] = tz;
    scratch.gx[tid] = gx;
    scratch.gy[tid] = gy;
    scratch.gz[tid] = gz;
    scratch.thrust[tid] = thrust;
    scratch.contact[tid] = contact;
    __syncthreads();

    for (int stride = kBlockThreads / 2; stride > 0; stride >>= 1) {
        if (tid < stride) {
            scratch.fx[tid] += scratch.fx[tid + stride];
            scratch.fy[tid] += scratch.fy[tid + stride];
            scratch.fz[tid] += scratch.fz[tid + stride];
            scratch.tx[tid] += scratch.tx[tid + stride];
            scratch.ty[tid] += scratch.ty[tid + stride];
            scratch.tz[tid] += scratch.tz[tid + stride];
            scratch.gx[tid] += scratch.gx[tid + stride];
            scratch.gy[tid] += scratch.gy[tid + stride];
            scratch.gz[tid] += scratch.gz[tid + stride];
            scratch.thrust[tid] += scratch.thrust[tid + stride];
            scratch.contact[tid] |= scratch.contact[tid + stride];
        }
        __syncthreads();
    }
}

__global__ void step_physics_kernel(const DeviceConfig* d_cfg,
                                    const DeviceRotor* d_rotors,
                                    const double* d_rotor_rpms,
                                    const double* d_contacts,
                                    double* d_rotor_angles,
                                    DeviceState* d_state,
                                    double dt_sub,
                                    int substeps) {
    const int tid = threadIdx.x;

    __shared__ DeviceConfig cfg;
    __shared__ DeviceState st;
    __shared__ double vel_half[3];
    __shared__ double omega_half[3];
    __shared__ SharedScratch scratch;

    if (tid == 0) {
        cfg = *d_cfg;
        st = *d_state;
    }
    __syncthreads();

    for (int s = 0; s < substeps; ++s) {
        // Step rotor angles on-device in parallel across the warp.
        for (int i = tid; i < cfg.rotor_count; i += kBlockThreads) {
            double next = d_rotor_angles[i] +
                          d_rotors[i].direction * d_rotor_rpms[i] * kRpmToRadPerSec * dt_sub;
            next = fmod(next, kTwoPi);
            if (next < 0.0) next += kTwoPi;
            d_rotor_angles[i] = next;
        }

        // Velocity Verlet stage 1: evaluate forces/torques at current state, drift pose.
        evaluate_wrench(tid, cfg, d_rotors, d_rotor_rpms, d_contacts,
                        st.pos_cg, st.vel_cg, st.quat, st.omega_body, scratch);

        if (tid == 0) {
            const double f0[3] = {scratch.fx[0], scratch.fy[0], scratch.fz[0]};
            const double t0[3] = {scratch.tx[0], scratch.ty[0], scratch.tz[0]};
            double alpha0[3];
            compute_angular_accel(cfg, st.omega_body, t0, alpha0);

            for (int a = 0; a < 3; ++a) {
                vel_half[a] = st.vel_cg[a] + 0.5 * dt_sub * f0[a] * cfg.inv_mass_kg;
                omega_half[a] = st.omega_body[a] + 0.5 * dt_sub * alpha0[a];
                st.pos_cg[a] += dt_sub * vel_half[a];
            }
            double q_next[4];
            quat_integrate(st.quat, omega_half, dt_sub, q_next);
            for (int a = 0; a < 4; ++a) st.quat[a] = q_next[a];
        }
        __syncthreads();

        // Velocity Verlet stage 2: re-evaluate at new pose/mid-velocities, finish kick.
        evaluate_wrench(tid, cfg, d_rotors, d_rotor_rpms, d_contacts,
                        st.pos_cg, vel_half, st.quat, omega_half, scratch);

        if (tid == 0) {
            const double f1[3] = {scratch.fx[0], scratch.fy[0], scratch.fz[0]};
            const double t1[3] = {scratch.tx[0], scratch.ty[0], scratch.tz[0]};
            double alpha1[3];
            compute_angular_accel(cfg, omega_half, t1, alpha1);

            for (int a = 0; a < 3; ++a) {
                st.vel_cg[a] = vel_half[a] + 0.5 * dt_sub * f1[a] * cfg.inv_mass_kg;
                st.omega_body[a] = omega_half[a] + 0.5 * dt_sub * alpha1[a];
                st.force_world[a] = f1[a];
                st.torque_body[a] = t1[a];
            }
            st.ground_force[0] = scratch.gx[0];
            st.ground_force[1] = scratch.gy[0];
            st.ground_force[2] = scratch.gz[0];
            st.thrust_total = scratch.thrust[0];
            st.in_contact = scratch.contact[0];
            st.time_sec += dt_sub;
        }
        __syncthreads();
    }

    if (tid == 0) {
        double r[9];
        quat_to_rot(st.quat, r);
        double cg_rot[3];
        mat3_mul_vec(r, cfg.cg_cad_m, cg_rot);
        for (int a = 0; a < 3; ++a) {
            st.pos_origin[a] = st.pos_cg[a] - cg_rot[a];
        }
        *d_state = st;
    }
}

}  // namespace

CudaPhysicsEngine::CudaPhysicsEngine(const PhysicsBodyConfig& cfg)
    : rotor_count_(static_cast<int>(cfg.rotors.size())),
      initial_cg_cad_m_(cfg.cg_cad_m) {
    if (rotor_count_ <= 0) {
        throw std::invalid_argument("Physics config must define at least one rotor.");
    }
    if (!std::isfinite(cfg.mass_kg) || cfg.mass_kg <= 0.0) {
        throw std::invalid_argument("Physics config mass_kg must be positive.");
    }
    if (!std::isfinite(cfg.gravity_mps2) || cfg.gravity_mps2 < 0.0) {
        throw std::invalid_argument("Physics config gravity_mps2 must be non-negative.");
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

    std::vector<std::array<double, 3>> contacts = cfg.contact_points_cad_m;
    if (contacts.empty()) {
        contacts.push_back({cfg.cg_cad_m[0], cfg.cg_cad_m[1], 0.0});
    }
    contact_count_ = static_cast<int>(contacts.size());

    DevicePhysicsConfig h_cfg{};
    h_cfg.mass_kg = cfg.mass_kg;
    h_cfg.inv_mass_kg = 1.0 / cfg.mass_kg;
    h_cfg.gravity_mps2 = cfg.gravity_mps2;
    for (int i = 0; i < 3; ++i) h_cfg.cg_cad_m[i] = cfg.cg_cad_m[i];
    for (int i = 0; i < 9; ++i) h_cfg.inertia[i] = cfg.inertia_kg_m2[i];
    invert_symmetric_3x3(cfg.inertia_kg_m2, h_cfg.inertia_inv);

    const double inertia_trace = cfg.inertia_kg_m2[0] + cfg.inertia_kg_m2[4] + cfg.inertia_kg_m2[8];
    h_cfg.ground_z_m = cfg.ground_z_m;
    h_cfg.ground_k = cfg.ground_stiffness_n_per_m >= 0.0 ? cfg.ground_stiffness_n_per_m : 12000.0 * cfg.mass_kg;
    h_cfg.ground_c = cfg.ground_damping_n_s_per_m >= 0.0 ? cfg.ground_damping_n_s_per_m : 130.0 * cfg.mass_kg;
    h_cfg.ground_mu = cfg.ground_friction_coeff;
    h_cfg.ground_ct = cfg.ground_tangential_damping_n_s_per_m >= 0.0
                          ? cfg.ground_tangential_damping_n_s_per_m
                          : 60.0 * cfg.mass_kg;
    h_cfg.air_lin_damping = cfg.air_linear_damping >= 0.0 ? cfg.air_linear_damping : 0.05 * cfg.mass_kg;
    h_cfg.air_ang_damping = cfg.air_angular_damping >= 0.0 ? cfg.air_angular_damping : 0.002 * inertia_trace;
    h_cfg.rotor_count = rotor_count_;
    h_cfg.contact_count = contact_count_;

    std::vector<DevicePhysicsRotor> h_rotors(static_cast<size_t>(rotor_count_));
    initial_rotor_angles_rad_.resize(static_cast<size_t>(rotor_count_));
    for (int i = 0; i < rotor_count_; ++i) {
        for (int a = 0; a < 3; ++a) {
            h_rotors[i].offset_from_cg[a] = cfg.rotors[i].pivot_cad_m[a] - cfg.cg_cad_m[a];
        }
        h_rotors[i].direction = cfg.rotors[i].direction;
        h_rotors[i].k_thrust = cfg.rotors[i].k_thrust;
        h_rotors[i].k_torque = cfg.rotors[i].k_torque;
        initial_rotor_angles_rad_[i] = cfg.rotors[i].initial_angle_rad;
    }

    std::vector<double> h_contacts(static_cast<size_t>(contact_count_) * 3);
    for (int k = 0; k < contact_count_; ++k) {
        for (int a = 0; a < 3; ++a) {
            h_contacts[3 * k + a] = contacts[k][a] - cfg.cg_cad_m[a];
        }
    }

    try {
        check_cuda(cudaMalloc(&d_config_, sizeof(DevicePhysicsConfig)), "cudaMalloc config");
        check_cuda(cudaMalloc(&d_state_, sizeof(DevicePhysicsState)), "cudaMalloc state");
        check_cuda(cudaMalloc(&d_rotors_, static_cast<size_t>(rotor_count_) * sizeof(DevicePhysicsRotor)),
                   "cudaMalloc rotors");
        check_cuda(cudaMalloc(&d_rotor_angles_, static_cast<size_t>(rotor_count_) * sizeof(double)),
                   "cudaMalloc rotor angles");
        check_cuda(cudaMalloc(&d_rotor_rpms_, static_cast<size_t>(rotor_count_) * sizeof(double)),
                   "cudaMalloc rotor rpms");
        check_cuda(cudaMalloc(&d_contacts_, h_contacts.size() * sizeof(double)), "cudaMalloc contacts");

        check_cuda(cudaMemcpy(d_config_, &h_cfg, sizeof(DevicePhysicsConfig), cudaMemcpyHostToDevice),
                   "cudaMemcpy config");
        check_cuda(cudaMemcpy(d_rotors_, h_rotors.data(),
                              h_rotors.size() * sizeof(DevicePhysicsRotor), cudaMemcpyHostToDevice),
                   "cudaMemcpy rotors");
        check_cuda(cudaMemcpy(d_contacts_, h_contacts.data(),
                              h_contacts.size() * sizeof(double), cudaMemcpyHostToDevice),
                   "cudaMemcpy contacts");
        check_cuda(cudaMemset(d_rotor_rpms_, 0, static_cast<size_t>(rotor_count_) * sizeof(double)),
                   "cudaMemset rotor rpms");

        reset();
    } catch (...) {
        cudaFree(d_config_);
        cudaFree(d_state_);
        cudaFree(d_rotors_);
        cudaFree(d_rotor_angles_);
        cudaFree(d_rotor_rpms_);
        cudaFree(d_contacts_);
        d_config_ = nullptr;
        d_state_ = nullptr;
        d_rotors_ = nullptr;
        d_rotor_angles_ = nullptr;
        d_rotor_rpms_ = nullptr;
        d_contacts_ = nullptr;
        throw;
    }
}

CudaPhysicsEngine::~CudaPhysicsEngine() {
    cudaFree(d_config_);
    cudaFree(d_state_);
    cudaFree(d_rotors_);
    cudaFree(d_rotor_angles_);
    cudaFree(d_rotor_rpms_);
    cudaFree(d_contacts_);
}

void CudaPhysicsEngine::set_rpms(const std::vector<float>& rpms) {
    if (static_cast<int>(rpms.size()) != rotor_count_) {
        throw std::invalid_argument("RPM vector length does not match rotor count.");
    }
    std::vector<double> h_rpms(static_cast<size_t>(rotor_count_));
    for (int i = 0; i < rotor_count_; ++i) {
        h_rpms[i] = static_cast<double>(rpms[i]);
    }
    check_cuda(cudaMemcpy(d_rotor_rpms_, h_rpms.data(),
                          h_rpms.size() * sizeof(double), cudaMemcpyHostToDevice),
               "cudaMemcpy rotor rpms");
}

void CudaPhysicsEngine::reset() {
    DevicePhysicsState h_state{};
    h_state.time_sec = 0.0;
    for (int a = 0; a < 3; ++a) {
        h_state.pos_cg[a] = initial_cg_cad_m_[a];
        h_state.pos_origin[a] = 0.0;
    }
    h_state.quat[0] = 1.0;
    check_cuda(cudaMemcpy(d_state_, &h_state, sizeof(DevicePhysicsState), cudaMemcpyHostToDevice),
               "cudaMemcpy reset state");
    check_cuda(cudaMemcpy(d_rotor_angles_, initial_rotor_angles_rad_.data(),
                          initial_rotor_angles_rad_.size() * sizeof(double), cudaMemcpyHostToDevice),
               "cudaMemcpy reset rotor angles");
}

void CudaPhysicsEngine::set_pose(const std::array<double, 3>& pos_cg_m,
                                 const std::array<double, 3>& vel_cg_mps,
                                 const std::array<double, 4>& quat,
                                 const std::array<double, 3>& omega_body_rad_s) {
    const double qnorm = std::sqrt(quat[0] * quat[0] + quat[1] * quat[1] +
                                   quat[2] * quat[2] + quat[3] * quat[3]);
    if (!std::isfinite(qnorm) || qnorm <= 0.0) {
        throw std::invalid_argument("Pose quaternion must be finite and non-zero.");
    }

    DevicePhysicsState h_state{};
    check_cuda(cudaMemcpy(&h_state, d_state_, sizeof(DevicePhysicsState), cudaMemcpyDeviceToHost),
               "cudaMemcpy state before set_pose");
    for (int a = 0; a < 3; ++a) {
        h_state.pos_cg[a] = pos_cg_m[a];
        h_state.vel_cg[a] = vel_cg_mps[a];
        h_state.omega_body[a] = omega_body_rad_s[a];
    }
    for (int a = 0; a < 4; ++a) {
        h_state.quat[a] = quat[a] / qnorm;
    }

    // Update CAD origin position consistently with the requested pose.
    const double w = h_state.quat[0], x = h_state.quat[1], y = h_state.quat[2], z = h_state.quat[3];
    const double r[9] = {
        1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - w * z), 2.0 * (x * z + w * y),
        2.0 * (x * y + w * z), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - w * x),
        2.0 * (x * z - w * y), 2.0 * (y * z + w * x), 1.0 - 2.0 * (x * x + y * y),
    };
    for (int row = 0; row < 3; ++row) {
        const double cg_rot = r[3 * row] * initial_cg_cad_m_[0] +
                              r[3 * row + 1] * initial_cg_cad_m_[1] +
                              r[3 * row + 2] * initial_cg_cad_m_[2];
        h_state.pos_origin[row] = h_state.pos_cg[row] - cg_rot;
    }

    check_cuda(cudaMemcpy(d_state_, &h_state, sizeof(DevicePhysicsState), cudaMemcpyHostToDevice),
               "cudaMemcpy set_pose");
}

void CudaPhysicsEngine::copy_state_to_host(RigidBodyState& out_state) const {
    DevicePhysicsState h_state{};
    std::vector<double> h_angles(static_cast<size_t>(rotor_count_));

    check_cuda(cudaMemcpy(&h_state, d_state_, sizeof(DevicePhysicsState), cudaMemcpyDeviceToHost),
               "cudaMemcpy state D2H");
    check_cuda(cudaMemcpy(h_angles.data(), d_rotor_angles_,
                          h_angles.size() * sizeof(double), cudaMemcpyDeviceToHost),
               "cudaMemcpy rotor angles D2H");

    out_state.time_sec = h_state.time_sec;
    for (int a = 0; a < 3; ++a) {
        out_state.pos_cg_m[a] = h_state.pos_cg[a];
        out_state.pos_origin_m[a] = h_state.pos_origin[a];
        out_state.vel_cg_mps[a] = h_state.vel_cg[a];
        out_state.omega_body_rad_s[a] = h_state.omega_body[a];
        out_state.force_world_n[a] = h_state.force_world[a];
        out_state.torque_body_nm[a] = h_state.torque_body[a];
        out_state.ground_force_world_n[a] = h_state.ground_force[a];
    }
    for (int a = 0; a < 4; ++a) {
        out_state.quat[a] = h_state.quat[a];
    }
    out_state.thrust_total_n = h_state.thrust_total;
    out_state.in_ground_contact = (h_state.in_contact != 0);
    out_state.rotor_angles_rad.resize(static_cast<size_t>(rotor_count_));
    for (int i = 0; i < rotor_count_; ++i) {
        out_state.rotor_angles_rad[i] = static_cast<float>(h_angles[i]);
    }
}

void CudaPhysicsEngine::read_state(RigidBodyState& out_state) const {
    copy_state_to_host(out_state);
}

void CudaPhysicsEngine::step(double dt_seconds, int substeps, RigidBodyState& out_state) {
    if (!std::isfinite(dt_seconds) || dt_seconds <= 0.0 || substeps <= 0) {
        throw std::invalid_argument("dt_seconds and substeps must be positive.");
    }
    const double dt_sub = dt_seconds / static_cast<double>(substeps);
    step_physics_kernel<<<1, kBlockThreads>>>(
        d_config_, d_rotors_, d_rotor_rpms_, d_contacts_, d_rotor_angles_, d_state_, dt_sub, substeps);
    check_cuda(cudaGetLastError(), "step_physics_kernel launch");
    copy_state_to_host(out_state);
}
