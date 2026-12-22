class_name AudioDirector
extends Node
## Sound effects from a small voice pool, and music whose layers join in as the
## player's machine grows.

const VOICES := 14
const LAYERS := ["pad", "bells", "bass", "pulse", "choir"]
## Seconds between two plays of the same sound, so crowds never turn to noise.
const MIN_GAP := {"hover": 0.05, "land": 0.05, "impact": 0.12, "pop": 0.03, "tap": 0.02}

var session: GameSession
var silent_events: bool = false
var _voices: Array[AudioStreamPlayer] = []
var _sounds: Dictionary = {}
var _last: Dictionary = {}
var _music: AudioStreamPlayer
var _synced: AudioStreamSynchronized
var _levels: PackedFloat32Array = [1.0, 0.0, 0.0, 0.0, 0.0]
var _check: float = 0.0
var _wanted: PackedFloat32Array = [1.0, 0.0, 0.0, 0.0, 0.0]


func _ready() -> void:
	Sfx.director = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_synced = AudioStreamSynchronized.new()
	_synced.stream_count = LAYERS.size()
	for i in LAYERS.size():
		var path := "res://assets/audio/music/%s.ogg" % LAYERS[i]
		if ResourceLoader.exists(path):
			var stream: AudioStreamOggVorbis = load(path)
			stream.loop = true
			_synced.set_sync_stream(i, stream)
			_synced.set_sync_stream_volume(i, 0.0 if i == 0 else -60.0)
	_music = AudioStreamPlayer.new()
	_music.stream = _synced
	add_child(_music)
	apply_volumes()
	_music.play()


func _exit_tree() -> void:
	if Sfx.director == self:
		Sfx.director = null
	hush()


func hush() -> void:
	_music.stop()
	for voice in _voices:
		voice.stop()


func apply_volumes() -> void:
	_music.volume_db = linear_to_db(maxf(Settings.music * Settings.music, 0.0001)) - 5.0


func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if Settings.sound <= 0.0 or (silent_events and sound not in ["hover", "place", "open", "pick", "deny", "start"]):
		return
	var now := Time.get_ticks_msec() * 0.001
	if now - float(_last.get(sound, -9.0)) < float(MIN_GAP.get(sound, 0.04)):
		return
	_last[sound] = now
	if not _sounds.has(sound):
		var path := "res://assets/audio/sfx/%s.wav" % sound
		_sounds[sound] = load(path) if ResourceLoader.exists(path) else null
	if _sounds[sound] == null:
		return
	var voice := _free_voice()
	voice.stream = _sounds[sound]
	voice.pitch_scale = pitch
	voice.volume_db = volume_db + linear_to_db(Settings.sound * Settings.sound)
	voice.play()


func _free_voice() -> AudioStreamPlayer:
	var oldest := _voices[0]
	for voice in _voices:
		if not voice.playing:
			return voice
		if voice.get_playback_position() > oldest.get_playback_position():
			oldest = voice
	return oldest


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_choose_layers()
		apply_volumes()
	for i in LAYERS.size():
		_levels[i] = move_toward(_levels[i], _wanted[i], delta * 0.22)
		_synced.set_sync_stream_volume(i, linear_to_db(maxf(_levels[i], 0.001)))


## Every layer steps back now and then, on its own clock, so that hours of play
## never settle into one mix.
func _breath(layer: int) -> float:
	var clock := Time.get_ticks_msec() * 0.001 / (170.0 + 46.0 * layer)
	return clampf(0.72 + 0.65 * sin(TAU * clock + layer * 1.9), 0.12, 1.0)


func _choose_layers() -> void:
	if session == null or session.sim == null:
		return
	var sim := session.sim
	var machines := sim.economy.machine_slots.size()
	var colonies := sim.colony_count()
	_wanted[0] = 1.0
	_wanted[1] = clampf((machines - 2) / 6.0, 0.0, 1.0)
	_wanted[2] = clampf((colonies - 1) / 2.0, 0.0, 1.0)
	_wanted[3] = clampf((colonies - 3) / 3.0, 0.0, 1.0)
	for i in range(1, 4):
		_wanted[i] *= _breath(i)
	_wanted[4] = 1.0 if not sim.events.aligned_worlds.is_empty() else clampf(sim.dyson.progress() * 1.5, 0.0, 1.0)
	if session.paused:
		for i in range(1, 5):
			_wanted[i] *= 0.25
