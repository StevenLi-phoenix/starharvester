#ifndef BULK_ECONOMY_SOLVER_H
#define BULK_ECONOMY_SOLVER_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <vector>

namespace godot {

class BulkEconomySolver : public RefCounted {
    GDCLASS(BulkEconomySolver, RefCounted)

private:
    std::vector<double> stockpiles;
    std::vector<double> capacities;
    std::vector<double> production_rates;
    std::vector<double> consumption_rates;
    int resource_count = 0;

    double find_first_bottleneck(double dt) const;
    void apply_rates(double dt);
    void clamp_stockpiles();

protected:
    static void _bind_methods();

public:
    BulkEconomySolver();
    ~BulkEconomySolver();

    void set_resource_count(int n);
    void set_stockpiles(const PackedFloat64Array &data);
    void set_capacities(const PackedFloat64Array &data);
    void set_production_rates(const PackedFloat64Array &data);
    void set_consumption_rates(const PackedFloat64Array &data);
    PackedFloat64Array bulk_tick(double dt);
    PackedFloat64Array get_stockpiles() const;
    bool is_steady_state() const;
    double get_bottleneck_time() const;
};

} // namespace godot

#endif // BULK_ECONOMY_SOLVER_H
