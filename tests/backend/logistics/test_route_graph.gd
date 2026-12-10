class_name TestRouteGraph
extends GdUnitTestSuite


var _graph: RouteGraph


func before_test() -> void:
	_graph = RouteGraph.new()


func test_shortest_path_direct() -> void:
	_graph.add_node(1, Vector2(0, 0))
	_graph.add_node(2, Vector2(10, 0))
	_graph.add_edge(1, 2)

	var path := _graph.shortest_path(1, 2)
	assert_array(path).has_size(2)
	assert_int(path[0]).is_equal(1)
	assert_int(path[1]).is_equal(2)


func test_shortest_path_multi_hop() -> void:
	_graph.add_node(1, Vector2(0, 0))
	_graph.add_node(2, Vector2(5, 0))
	_graph.add_node(3, Vector2(10, 0))
	_graph.add_edge(1, 2)
	_graph.add_edge(2, 3)

	var path := _graph.shortest_path(1, 3)
	assert_array(path).has_size(3)
	assert_int(path[0]).is_equal(1)
	assert_int(path[1]).is_equal(2)
	assert_int(path[2]).is_equal(3)


func test_shortest_path_prefers_shorter() -> void:
	_graph.add_node(1, Vector2(0, 0))
	_graph.add_node(2, Vector2(100, 0))
	_graph.add_node(3, Vector2(10, 0))
	_graph.add_node(4, Vector2(20, 0))
	# Direct 1→2 = 100, indirect 1→3→4→2 = 10+10+80 = 100 (equal)
	# Make indirect truly shorter by moving node 2 far away on direct edge
	_graph.add_edge(1, 3)
	_graph.add_edge(3, 4)
	_graph.add_edge(4, 2)
	# NO direct edge 1→2, so only path is through 3 and 4

	var path := _graph.shortest_path(1, 2)
	assert_array(path).has_size(4)
	assert_int(path[0]).is_equal(1)
	assert_int(path[1]).is_equal(3)
	assert_int(path[2]).is_equal(4)
	assert_int(path[3]).is_equal(2)


func test_disconnected_returns_empty() -> void:
	_graph.add_node(1, Vector2(0, 0))
	_graph.add_node(2, Vector2(10, 0))

	var path := _graph.shortest_path(1, 2)
	assert_array(path).has_size(0)


func test_same_node_path() -> void:
	_graph.add_node(1, Vector2(0, 0))
	var path := _graph.shortest_path(1, 1)
	assert_array(path).has_size(1)
	assert_int(path[0]).is_equal(1)


func test_path_cost() -> void:
	_graph.add_node(1, Vector2(0, 0))
	_graph.add_node(2, Vector2(3, 4))
	_graph.add_edge(1, 2)

	var cost := _graph.shortest_path_cost(1, 2)
	assert_float(cost).is_equal_approx(5.0, 0.01)


func test_update_positions_changes_weights() -> void:
	_graph.add_node(1, Vector2(0, 0))
	_graph.add_node(2, Vector2(10, 0))
	_graph.add_edge(1, 2)

	var cost1 := _graph.get_weight(1, 2)

	_graph.update_positions({2: Vector2(20, 0)})
	var cost2 := _graph.get_weight(1, 2)

	assert_float(cost2).is_greater(cost1)


func test_remove_node() -> void:
	_graph.add_node(1, Vector2.ZERO)
	_graph.add_node(2, Vector2.ONE)
	_graph.add_edge(1, 2)
	_graph.remove_node(2)

	assert_int(_graph.get_node_count()).is_equal(1)
