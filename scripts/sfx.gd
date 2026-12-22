class_name Sfx
extends Node
## Sound effects, music and vibration. Clips are synthesized by
## tools/make_audio.py into assets/audio/; a missing clip just stays silent.

const JUMP := "jump"
const SLIDE := "slide"
const LANE := "lane"
const TURN := "turn"
const COIN := "coin"
const STUMBLE := "stumble"
const CRASH := "crash"
const FALL := "fall"
const ROAR := "roar"
const RESULTS := "results"
const TAP := "tap"
const FLARE := "flare"
const FIZZLE := "fizzle"
const BLAZE := "blaze"
const BAT := "bat"
const GATE := "gate"
const DAWN := "dawn"

const VOLUMES := {
	"jump": -6.0, "slide": -8.0, "lane": -14.0, "turn": -8.0, "coin": -10.0,
	"stumble": -4.0, "crash": -2.0, "fall": -4.0, "roar": -3.0, "results": -6.0, "tap": -10.0,
	"flare": -4.0, "fizzle": -10.0, "blaze": -13.0, "bat": -8.0, "gate": -5.0, "dawn": -4.0,
}

var _streams := {}
var _waiting := {} ## path → clip name, still loading in the background
var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _sound_on := true
var _music_on := true
var _coin_pitch := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -11.0
	add_child(_music)
	# The clips (and 2 MB of music) load in the background: the title doesn't
	# wait for them. A clip asked for before it's in just stays silent.
	# The music loop is set in music.wav.import (forward loop, whole file).
	for clip in VOLUMES.keys() + ["music"]:
		var path := "res://assets/audio/%s.wav" % clip
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
			_waiting[path] = clip

func _process(_delta: float) -> void:
	for path in _waiting.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var clip: String = _waiting[path]
		_waiting.erase(path)
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			continue
		if clip == "music":
			_music.stream = ResourceLoader.load_threaded_get(path)
			play_music()
		else:
			_streams[clip] = ResourceLoader.load_threaded_get(path)
	if _waiting.is_empty():
		set_process(false)

func apply_settings(save: SaveData) -> void:
	_sound_on = save.sound
	_music_on = save.music
	if not _music_on:
		_music.stop()
	elif _music.stream and not _music.playing:
		_music.play()

func play_music() -> void:
	if _music_on and _music.stream and not _music.playing:
		_music.play()

func play(clip: String) -> void:
	if not _sound_on or not _streams.has(clip):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _streams[clip]
			p.volume_db = VOLUMES[clip]
			# Coins climb a pentatonic step each pickup, then wrap.
			if clip == COIN:
				p.pitch_scale = [1.0, 1.125, 1.25, 1.5, 1.667][_coin_pitch]
				_coin_pitch = (_coin_pitch + 1) % 5
			else:
				p.pitch_scale = randf_range(0.96, 1.04)
			p.play()
			return

func vibrate(save: SaveData, ms: int) -> void:
	if save.vibration:
		Input.vibrate_handheld(ms)
