extends SceneTree
## Run with godot --headless --path . --script dev/check_analytics.gd
## Opens every page of the game against a pretend server on this PC and checks
## what gets tracked: every screen is named, every button has an id, events
## reach the server whole, survive its absence, and turn into valid Analytics
## events. No sign-in, no real network, no writes to player progress.

const PORT := 18395

var server := TCPServer.new()
var peers: Array = [] ## [[stream, bytes so far]]
var answer := 200
var got: Array = [] ## events the pretend server took
var client_header := ""
var failed := false

func _expect(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error("FAILED: " + what)

func _serve() -> void:
	while server.is_connection_available():
		peers.append([server.take_connection(), PackedByteArray()])
	for p in peers.duplicate():
		var c: StreamPeerTCP = p[0]
		c.poll()
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			peers.erase(p)
			continue
		var n := c.get_available_bytes()
		if n > 0:
			p[1].append_array(c.get_data(n)[1])
		var text: String = p[1].get_string_from_utf8()
		var cut := text.find("\r\n\r\n")
		if cut < 0:
			continue
		var size := 0
		for line in text.left(cut).split("\r\n"):
			if line.to_lower().begins_with("content-length:"):
				size = line.split(":")[1].to_int()
			if line.begins_with("X-Sunstone-Client:"):
				client_header = line.split(":", true, 1)[1].strip_edges()
		if text.substr(cut + 4).to_utf8_buffer().size() < size:
			continue
		if "/events" in text.left(60) and answer == 200:
			got.append_array(JSON.parse_string(text.substr(cut + 4)))
		c.put_data(("HTTP/1.1 %d X\r\nContent-Length: 2\r\nConnection: close\r\n\r\n{}" % answer).to_utf8_buffer())
		peers.erase(p)

func _wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		_serve()
		await process_frame

func _buttons(root_node: Node) -> Array:
	var out: Array = []
	for c in root_node.find_children("*", "Control", true, false):
		if c is UiKit.GlyphButton and not c.is_queued_for_deletion():
			out.append(c)
	return out

func _tap(b: Control) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = b.size / 2.0
		b._gui_input(e)

## Where a label's words are, whatever the size of its box.
func _ink(l: Label) -> Rect2:
	var box := l.get_global_rect()
	var w := minf(l.get_minimum_size().x * l.get_global_transform().get_scale().x, box.size.x)
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		box.position.x = box.end.x - w
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		box.position.x += (box.size.x - w) * 0.5
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		box.size.x = w
	return box

func _initialize() -> void:
	await process_frame
	_expect(server.listen(PORT, "127.0.0.1") == OK, "the pretend server started")
	var save := SaveData.new()
	save.bank = 100000
	var online := Online.new()
	root.add_child(online)
	online.base_url = "http://127.0.0.1:%d" % PORT
	online._events.clear()
	online._state = {"jwt": "test", "jwt_exp": Time.get_unix_time_from_system() + 9999.0, "refresh_token": ""}
	var ads := Ads.new()
	var store := Store.new()
	var ui := GameUI.new()
	root.add_child(ads)
	root.add_child(ui)
	ui.setup(save, online, ads, store)
	ui.show_title(save)
	await _wait(0.4)

	# Every page: named, and every button on it has an id.
	var pages := {"settings": ui._open_settings, "developer": ui._open_developer, "language": ui._open_language, "howto": ui._open_howto, "legal": ui._open_legal,
		"account": ui._open_account, "email": ui._open_email, "records": ui._open_records, "daily_dusk": ui._open_daily,
		"glyphs": ui._open_glyphs, "offerings": ui._open_offerings, "ranks": ui._open_ranks, "shop": ui._open_market,
		"confirm": ui.ask_for_push, "pause": ui.show_pause, "run": ui.show_hud, "second_wind": ui.show_second_wind.bind(100, 500),
		"results": ui.show_results.bind("Hit a stone wall", 420, 80, 900, false), "gift_offer": ui.show_reward_offer.bind(50)}
	for name: String in pages:
		pages[name].call()
		await _wait(0.35)
		_expect(ui.screen == name, "screen is %s, not %s" % [name, ui.screen])
		if name == "shop":
			for i in ui.market_tabs.size():
				ui._market_tab = i
				ui._fill_market()
				for b in _buttons(ui):
					_expect(b.id != "", "a button on the %s shelf has an id (%s)" % [ui.market_tabs[i], b.text])
		for b in _buttons(ui):
			_expect(b.id != "", "a button on %s has an id (%s)" % [name, b.text])
		# Every page over the game has the X, on its own top corner, and it closes just that page.
		if name != "run":
			var xs := ui.find_children("*", "Control", true, false).filter(func(c): return c is UiKit.GlyphIcon and c.icon == UiKit.GlyphIcon.Icon.CLOSE and c.is_visible_in_tree() and not c.is_queued_for_deletion())
			_expect(xs.size() >= 1, "%s has an X" % name)
			for x: Control in xs:
				for l: Label in ui.find_children("*", "Label", true, false):
					if l.is_visible_in_tree() and not l.is_queued_for_deletion() and x.get_parent().is_ancestor_of(l):
						_expect(not _ink(l).intersects(x.get_global_rect().grow(-10.0)), "'%s' on %s is clear of the X" % [l.text, name])
			if xs.size() == 1 and name not in ["pause", "second_wind", "results"]:
				_tap(xs[0])
				await process_frame
				_expect(ui._screen_now() != name, "the X closes %s" % name)
		while ui.close_modal():
			pass
	print("%d screens named, every button has an id" % pages.size())

	# A tap says which button on which page; a switch says its new value.
	ui.show_title(save)
	ui._open_settings()
	await _wait(0.3)
	for b in _buttons(ui._settings):
		if b.id == "swipe_firm":
			_tap(b)
	var taps := online._events.filter(func(e): return e.name == "tap") + got.filter(func(e): return e.name == "tap")
	_expect(taps.any(func(e): return e.props.button == "swipe_firm" and e.props.screen == "settings"), "a tap is counted")
	var kept := online._events + got
	_expect(kept.any(func(e): return e.name == "setting" and e.props.name == "swipe" and e.props.value == "firm"), "a setting is counted")

	# "How was that run?" comes from the third run on, then every fifth, and its answer carries the run's facts.
	ui.close_modal()
	ui.run_facts = {"house": "bats", "cause": "Hit a stone wall", "tuning": 3}
	for runs in [2, 3, 5, 8]:
		save.runs = runs
		ui.show_results("Hit a stone wall", 420, 80, 900, false)
		await _wait(0.2)
		var asked := _buttons(ui).filter(func(b): return b.id == "feel_hard" and b.is_visible_in_tree())
		_expect(asked.size() == (1 if runs in [3, 8] else 0), "asked how it was after run %d: %d" % [runs, asked.size()])
		if runs == 8 and not asked.is_empty():
			_tap(asked[0])
	var felt := (online._events + got).filter(func(e): return e.name == "run_feel")
	_expect(felt.size() == 1 and felt[0].props.get("answer") == "hard" and felt[0].props.get("house") == "bats" and felt[0].props.get("tuning") == 3, "the answer is counted with the run's facts: %s" % [felt])

	# Everything gets through, once, under one session, with the phone described.
	online._flush_events()
	await _wait(0.8)
	_expect(online._events.is_empty(), "everything was sent")
	var total := got.size()
	_expect(total > 20, "%d events arrived" % total)
	var valid := RegEx.create_from_string("^[a-z][a-z0-9_]{1,39}$")
	for e in got:
		_expect(valid.search(e.name) != null and JSON.stringify(e.props).length() < 2048, "%s is something the server keeps" % e.name)
		_expect(e.session == Online._session and e.version == str(ProjectSettings.get_setting("application/config/version")), "%s carries its session and version" % e.name)
	for part in ["v=", ";b=", ";p=", ";d=", ";o=", ";l=", ";s="]:
		_expect(part in client_header, "the header has " + part)
	print("%d events sent; header: %s" % [total, client_header])

	# A server that's down or busy loses nothing, and neither does closing the game.
	for code in [503, 429]:
		answer = code
		online.track("lesson", {"key": "jump", "runs": code})
		online._flush_events()
		await _wait(0.4)
	online.keep_events()
	var again := Online.new()
	root.add_child(again)
	_expect(again._events.size() == 2, "the next launch finds what wasn't sent (%d)" % again._events.size())
	again.free()
	answer = 200
	online._flush_events()
	await _wait(0.5)
	_expect(got.size() == total + 2, "it arrives once the server is back")
	_expect(Online._read_json(Online.EVENTS_PATH, []).is_empty(), "and isn't sent again")
	DirAccess.remove_absolute(Online.EVENTS_PATH)

	# What Analytics hears: Google's names, and values it accepts.
	var run := {"mode": "free", "distance": 640, "drops": 40, "nights": 0.4, "runs": 1}
	var samples := got + [{"name": "run_start", "props": {"mode": "free"}}, {"name": "run_end", "props": run}, {"name": "first_run_auto", "props": {}},
		{"name": "purchase", "props": {"product": "x", "granted": true}}, {"name": "glyph_earned", "props": {"id": "a"}},
		{"name": "glyph_claim", "props": {"id": "a", "reward": 50}}, {"name": "ad_gift", "props": {"reward": 50}},
		{"name": "market_buy", "props": {"id": "a", "drops": 300}}, {"name": "second_wind", "props": {"distance": 3, "by": "ad", "drops": 0}},
		{"name": "item_view", "props": {"id": "a", "shelf": "Hats", "owned": false}}, {"name": "share_run", "props": {"distance": 3}},
		{"name": "sign_in", "props": {"method": "google", "result": "ok"}}, {"name": "sign_in", "props": {"method": "google", "result": "failed"}}]
	var reserved := ["ad_click", "ad_impression", "ad_reward", "app_update", "app_remove", "app_exception", "error", "first_open",
		"in_app_purchase", "notification_open", "notification_receive", "os_update", "session_start", "user_engagement"]
	var names := {}
	for e in samples:
		for out in Firebase.standard(e.name, e.props):
			names[out[0]] = true
			_expect(valid.search(out[0]) != null and out[0] not in reserved and out[1].size() <= 25, "%s is a valid Analytics event" % out[0])
			for k in out[1]:
				_expect(str(k).length() <= 40, "%s.%s fits" % [out[0], k])
	for must in ["screen_view", "level_start", "level_end", "post_score", "tutorial_begin", "tutorial_complete", "earn_virtual_currency",
		"spend_virtual_currency", "unlock_achievement", "share", "login", "purchase_granted"]:
		_expect(names.has(must), "Analytics gets " + must)

	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	var build := str(ProjectSettings.get_setting("application/config/build"))
	_expect(presets.count("version/code=" + build) == presets.count("version/code=") and ('application/version="%s"' % build) in presets,
		"project.godot's build number matches every export preset")
	print("Analytics checks failed" if failed else "Analytics checks passed")
	store.free()
	quit(1 if failed else 0)
