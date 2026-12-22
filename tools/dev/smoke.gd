extends SceneTree


func _init() -> void:
	var sim := Sim.new()
	for i in 12:
		sim.tap(0, 0)
	print("iron ", sim.economy.home_stock(0))
	print(sim.build(0, 0, "miner"))
	sim.advance(30.0)
	print("iron ", sim.economy.home_stock(0), " t=", sim.time(), " goal=", sim.goals.active().id)
	quit()
