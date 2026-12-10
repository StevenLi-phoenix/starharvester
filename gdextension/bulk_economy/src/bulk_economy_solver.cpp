#include "bulk_economy_solver.h"
#include <godot_cpp/core/class_db.hpp>
#include <cmath>
#include <algorithm>

namespace godot {

void BulkEconomySolver::_bind_methods() {
    ClassDB::bind_method(D_METHOD("set_resource_count", "n"), &BulkEconomySolver::set_resource_count);
    ClassDB::bind_method(D_METHOD("set_stockpiles", "data"), &BulkEconomySolver::set_stockpiles);
    ClassDB::bind_method(D_METHOD("set_capacities", "data"), &BulkEconomySolver::set_capacities);
    ClassDB::bind_method(D_METHOD("set_production_rates", "data"), &BulkEconomySolver::set_production_rates);
    ClassDB::bind_method(D_METHOD("set_consumption_rates", "data"), &BulkEconomySolver::set_consumption_rates);
    ClassDB::bind_method(D_METHOD("bulk_tick", "dt"), &BulkEconomySolver::bulk_tick);
    ClassDB::bind_method(D_METHOD("get_stockpiles"), &BulkEconomySolver::get_stockpiles);
    ClassDB::bind_method(D_METHOD("is_steady_state"), &BulkEconomySolver::is_steady_state);
    ClassDB::bind_method(D_METHOD("get_bottleneck_time"), &BulkEconomySolver::get_bottleneck_time);
}

BulkEconomySolver::BulkEconomySolver() {}
BulkEconomySolver::~BulkEconomySolver() {}

void BulkEconomySolver::set_resource_count(int n) {
    resource_count = n;
    stockpiles.resize(n, 0.0);
    capacities.resize(n, 1000.0);
    production_rates.resize(n, 0.0);
    consumption_rates.resize(n, 0.0);
}

void BulkEconomySolver::set_stockpiles(const PackedFloat64Array &data) {
    for (int i = 0; i < std::min((int)data.size(), resource_count); i++) {
        stockpiles[i] = data[i];
    }
}

void BulkEconomySolver::set_capacities(const PackedFloat64Array &data) {
    for (int i = 0; i < std::min((int)data.size(), resource_count); i++) {
        capacities[i] = data[i];
    }
}

void BulkEconomySolver::set_production_rates(const PackedFloat64Array &data) {
    for (int i = 0; i < std::min((int)data.size(), resource_count); i++) {
        production_rates[i] = data[i];
    }
}

void BulkEconomySolver::set_consumption_rates(const PackedFloat64Array &data) {
    for (int i = 0; i < std::min((int)data.size(), resource_count); i++) {
        consumption_rates[i] = data[i];
    }
}

double BulkEconomySolver::find_first_bottleneck(double dt) const {
    double earliest = dt;

    for (int i = 0; i < resource_count; i++) {
        double net = production_rates[i] - consumption_rates[i];

        if (net < -1e-12) {
            // Resource depleting
            double time_to_zero = stockpiles[i] / (-net);
            if (time_to_zero < earliest && time_to_zero > 1e-12) {
                earliest = time_to_zero;
            }
        } else if (net > 1e-12) {
            // Resource filling
            double remaining = capacities[i] - stockpiles[i];
            if (remaining > 1e-12) {
                double time_to_cap = remaining / net;
                if (time_to_cap < earliest && time_to_cap > 1e-12) {
                    earliest = time_to_cap;
                }
            }
        }
    }

    return earliest;
}

void BulkEconomySolver::apply_rates(double dt) {
    for (int i = 0; i < resource_count; i++) {
        double net = production_rates[i] - consumption_rates[i];
        stockpiles[i] += net * dt;
    }
}

void BulkEconomySolver::clamp_stockpiles() {
    for (int i = 0; i < resource_count; i++) {
        if (stockpiles[i] < 0.0) stockpiles[i] = 0.0;
        if (stockpiles[i] > capacities[i]) stockpiles[i] = capacities[i];
    }
}

PackedFloat64Array BulkEconomySolver::bulk_tick(double dt) {
    if (resource_count == 0 || dt <= 0.0) {
        return get_stockpiles();
    }

    const int MAX_SEGMENTS = 100;
    double remaining = dt;

    for (int seg = 0; seg < MAX_SEGMENTS && remaining > 1e-12; seg++) {
        if (is_steady_state()) {
            apply_rates(remaining);
            clamp_stockpiles();
            break;
        }

        double bottleneck_t = find_first_bottleneck(remaining);
        apply_rates(bottleneck_t);
        clamp_stockpiles();
        remaining -= bottleneck_t;
    }

    return get_stockpiles();
}

PackedFloat64Array BulkEconomySolver::get_stockpiles() const {
    PackedFloat64Array result;
    result.resize(resource_count);
    for (int i = 0; i < resource_count; i++) {
        result[i] = stockpiles[i];
    }
    return result;
}

bool BulkEconomySolver::is_steady_state() const {
    for (int i = 0; i < resource_count; i++) {
        double net = production_rates[i] - consumption_rates[i];
        // Depleting and near zero
        if (net < -1e-12 && stockpiles[i] < 1e-6) {
            return false;
        }
        // Filling and near cap
        if (net > 1e-12 && stockpiles[i] > capacities[i] - 1e-6) {
            return false;
        }
    }
    return true;
}

double BulkEconomySolver::get_bottleneck_time() const {
    return find_first_bottleneck(1e12);
}

} // namespace godot
