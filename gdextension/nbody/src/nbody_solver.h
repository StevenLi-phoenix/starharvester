#ifndef NBODY_SOLVER_H
#define NBODY_SOLVER_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <vector>

namespace godot {

class NBodySolver : public RefCounted {
    GDCLASS(NBodySolver, RefCounted)

public:
    struct Body {
        int id;
        double mass;
        double pos_x, pos_y;
        double vel_x, vel_y;
        double acc_x, acc_y;
        bool is_test_particle;
    };

private:
    std::vector<Body> major_bodies;
    std::vector<Body> test_particles;
    double gravitational_constant = 1.0;

    void compute_accelerations();
    void compute_test_particle_accelerations();

protected:
    static void _bind_methods();

public:
    NBodySolver();
    ~NBodySolver();

    void add_body(int id, double mass, Vector2 pos, Vector2 vel, bool is_test_particle);
    void remove_body(int id);
    void step(double dt);
    void step_n(double dt, int steps);
    Vector2 get_position(int id) const;
    Vector2 get_velocity(int id) const;
    double get_total_energy() const;
    int get_body_count() const;
    void clear();
    // Drives a massive body from outside (planets run on analytic orbits so that
    // launch windows stay predictable; only the small bodies are integrated).
    void set_body_state(int id, Vector2 pos, Vector2 vel);
    int get_particle_count() const;
    // Writes particle origins into a 2D MultiMesh buffer laid out by Godot with
    // `stride` floats per instance, leaving rotation, scale and colour untouched.
    PackedFloat32Array write_particle_origins(PackedFloat32Array buffer, int stride) const;
    void set_gravitational_constant(double g);
    double get_gravitational_constant() const;
};

} // namespace godot

#endif // NBODY_SOLVER_H
