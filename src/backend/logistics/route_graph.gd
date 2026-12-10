class_name RouteGraph
extends RefCounted

var _nodes: Dictionary = {}
var _edges: Dictionary = {}
var _weights: Dictionary = {}


func add_node(id: int, position: Vector2) -> void:
	_nodes[id] = position
	if not _edges.has(id):
		_edges[id] = []


func remove_node(id: int) -> void:
	_nodes.erase(id)
	_edges.erase(id)
	for node_id in _edges:
		_edges[node_id].erase(id)


func add_edge(from_id: int, to_id: int) -> void:
	if not _edges.has(from_id):
		_edges[from_id] = []
	if to_id not in _edges[from_id]:
		_edges[from_id].append(to_id)
	if not _edges.has(to_id):
		_edges[to_id] = []
	if from_id not in _edges[to_id]:
		_edges[to_id].append(from_id)
	_update_edge_weight(from_id, to_id)


func update_positions(positions: Dictionary) -> void:
	for id in positions:
		if _nodes.has(id):
			_nodes[id] = positions[id]
	_recalculate_all_weights()


func _update_edge_weight(from_id: int, to_id: int) -> void:
	if _nodes.has(from_id) and _nodes.has(to_id):
		var dist: float = _nodes[from_id].distance_to(_nodes[to_id])
		var key := _edge_key(from_id, to_id)
		_weights[key] = dist


func _recalculate_all_weights() -> void:
	for from_id in _edges:
		for to_id in _edges[from_id]:
			_update_edge_weight(from_id, to_id)


func _edge_key(a: int, b: int) -> int:
	return mini(a, b) * 100000 + maxi(a, b)


func get_weight(from_id: int, to_id: int) -> float:
	return _weights.get(_edge_key(from_id, to_id), INF)


func shortest_path(from_id: int, to_id: int) -> Array[int]:
	if from_id == to_id:
		return [from_id]
	if not _nodes.has(from_id) or not _nodes.has(to_id):
		return []

	var dist: Dictionary = {}
	var prev: Dictionary = {}
	var visited: Dictionary = {}

	for node_id in _nodes:
		dist[node_id] = INF
	dist[from_id] = 0.0

	while true:
		var u := -1
		var min_d := INF
		for node_id in _nodes:
			if not visited.has(node_id) and dist[node_id] < min_d:
				min_d = dist[node_id]
				u = node_id

		if u < 0 or u == to_id:
			break

		visited[u] = true
		for v in _edges.get(u, []):
			if visited.has(v):
				continue
			var alt: float = dist[u] + get_weight(u, v)
			if alt < dist[v]:
				dist[v] = alt
				prev[v] = u

	if not prev.has(to_id) and from_id != to_id:
		return []

	var path: Array[int] = []
	var current := to_id
	while current != from_id:
		path.push_front(current)
		if not prev.has(current):
			return []
		current = prev[current]
	path.push_front(from_id)
	return path


func shortest_path_cost(from_id: int, to_id: int) -> float:
	var path := shortest_path(from_id, to_id)
	if path.is_empty():
		return INF
	var cost := 0.0
	for i in range(path.size() - 1):
		cost += get_weight(path[i], path[i + 1])
	return cost


func get_node_count() -> int:
	return _nodes.size()


func get_edge_count() -> int:
	var count := 0
	for from_id in _edges:
		count += _edges[from_id].size()
	return count / 2
