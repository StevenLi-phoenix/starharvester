class_name Art
extends RefCounted
## Colours, textures and the few drawing helpers every view shares.

const INK := Color("0b1026")
const INK_PANEL := Color("121838")
const INK_LINE := Color("2c3667")
const GOLD := Color("e3b566")
const GOLD_DARK := Color("9c6c36")
const GOLD_LIGHT := Color("fce3a6")
const CREAM := Color("f5e9d2")
const MUTED := Color("8f9ac6")
const TEAL := Color("45bca8")
const CORAL := Color("f0705a")
const SURGE := Color("b99bff")
## Whatever is ordered or drawn but not paid for yet.
const BLUEPRINT := Color("8fc4ff")
const DAY := Color(1.0, 0.98, 0.95)
const NIGHT := Color(0.66, 0.66, 0.92)

## Picture, then a small second glyph; "#" marks a numeral, "world:" a planet.
const TECH_ICONS := {
	"solar": ["buildings/solar_head_0"], "drill1": ["ui/drill", "#I"], "rocketry": ["ships/pod"],
	"refit1": ["ui/upgrade", "#I"], "surge": ["ui/bolt"], "electronics": ["items/circuit"], "cargo1": ["ui/crate", "#I"],
	"inner_orbit": ["world:cinder"], "outer_orbit": ["world:rust"], "smelt1": ["buildings/smelter_0", "#I"],
	"amplifier": ["buildings/amplifier_0"], "engines1": ["ships/shuttle", "#I"], "depot": ["buildings/depot_0"],
	"scaffold1": ["ui/slot"], "assembly1": ["buildings/assembler_0", "#I"], "lab1": ["buildings/lab_0", "#I"],
	"metallurgy": ["items/alloy"], "refit2": ["ui/upgrade", "#II"], "belt": ["world:anvil"], "drill2": ["ui/drill", "#II"],
	"solar2": ["buildings/solar_head_1", "#II"], "computing": ["items/core"], "cargo2": ["ui/crate", "#II"],
	"surge2": ["ui/bolt", "#II"], "deep_space": ["world:goliath"], "smelt2": ["buildings/smelter_1", "#II"],
	"assembly2": ["buildings/assembler_1", "#II"], "lab2": ["buildings/lab_1", "#II"], "engines2": ["ships/shuttle", "#II"],
	"refit3": ["ui/upgrade", "#III"], "fusion": ["buildings/reactor_0"], "sails": ["items/sail"], "launcher": ["buildings/launcher_0"],
	"drill3": ["ui/drill", "#III"], "swarm2": ["buildings/launcher_1", "#II"], "beaming": ["ui/sphere", "ui/power"],
	"endless_industry": ["buildings/assembler_2", "ui/infinity"], "endless_fleet": ["ships/shuttle", "ui/infinity"], "endless_light": ["ui/sphere", "ui/infinity"],
}

const DOCTRINE_ICONS := {
	"tight_weld": "ui/pipe", "swift_fleet": "ui/ship", "deep_bore": "ui/drill",
	"specialist": "ui/same", "all_trades": "ui/grid", "hot_grid": "ui/sun",
	"syzygy_cult": "ui/align", "stormcallers": "ui/bolt", "trawlers": "ui/comet",
	"sunbathers": "ui/star", "sail_makers": "ui/sail", "wide_ring": "ui/slot",
	"overdrive": "ui/power", "masterwork": "ui/upgrade", "convoy": "ui/crate",
	"hearths": "ui/spark", "workshops": "ui/gear", "long_storm": "ui/clock",
}

