class_name Sfx
extends RefCounted
## Fire-and-forget access to the audio director; silent when there is none.

static var director: Node


static func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if is_instance_valid(director):
		director.play(sound, pitch, volume_db)
