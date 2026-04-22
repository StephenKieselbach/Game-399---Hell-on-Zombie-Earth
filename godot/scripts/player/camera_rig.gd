extends Node3D

@export var player_path: NodePath
@export var first_person: bool = true
@export var mouse_sensitivity: float = 0.0022
@export var key_look_speed: float = 1.7
@export var third_distance: float = 4.6
@export var third_height: float = 1.25
@export var third_smooth: float = 10.0
@export var flashlight_enabled: bool = false

@onready var cam: Camera3D = $Camera3D
var _player: CharacterBody3D
var _yaw: float = 0.0
var _pitch: float = 0.0
var _third_pos: Vector3 = Vector3.ZERO
var _flashlight: SpotLight3D
var _weapon_root: Node3D
var _weapon_blade: MeshInstance3D
var _weapon_anim_t: float = 0.0

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_flashlight = SpotLight3D.new()
	_flashlight.name = "Flashlight"
	_flashlight.light_color = Color(1.0, 0.97, 0.9)
	_flashlight.light_energy = 7.2
	_flashlight.spot_range = 34.0
	_flashlight.spot_angle = 34.0
	_flashlight.spot_attenuation = 0.48
	_flashlight.shadow_enabled = true
	_flashlight.shadow_bias = 0.05
	_flashlight.position = Vector3(0.12, -0.08, 0.0)
	_flashlight.rotation_degrees = Vector3(-2.0, 0.0, 0.0)
	_flashlight.visible = flashlight_enabled
	cam.add_child(_flashlight)
	_build_weapon_model()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch = clamp(_pitch - event.relative.y * mouse_sensitivity, -1.15, 1.15)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if _player == null:
		return
	if Input.is_action_just_pressed("camera_toggle"):
		first_person = not first_person
	if Input.is_action_just_pressed("flashlight_toggle"):
		flashlight_enabled = not flashlight_enabled
		_flashlight.visible = flashlight_enabled
	if Input.is_action_just_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if Input.is_action_just_pressed("attack"):
		_weapon_anim_t = 1.0

	if Input.is_action_pressed("look_up"):
		_pitch = clamp(_pitch + key_look_speed * delta, -1.15, 1.15)
	if Input.is_action_pressed("look_down"):
		_pitch = clamp(_pitch - key_look_speed * delta, -1.15, 1.15)

	_player.rotation.y = _yaw
	var player_pos := _player.global_position
	var focus := player_pos + Vector3(0.0, 1.15, 0.0)
	var forward := Vector3(sin(_yaw), 0.0, cos(_yaw)).normalized()
	_weapon_anim_t = maxf(0.0, _weapon_anim_t - delta * 6.8)
	_update_weapon_pose(delta)

	if first_person:
		cam.global_position = player_pos + Vector3(0.0, 1.7, 0.0)
		cam.look_at(cam.global_position + Vector3(forward.x, tan(_pitch) * 0.6, forward.z), Vector3.UP)
		return

	var desired := focus + Vector3(0.0, third_height + _pitch * 0.7, 0.0) - forward * third_distance
	if _third_pos == Vector3.ZERO:
		_third_pos = desired
	_third_pos = _third_pos.lerp(desired, 1.0 - exp(-third_smooth * delta))
	cam.global_position = _third_pos
	cam.look_at(focus, Vector3.UP)

func _build_weapon_model() -> void:
	_weapon_root = Node3D.new()
	_weapon_root.name = "WeaponRoot"
	cam.add_child(_weapon_root)

	var handle := MeshInstance3D.new()
	var handle_mesh := CylinderMesh.new()
	handle_mesh.top_radius = 0.03
	handle_mesh.bottom_radius = 0.035
	handle_mesh.height = 0.86
	handle.mesh = handle_mesh
	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.20, 0.21, 0.24)
	handle_mat.roughness = 0.82
	handle_mat.metallic = 0.35
	handle.material_override = handle_mat
	handle.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	handle.position = Vector3(0.12, -0.06, -0.03)
	_weapon_root.add_child(handle)

	_weapon_blade = MeshInstance3D.new()
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(1.12, 0.07, 0.03)
	_weapon_blade.mesh = blade_mesh
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.88, 0.92, 1.0)
	blade_mat.metallic = 0.92
	blade_mat.roughness = 0.16
	blade_mat.emission_enabled = true
	blade_mat.emission = Color(0.28, 0.08, 0.08)
	blade_mat.emission_energy_multiplier = 0.55
	_weapon_blade.material_override = blade_mat
	_weapon_blade.position = Vector3(0.74, -0.06, -0.03)
	_weapon_root.add_child(_weapon_blade)

	var guard := MeshInstance3D.new()
	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3(0.08, 0.12, 0.06)
	guard.mesh = guard_mesh
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.42, 0.64, 0.82)
	guard_mat.emission_enabled = true
	guard_mat.emission = Color(0.08, 0.2, 0.3)
	guard_mat.emission_energy_multiplier = 0.32
	guard.material_override = guard_mat
	guard.position = Vector3(0.26, -0.06, -0.03)
	_weapon_root.add_child(guard)

func _update_weapon_pose(delta: float) -> void:
	if _weapon_root == null:
		return
	_weapon_root.visible = first_person
	if not first_person:
		return
	var bob: float = sin(Time.get_ticks_msec() * 0.012) * 0.008
	var swing: float = 1.0 - pow(1.0 - _weapon_anim_t, 2.0)
	_weapon_root.position = Vector3(0.44 + bob, -0.34 + absf(bob) * 0.45, -0.66)
	_weapon_root.rotation = Vector3(-0.2 + swing * 0.95, -0.48 - swing * 1.15, -0.04 + swing * 0.5)
	if _weapon_blade != null:
		var blade_mat := _weapon_blade.material_override as StandardMaterial3D
		if blade_mat != null:
			blade_mat.emission_energy_multiplier = lerp(0.34, 1.1, swing)
