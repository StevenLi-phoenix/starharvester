class_name OfflineCalculator
extends RefCounted

const OFFLINE_MULTIPLIER := 0.9


func calculate_offline_gains(
	elapsed_seconds: float,
	averages: Dictionary,
	current_stockpiles: Dictionary,
	capacities: Dictionary,
) -> Dictionary:
	var gains := {}
	for res_id in averages:
		var avg: float = averages[res_id]
		if avg <= 0.0:
			gains[res_id] = 0.0
			continue

		var raw_gain := avg * elapsed_seconds * OFFLINE_MULTIPLIER
		var current: float = current_stockpiles.get(res_id, 0.0)
		var cap: float = capacities.get(res_id, INF)
		var clamped := minf(raw_gain, cap - current)
		gains[res_id] = maxf(clamped, 0.0)
	return gains
