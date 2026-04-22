extends Node3D

@onready var _player: CharacterBody3D = $Player
@onready var _camera_rig: Node3D = $CameraRig
@onready var _world: Node3D = $WorldRoot
@onready var _enemies: Node3D = $EnemyManager
@onready var _tools: Node3D = $ToolManager
@onready var _audio: Node3D = $AudioManager
@onready var _visuals: Node3D = $WorldVisuals
@onready var _debug_root: Node3D = $DebugRoot
@onready var _phase_label: Label = $UIRoot/PhaseLabel
@onready var _hud_label: Label = $UIRoot/HudLabel
@onready var _msg_label: Label = $UIRoot/MessageLabel
@onready var _hp_bar: ProgressBar = $UIRoot/HealthBar
@onready var _stamina_bar: ProgressBar = $UIRoot/StaminaBar
@onready var _threat_bar: ProgressBar = $UIRoot/ThreatBar
@onready var _pause_button: Button = $UIRoot/PauseButton
@onready var _debug_button: Button = $UIRoot/DebugButton
@onready var _camera_button: Button = $UIRoot/CameraButton

var _paused: bool = false
var _debug_enabled: bool = false
var _distance_best: float = 0.0
var _run_distance: float = 0.0
var _save_path := "user://save.cfg"
var _time_accum: float = 0.0
var _in_silent: bool = false
var _silent_until: float = -1.0
var _next_silent_at: float = 24.0
var _forced_silent_wave: bool = false
var _status_msg: String = ""
var _status_msg_until: float = 0.0

func _ready() -> void:
	print("Phase 7 bootstrap scene loaded.")
	_print_input_status()
	_phase_label.text = "Godot Migration - Phase 7 Cutover Complete"
	_load_save_data()
	_apply_debug_mode()
	_connect_audio_signals()
	_connect_ui_buttons()
	_next_silent_at = 20.0 + randf() * 18.0

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()
	if event.is_action_pressed("debug_toggle"):
		_toggle_debug()
	if event.is_action_pressed("camera_toggle"):
		_toggle_camera()
	if _paused:
		return
	if event.is_action_pressed("place_barricade") and _tools != null and _tools.has_method("try_place_barricade"):
		var ok_barricade := bool(_tools.call("try_place_barricade"))
		if ok_barricade and _audio != null and _audio.has_method("play_sfx"):
			_audio.call("play_sfx", "barricade", 0.58, 0.9 + randf() * 0.08)
	if event.is_action_pressed("throw_beacon") and _tools != null and _tools.has_method("try_throw_beacon"):
		var ok_beacon := bool(_tools.call("try_throw_beacon"))
		if ok_beacon and _audio != null and _audio.has_method("play_sfx"):
			_audio.call("play_sfx", "beacon", 0.48, 0.82 + randf() * 0.08)
	if event.is_action_pressed("attack") and _enemies != null and _enemies.has_method("try_melee_hit"):
		if _audio != null and _audio.has_method("play_sfx"):
			_audio.call("play_sfx", "swing", 0.32, 0.88 + randf() * 0.12)
		var hit := bool(_enemies.call("try_melee_hit"))
		if hit:
			print("Melee hit landed.")

