#include "bulk_economy_solver.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>

namespace godot {

namespace {

// Idle machines keep a trickle of power so a starved line cannot hide its load.
constexpr double IDLE_POWER = 0.1;
// Smoothing of the reported utilization (about two seconds), display only.
constexpr double UTILIZATION_BLEND = 0.05;
// A world that wants an item too keeps this many seconds of its own use.
constexpr double KEEP_SECONDS = 10.0;

void copy_into(std::vector<double> &r_target, const PackedFloat64Array &p_source) {
	r_target.assign(p_source.ptr(), p_source.ptr() + p_source.size());
}

void copy_into(std::vector<int> &r_target, const PackedInt32Array &p_source) {
	r_target.assign(p_source.ptr(), p_source.ptr() + p_source.size());
}

PackedFloat64Array to_packed(const std::vector<double> &p_source) {
	PackedFloat64Array result;
	result.resize(p_source.size());
	std::copy(p_source.begin(), p_source.end(), result.ptrw());
	return result;
}

PackedInt32Array to_packed(const std::vector<int> &p_source) {
	PackedInt32Array result;
	result.resize(p_source.size());
	std::copy(p_source.begin(), p_source.end(), result.ptrw());
	return result;
}

} // namespace

void BulkEconomySolver::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_cells", "stock", "capacity"), &BulkEconomySolver::set_cells);
	ClassDB::bind_method(D_METHOD("set_capacity", "capacity"), &BulkEconomySolver::set_capacity);
	ClassDB::bind_method(D_METHOD("set_held", "held"), &BulkEconomySolver::set_held);
	ClassDB::bind_method(D_METHOD("set_machines", "world", "in_ptr", "in_cell", "in_qty", "out_ptr", "out_cell", "out_qty"), &BulkEconomySolver::set_machines);
	ClassDB::bind_method(D_METHOD("set_rates", "rates", "power_draw"), &BulkEconomySolver::set_rates);
	ClassDB::bind_method(D_METHOD("set_power_supply", "supply"), &BulkEconomySolver::set_power_supply);
	ClassDB::bind_method(D_METHOD("set_utilization", "utilization"), &BulkEconomySolver::set_utilization);
	ClassDB::bind_method(D_METHOD("set_availability", "availability"), &BulkEconomySolver::set_availability);
	ClassDB::bind_method(D_METHOD("get_availability"), &BulkEconomySolver::get_availability);
	ClassDB::bind_method(D_METHOD("get_interval_produced"), &BulkEconomySolver::get_interval_produced);
	ClassDB::bind_method(D_METHOD("get_interval_consumed"), &BulkEconomySolver::get_interval_consumed);
	ClassDB::bind_method(D_METHOD("set_interval", "produced", "consumed"), &BulkEconomySolver::set_interval);
	ClassDB::bind_method(D_METHOD("blend_rates", "rates", "consumed", "seconds", "blend"), &BulkEconomySolver::blend_rates);
	ClassDB::bind_method(D_METHOD("sum_by_item", "cells", "items"), &BulkEconomySolver::sum_by_item);
	ClassDB::bind_method(D_METHOD("clear_interval"), &BulkEconomySolver::clear_interval);
	ClassDB::bind_method(D_METHOD("advance", "steps"), &BulkEconomySolver::advance);
	ClassDB::bind_method(D_METHOD("set_freight", "target", "own_need", "urgency", "shared"), &BulkEconomySolver::set_freight);
	ClassDB::bind_method(D_METHOD("set_transit", "transit"), &BulkEconomySolver::set_transit);
	ClassDB::bind_method(D_METHOD("add_transit", "cell", "amount"), &BulkEconomySolver::add_transit);
	ClassDB::bind_method(D_METHOD("get_transit", "cell"), &BulkEconomySolver::get_transit);
	ClassDB::bind_method(D_METHOD("waiting", "from", "to", "items", "enough"), &BulkEconomySolver::waiting);
	ClassDB::bind_method(D_METHOD("plan_cargo", "from", "to", "items", "hold"), &BulkEconomySolver::plan_cargo);
	ClassDB::bind_method(D_METHOD("get_stock", "cell"), &BulkEconomySolver::get_stock);
	ClassDB::bind_method(D_METHOD("add_stock", "cell", "amount"), &BulkEconomySolver::add_stock);
	ClassDB::bind_method(D_METHOD("refund_stock", "cell", "amount"), &BulkEconomySolver::refund_stock);
	ClassDB::bind_method(D_METHOD("take_stock", "cell", "amount"), &BulkEconomySolver::take_stock);
	ClassDB::bind_method(D_METHOD("get_stocks"), &BulkEconomySolver::get_stocks);
	ClassDB::bind_method(D_METHOD("get_utilization"), &BulkEconomySolver::get_utilization);
	ClassDB::bind_method(D_METHOD("get_limits"), &BulkEconomySolver::get_limits);
	ClassDB::bind_method(D_METHOD("get_limit_cells"), &BulkEconomySolver::get_limit_cells);
	ClassDB::bind_method(D_METHOD("get_power_ratios"), &BulkEconomySolver::get_power_ratios);
	ClassDB::bind_method(D_METHOD("get_power_demand"), &BulkEconomySolver::get_power_demand);
	ClassDB::bind_method(D_METHOD("get_produced"), &BulkEconomySolver::get_produced);
	ClassDB::bind_method(D_METHOD("get_consumed"), &BulkEconomySolver::get_consumed);

