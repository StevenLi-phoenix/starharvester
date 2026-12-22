class_name Backdrop
extends CanvasLayer

var _rect: ColorRect
var _material: ShaderMaterial
var gold: float = 0.0
var seeds: SeedSky


func _init() -> void:
	layer = -10
	_material = ShaderMaterial.new()
	_material.shader = load("res://assets/shaders/space.gdshader")
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _material
	add_child(_rect)
	seeds = SeedSky.new()
	add_child(seeds)


func update(rig: CameraRig, delta: float, wanted_gold: float) -> void:
	gold = lerpf(gold, wanted_gold, 1.0 - exp(-delta * 1.5))
	_material.set_shader_parameter("view_size", rig.view_size())
	_material.set_shader_parameter("camera", rig.position)
	_material.set_shader_parameter("zoom", rig.current_zoom())
	_material.set_shader_parameter("gold", gold)
	seeds.update(rig, delta)
