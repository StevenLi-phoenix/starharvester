class_name TestOrbitCache
extends GdUnitTestSuite


var _cache: OrbitCache


func before_test() -> void:
	_cache = OrbitCache.new()


func test_record_and_query_exact_time() -> void:
	_cache.record(1, 0.0, Vector2(1.0, 0.0), Vector2(0.0, 1.0))
	_cache.record(1, 1.0, Vector2(0.0, 1.0), Vector2(-1.0, 0.0))

	var result := _cache.query(1, 0.0)
	assert_bool(result.is_empty()).is_false()
	assert_float(result["position"].x).is_equal_approx(1.0, 0.01)


func test_interpolation_between_samples() -> void:
	_cache.record(1, 0.0, Vector2(1.0, 0.0), Vector2(0.0, 1.0))
	_cache.record(1, 1.0, Vector2(0.0, 1.0), Vector2(-1.0, 0.0))

	var result := _cache.query(1, 0.5)
	assert_bool(result.is_empty()).is_false()
	assert_bool(result["position"].length() > 0.0).is_true()


func test_query_unknown_body_returns_empty() -> void:
	var result := _cache.query(999, 0.0)
	assert_bool(result.is_empty()).is_true()


func test_query_outside_range_returns_empty() -> void:
	_cache.record(1, 10.0, Vector2.ONE, Vector2.ZERO)
	_cache.record(1, 11.0, Vector2.ONE, Vector2.ZERO)

	var result := _cache.query(1, 5.0)
	assert_bool(result.is_empty()).is_true()


func test_ring_buffer_wraps() -> void:
	for i in OrbitCache.BUFFER_SIZE + 100:
		_cache.record(1, float(i), Vector2(float(i), 0.0), Vector2.ZERO)

	var old_result := _cache.query(1, 0.0)
	assert_bool(old_result.is_empty()).is_true()

	var new_result := _cache.query(1, float(OrbitCache.BUFFER_SIZE + 50))
	assert_bool(new_result.is_empty()).is_false()


func test_hit_rate() -> void:
	_cache.record(1, 0.0, Vector2.ONE, Vector2.ZERO)
	_cache.record(1, 1.0, Vector2.ONE, Vector2.ZERO)

	_cache.query(1, 0.5)
	_cache.query(1, 0.5)
	_cache.query(999, 0.0)

	assert_float(_cache.get_hit_rate()).is_equal_approx(2.0 / 3.0, 0.01)


func test_clear_body() -> void:
	_cache.record(1, 0.0, Vector2.ONE, Vector2.ZERO)
	_cache.record(1, 1.0, Vector2.ONE, Vector2.ZERO)
	_cache.clear(1)

	var result := _cache.query(1, 0.5)
	assert_bool(result.is_empty()).is_true()


func test_clear_all() -> void:
	_cache.record(1, 0.0, Vector2.ONE, Vector2.ZERO)
	_cache.record(2, 0.0, Vector2.ONE, Vector2.ZERO)
	_cache.clear_all()
	assert_float(_cache.get_hit_rate()).is_equal(0.0)