func _process(_delta: float) -> void:
	_time_accum += _delta
	var distance_now := 0.0
	var speed := 0.0
	var grounded := false
	var mantle := false
	var health01 := 1.0
	var stamina01 := 1.0
	if _player != null:
		distance_now = max(0.0, _player.global_position.z - 6.0)
		_run_distance = max(_run_distance, distance_now)
		_distance_best = max(_distance_best, _run_distance)
		speed = Vector2(_player.velocity.x, _player.velocity.z).length()
		grounded = _player.is_on_floor()
		mantle = bool(_player.get("mantle_active"))
		health01 = float(_player.call("get_health01"))
		stamina01 = float(_player.call("get_stamina01"))
	var cam_mode := "First"
	if _camera_rig != null:
		cam_mode = "First" if bool(_camera_rig.get("first_person")) else "Third"
	var world_line := "Chunks: n/a | Inside: n/a | Seed: n/a"
	if _world != null and _world.has_method("get_status_line"):
		world_line = _world.call("get_status_line")
	var enemy_line := "Enemies: n/a"
	if _enemies != null and _enemies.has_method("get_status_line"):
		enemy_line = _enemies.call("get_status_line")
	var tools_line := "Barricades: n/a | Beacons: n/a"
	if _tools != null and _tools.has_method("get_status_line"):
		tools_line = _tools.call("get_status_line")
	var threat01 := 0.0
	if _enemies != null and _enemies.has_method("get_debug_enemies") and _player != null:
		threat01 = _compute_web_style_threat(_player.global_position)
	elif _enemies != null and _enemies.has_method("get_threat01"):
		threat01 = float(_enemies.call("get_threat01"))
	var inside_silent01 := 1.0 if (_world != null and _world.has_method("is_inside_building") and bool(_world.call("is_inside_building"))) else 0.0
	_update_silent_zone_flow()
	var timed_silent01 := 0.0
	if _in_silent:
		timed_silent01 = clamp((_silent_until - _time_accum) / 2.5, 0.0, 1.0)
	var silent01: float = max(inside_silent01, timed_silent01)
	var audio_mood01: float = clamp(_distance_best / 900.0, 0.0, 1.0)
	var visual_mood01: float = clamp(_run_distance / 900.0, 0.0, 1.0)
	var alive := true if _player == null else bool(_player.get("alive"))
	var death_msg := ""
	if _enemies != null and _enemies.has_method("get_death_message"):
		death_msg = String(_enemies.call("get_death_message"))
	_hud_label.text = "Dist: %dm  Best: %dm\nHP: %d%%  Stamina: %d%%  Threat: %d%%\nSpeed: %.2f  Grounded: %s  Mantle: %s\nCamera: %s  Paused: %s  Debug: %s\n%s\n%s\n%s" % [
		int(_run_distance), int(_distance_best),
		int(health01 * 100.0), int(stamina01 * 100.0), int(threat01 * 100.0),
		speed, str(grounded), str(mantle),
		cam_mode, str(_paused), str(_debug_enabled),
		world_line, enemy_line, tools_line
	]
	if _status_msg != "" and _time_accum < _status_msg_until:
		_hud_label.text += "\n" + _status_msg
	_refresh_hud_bars(health01, stamina01, threat01, cam_mode)
	if not alive:
		_hud_label.text += "\n" + death_msg + " (LMB)"
		if Input.is_action_just_pressed("attack"):
			_restart_run()
	if _audio != null:
		if _audio.has_method("set_mix"):
			_audio.call("set_mix", audio_mood01, threat01, silent01)
		if _audio.has_method("update_ambient"):
			var footstep01 := 0.0
			if _player != null and grounded and not mantle and alive:
				footstep01 = clamp(speed / 8.5, 0.0, 1.0)
			_audio.call("update_ambient", _time_accum, threat01, silent01, footstep01)
	if _visuals != null and _visuals.has_method("set_visual_mix"):
		_visuals.call("set_visual_mix", visual_mood01, threat01, silent01, _time_accum)
	if Engine.get_process_frames() % 30 == 0:
		_save_save_data()

func _refresh_hud_bars(health01: float, stamina01: float, threat01: float, cam_mode: String) -> void:
	_hp_bar.value = health01 * 100.0
	_stamina_bar.value = stamina01 * 100.0
	_threat_bar.value = threat01 * 100.0
	if _status_msg != "" and _time_accum < _status_msg_until:
		_msg_label.text = _status_msg
	else:
		_msg_label.text = ""
	_pause_button.text = "Pause: %s" % ("ON" if _paused else "OFF")
	_debug_button.text = "Debug: %s" % ("ON" if _debug_enabled else "OFF")
	_camera_button.text = "Camera: %s" % cam_mode

func _connect_ui_buttons() -> void:
	_pause_button.pressed.connect(Callable(self, "_on_pause_pressed"))
	_debug_button.pressed.connect(Callable(self, "_on_debug_pressed"))
	_camera_button.pressed.connect(Callable(self, "_on_camera_pressed"))

func _toggle_pause() -> void:
	_paused = not _paused
	_apply_pause_mode()

func _toggle_debug() -> void:
	_debug_enabled = not _debug_enabled
	_apply_debug_mode()

func _toggle_camera() -> void:
	if _camera_rig != null:
		_camera_rig.set("first_person", not bool(_camera_rig.get("first_person")))

func _on_pause_pressed() -> void:
	_toggle_pause()

func _on_debug_pressed() -> void:
	_toggle_debug()

func _on_camera_pressed() -> void:
	_toggle_camera()

func _update_silent_zone_flow() -> void:
	if _time_accum > _next_silent_at and not _in_silent:
		_in_silent = true
		_silent_until = _time_accum + 7.5 + randf() * 4.0
		_next_silent_at = _time_accum + 32.0 + randf() * 24.0
		_forced_silent_wave = false
		_show_status("...too quiet.", 2.6)
		if _audio != null and _audio.has_method("play_sfx"):
			_audio.call("play_sfx", "silent", 0.22, 0.62 + randf() * 0.08)
	if _in_silent and _time_accum > _silent_until:
		_in_silent = false
		_show_status("RUN.", 2.0)
		if _audio != null and _audio.has_method("play_sfx"):
			_audio.call("play_sfx", "run_sting", 0.52, 0.92 + randf() * 0.06)
		if not _forced_silent_wave and _enemies != null and _enemies.has_method("spawn_silent_break_wave"):
			_enemies.call("spawn_silent_break_wave")
			_forced_silent_wave = true