	BIND_ENUM_CONSTANT(LIMIT_NONE);
	BIND_ENUM_CONSTANT(LIMIT_INPUT);
	BIND_ENUM_CONSTANT(LIMIT_OUTPUT);
	BIND_ENUM_CONSTANT(LIMIT_POWER);
	BIND_ENUM_CONSTANT(LIMIT_OFF);
}

void BulkEconomySolver::set_cells(const PackedFloat64Array &p_stock, const PackedFloat64Array &p_capacity) {
	ERR_FAIL_COND_MSG(p_stock.size() != p_capacity.size(), "stock and capacity must have the same size");
	copy_into(stock, p_stock);
	copy_into(capacity, p_capacity);
	const size_t n = stock.size();
	held.assign(n, 0.0);
	produced.assign(n, 0.0);
	consumed.assign(n, 0.0);
	interval_produced.assign(n, 0.0);
	interval_consumed.assign(n, 0.0);
	want_in.assign(n, 0.0);
	want_out.assign(n, 0.0);
	ratio_in.assign(n, 1.0);
	ratio_out.assign(n, 1.0);
}

void BulkEconomySolver::set_capacity(const PackedFloat64Array &p_capacity) {
	ERR_FAIL_COND(p_capacity.size() != (int64_t)stock.size());
	copy_into(capacity, p_capacity);
}

void BulkEconomySolver::set_held(const PackedFloat64Array &p_held) {
	ERR_FAIL_COND(p_held.size() != (int64_t)stock.size());
	copy_into(held, p_held);
}

void BulkEconomySolver::set_machines(const PackedInt32Array &p_world,
		const PackedInt32Array &p_in_ptr, const PackedInt32Array &p_in_cell, const PackedFloat64Array &p_in_qty,
		const PackedInt32Array &p_out_ptr, const PackedInt32Array &p_out_cell, const PackedFloat64Array &p_out_qty) {
	const int64_t n = p_world.size();
	ERR_FAIL_COND_MSG(p_in_ptr.size() != n + 1 || p_out_ptr.size() != n + 1, "CSR pointers must have one entry more than machines");
	ERR_FAIL_COND(p_in_cell.size() != p_in_qty.size() || p_out_cell.size() != p_out_qty.size());
	ERR_FAIL_COND(p_in_ptr[n] != p_in_cell.size() || p_out_ptr[n] != p_out_cell.size());
	for (int64_t i = 0; i < p_in_cell.size(); i++) {
		ERR_FAIL_INDEX(p_in_cell[i], (int64_t)stock.size());
	}
	for (int64_t i = 0; i < p_out_cell.size(); i++) {
		ERR_FAIL_INDEX(p_out_cell[i], (int64_t)stock.size());
	}
	copy_into(world, p_world);
	copy_into(in_ptr, p_in_ptr);
	copy_into(in_cell, p_in_cell);
	copy_into(in_qty, p_in_qty);
	copy_into(out_ptr, p_out_ptr);
	copy_into(out_cell, p_out_cell);
	copy_into(out_qty, p_out_qty);
	rate.assign(n, 0.0);
	power_draw.assign(n, 0.0);
	utilization.assign(n, 0.0);
	availability.assign(n, 1.0);
	limit.assign(n, LIMIT_NONE);
	limit_cell.assign(n, -1);
}

