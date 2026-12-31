extends Node
## The AdMob half of Ads (ads.gd has the rules): the only script that names the
## plugin's classes, so nothing else pulls them in at launch. Never refer to it
## by preload or as a type; Ads loads it in the background.
##
## - Consent (Google's UMP form, GDPR/CCPA) is asked before any ad is requested.
## - Debug builds always use Google's test ad units; live units come from the
##   gitignored res://ads_config.json, per platform.

signal rewarded_ready_changed(ready: bool)
signal happened(event: String, props: Dictionary)

## Google's public test units — safe to load as often as you like.
const TEST_UNITS := {
	"android": {
		"rewarded": "ca-app-pub-3940256099942544/5224354917",
		"interstitial": "ca-app-pub-3940256099942544/1033173712",
		"rewarded_interstitial": "ca-app-pub-3940256099942544/5354046379",
	},
	"ios": {
		"rewarded": "ca-app-pub-3940256099942544/1712485313",
		"interstitial": "ca-app-pub-3940256099942544/4411468910",
		"rewarded_interstitial": "ca-app-pub-3940256099942544/6978759866",
	},
}
## Live units: {"android": {"rewarded", "interstitial", "rewarded_interstitial"},
## "ios": {…}} — gitignored, shipped with release builds. Missing → no ads.
const LIVE_CONFIG := "res://ads_config.json"

var no_ads := false
var showing := false ## a full-screen ad covers the game
var _live := {}
var _started := false
var _ready_to_load := false
var _rewarded: RewardedAd
var _rewarded_busy := false
var _rewarded_retry := false ## a retry is already waiting
var _interstitial: InterstitialAd
var _rewarded_interstitial: RewardedInterstitialAd
var _rewarded_loader: RewardedAdLoader
var _interstitial_loader: InterstitialAdLoader
var _ri_loader: RewardedInterstitialAdLoader

func _ready() -> void:
	if FileAccess.file_exists(LIVE_CONFIG):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIVE_CONFIG))
		_live = parsed if parsed is Dictionary else {}

func _platform() -> String:
	return "ios" if OS.get_name() == "iOS" else "android"

func _unit(kind: String) -> String:
	if OS.is_debug_build():
		return TEST_UNITS[_platform()][kind]
	var units: Variant = _live.get(_platform(), {})
	return str(units.get(kind, "")) if units is Dictionary else ""

## Asks for consent, then starts the SDK. False when this build has no units.
func start() -> bool:
	if _unit("rewarded") == "":
		return false
	if _started:
		return true
	_started = true
	# Google's consent flow: refresh what we know, show the form if this
	# player still has to choose, then start the SDK.
	var info := UserMessagingPlatform.consent_information
	info.update(ConsentRequestParameters.new(), func() -> void:
		if info.get_is_consent_form_available() and info.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
			UserMessagingPlatform.load_consent_form(
				func(form: ConsentForm) -> void: form.show(func(_e: FormError) -> void: _init_sdk()),
				func(_e: FormError) -> void: _init_sdk())
		else:
			_init_sdk(),
		func(_e: FormError) -> void: _init_sdk())
	return true

## Lets the player revisit their ad privacy choices (from Settings).
func show_privacy_options() -> void:
	if _started:
		UserMessagingPlatform.show_privacy_options_form(func(_e: FormError) -> void: pass)

func privacy_options_required() -> bool:
	if not _started:
		return false
	var status := UserMessagingPlatform.consent_information.get_privacy_options_requirement_status()
	return status == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED

## Counts what an ad does while it's up: seen, tapped, and what it paid (the
## network's own estimate, in millionths of [currency]).
func _count(ad: Variant, callbacks: FullScreenContentCallback, format: String, placement: String) -> void:
	var network := "unknown"
	var info: ResponseInfo = ad.get_response_info()
	if info and info.loaded_adapter_response_info:
		network = info.loaded_adapter_response_info.ad_source_name
	callbacks.on_ad_impression = func() -> void:
		happened.emit("ad_show", {"format": format, "placement": placement, "network": network})
	callbacks.on_ad_clicked = func() -> void:
		happened.emit("ad_tap", {"format": format, "placement": placement, "network": network})
	ad.on_ad_paid = func(value: AdValue) -> void:
		happened.emit("ad_revenue", {"micros": value.value_micros, "currency": value.currency_code,
			"network": network, "format": format, "placement": placement})

var _failed := {} ## formats whose failure to load was already told this session
func _load_failed(format: String, e: LoadAdError) -> void:
	print("[ads] %s failed to load: %s" % [format, e.message])
	if not _failed.has(format):
		_failed[format] = true
		happened.emit("ad_failed", {"format": format, "code": e.code, "message": e.message.left(100)})

func _init_sdk() -> void:
	happened.emit("ad_consent", {"status": str(ConsentInformation.ConsentStatus.find_key(
		UserMessagingPlatform.consent_information.get_consent_status())).to_lower()})
	# Never request ads while consent is still required and not given.
	if UserMessagingPlatform.consent_information.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
		return
	var on_init := OnInitializationCompleteListener.new()
	on_init.on_initialization_complete = func(_s: InitializationStatus) -> void:
		_ready_to_load = true
		load_rewarded()
		_load_interstitial()
		_load_rewarded_interstitial()
	MobileAds.initialize(on_init)