func _show_status(msg: String, duration: float) -> void:
	_status_msg = msg
	_status_msg_until = _time_accum + duration

func _restart_run() -> void:
	if _player != null:
		_player.call("revive", Vector3(0, 1.2, 6.0))
	_run_distance = 0.0
	if _enemies != null and _enemies.has_method("restart"):
		_enemies.call("restart")
	if _tools != null and _tools.has_method("restart"):
		_tools.call("restart")
	if _audio != null and _audio.has_method("play_sfx"):
		_audio.call("play_sfx", "restart", 0.4, 0.92)

func _compute_web_style_threat(player_pos: Vector3) -> float:
	var entries: Array = _enemies.call("get_debug_enemies")
	if entries.is_empty():
		return 0.0
	var closest := INF
	for e in entries:
		if typeof(e) != TYPE_DICTIONARY or not e.has("pos"):
			continue
		var ep: Vector3 = e["pos"]
		var d := Vector2(ep.x - player_pos.x, ep.z - player_pos.z).length()
		closest = min(closest, d)
	if not is_finite(closest):
		return 0.0
	return clamp(1.0 - closest / 18.0, 0.0, 1.0)

func _print_input_status() -> void:
	var required_actions := [
		"move_forward",
		"move_back",
		"move_left",
		"move_right",
		"sprint",
		"jump",
		"attack",
		"place_barricade",
		"throw_beacon",
		"pause",
		"debug_toggle",
		"camera_toggle",
		"flashlight_toggle",
		"look_up",
		"look_down"
	]
	var missing: Array[String] = []
	for action_name in required_actions:
		if not InputMap.has_action(action_name):
			missing.append(action_name)
	if missing.is_empty():
		print("Phase 0 input map parity: OK")
	else:
		push_warning("Phase 0 input map missing actions: %s" % ", ".join(missing))

func _apply_pause_mode() -> void:
	if _player != null:
		_player.set_physics_process(not _paused)
	if _world != null:
		_world.set_physics_process(not _paused)
	if _enemies != null:
		_enemies.set_physics_process(not _paused)
	if _tools != null:
		_tools.set_physics_process(not _paused)
	if _camera_rig != null:
		_camera_rig.set_process(not _paused)
	if _audio != null and _audio.has_method("set_paused_audio"):
		_audio.call("set_paused_audio", _paused)

func _apply_debug_mode() -> void:
	if _debug_root != null:
		_debug_root.visible = _debug_enabled

func _load_save_data() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(_save_path)
	if err == OK:
		_distance_best = float(cfg.get_value("game", "best_distance", 0.0))

func _save_save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "best_distance", _distance_best)
	cfg.save(_save_path)

func _connect_audio_signals() -> void:
	if _audio == null:
		return
	if _player != null:
		if _player.has_signal("jumped"):
			_player.connect("jumped", Callable(self, "_on_player_jumped"))
		if _player.has_signal("mantled"):
			_player.connect("mantled", Callable(self, "_on_player_mantled"))
	if _enemies != null:
		if _enemies.has_signal("player_hurt"):
			_enemies.connect("player_hurt", Callable(self, "_on_player_hurt"))
		if _enemies.has_signal("player_died"):
			_enemies.connect("player_died", Callable(self, "_on_player_died"))
		if _enemies.has_signal("melee_hit"):
			_enemies.connect("melee_hit", Callable(self, "_on_enemy_melee_hit"))

func _on_player_jumped() -> void:
	if _audio != null and _audio.has_method("play_sfx"):
		_audio.call("play_sfx", "jump", 0.42, 0.9 + randf() * 0.08)

func _on_player_mantled() -> void:
	if _audio != null and _audio.has_method("play_sfx"):
		_audio.call("play_sfx", "mantle", 0.52, 0.88 + randf() * 0.08)

func _on_player_hurt(amount: int) -> void:
	if _audio != null and _audio.has_method("play_sfx"):
		var vol := 0.5 + float(amount) * 0.012
		_audio.call("play_sfx", "hurt", min(vol, 0.95), 0.82 + randf() * 0.08)

func _on_player_died() -> void:
	if _audio != null and _audio.has_method("play_sfx"):
		_audio.call("play_sfx", "death", 0.5, 0.72)

func _on_enemy_melee_hit() -> void:
	if _audio != null and _audio.has_method("play_sfx"):
		_audio.call("play_sfx", "hit", 0.52, 0.86 + randf() * 0.12)
