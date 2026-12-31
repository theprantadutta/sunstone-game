class_name Ads
extends Node
## Ads, only ever as an offer or a pause between runs — never during play.
##
## - Rewarded: the player chooses to watch and gets the reward only if they
##   finish it. Every button that plays one says so ("Watch ad…", UiKit.AdButton).
##   Placements: second_wind, double_drops, double_offering, free_drops (shop),
##   free_boost (before a run and in the shop), trial (a look for a day),
##   double_glyph, daily.
## - Between runs (paced: never in the first runs, at most every Nth run, never
##   twice within a few minutes, never for players who removed ads):
##     * a rewarded interstitial when one is loaded — announced first by an
##       intro with the reward and a clear "No thanks" (AdMob policy), or
##     * a plain interstitial otherwise.
## - The server's /config switches ads on or off without a release.
##
## This half only holds the rules. Everything that names a class of the AdMob
## plugin is in ads_admob.gd, loaded in the background once the server says ads
## are on: compiling the plugin's ~140 scripts was a fifth of the launch.

signal rewarded_ready_changed(ready: bool)
## Something worth counting: ad_show, ad_revenue, ad_click, ad_failed, ad_consent.
signal happened(event: String, props: Dictionary)

## How asking for a rewarded ad ended.
enum Result { EARNED, SKIPPED, UNAVAILABLE }

const BACKEND := "res://scripts/ads_admob.gd"
const BETWEEN_RUNS_REWARD := 50 ## sun-drops for watching a rewarded interstitial
const FREE_DROPS := 60 ## the shop's "watch ad" gift
const LOAD_WAIT := 6.0 ## seconds a tap waits for an ad that isn't loaded yet

## From the server's /config (the dashboard's Game controls):
var enabled := false
var interstitial_every := 4
var offers_on := true ## the "Watch ad" buttons
var first_runs_free := 3 ## no ads between runs during a player's first runs
var min_gap_seconds := 180.0 ## between two ads the player didn't choose
var no_ads := false: ## bought "Remove ads" (offers the player chooses stay)
	set(v):
		no_ads = v
		if _backend:
			_backend.no_ads = v

var _backend: Node ## ads_admob.gd, once loaded
var _loading := false
var _showing := false
var _runs_since := 0
var _last_shown := -1000.0
## Dev: `files/dev_ads_eager` offers the between-runs ad after every run.
var _eager := FileAccess.file_exists("user://dev_ads_eager")

## Called once the server config is known: loads the plugin half off the main
## thread, which then asks for consent and starts the SDK.
func configure(ads_enabled: bool, every: int, removed: bool) -> void:
	enabled = ads_enabled and OS.get_name() in ["Android", "iOS"]
	interstitial_every = maxi(every, 2)
	no_ads = removed
	if not enabled or _backend or _loading:
		return
	_loading = true
	var script: Script
	if ResourceLoader.load_threaded_request(BACKEND) == OK:
		while ResourceLoader.load_threaded_get_status(BACKEND) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		script = ResourceLoader.load_threaded_get(BACKEND)
	if script == null:
		script = load(BACKEND)
	_backend = script.new()
	_backend.no_ads = no_ads
	add_child(_backend)
	_backend.rewarded_ready_changed.connect(func(ready: bool): rewarded_ready_changed.emit(ready))
	_backend.happened.connect(func(event: String, props: Dictionary): happened.emit(event, props))
	_loading = false
	if not _backend.start():
		enabled = false # no live ad units in this build

## Worth offering one: it's loaded, or on its way (watch() waits for it).
func offers() -> bool:
	return enabled and offers_on and _backend != null and (_backend.has_rewarded() or _backend.rewarded_coming())

## Lets the player revisit their ad privacy choices (from Settings).
func show_privacy_options() -> void:
	if _backend:
		_backend.show_privacy_options()

func privacy_options_required() -> bool:
	return _backend != null and _backend.privacy_options_required()

# ----------------------------------------------------------------- rewarded

func rewarded_ready() -> bool:
	return enabled and _backend != null and _backend.has_rewarded()

## Shows a rewarded ad, waiting up to LOAD_WAIT for one to load. Pay out only
## on EARNED. One at a time: a second ask while one is up is UNAVAILABLE.
func watch(placement: String) -> Result:
	if not enabled or not offers_on or _showing:
		return Result.UNAVAILABLE
	_showing = true
	if not rewarded_ready() and _backend:
		_backend.load_rewarded()
	var until := Time.get_ticks_msec() + int(LOAD_WAIT * 1000.0)
	while not rewarded_ready() and Time.get_ticks_msec() < until:
		if _backend and not _backend.rewarded_coming():
			break # the ad network has none for them right now
		await get_tree().process_frame
	var result := Result.UNAVAILABLE
	if rewarded_ready():
		result = await _backend.show_rewarded(placement)
		# They just watched one: hold the between-runs ad back a while.
		if result != Result.UNAVAILABLE:
			_last_shown = Time.get_ticks_msec() / 1000.0
	_showing = false
	return result

# --------------------------------------------------------------- between runs

## What, if anything, to show as the player leaves a run's results:
## "offer" (a rewarded interstitial — show its intro first), "interstitial",
## or "" (nothing). Applies the pacing rules; call once per finished run.
func between_runs(total_runs: int) -> String:
	_runs_since += 1
	if not enabled or no_ads or _backend == null:
		return ""
	var now := Time.get_ticks_msec() / 1000.0
	if not _eager:
		if total_runs <= first_runs_free or _runs_since < interstitial_every:
			return ""
		if now - _last_shown < min_gap_seconds:
			return ""
	var kind: String = _backend.between_runs_kind()
	if kind != "":
		_runs_since = 0
		_last_shown = now
	return kind

## The rewarded interstitial, after the player let its intro run out (or
## tapped Watch). Returns true when the reward was earned.
func show_rewarded_interstitial() -> bool:
	return _backend != null and await _backend.show_rewarded_interstitial()

## A full-screen ad is up right now.
func on_screen() -> bool:
	return _backend != null and _backend.showing

func show_interstitial() -> void:
	if _backend:
		_backend.show_interstitial()
