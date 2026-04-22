extends Node3D

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const UI_BUS := "UI"
var _music_main: AudioStreamPlayer
var _music_hype: AudioStreamPlayer
var _sfx: Dictionary = {}
var _next_impact_t: float = 0.0
var _next_stomp_t: float = 0.0
var _next_step_t: float = 0.0

func _ready() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_ensure_bus(UI_BUS)
	# Use two distinct tracks so the mix audibly changes in gameplay.
	_music_main = _make_player("MusicMain", MUSIC_BUS, "res://audio/music_orchestral_chase.wav", true)
	_music_hype = _make_player("MusicHype", MUSIC_BUS, "res://audio/music_orchestral_dungeon.ogg", true)
	if _music_hype != null:
		_music_hype.pitch_scale = 1.03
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
	if _music_main != null and not _music_main.playing:
		_music_main.play()
	if _music_hype != null and not _music_hype.playing:
		_music_hype.play(3.0)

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
	var panic01: float = clamp(threat01 * 0.78 + mood01 * 0.22, 0.0, 1.0)
	var surge01: float = smoothstep(0.35, 0.85, panic01)
	var duck: float = 1.0 - 0.84 * silent01
	# Distinct layering: chase bed steady, dungeon tension rises with threat.
	var bed: float = lerp(0.34, 0.66, panic01) * (1.0 - 0.10 * surge01) * duck
	var hype: float = lerp(0.00, 0.62, panic01) * (1.0 + 0.18 * surge01) * duck
	if _music_main != null:
		_music_main.volume_db = linear_to_db(clamp(bed, 0.001, 1.0))
		_music_main.pitch_scale = lerp(0.97, 1.05, panic01)
	if _music_hype != null:
		_music_hype.volume_db = linear_to_db(clamp(hype, 0.001, 1.0))
		_music_hype.pitch_scale = lerp(0.98, 1.08, panic01)

func update_ambient(time_s: float, threat01: float, silent01: float, footstep01: float) -> void:
	if silent01 > 0.85:
		return
	# Keep ambient impacts/stomps muted for now; users reported static-like artifacts.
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

