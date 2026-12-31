extends Node
## Autoload "Sfx": sound effects and music. Every file comes from tools/make_audio.py.

const EFFECTS: Array[StringName] = [
	&"throw", &"heave", &"thunk", &"land", &"haul", &"catch", &"catch_heave", &"zip", &"slam", &"roll",
	&"hit", &"hit_heavy", &"block", &"kill", &"smack", &"inflate", &"burst", &"shoot", &"spine", &"zap",
	&"dive", &"bite", &"sing", &"ward_pop", &"spawn", &"pearl", &"brass", &"air", &"chest", &"charm",
	&"door", &"hurt", &"die", &"crate", &"keg", &"freeze", &"ui_move", &"ui_ok", &"ui_back", &"buy",
	&"deny", &"roar", &"boss_slam", &"boss_die", &"tentacle", &"clam_open", &"clam_shut", &"low_air",
	&"creak", &"deck_roll", &"cannon", &"cannon_ready", &"plank_break", &"overboard", &"boing", &"geyser",
	&"crystal", &"mine_beep", &"hook", &"fling", &"trip", &"bell", &"box_drag", &"box_done",
	&"whale_ready", &"whale_call", &"breach", &"idol", &"curse", &"curse_end", &"fish",
	&"sleeper_breath", &"sleeper_wake", &"sleeper_roar", &"hand_slam", &"hand_rake", &"gaze", &"gate", &"whisper",
	&"seal_hit", &"seal_crack", &"dream_throw", &"sleeper_die",
	&"whistle", &"gun_out", &"broadside", &"spit_back", &"cloak_shut", &"cloak_open", &"countess_laugh", &"candle",
	&"pearl_roll", &"pearl_crack", &"lure_on", &"lure_out", &"jaws", &"trawl", &"latch", &"whirlpool", &"cork", &"spout",
	&"weakness", &"skill_ready", &"skill_wait",
	&"laser_charge", &"laser", &"star_spin", &"arm_off", &"mirage", &"vampire", &"drink",
	&"eye_turn", &"sight", &"shaft", &"dome_crack", &"string_cut", &"clank", &"curl", &"ball_roll", &"flip", &"dig", &"shed", &"moult",
	&"fuse", &"noose", &"thread_snap", &"thunderclap", &"wave_rise", &"wave_crash", &"ink_spread", &"flash", &"warm_light", &"grave", &"gnaw",
	&"plate_down", &"plate_up", &"sunbeam", &"spears_ready", &"spears_up", &"hoplite_step", &"hoplite_thrust", &"ray_glide", &"ray_zap",
	&"flop", &"belly_bounce", &"munch", &"sandwich_drop", &"okay", &"transform", &"flex", &"punch", &"pant", &"pop_back", &"wave_bye",
	&"spear_thrust", &"spear_land", &"bowl_fork", &"bowl_ring", &"king_down", &"king_up", &"bind", &"crown_pass",
	&"dome_groan", &"dome_fall", &"pillar_rise", &"pillar_crack", &"atlas_slam", &"atlas_flick", &"atlas_slump", &"atlas_rest",
	&"trident_throw", &"trident_stick", &"trident_haul", &"shark_pass", &"whale_taken", &"whale_freed", &"flood_rise", &"current_turn",
	&"poseidon_roar", &"poseidon_fall",
]
const STINGS: Array[StringName] = [&"victory", &"defeat"]  ## music that plays once
const TWO_MIXES: Array[StringName] = [&"wreck", &"reef", &"trench", &"sleeper", &"midnight", &"atlantis", &"poseidon"]  ## music with a calm version to fade to
const LOOP_FROM := {&"sleeper": 47.12, &"poseidon": 13.92}  ## seconds; the opening plays once. Matches SLEEPER_LOOP and POSEIDON_OPENING in make_audio.py
const VOICES := 24
const GAP_MS := 45  ## the same effect can't start twice within this time
const SILENT := -60.0
const MUFFLED_HZ := 650.0
const OPEN_HZ := 16000.0


## Two players that take turns, so one track can fade out while the next fades in.
class Channel:
	var decks: Array[AudioStreamPlayer] = []
	var fades: Array[Tween] = [null, null]
	var deck := 0
	var track := &""

	func _init(owner: Node, bus: StringName) -> void:
		for i in 2:
			decks.append(owner._player(bus))

	func start(stream: AudioStream, fade: float, full_at_once := false) -> void:
		deck = 1 - deck
		decks[deck].stream = stream
		decks[deck].volume_db = 0.0 if full_at_once or fade <= 0.0 else SILENT
		decks[deck].play()
		_fade(deck, 0.0, fade)

	func stop(fade: float) -> void:
		track = &""
		if decks[deck].playing:
			_fade(deck, SILENT, fade)

	func _fade(i: int, to_db: float, time: float) -> void:
		if fades[i]:
			fades[i].kill()
		var p := decks[i]
		var out := to_db <= SILENT
		if time <= 0.0:
			p.volume_db = to_db
			if out:
				p.stop()
			return
		var t := p.create_tween().set_ignore_time_scale()  # hitstop must not stretch a fade
		fades[i] = t
		# Fading by loudness rather than decibels keeps the middle of a crossfade from dipping.
		t.tween_method(func(v: float) -> void: p.volume_db = linear_to_db(maxf(v, 0.001)),
			db_to_linear(p.volume_db), 0.0 if out else db_to_linear(to_db), time)
		if out:
			t.tween_callback(p.stop)


