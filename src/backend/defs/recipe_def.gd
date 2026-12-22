class_name RecipeDef
extends Resource

@export var id: String = ""
@export var building: String = ""
@export var seconds: float = 1.0
@export var inputs: Dictionary = {}
@export var outputs: Dictionary = {}
@export var at_start: bool = false

## Same tables keyed by item index, filled in by GameDB.
var input_items: Dictionary = {}
var output_items: Dictionary = {}


## The item shown on the building's sign, or -1 for recipes without a product.
func main_output() -> int:
	return output_items.keys()[0] if not output_items.is_empty() else -1