const PLANETS := {
	"ocean": {"kind": 0, "deep": "1f5fa8", "mid": "3f9bd0", "high": "7fc46a", "accent": "f4fbff", "air": "8fd6ff", "strength": 0.75},
	"moon": {"kind": 1, "deep": "9a8fb0", "mid": "cfc4d8", "high": "efe8f2", "accent": "ffffff", "air": "d8ccff", "strength": 0.22},
	"lava": {"kind": 2, "deep": "3a2438", "mid": "5e3444", "high": "ffe08a", "accent": "ff7a3a", "air": "ff9a5a", "strength": 0.55},
	"desert": {"kind": 3, "deep": "a84a34", "mid": "d8754a", "high": "f0a268", "accent": "fbe9d8", "air": "ffb98a", "strength": 0.50},
	"asteroid": {"kind": 4, "deep": "5b5470", "mid": "7d7590", "high": "a9a0b8", "accent": "e3b566", "air": "a9a0ff", "strength": 0.10},
	"crystal": {"kind": 4, "deep": "2f4a72", "mid": "5a7fae", "high": "a8d4ea", "accent": "9af0e4", "air": "a8e8ff", "strength": 0.34},
	"gas": {"kind": 5, "deep": "b8683f", "mid": "e0a468", "high": "f8dcab", "accent": "d8583f", "air": "ffd9a0", "strength": 0.60},
	"ice": {"kind": 6, "deep": "5aa5cc", "mid": "a8dcee", "high": "e4f7fc", "accent": "ffffff", "air": "a8f0ff", "strength": 0.50},
}

static var _cache: Dictionary = {}


static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load("res://assets/%s.svg" % name)
	return _cache[name]


static func item(index: int) -> Texture2D:
	return tex("items/" + GameDB.shared().items[index].id)


static func item_color(index: int) -> Color:
	return GameDB.shared().items[index].color


static func building(id: String, level: int = 1) -> Texture2D:
	return tex("buildings/%s_%d" % [id, tier(level)])


## Buildings change shape at the same levels where their price changes material.
static func tier(level: int) -> int:
	return 0 if level < 4 else 1 if level < 9 else 2


static func planet_material(def: WorldDef, extent: float) -> ShaderMaterial:
	var look: Dictionary = PLANETS[def.kind]
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/planet.gdshader")
	material.set_shader_parameter("kind", look["kind"])
	material.set_shader_parameter("seed", 3.7 * (def.index + 1))
	material.set_shader_parameter("extent", extent)
	for key: String in ["deep", "mid", "high", "accent", "air"]:
		material.set_shader_parameter(key, Color(String(look[key])))
	material.set_shader_parameter("air_strength", look["strength"])
	return material


static func white() -> Texture2D:
	if not _cache.has("#white"):
		var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_cache["#white"] = ImageTexture.create_from_image(image)
	return _cache["#white"]


## Soft round light, white in the middle, for additive glows and particles.
static func glow() -> Texture2D:
	if not _cache.has("#glow"):
		var size := 128
		var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for y in size:
			for x in size:
				var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
				var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.4)
				image.set_pixel(x, y, Color(1, 1, 1, a))
		image.generate_mipmaps()
		_cache["#glow"] = ImageTexture.create_from_image(image)
	return _cache["#glow"]


## A band of light, soft across its height and even along its width.
static func beam() -> Texture2D:
	if not _cache.has("#beam"):
		var image := Image.create(4, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			var d := absf(y + 0.5 - 32.0) / 32.0
			for x in 4:
				image.set_pixel(x, y, Color(1, 1, 1, pow(1.0 - d, 2.6)))
		_cache["#beam"] = ImageTexture.create_from_image(image)
	return _cache["#beam"]


static func additive() -> CanvasItemMaterial:
	if not _cache.has("#add"):
		var material := CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_cache["#add"] = material
	return _cache["#add"]


## 950, 1.2k, 34k, 1.5M
static func short_number(value: float) -> String:
	var v := absf(value)
	if v < 1000.0:
		return str(floori(value + 1e-6))
	for unit: Array in [[1e9, "B"], [1e6, "M"], [1e3, "k"]]:
		if v >= unit[0]:
			var scaled: float = value / unit[0]
			return ("%.1f%s" if absf(scaled) < 10.0 else "%.0f%s") % [scaled, unit[1]]
	return str(int(value))


## 2, 1.5, 0.35
static func factor(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 2)


static func rate_text(per_second: float) -> String:
	var per_minute := per_second * 60.0
	if per_minute < 0.05:
		return "0"
	return ("%.1f" % per_minute if per_minute < 10.0 else short_number(per_minute))


## A countdown, or dashes when there is no telling.
static func clock_text(seconds: float) -> String:
	return "--:--" if seconds == INF else time_text(ceilf(seconds))


## For guesses: whole minutes while it is still far off.
static func about_text(seconds: float) -> String:
	if seconds == INF or seconds < 150.0:
		return clock_text(seconds)
	return "≈%d:00" % roundi(seconds / 60.0)


static func time_text(seconds: float) -> String:
	var s := int(seconds)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]