void BulkEconomySolver::set_rates(const PackedFloat64Array &p_rates, const PackedFloat64Array &p_power_draw) {
	ERR_FAIL_COND(p_rates.size() != (int64_t)world.size() || p_power_draw.size() != (int64_t)world.size());
	copy_into(rate, p_rates);
	copy_into(power_draw, p_power_draw);
}

void BulkEconomySolver::set_power_supply(const PackedFloat64Array &p_supply) {
	copy_into(supply, p_supply);
	demand.assign(supply.size(), 0.0);
	power_ratio.assign(supply.size(), 1.0);
	for (size_t i = 0; i < world.size(); i++) {
		ERR_FAIL_INDEX(world[i], (int64_t)supply.size());
	}
}

void BulkEconomySolver::set_utilization(const PackedFloat64Array &p_utilization) {
	ERR_FAIL_COND(p_utilization.size() != (int64_t)world.size());
	copy_into(utilization, p_utilization);
}

void BulkEconomySolver::set_availability(const PackedFloat64Array &p_availability) {
	ERR_FAIL_COND(p_availability.size() != (int64_t)world.size());
	copy_into(availability, p_availability);
}

void BulkEconomySolver::advance(int p_steps) {
	ERR_FAIL_COND_MSG(!world.empty() && supply.empty(), "set_power_supply must be called before advance");
	for (int i = 0; i < p_steps; i++) {
		step();
	}
}

void BulkEconomySolver::step() {
	const size_t machines = world.size();

	std::fill(demand.begin(), demand.end(), 0.0);
	for (size_t i = 0; i < machines; i++) {
		if (rate[i] > 0.0) {
			demand[world[i]] += power_draw[i] * std::max(IDLE_POWER, availability[i]);
		}
	}
	for (size_t w = 0; w < supply.size(); w++) {
		power_ratio[w] = demand[w] > supply[w] ? supply[w] / demand[w] : 1.0;
	}

	std::fill(want_in.begin(), want_in.end(), 0.0);
	std::fill(want_out.begin(), want_out.end(), 0.0);
	for (size_t i = 0; i < machines; i++) {
		const double powered = power_draw[i] > 0.0 ? power_ratio[world[i]] : 1.0;
		const double cycles = rate[i] * powered * STEP;
		for (int k = in_ptr[i]; k < in_ptr[i + 1]; k++) {
			want_in[in_cell[k]] += cycles * in_qty[k];
		}
		for (int k = out_ptr[i]; k < out_ptr[i + 1]; k++) {
			want_out[out_cell[k]] += cycles * out_qty[k];
		}
	}
	for (size_t c = 0; c < stock.size(); c++) {
		const double available = stock[c] * (1.0 - held[c]);
		const double space = std::max(0.0, capacity[c] - stock[c]);
		ratio_in[c] = want_in[c] > available ? available / want_in[c] : 1.0;
		ratio_out[c] = want_out[c] > space ? space / want_out[c] : 1.0;
	}

	for (size_t i = 0; i < machines; i++) {
		if (rate[i] <= 0.0) {
			limit[i] = LIMIT_OFF;
			limit_cell[i] = -1;
			utilization[i] += (0.0 - utilization[i]) * UTILIZATION_BLEND;
			continue;
		}
		const double powered = power_draw[i] > 0.0 ? power_ratio[world[i]] : 1.0;
		double flow = 1.0;
		int reason = powered < 0.98 ? LIMIT_POWER : LIMIT_NONE;
		int cell = -1;
		for (int k = in_ptr[i]; k < in_ptr[i + 1]; k++) {
			if (ratio_in[in_cell[k]] < flow) {
				flow = ratio_in[in_cell[k]];
				if (flow < powered * 0.95) {
					reason = LIMIT_INPUT;
					cell = in_cell[k];
				}
			}
		}
		for (int k = out_ptr[i]; k < out_ptr[i + 1]; k++) {
			if (ratio_out[out_cell[k]] < flow) {
				flow = ratio_out[out_cell[k]];
				if (flow < powered * 0.95) {
					reason = LIMIT_OUTPUT;
					cell = out_cell[k];
				}
			}
		}
		availability[i] = flow;
		limit[i] = reason;
		limit_cell[i] = cell;
		utilization[i] += (powered * flow - utilization[i]) * UTILIZATION_BLEND;

		const double cycles = rate[i] * powered * flow * STEP;
		if (cycles <= 0.0) {
			continue;
		}
		for (int k = in_ptr[i]; k < in_ptr[i + 1]; k++) {
			const double amount = cycles * in_qty[k];
			stock[in_cell[k]] -= amount;
			consumed[in_cell[k]] += amount;
			interval_consumed[in_cell[k]] += amount;
		}
		for (int k = out_ptr[i]; k < out_ptr[i + 1]; k++) {
			const double amount = cycles * out_qty[k];
			stock[out_cell[k]] += amount;
			produced[out_cell[k]] += amount;
			interval_produced[out_cell[k]] += amount;
		}
	}

	// Rounding can leave a cell a few ulps below zero.
	for (double &value : stock) {
		if (value < 0.0) {
			value = 0.0;
		}
	}
}

