#ifndef NBODY_SOLVER_H
#define NBODY_SOLVER_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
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
    void set_gravitational_constant(double g);
    double get_gravitational_constant() const;
};

} // namespace godot

#endif // NBODY_SOLVER_H
