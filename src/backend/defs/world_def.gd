class_name WorldDef
extends Resource

@export var id: String = ""
## Empty for bodies that orbit the star.
@export var parent: String = ""
@export var orbit_radius: float = 0.0
## Seconds per revolution. Zero means "derive from Kepler's third law".
@export var period: float = 0.0
@export var phase: float = 0.0
@export var radius: float = 50.0
@export var solar: float = 1.0
@export var base_power: float = 0.0
## One entry per slot: an item id for an ore deposit, "" for open ground.
@export var slots: PackedStringArray = []
@export var richness: float = 1.0
## building id -> speed multiplier on this world.
@export var traits: Dictionary = {}
@export var cost: Dictionary = {}
@export var at_start: bool = false
@export var kind: String = "moon"

var index: int = -1
