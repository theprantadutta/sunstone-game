class_name Tuning
## How hard the game is, set from the dashboard without a release: speed, what
## the road holds, the light, the jaguars, the Houses. The server's /config
## carries two sets: [live] for free runs and [daily] for today's dusk, which
## is fixed at midnight UTC so everyone runs the same road all day.
##
## KNOBS mirrors sunstone-api Config/GameSettings.cs (the "levels" page): same
## names, defaults and limits. A default is the game as it was built, so with no
## server, or nothing changed, a seed builds exactly the road it always did
## (version 0). Values are clamped here too: whatever arrives, the game stays
## playable and inside the server's RunRules.
##
## A run keeps the set it began with. Worker threads read these while they bake
## the road, so they change only between roads, when no bake is running
## (game.gd _reset_run).

const PATH := "user://tuning.json"
## name → [as built, lowest, highest]. Percent unless the name says otherwise.
const KNOBS := {
	"run_speed": [100, 70, 120], "speed_growth": [100, 0, 200], "night_length": [100, 60, 150],
	"gentle_runs": [0, 0, 20], "gentle_speed": [85, 70, 100],
	"row_gap": [100, 90, 200], "second_dangers": [100, 0, 200],
	"rows_drop": [100, 0, 300], "rows_stela": [100, 0, 300], "rows_wall": [100, 0, 300], "rows_lintel": [100, 0, 300],
	"rows_pit": [100, 0, 300], "rows_blades": [100, 0, 300], "rows_jag": [100, 0, 300], "rows_brazier": [100, 0, 300],
	"light_drain": [100, 50, 200], "flare_cost": [100, 50, 200], "drop_light": [100, 50, 300],
	"jaguar_warning": [100, 80, 200], "bats": [100, 0, 200], "stumble_window_s": [6, 3, 10],
	"house_gloom": [100, 0, 300], "house_knives": [100, 0, 300], "house_cold": [100, 0, 300],
	"house_jaguars": [100, 0, 300], "house_bats": [100, 0, 300], "house_fire": [100, 0, 300],
	"dangers_dusk": [100, 50, 200], "dangers_gloom": [100, 50, 200], "dangers_knives": [100, 50, 200],
	"dangers_cold": [100, 50, 200], "dangers_jaguars": [100, 50, 200], "dangers_bats": [100, 50, 200], "dangers_fire": [100, 50, 200],
}
## The second and third House of the first night: name → as built.
const FIRST_NIGHT := {"night1_second": "jaguars", "night1_third": "bats"}

static var version := 0 ## the set this road was built with (0 = as built)
static var gentle := false ## one of a new player's gentle first runs
static var speed := 1.0
static var growth := 1.0
static var night := 1.0
static var gap := 1.0
static var first_night: Array = ["dusk", "jaguars", "bats"]
static var _v := {}
static var _live := {} ## {version, values}
static var _daily := {} ## {day, version, values}
static var _using := "" ## what use() last chose, to notice a change

## The sets the server sent last time, so a launch starts with them.
static func load_saved() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if d is Dictionary:
		_take(d)

## Keeps what /config says. It counts from the next road on. A server from
## before this existed says nothing: then nothing changes.
static func receive(config: Dictionary) -> void:
	if not config.get("tuning") is Dictionary:
		return
	var d := {"tuning": config.tuning, "daily": config.get("daily", {})}
	if _take(d):
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(d))

static func _take(d: Dictionary) -> bool:
	var live: Dictionary = d.get("tuning") if d.get("tuning") is Dictionary else {}
	var daily: Dictionary = d.get("daily") if d.get("daily") is Dictionary else {}
	if live.hash() == _live.hash() and daily.hash() == _daily.hash():
		return false
	_live = live
	_daily = daily
	return true

## The set for a road: the day's own for the daily dusk, else the live one.
static func _pick(daily_key: String) -> Dictionary:
	return _daily if daily_key != "" and str(_daily.get("day", "")) == daily_key else _live

static func _key(daily_key: String, runs: int) -> String:
	var values: Variant = _pick(daily_key).get("values", {})
	var g := 0
	if daily_key == "" and values is Dictionary:
		g = 1 if runs < _clamped("gentle_runs", values) else 0
	return "%d/%d" % [int(_pick(daily_key).get("version", 0)), g]

## True when the next road would be built with something else than this one.
static func stale(daily_key: String, runs: int) -> bool:
	return _key(daily_key, runs) != _using

static func _clamped(key: String, values: Dictionary) -> int:
	var k: Array = KNOBS[key]
	var x: Variant = values.get(key, k[0])
	return clampi(int(x), k[1], k[2]) if x is float or x is int else int(k[0])

## Puts the right set in force for the road about to be built.
static func use(daily_key: String, runs: int) -> void:
	_using = _key(daily_key, runs)
	var d := _pick(daily_key)
	var values: Dictionary = d.get("values") if d.get("values") is Dictionary else {}
	version = int(d.get("version", 0))
	var v := {}
	for key: String in KNOBS:
		v[key] = _clamped(key, values)
	_v = v
	gentle = _using.ends_with("/1")
	var ease := mul("gentle_speed") if gentle else 1.0
	speed = mul("run_speed") * ease
	growth = mul("speed_growth")
	night = mul("night_length")
	gap = mul("row_gap") * (2.0 - ease)
	var houses := ["dusk"]
	for key: String in FIRST_NIGHT:
		var id := str(values.get(key, FIRST_NIGHT[key]))
		houses.append(id if id in Nights.LATER else FIRST_NIGHT[key])
	first_night = houses

## A percent knob as a factor (100 → 1.0).
static func mul(key: String) -> float:
	return _v.get(key, 100) / 100.0

static func number(key: String) -> int:
	return _v.get(key, KNOBS[key][0])

## How much of [kind] of row a House holds, next to what it was built with.
static func rows(kind: String, house: String) -> float:
	return mul("rows_" + kind) * (1.0 if kind in ["drop", "brazier"] else mul("dangers_" + house))
