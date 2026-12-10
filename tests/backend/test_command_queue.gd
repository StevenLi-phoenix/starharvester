class_name TestCommandQueue
extends GdUnitTestSuite


var _queue: CommandQueue


func before_test() -> void:
	_queue = CommandQueue.new()


func test_enqueue_and_size() -> void:
	assert_int(_queue.size()).is_equal(0)
	assert_bool(_queue.is_empty()).is_true()

	var cmd := CommandQueue.Command.new(CommandTypes.Type.PLACE_BUILDING, {"x": 1})
	_queue.enqueue(cmd)
	assert_int(_queue.size()).is_equal(1)
	assert_bool(_queue.is_empty()).is_false()


func test_fifo_order() -> void:
	var cmd1 := CommandQueue.Command.new(CommandTypes.Type.PLACE_BUILDING, {"id": 1})
	var cmd2 := CommandQueue.Command.new(CommandTypes.Type.DISPATCH_SHIP, {"id": 2})
	var cmd3 := CommandQueue.Command.new(CommandTypes.Type.START_RESEARCH, {"id": 3})

	_queue.enqueue(cmd1)
	_queue.enqueue(cmd2)
	_queue.enqueue(cmd3)
	assert_int(_queue.size()).is_equal(3)

	var d1 := _queue.dequeue()
	assert_int(d1.type).is_equal(CommandTypes.Type.PLACE_BUILDING)
	assert_int(d1.payload["id"]).is_equal(1)

	var d2 := _queue.dequeue()
	assert_int(d2.type).is_equal(CommandTypes.Type.DISPATCH_SHIP)

	var d3 := _queue.dequeue()
	assert_int(d3.type).is_equal(CommandTypes.Type.START_RESEARCH)

	assert_int(_queue.size()).is_equal(0)


func test_dequeue_empty_returns_null() -> void:
	var result := _queue.dequeue()
	assert_object(result).is_null()


func test_peek_does_not_remove() -> void:
	var cmd := CommandQueue.Command.new(CommandTypes.Type.PAUSE)
	_queue.enqueue(cmd)

	var peeked := _queue.peek()
	assert_int(peeked.type).is_equal(CommandTypes.Type.PAUSE)
	assert_int(_queue.size()).is_equal(1)


func test_clear() -> void:
	for i in 5:
		_queue.enqueue(CommandQueue.Command.new(CommandTypes.Type.PAUSE))
	assert_int(_queue.size()).is_equal(5)

	_queue.clear()
	assert_int(_queue.size()).is_equal(0)
	assert_bool(_queue.is_empty()).is_true()