void BulkEconomySolver::set_freight(const PackedFloat64Array &p_target, const PackedFloat64Array &p_own_need,
		const PackedFloat64Array &p_urgency, const PackedInt32Array &p_shared) {
	const int64_t n = p_target.size();
	ERR_FAIL_COND(n > (int64_t)stock.size() || p_own_need.size() != n || p_urgency.size() != n || p_shared.size() != n);
	copy_into(target, p_target);
	copy_into(own_need, p_own_need);
	copy_into(urgency, p_urgency);
	copy_into(shared, p_shared);
	if (transit.size() != target.size()) {
		transit.assign(target.size(), 0.0);
	}
}

void BulkEconomySolver::set_transit(const PackedFloat64Array &p_transit) {
	ERR_FAIL_COND(p_transit.size() != (int64_t)target.size());
	copy_into(transit, p_transit);
}

void BulkEconomySolver::add_transit(int p_cell, double p_amount) {
	ERR_FAIL_INDEX(p_cell, (int)transit.size());
	transit[p_cell] += p_amount;
}

double BulkEconomySolver::get_transit(int p_cell) const {
	ERR_FAIL_INDEX_V(p_cell, (int)transit.size(), 0.0);
	return transit[p_cell];
}

// How much of an item may leave one world for the other right now.
double BulkEconomySolver::movable(int p_from, int p_to, int p_item) const {
	const int from = p_from + p_item;
	const int to = p_to + p_item;
	double here = stock[from];
	if (here < 1.0) {
		return 0.0;
	}
	const double goal = target[to];
	const double there = stock[to] + transit[to];
	const double room = goal - there;
	if (room < 1.0) {
		return 0.0;
	}
	if (shared[from]) {
		// Both ends want it: share so that the emptier side catches up.
		if (here / std::max(target[from], 1.0) <= there / std::max(goal, 1.0) + 0.05) {
			return 0.0;
		}
		here = std::min(here * 0.5, here - std::min(own_need[from] * KEEP_SECONDS, here * 0.5));
	}
	return std::min(here, room);
}

double BulkEconomySolver::waiting(int p_from, int p_to, const PackedInt32Array &p_items, double p_enough) const {
	const int cells = (int)target.size();
	ERR_FAIL_COND_V(p_from < 0 || p_to < 0, 0.0);
	double total = 0.0;
	for (int64_t i = 0; i < p_items.size() && total < p_enough; i++) {
		ERR_FAIL_INDEX_V(std::max(p_from, p_to) + p_items[i], cells, total);
		total += movable(p_from, p_to, p_items[i]);
	}
	return total;
}

// Whole units per entry of p_items: shares by urgency first, then the rest of
// the hold goes to whatever is still waiting, neediest first.
PackedFloat64Array BulkEconomySolver::plan_cargo(int p_from, int p_to, const PackedInt32Array &p_items, double p_hold) const {
	const int64_t n = p_items.size();
	const int cells = (int)target.size();
	PackedFloat64Array cargo;
	cargo.resize(n);
	cargo.fill(0.0);
	ERR_FAIL_COND_V(p_from < 0 || p_to < 0, cargo);
	std::vector<double> amounts(n, 0.0), weights(n, 0.0);
	std::vector<int> order;
	double weight_total = 0.0;
	for (int64_t i = 0; i < n; i++) {
		ERR_FAIL_INDEX_V(std::max(p_from, p_to) + p_items[i], cells, cargo);
		amounts[i] = movable(p_from, p_to, p_items[i]);
		if (amounts[i] < 1.0) {
			continue;
		}
		const int to = p_to + p_items[i];
		weights[i] = std::clamp(1.0 - (stock[to] + transit[to]) / std::max(target[to], 1.0), 0.02, 1.0) * urgency[to];
		weight_total += weights[i];
		order.push_back((int)i);
	}
	double *hold = cargo.ptrw();
	double left = p_hold;
	for (int i : order) {
		hold[i] = std::floor(std::min(amounts[i], p_hold * weights[i] / weight_total));
		left -= hold[i];
	}
	std::stable_sort(order.begin(), order.end(), [&weights](int a, int b) { return weights[a] > weights[b]; });
	for (int i : order) {
		if (left < 1.0) {
			break;
		}
		const double extra = std::floor(std::min(left, amounts[i] - hold[i]));
		hold[i] += extra;
		left -= extra;
	}
	return cargo;
}

