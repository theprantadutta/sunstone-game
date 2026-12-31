class_name Firebase
extends Node
## Firebase Analytics and Crashlytics, through our Android plugin
## (SunstoneGoogleSignIn: logEvent, setUser, setUserProperty, setCollection,
## crashLog, setCrashKey, recordError).
##
## Every event the game tracks for our server (Online.track) comes here too:
## - to Analytics under its own name, or as Google's own event where there is
##   one (STANDARD), so GA4's ready-made game reports fill themselves;
## - to Crashlytics as a breadcrumb: a crash report shows what led up to it.
## Script and engine errors become Crashlytics non-fatals, and are handed out
## (error_caught) for our own server; native crashes are Crashlytics' own.
##
## Release builds only: a debug build switches collection off (and its
## manifest starts with it off, see addons/sunstone_google_signin), and sends
## nothing. Firebase is Android only; the errors for our server work on iOS too.

signal error_caught(message: String, where: String)

const MAX_ERRORS := 25 ## per session, so a broken frame can't flood Crashlytics
const DROPS := "sun_drops"

## Not for Analytics: AdMob and Google Play report these to it themselves, and
## errors are Crashlytics'. Sending them too would count them twice.
const OURS_ONLY := ["ad_revenue", "ad_show", "ad_tap", "game_error"]

## Errors caught by the logger, which may run on any thread: drained on the
## main thread in _process.
static var _pending: Array = []
static var _lock := Mutex.new()
static var _logger: ErrorLogger ## one for the app's life: a language change restarts the scene

var _plugin: Object
var _sent := 0
var _seen := {} ## "file:line" → true: each place reported once a session
var _about := {} ## user properties and crash keys as last set, to skip repeats

func _ready() -> void:
	# (has_method is no use here: it can be false for plugin methods on Android.)
	if Engine.has_singleton("SunstoneGoogleSignIn"):
		_plugin = Engine.get_singleton("SunstoneGoogleSignIn")
	if OS.is_debug_build():
		if _plugin:
			_plugin.call("setCollection", false)
			_plugin = null
		set_process(false)
		return
	if _plugin:
		_plugin.call("setCollection", true)
	if _logger == null:
		_logger = ErrorLogger.new()
		OS.add_logger(_logger)

func event(name: String, props: Dictionary) -> void:
	if _plugin == null:
		return
	_plugin.call("crashLog", ("%s %s" % [name, JSON.stringify(props) if not props.is_empty() else ""]).left(300))
	if name in OURS_ONLY:
		return
	for e in standard(name, props):
		_log(e[0], e[1])

## [name] as Analytics should hear it: [[event, params], …].
static func standard(name: String, p: Dictionary) -> Array:
	match name:
		"screen_open":
			return [["screen_view", {"screen_name": p.name, "screen_class": "Sunstone", "from_screen": p.from, "stay": p.stay}]]
		"purchase":
			# Google Play reports the sale itself (in_app_purchase, with its price).
			return [["purchase_granted", p]]
		"first_run_auto":
			return [[name, p], ["tutorial_begin", {}]]
		"run_start":
			return [[name, p], ["level_start", {"level_name": p.mode}]]
		"run_end":
			var all := [[name, p], ["level_end", {"level_name": p.mode, "success": 1 if float(p.nights) >= 1.0 else 0}],
				["post_score", {"score": p.distance, "level": int(p.nights) + 1, "mode": p.mode}]]
			if p.runs == 1:
				all.append(["tutorial_complete", {}])
			if p.drops > 0:
				all.append(["earn_virtual_currency", {"virtual_currency_name": DROPS, "value": p.drops, "source": "run"}])
			return all
		"glyph_earned":
			return [["unlock_achievement", {"achievement_id": p.id}]]
		"glyph_claim", "offering_take", "ad_gift":
			return [[name, p], ["earn_virtual_currency", {"virtual_currency_name": DROPS, "value": p.reward, "source": name}]]
		"market_buy", "boost_buy", "second_wind":
			var spent: int = p.get("drops", 0)
			return [[name, p]] + ([["spend_virtual_currency", {"virtual_currency_name": DROPS, "value": spent,
				"item_name": p.get("id", name)}]] if spent > 0 else [])
		"item_view":
			return [["select_content", {"content_type": p.shelf, "item_id": p.id, "owned": p.owned}]]
		"share_run":
			return [["share", {"content_type": "run", "item_id": "run", "method": "share_sheet", "distance": p.distance}]]
		"sign_in":
			if p.result == "ok":
				return [["sign_up" if p.method == "new_email" else "login", {"method": p.method}]]
	return [[name, p]]

func _log(name: String, props: Dictionary) -> void:
	var flat := {}
	for k in props:
		var v: Variant = props[k]
		flat[str(k)] = v if (v is int or v is float or v is bool or v is String) else str(v)
	_plugin.call("logEvent", name, flat)

## Our player id on events and crashes ("" when signed out).
func set_user(id: String) -> void:
	if _plugin:
		_plugin.call("setUser", id)

## What kind of player this is: Analytics user properties (to split any
## report by) and Crashlytics keys. Values that haven't changed cost nothing.
func describe(props: Dictionary) -> void:
	for k: String in props:
		var v := str(props[k]).left(36)
		if _plugin and _about.get(k) != v:
			_about[k] = v
			_plugin.call("setUserProperty", k, v)
			_plugin.call("setCrashKey", k, v)

## Where the game is right now, for crash reports only.
func crash_keys(props: Dictionary) -> void:
	for k: String in props:
		var v := str(props[k]).left(100)
		if _plugin and _about.get(k) != v:
			_about[k] = v
			_plugin.call("setCrashKey", k, v)

func _process(_delta: float) -> void:
	_lock.lock()
	var batch := _pending.duplicate()
	_pending.clear()
	_lock.unlock()
	for e in batch:
		var where: String = e[1]
		if _sent >= MAX_ERRORS or _seen.has(where):
			continue
		_seen[where] = true
		_sent += 1
		if _plugin:
			_plugin.call("recordError", e[0], where)
		error_caught.emit(e[0], where)

## Hands every error Godot prints (script, engine, shader) to Firebase.
class ErrorLogger:
	extends Logger

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var message := rationale if rationale != "" else code
		Firebase._lock.lock()
		if Firebase._pending.size() < 50:
			Firebase._pending.append([message.left(300), "%s:%d %s" % [file.get_file(), line, function]])
		Firebase._lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass
