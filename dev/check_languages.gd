extends SceneTree
## Run with godot --headless --path . --script dev/check_languages.gd
## Opens every page in Arabic and lists each text still in English: a data
## string missing from i18n/data_strings.txt, or not translated yet.
## Then `-- hi` (or any language) lists the paragraphs that outgrow their room.

## Names and signs that stay as they are everywhere.
const KEEP := ["SUNSTONE", "Sunstone", "Pranta Dutta", "Privacy", "Terms", "Refunds", "English", "Português", "Bahasa Indonesia", "Español", "Türkçe", "Deutsch", "Italiano", "Tiếng Việt", "you@example.com", "Hit a stone wall"] # (the last is only this test's)

var missing := {}
var crowded := {}

func _wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame

## A paragraph must end before the next text or button on its page.
func _below(l: Label, page: String) -> void:
	var r := Rect2(l.position, Vector2(l.size.x, UiKit.text_height(l) - 6.0))
	for o: Control in l.get_parent().get_children().filter(func(c): return c is Control):
		if o == l or o.is_queued_for_deletion() or not o.visible or not (o is Label or o is UiKit.GlyphButton) or str(o.get("text")) == "":
			continue
		var box := Rect2(o.position, o.size)
		if o is Label:
			box = box.grow_individual(0, -6, 0, 0)
		if o.position.y > l.position.y and box.intersects(r):
			crowded["%s: '%s' runs into '%s'" % [page, l.text.left(40), str(o.text).left(20)]] = true

func _initialize() -> void:
	await process_frame
	var save := SaveData.new()
	save.bank = 100000
	save.runs = 3
	var args := OS.get_cmdline_user_args()
	var lang: String = args[0] if not args.is_empty() else "ar"
	save.lang = lang
	GameUI.apply_language(lang)
	var online := Online.new()
	root.add_child(online)
	online.base_url = "http://127.0.0.1:9"
	var ads := Ads.new()
	var ui := GameUI.new()
	root.add_child(ads)
	root.add_child(ui)
	ui.setup(save, online, ads, Store.new())
	ui.show_title(save)
	var pages := {"title": func(): pass, "settings": ui._open_settings, "developer": ui._open_developer, "howto": ui._open_howto,
		"account": ui._open_account, "email": ui._open_email, "records": ui._open_records, "daily": ui._open_daily,
		"glyphs": ui._open_glyphs, "offerings": ui._open_offerings, "ranks": ui._open_ranks, "shop": ui._open_market,
		"push": ui.ask_for_push, "pause": ui.show_pause, "run": ui.show_hud, "wind": ui.show_second_wind.bind(100, 500),
		"results": ui.show_results.bind("Hit a stone wall", 420, 80, 900, false), "gift": ui.show_reward_offer.bind(50)}
	var latin := RegEx.create_from_string("[A-Za-z]{3,}")
	var arabic := RegEx.create_from_string("[\\x{0600}-\\x{06FF}]")
	for name: String in pages:
		pages[name].call()
		await _wait(0.15)
		var shelves: int = ui.market_tabs.size() if name == "shop" else 1
		for i in shelves:
			if name == "shop":
				ui._market_tab = i
				ui._fill_market()
				await process_frame
				await process_frame
			for c: Control in ui.find_children("*", "Control", true, false):
				if not c.is_visible_in_tree() or c.is_queued_for_deletion() or not "text" in c:
					continue
				var t := str(c.text)
				if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF:
					_below(c, name)
				if lang == "ar" and t not in KEEP and latin.search(t) and not arabic.search(t):
					missing[t] = name
		while ui.close_modal():
			pass
	for t: String in missing:
		print("in English on ", missing[t], ": ", t)
	print("%d texts still in English" % missing.size())
	for t: String in crowded:
		print(lang, " ", t)
	quit(1 if missing.size() + crowded.size() > 0 else 0)