## Shows a full-screen ad that can pay a reward; returns how it ended.
func _show_paying(ad: Variant, format: String, placement: String) -> Ads.Result:
	var outcome := {"result": Ads.Result.SKIPPED}
	var done := [false]
	var callbacks := FullScreenContentCallback.new()
	callbacks.on_ad_dismissed_full_screen_content = func() -> void: done[0] = true
	callbacks.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void:
		outcome.result = Ads.Result.UNAVAILABLE
		done[0] = true
	_count(ad, callbacks, format, placement)
	ad.full_screen_content_callback = callbacks
	var listener := OnUserEarnedRewardListener.new()
	listener.on_user_earned_reward = func(_item: RewardedItem) -> void: outcome.result = Ads.Result.EARNED
	showing = true
	ad.show(listener)
	while not done[0]:
		await get_tree().process_frame
	showing = false
	ad.destroy()
	print("[ads] %s %s: %s" % [format, placement, Ads.Result.keys()[outcome.result]])
	return outcome.result

# ----------------------------------------------------------------- rewarded

func has_rewarded() -> bool:
	return _rewarded != null

## One may still arrive: it's on its way, or the SDK is still starting.
func rewarded_coming() -> bool:
	return _rewarded_busy or not _ready_to_load

func show_rewarded(placement: String) -> Ads.Result:
	if _rewarded == null:
		return Ads.Result.UNAVAILABLE
	var ad := _rewarded
	_rewarded = null
	rewarded_ready_changed.emit(false)
	var result := await _show_paying(ad, "rewarded", placement)
	load_rewarded()
	return result

## Asks for one if none is loaded or on its way.
func load_rewarded() -> void:
	if not _ready_to_load or _rewarded != null or _rewarded_busy:
		return
	_rewarded_busy = true
	if _rewarded_loader == null:
		_rewarded_loader = RewardedAdLoader.new()
	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_rewarded_busy = false
		_rewarded = ad
		rewarded_ready_changed.emit(true)
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void:
		_rewarded_busy = false
		_load_failed("rewarded", e)
		if _rewarded_retry:
			return
		_rewarded_retry = true
		get_tree().create_timer(30.0).timeout.connect(func() -> void:
			_rewarded_retry = false
			load_rewarded())
	_rewarded_loader.load(_unit("rewarded"), AdRequest.new(), cb)

# --------------------------------------------------------------- between runs

## What's loaded for the gap between runs: "offer", "interstitial" or "".
func between_runs_kind() -> String:
	if _rewarded_interstitial != null:
		return "offer"
	return "interstitial" if _interstitial != null else ""

## The rewarded interstitial, after the player let its intro run out (or
## tapped Watch). Returns true when the reward was earned.
func show_rewarded_interstitial() -> bool:
	if _rewarded_interstitial == null:
		return false
	var ad := _rewarded_interstitial
	_rewarded_interstitial = null
	var result := await _show_paying(ad, "rewarded_interstitial", "gift")
	_load_rewarded_interstitial()
	return result == Ads.Result.EARNED

func show_interstitial() -> void:
	if _interstitial == null:
		return
	var ad := _interstitial
	_interstitial = null
	var callbacks := FullScreenContentCallback.new()
	callbacks.on_ad_dismissed_full_screen_content = func() -> void:
		showing = false
		ad.destroy()
		_load_interstitial()
	callbacks.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void:
		showing = false
		ad.destroy()
		_load_interstitial()
	_count(ad, callbacks, "interstitial", "between_runs")
	ad.full_screen_content_callback = callbacks
	showing = true
	ad.show()

func _load_interstitial() -> void:
	if not _ready_to_load or no_ads or _interstitial != null or _unit("interstitial") == "":
		return
	if _interstitial_loader == null:
		_interstitial_loader = InterstitialAdLoader.new()
	var cb := InterstitialAdLoadCallback.new()
	cb.on_ad_loaded = func(ad: InterstitialAd) -> void: _interstitial = ad
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void:
		_load_failed("interstitial", e)
		get_tree().create_timer(60.0).timeout.connect(_load_interstitial)
	_interstitial_loader.load(_unit("interstitial"), AdRequest.new(), cb)

func _load_rewarded_interstitial() -> void:
	if not _ready_to_load or no_ads or _rewarded_interstitial != null or _unit("rewarded_interstitial") == "":
		return
	if _ri_loader == null:
		_ri_loader = RewardedInterstitialAdLoader.new()
	var cb := RewardedInterstitialAdLoadCallback.new()
	cb.on_ad_loaded = func(ad: RewardedInterstitialAd) -> void: _rewarded_interstitial = ad
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void:
		_load_failed("rewarded_interstitial", e)
		get_tree().create_timer(60.0).timeout.connect(_load_rewarded_interstitial)
	_ri_loader.load(_unit("rewarded_interstitial"), AdRequest.new(), cb)
