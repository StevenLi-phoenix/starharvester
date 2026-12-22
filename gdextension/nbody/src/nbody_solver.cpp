#include "nbody_solver.h"
#include <godot_cpp/core/class_db.hpp>
#include <cmath>

namespace godot {

void NBodySolver::_bind_methods() {
    ClassDB::bind_method(D_METHOD("add_body", "id", "mass", "pos", "vel", "is_test_particle"), &NBodySolver::add_body);
    ClassDB::bind_method(D_METHOD("remove_body", "id"), &NBodySolver::remove_body);
    ClassDB::bind_method(D_METHOD("step", "dt"), &NBodySolver::step);
    ClassDB::bind_method(D_METHOD("step_n", "dt", "steps"), &NBodySolver::step_n);
    ClassDB::bind_method(D_METHOD("get_position", "id"), &NBodySolver::get_position);
    ClassDB::bind_method(D_METHOD("get_velocity", "id"), &NBodySolver::get_velocity);
    ClassDB::bind_method(D_METHOD("get_total_energy"), &NBodySolver::get_total_energy);
    ClassDB::bind_method(D_METHOD("get_body_count"), &NBodySolver::get_body_count);
    ClassDB::bind_method(D_METHOD("clear"), &NBodySolver::clear);
    ClassDB::bind_method(D_METHOD("set_body_state", "id", "pos", "vel"), &NBodySolver::set_body_state);
    ClassDB::bind_method(D_METHOD("get_particle_count"), &NBodySolver::get_particle_count);
    ClassDB::bind_method(D_METHOD("write_particle_origins", "buffer", "stride"), &NBodySolver::write_particle_origins);
    ClassDB::bind_method(D_METHOD("set_gravitational_constant", "g"), &NBodySolver::set_gravitational_constant);
    ClassDB::bind_method(D_METHOD("get_gravitational_constant"), &NBodySolver::get_gravitational_constant);
}

NBodySolver::NBodySolver() {}
NBodySolver::~NBodySolver() {}

void NBodySolver::add_body(int id, double mass, Vector2 pos, Vector2 vel, bool is_test_particle) {
    Body b;
    b.id = id;
    b.mass = mass;
    b.pos_x = pos.x;
    b.pos_y = pos.y;
    b.vel_x = vel.x;
    b.vel_y = vel.y;
    b.acc_x = 0.0;
    b.acc_y = 0.0;
    b.is_test_particle = is_test_particle;

    if (is_test_particle) {
        test_particles.push_back(b);
    } else {
        major_bodies.push_back(b);
    }
}

void NBodySolver::remove_body(int id) {
    for (auto it = major_bodies.begin(); it != major_bodies.end(); ++it) {
        if (it->id == id) {
            major_bodies.erase(it);
            return;
        }
    }
    for (auto it = test_particles.begin(); it != test_particles.end(); ++it) {
        if (it->id == id) {
            test_particles.erase(it);
            return;
        }
    }
}

void NBodySolver::compute_accelerations() {
    const size_t n = major_bodies.size();

    for (size_t i = 0; i < n; i++) {
        major_bodies[i].acc_x = 0.0;
        major_bodies[i].acc_y = 0.0;
    }

    for (size_t i = 0; i < n; i++) {
        for (size_t j = i + 1; j < n; j++) {
            double dx = major_bodies[j].pos_x - major_bodies[i].pos_x;
            double dy = major_bodies[j].pos_y - major_bodies[i].pos_y;
            double r2 = dx * dx + dy * dy;
            double softening = 1e-10;
            double r2s = r2 + softening;
            double inv_r = 1.0 / std::sqrt(r2s);
            double inv_r3 = inv_r * inv_r * inv_r;
            double f = gravitational_constant * inv_r3;

            double fx = f * dx;
            double fy = f * dy;

            major_bodies[i].acc_x += fx * major_bodies[j].mass;
            major_bodies[i].acc_y += fy * major_bodies[j].mass;
            major_bodies[j].acc_x -= fx * major_bodies[i].mass;
            major_bodies[j].acc_y -= fy * major_bodies[i].mass;
        }
    }
}

void NBodySolver::compute_test_particle_accelerations() {
    const size_t nm = major_bodies.size();
    const size_t np = test_particles.size();

    for (size_t i = 0; i < np; i++) {
        test_particles[i].acc_x = 0.0;
        test_particles[i].acc_y = 0.0;
    }

    for (size_t i = 0; i < np; i++) {
        for (size_t j = 0; j < nm; j++) {
            double dx = major_bodies[j].pos_x - test_particles[i].pos_x;
            double dy = major_bodies[j].pos_y - test_particles[i].pos_y;
            double r2 = dx * dx + dy * dy;
            double softening = 1e-10;
            double r2s = r2 + softening;
            double inv_r = 1.0 / std::sqrt(r2s);
            double inv_r3 = inv_r * inv_r * inv_r;
            double f = gravitational_constant * major_bodies[j].mass * inv_r3;

            test_particles[i].acc_x += f * dx;
            test_particles[i].acc_y += f * dy;
        }
    }
}

void NBodySolver::step(double dt) {
    // Velocity Verlet integration
    // Step 1: half-step velocity + full-step position
    for (auto &b : major_bodies) {
        b.vel_x += 0.5 * dt * b.acc_x;
        b.vel_y += 0.5 * dt * b.acc_y;
        b.pos_x += dt * b.vel_x;
        b.pos_y += dt * b.vel_y;
    }
    for (auto &p : test_particles) {
        p.vel_x += 0.5 * dt * p.acc_x;
        p.vel_y += 0.5 * dt * p.acc_y;
        p.pos_x += dt * p.vel_x;
        p.pos_y += dt * p.vel_y;
    }

    // Step 2: recompute accelerations at new positions
    compute_accelerations();
    compute_test_particle_accelerations();

    // Step 3: half-step velocity with new accelerations
    for (auto &b : major_bodies) {
        b.vel_x += 0.5 * dt * b.acc_x;
        b.vel_y += 0.5 * dt * b.acc_y;
    }
    for (auto &p : test_particles) {
        p.vel_x += 0.5 * dt * p.acc_x;
        p.vel_y += 0.5 * dt * p.acc_y;
    }
}

void NBodySolver::step_n(double dt, int steps) {
    // Initial acceleration computation
    compute_accelerations();
    compute_test_particle_accelerations();
    for (int i = 0; i < steps; i++) {
        step(dt);
    }
}

Vector2 NBodySolver::get_position(int id) const {
    for (const auto &b : major_bodies) {
        if (b.id == id) return Vector2(b.pos_x, b.pos_y);
    }
    for (const auto &p : test_particles) {
        if (p.id == id) return Vector2(p.pos_x, p.pos_y);
    }
    return Vector2(0, 0);
}

Vector2 NBodySolver::get_velocity(int id) const {
    for (const auto &b : major_bodies) {
        if (b.id == id) return Vector2(b.vel_x, b.vel_y);
    }
    for (const auto &p : test_particles) {
        if (p.id == id) return Vector2(p.vel_x, p.vel_y);
    }
    return Vector2(0, 0);
}

double NBodySolver::get_total_energy() const {
    double energy = 0.0;

    // Kinetic energy
    for (const auto &b : major_bodies) {
        energy += 0.5 * b.mass * (b.vel_x * b.vel_x + b.vel_y * b.vel_y);
    }

    // Potential energy
    const size_t n = major_bodies.size();
    for (size_t i = 0; i < n; i++) {
        for (size_t j = i + 1; j < n; j++) {
            double dx = major_bodies[j].pos_x - major_bodies[i].pos_x;
            double dy = major_bodies[j].pos_y - major_bodies[i].pos_y;
            double r = std::sqrt(dx * dx + dy * dy);
            if (r > 1e-15) {
                energy -= gravitational_constant * major_bodies[i].mass * major_bodies[j].mass / r;
            }
        }
    }

    return energy;
}

int NBodySolver::get_body_count() const {
    return static_cast<int>(major_bodies.size() + test_particles.size());
}

void NBodySolver::clear() {
    major_bodies.clear();
    test_particles.clear();
}

void NBodySolver::set_body_state(int id, Vector2 pos, Vector2 vel) {
    for (auto &b : major_bodies) {
        if (b.id == id) {
            b.pos_x = pos.x;
            b.pos_y = pos.y;
            b.vel_x = vel.x;
            b.vel_y = vel.y;
            return;
        }
    }
}

int NBodySolver::get_particle_count() const {
    return static_cast<int>(test_particles.size());
}

PackedFloat32Array NBodySolver::write_particle_origins(PackedFloat32Array buffer, int stride) const {
    ERR_FAIL_COND_V_MSG(stride < 8, buffer, "A 2D MultiMesh transform needs at least 8 floats");
    ERR_FAIL_COND_V(buffer.size() < (int64_t)test_particles.size() * stride, buffer);
    float *out = buffer.ptrw();
    for (size_t i = 0; i < test_particles.size(); i++) {
        out[i * stride + 3] = static_cast<float>(test_particles[i].pos_x);
        out[i * stride + 7] = static_cast<float>(test_particles[i].pos_y);
    }
    return buffer;
}

void NBodySolver::set_gravitational_constant(double g) {
    gravitational_constant = g;
}

double NBodySolver::get_gravitational_constant() const {
    return gravitational_constant;
}

} // namespace godot