double BulkEconomySolver::get_stock(int p_cell) const {
	ERR_FAIL_INDEX_V(p_cell, (int)stock.size(), 0.0);
	return stock[p_cell];
}

double BulkEconomySolver::add_stock(int p_cell, double p_amount) {
	ERR_FAIL_INDEX_V(p_cell, (int)stock.size(), 0.0);
	const double accepted = std::clamp(p_amount, 0.0, std::max(0.0, capacity[p_cell] - stock[p_cell]));
	stock[p_cell] += accepted;
	return accepted;
}

void BulkEconomySolver::refund_stock(int p_cell, double p_amount) {
	ERR_FAIL_INDEX(p_cell, (int)stock.size());
	stock[p_cell] += std::max(0.0, p_amount);
}

double BulkEconomySolver::take_stock(int p_cell, double p_amount) {
	ERR_FAIL_INDEX_V(p_cell, (int)stock.size(), 0.0);
	const double taken = std::clamp(p_amount, 0.0, stock[p_cell]);
	stock[p_cell] -= taken;
	return taken;
}

PackedFloat64Array BulkEconomySolver::get_stocks() const {
	return to_packed(stock);
}

PackedFloat64Array BulkEconomySolver::get_utilization() const {
	return to_packed(utilization);
}

PackedFloat64Array BulkEconomySolver::get_availability() const {
	return to_packed(availability);
}

PackedFloat64Array BulkEconomySolver::get_interval_produced() const {
	return to_packed(interval_produced);
}

PackedFloat64Array BulkEconomySolver::get_interval_consumed() const {
	return to_packed(interval_consumed);
}

void BulkEconomySolver::set_interval(const PackedFloat64Array &p_produced, const PackedFloat64Array &p_consumed) {
	ERR_FAIL_COND(p_produced.size() != (int64_t)stock.size() || p_consumed.size() != (int64_t)stock.size());
	copy_into(interval_produced, p_produced);
	copy_into(interval_consumed, p_consumed);
}

void BulkEconomySolver::clear_interval() {
	std::fill(interval_produced.begin(), interval_produced.end(), 0.0);
	std::fill(interval_consumed.begin(), interval_consumed.end(), 0.0);
}

PackedFloat64Array BulkEconomySolver::blend_rates(const PackedFloat64Array &p_rates, bool p_consumed, double p_seconds, double p_blend) const {
	const std::vector<double> &amounts = p_consumed ? interval_consumed : interval_produced;
	ERR_FAIL_COND_V(p_rates.size() != (int64_t)amounts.size() || p_seconds <= 0.0, p_rates);
	PackedFloat64Array result = p_rates;
	double *rates = result.ptrw();
	for (size_t c = 0; c < amounts.size(); c++) {
		rates[c] += (amounts[c] / p_seconds - rates[c]) * p_blend;
	}
	return result;
}

PackedFloat64Array BulkEconomySolver::sum_by_item(const PackedFloat64Array &p_cells, int p_items) const {
	PackedFloat64Array result;
	ERR_FAIL_COND_V(p_items <= 0, result);
	result.resize(p_items);
	result.fill(0.0);
	double *sums = result.ptrw();
	const int64_t whole = p_cells.size() / p_items * p_items;
	for (int64_t c = 0; c < whole; c++) {
		sums[c % p_items] += p_cells[c];
	}
	return result;
}

PackedInt32Array BulkEconomySolver::get_limits() const {
	return to_packed(limit);
}

PackedInt32Array BulkEconomySolver::get_limit_cells() const {
	return to_packed(limit_cell);
}

PackedFloat64Array BulkEconomySolver::get_power_ratios() const {
	return to_packed(power_ratio);
}

PackedFloat64Array BulkEconomySolver::get_power_demand() const {
	return to_packed(demand);
}

PackedFloat64Array BulkEconomySolver::get_produced() const {
	return to_packed(produced);
}

PackedFloat64Array BulkEconomySolver::get_consumed() const {
	return to_packed(consumed);
}

} // namespace godot