var _effects := {}  # name -> AudioStream
var _last := {}  # name -> when it last started, in ms
var _voices: Array[AudioStreamPlayer] = []
var _music: Channel
var _ambience: Channel
var _mixes := {}  # name -> AudioStreamSynchronized: the fight mix, then the calm one
var _heat := 1.0  # 1 is the fight mix, 0 the calm one
var _heat_tween: Tween
var _low_pass := AudioEffectLowPassFilter.new()
var _muffled := false
var _muffle_tween: Tween
var _warned := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	Game.apply_settings()
	for id in EFFECTS:
		_effects[id] = _load("res://assets/audio/%s.wav" % id)
	for i in VOICES:
		_voices.append(_player(&"SFX"))
	_music = Channel.new(self, &"Music")
	_ambience = Channel.new(self, &"SFX")


func play(name: StringName, pitch_var := 0.06, volume_db := 0.0, pitch := 1.0) -> void:
	var stream: AudioStream = _effects.get(name)
	if stream == null:
		if not _effects.has(name):  # a missing file was already reported at startup
			_warn("No sound effect called '%s'" % name)
		return
	var now := Time.get_ticks_msec()
	if now - _last.get(name, -GAP_MS) < GAP_MS:
		return
	_last[name] = now
	var p := _voices[_free_voice()]
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.05, pitch * (1.0 + randf_range(-pitch_var, pitch_var)))
	p.play()


func music(name: StringName, fade := 0.8) -> void:
	if name == _music.track:
		return
	var sting := name in STINGS
	var stream := _two_mixes(name) if name in TWO_MIXES else _load("res://assets/audio/music/%s.wav" % name, not sting)
	_music.stop(fade)
	_music.track = name
	if stream:
		_music.start(stream, fade, sting)  # a sting is a reaction to something, so it doesn't fade in


func stop_music(fade := 0.8) -> void:
	_music.stop(fade)


## Fades between the fight mix and the calm mix of the current depth. Both run in step, so the tune carries on.
## The choice is kept when the track changes.
func intensity(high: bool) -> void:
	if _heat_tween:
		_heat_tween.kill()
	_heat_tween = create_tween().set_ignore_time_scale()
	_heat_tween.tween_method(_set_heat, _heat, 1.0 if high else 0.0, 0.5 if high else 2.0)


## Quiet background for a depth: wreck, reef, trench, midnight, city, atlantis or tide. An empty name stops it.
func ambience(name: StringName, fade := 2.0) -> void:
	if name == _ambience.track:
		return
	var stream: AudioStream = null
	if name != &"":
		stream = _load("res://assets/audio/ambience/%s.wav" % name, true)
	_ambience.stop(fade)
	_ambience.track = name
	if stream:
		_ambience.start(stream, fade)


func muffle(on: bool) -> void:
	if on == _muffled:
		return
	_muffled = on
	if _muffle_tween:
		_muffle_tween.kill()
	_muffle_tween = create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_EXPO)
	_muffle_tween.set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	_muffle_tween.tween_property(_low_pass, "cutoff_hz", MUFFLED_HZ if on else OPEN_HZ, 0.35)


func _set_heat(v: float) -> void:
	_heat = v
	for mix: AudioStreamSynchronized in _mixes.values():
		mix.set_sync_stream_volume(0, linear_to_db(maxf(v, 0.001)))
		mix.set_sync_stream_volume(1, linear_to_db(maxf(1.0 - v, 0.001)))


func _two_mixes(name: StringName) -> AudioStream:
	if not _mixes.has(name):
		var mix := AudioStreamSynchronized.new()
		mix.stream_count = 2
		var from: float = LOOP_FROM.get(name, 0.0)
		mix.set_sync_stream(0, _load("res://assets/audio/music/%s.wav" % name, true, from))
		mix.set_sync_stream(1, _load("res://assets/audio/music/%s_calm.wav" % name, true, from))
		_mixes[name] = mix
	_set_heat(_heat)
	return _mixes[name]


## An idle voice, or the one closest to finishing, so a crowd of hits can't cut off a bell or the whale.
func _free_voice() -> int:
	var best := 0
	var least := INF
	for i in VOICES:
		var p := _voices[i]
		if not p.playing:
			return i
		var left := p.stream.get_length() - p.get_playback_position()
		if left < least:
			least = left
			best = i
	return best


func _make_buses() -> void:
	for bus in [&"Music", &"SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	_low_pass.cutoff_hz = OPEN_HZ
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Music"), _low_pass)
	var limiter := AudioEffectHardLimiter.new()  # a crowded fight can add up past full scale
	limiter.ceiling_db = -0.5
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Master"), limiter)


func _player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _load(path: String, loop := false, loop_from := 0.0) -> AudioStream:
	if not ResourceLoader.exists(path):
		_warn("Missing audio file %s" % path)
		return null
	var stream: AudioStreamWAV = load(path)
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = roundi(loop_from * stream.mix_rate)
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream


func _warn(text: String) -> void:
	if not _warned.has(text):
		_warned[text] = true
		push_warning(text)
