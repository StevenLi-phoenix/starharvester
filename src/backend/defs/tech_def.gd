class_name TechDef
extends Resource

@export var id: String = ""
## One of each pack is consumed per cycle.
@export var packs: PackedStringArray = []
@export var cycles: int = 1
@export var prerequisites: PackedStringArray = []
@export var effects: Array = []
@export var chart: Vector2 = Vector2.ZERO
## Repeatable, only after the sphere is complete.
@export var endless: bool = false

var pack_items: PackedInt32Array = []
