extends SceneTree
## Run with godot --headless --path . --script dev/check_tuning.gd
## The dashboard's difficulty settings (tuning.gd): as built, every seed gives
## the road it always gave; at any setting, however extreme, a run stays
## playable: a way through every row, speeds and nights in bounds.

## The dealing before tuning existed, hashed for these seeds (d = metres).
var failed := false

func _expect(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error("FAILED: " + what)

func _tune(values: Dictionary, daily := {}, version := 7) -> void:
	Tuning._live = {"version": version, "values": values}
	Tuning._daily = daily

## Everything the road holds up to [upto], in dealing order, without building it.
func _deal(seed: int, upto: float) -> Dictionary:
	var w := World.new()
	w.seed = seed
	w._ev.seed = hash([seed, "road"])
	w._deal_until(upto)
	var all := {"obstacles": [], "pits": [], "drops": [], "jaguars": [], "braziers": []}
	var keys := w._pending.keys()
	keys.sort()
	for i in keys:
		for k: String in all:
			all[k].append_array(w._pending[i][k])
	w.free()
	return all

func _print_of(d: Dictionary) -> int:
	var out := []
	for o in d.obstacles:
		out.append([o.kind, snappedf(o.s, 0.01), o.lane])
	for p in d.pits:
		out.append([snappedf(p.s0, 0.01), p.c0])
	for c in d.drops:
		out.append(snappedf(c.s, 0.01))
	return hash(str(out))

func _initialize() -> void:
	await process_frame
	# As built: the same road, whatever way "nothing changed" is said.
	Tuning.use("", 50)
	var before := {}
	for seed in [1, 77, 2024, 991]:
		before[seed] = _print_of(_deal(seed, 2500.0))
	print("as built: ", before)
	var built: String = FileAccess.get_file_as_string("res://dev/road_as_built.txt").strip_edges()
	_expect(str(before) == built, "roads are what they were before tuning (dev/road_as_built.txt)")
	_tune({"run_speed": 100.0, "rows_jag": 100.0})
	Tuning.use("", 50)
	_expect(Tuning.version == 7 and _print_of(_deal(77, 2500.0)) == before[77], "100% is as built")
	_expect(is_equal_approx(Nights.length(1), 537.5) and Nights.plan(1, 5) == ["dusk", "jaguars", "bats"], "night 1 as built")

	# Extremes, and nonsense from the wire: clamped, and always a way through.
	var low := {}
	var high := {}
	for k: String in Tuning.KNOBS:
		low[k] = -9999.0
		high[k] = 9999.0
	for values: Dictionary in [low, high, {"rows_drop": 0, "rows_brazier": 0, "row_gap": 90, "second_dangers": 200, "run_speed": 120},
			{"run_speed": "fast", "row_gap": null, "night1_second": "moon", "night1_third": "fire"}]:
		_tune(values)
		Tuning.use("", 50)
		for n in range(1, 12):
			for t in [0.0, 0.5, 1.0]:
				var v := Nights.speed(n, t)
				_expect(v >= 6.9 and v <= Nights.MAX_SPEED, "speed %.1f in night %d" % [v, n])
			_expect(Nights.plan(n, 3).size() == 3 and Nights.plan(n, 3).all(func(id): return Nights.HOUSES.has(id)), "three Houses in night %d" % n)
		var road := _deal(5, 3000.0)
		var rows := {}
		for o in road.obstacles:
			if o.kind in ["stela", "blades"]:
				rows[snappedf(o.s, 0.01)] = rows.get(snappedf(o.s, 0.01), 0) + 1
		_expect(rows.values().all(func(n): return n <= 2), "never three lanes of stone")
		print("%4d dangers, %3d pits, %3d jaguars, %4d drops in 3 km" % [road.obstacles.size(), road.pits.size(), road.jaguars.size(), road.drops.size()])
	_expect(Tuning.first_night == ["dusk", "jaguars", "fire"], "an unknown House is as built, a known one is used")

	# Each knob does its thing.
	_tune({"rows_jag": 0, "rows_pit": 0})
	Tuning.use("", 50)
	var calm := _deal(5, 3000.0)
	_expect(calm.jaguars.is_empty() and calm.pits.is_empty(), "no jaguars, no pits when set to 0")
	_tune({"house_fire": 0, "house_cold": 300})
	Tuning.use("", 50)
	var seen := {}
	for seed in 400:
		for id: String in Nights.plan(2, seed):
			seen[id] = seen.get(id, 0) + 1
		_expect(Nights.plan(2, seed)[0] != Nights.plan(2, seed)[1], "Houses don't repeat")
	_expect(not seen.has("fire") and seen.cold > seen.gloom * 1.3, "House weights: %s" % seen)

	# The daily dusk keeps the day's own set; gentle runs are for new players and never on it.
	_tune({"gentle_runs": 5, "gentle_speed": 80}, {"day": "2026-12-31", "version": 3, "values": {"run_speed": 90}})
	Tuning.use("", 2)
	_expect(Tuning.gentle and is_equal_approx(Tuning.speed, 0.8) and Tuning.gap > 1.1, "a new player's run is gentle")
	_expect(Tuning.stale("", 5), "and the sixth isn't")
	_expect(Tuning.stale("2026-12-31", 2), "the daily dusk needs its own road")
	Tuning.use("2026-12-31", 2)
	_expect(Tuning.version == 3 and not Tuning.gentle and is_equal_approx(Tuning.speed, 0.9), "the daily dusk has the day's set")
	Tuning.use("2027-01-01", 2)
	_expect(Tuning.version == 7 and not Tuning.gentle, "the next day has the live one")
	print("Tuning checks failed" if failed else "Tuning checks passed")
	quit(1 if failed else 0)
