#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <vector>

namespace godot {

// Fixed-step flow network. A "cell" is one item in one world's stockpile; a
// "machine" moves quantities between cells. advance(n) runs n identical steps,
// so advancing in one call or in n calls gives bit-identical results: live play,
// the offline catch-up and the balance bots all share this exact code path.
class BulkEconomySolver : public RefCounted {
	GDCLASS(BulkEconomySolver, RefCounted)

public:
	enum Limit {
		LIMIT_NONE = 0,
		LIMIT_INPUT = 1,
		LIMIT_OUTPUT = 2,
		LIMIT_POWER = 3,
		LIMIT_OFF = 4,
	};

	static constexpr double STEP = 0.1;

	void set_cells(const PackedFloat64Array &p_stock, const PackedFloat64Array &p_capacity);
	void set_capacity(const PackedFloat64Array &p_capacity);
	void set_reserve(const PackedFloat64Array &p_reserve);
	// Inputs and outputs are CSR arrays: machine i owns [ptr[i], ptr[i + 1]).
	void set_machines(const PackedInt32Array &p_world,
			const PackedInt32Array &p_in_ptr, const PackedInt32Array &p_in_cell, const PackedFloat64Array &p_in_qty,
			const PackedInt32Array &p_out_ptr, const PackedInt32Array &p_out_cell, const PackedFloat64Array &p_out_qty);
	void set_rates(const PackedFloat64Array &p_rates, const PackedFloat64Array &p_power_draw);
	void set_power_supply(const PackedFloat64Array &p_supply);
	void set_utilization(const PackedFloat64Array &p_utilization);
	void set_availability(const PackedFloat64Array &p_availability);

	void advance(int p_steps);

	double get_stock(int p_cell) const;
	double add_stock(int p_cell, double p_amount);
	double take_stock(int p_cell, double p_amount);

	PackedFloat64Array get_stocks() const;
	PackedFloat64Array get_utilization() const;
	PackedFloat64Array get_availability() const;
	PackedInt32Array get_limits() const;
	PackedInt32Array get_limit_cells() const;
	PackedFloat64Array get_power_ratios() const;
	PackedFloat64Array get_power_demand() const;
	// Cumulative totals since set_cells, used for throughput and conservation.
	PackedFloat64Array get_produced() const;
	PackedFloat64Array get_consumed() const;
	// Amounts since the counters were last cleared, for rate displays.
	PackedFloat64Array get_interval_produced() const;
	PackedFloat64Array get_interval_consumed() const;
	void set_interval(const PackedFloat64Array &p_produced, const PackedFloat64Array &p_consumed);
	void clear_interval();

protected:
	static void _bind_methods();

private:
	void step();

	std::vector<double> stock, capacity, reserve, produced, consumed, interval_produced, interval_consumed;
	std::vector<double> want_in, want_out, ratio_in, ratio_out;

	std::vector<int> world, in_ptr, in_cell, out_ptr, out_cell;
	std::vector<double> in_qty, out_qty, rate, power_draw, utilization, availability;
	std::vector<int> limit, limit_cell;

	std::vector<double> supply, demand, power_ratio;
};

} // namespace godot

VARIANT_ENUM_CAST(BulkEconomySolver::Limit);
