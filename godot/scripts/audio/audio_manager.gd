extends Node3D

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const UI_BUS := "UI"

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_c: AudioStreamPlayer
var _sfx: Dictionary = {}
var _next_impact_t: float = 0.0
var _next_stomp_t: float = 0.0
var _next_step_t: float = 0.0

func _ready() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_ensure_bus(UI_BUS)
	_music_a = _make_player("MusicA", MUSIC_BUS, "res://audio/music_orchestral_chase.wav", true)
	_music_b = _make_player("MusicB", MUSIC_BUS, "res://audio/music_orchestral_dungeon.ogg", true)
	_music_c = _make_player("MusicC", MUSIC_BUS, "res://audio/music_symphonic_metal.wav", true)
	_register_sfx("jump", "res://audio/sfx_jump.ogg")
	_register_sfx("mantle", "res://audio/sfx_mantle.ogg")
	_register_sfx("swing", "res://audio/sfx_swing.ogg")
	_register_sfx("hit", "res://audio/sfx_melee_hit.ogg")
	_register_sfx("hurt", "res://audio/sfx_hurt.ogg")
	_register_sfx("death", "res://audio/sfx_sting_gameover.ogg")
	_register_sfx("restart", "res://audio/sfx_restart.wav")
	_register_sfx("beacon", "res://audio/sfx_beacon.ogg")
	_register_sfx("barricade", "res://audio/sfx_barricade.ogg")
	_register_sfx("impact_a", "res://audio/sfx_distant_impact.ogg")
	_register_sfx("impact_b", "res://audio/sfx_distant_impact_b.ogg")
	_register_sfx("stomp", "res://audio/sfx_stomp.ogg")
	_register_sfx("footstep", "res://audio/sfx_footstep.ogg")
	_register_sfx("run_sting", "res://audio/sfx_sting_run.ogg")
	_register_sfx("silent", "res://audio/sfx_silent_dread.ogg")
	_ensure_music_running()

func _ensure_music_running() -> void:
	for p in [_music_a, _music_b, _music_c]:
		if p != null and not p.playing:
			p.play()

func set_paused_audio(paused: bool) -> void:
	if paused:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC_BUS), true)
		AudioServer.set_bus_mute(AudioServer.get_bus_index(SFX_BUS), true)
	else:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC_BUS), false)
		AudioServer.set_bus_mute(AudioServer.get_bus_index(SFX_BUS), false)
		_ensure_music_running()

func set_mix(mood01: float, threat01: float, silent01: float) -> void:
	_ensure_music_running()
	var duck: float = 1.0 - 0.9 * silent01
	_music_a.volume_db = linear_to_db(clamp(lerp(0.24, 0.46, mood01) * lerp(0.85, 1.0, threat01) * duck, 0.001, 1.0))
	_music_b.volume_db = linear_to_db(clamp(lerp(0.12, 0.30, mood01) * lerp(0.45, 1.0, threat01) * duck, 0.001, 1.0))
	_music_c.volume_db = linear_to_db(clamp(lerp(0.10, 0.34, mood01) * lerp(0.68, 1.0, threat01) * duck, 0.001, 1.0))
	var rate: float = clamp(lerp(0.94, 1.05, threat01 * 0.55 + mood01 * 0.45) * (1.0 - 0.05 * silent01), 0.88, 1.10)
	_music_a.pitch_scale = rate
	_music_b.pitch_scale = clamp(rate * 0.985, 0.88, 1.06)
	_music_c.pitch_scale = clamp(rate * 1.01, 0.92, 1.12)

func update_ambient(time_s: float, threat01: float, silent01: float, footstep01: float) -> void:
	if silent01 > 0.85:
		return
	if time_s >= _next_impact_t:
		var spacing: float = lerp(5.0, 1.6, min(1.0, threat01 * 0.8 + time_s * 0.003))
		_next_impact_t = time_s + spacing + randf() * spacing
		if randf() < 0.45:
			play_sfx("impact_a", 0.13 + threat01 * 0.18, 0.74 + randf() * 0.2)
		else:
			play_sfx("impact_b", 0.13 + threat01 * 0.18, 0.68 + randf() * 0.2)
	if time_s >= _next_stomp_t:
		var spacing2: float = lerp(6.0, 2.5, min(1.0, time_s * 0.002))
		_next_stomp_t = time_s + spacing2 + randf() * spacing2
		play_sfx("stomp", 0.14 + threat01 * 0.14, 0.48 + randf() * 0.14)
	if footstep01 > 0.15 and time_s >= _next_step_t:
		_next_step_t = time_s + lerp(0.38, 0.22, footstep01)
		play_sfx("footstep", 0.16 * footstep01, 0.9 + randf() * 0.1)

func play_sfx(sfx_name: String, volume_linear: float = 0.5, pitch: float = 1.0) -> void:
	var p: AudioStreamPlayer = _sfx.get(sfx_name, null)
	if p == null:
		return
	p.stop()
	p.volume_db = linear_to_db(clamp(volume_linear, 0.001, 1.0))
	p.pitch_scale = pitch
	p.play()

func _register_sfx(sfx_name: String, path: String) -> void:
	_sfx[sfx_name] = _make_player("SFX_%s" % sfx_name, SFX_BUS, path, false)

func _make_player(node_name: String, bus_name: String, path: String, looped: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus_name
	var stream: AudioStream = load(path)
	if stream == null:
		push_warning("Audio missing: %s" % path)
	else:
		if stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
		elif stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = looped
		p.stream = stream
	add_child(p)
	return p

func _ensure_bus(bus_name: String) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		return
	AudioServer.add_bus(AudioServer.get_bus_count())
	var new_idx := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(new_idx, bus_name)
