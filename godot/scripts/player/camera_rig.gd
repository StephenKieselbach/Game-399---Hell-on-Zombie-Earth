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

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_flashlight = SpotLight3D.new()
	_flashlight.name = "Flashlight"
	_flashlight.light_color = Color(1.0, 0.97, 0.9)
	_flashlight.light_energy = 3.8
	_flashlight.spot_range = 24.0
	_flashlight.spot_angle = 34.0
	_flashlight.spot_attenuation = 0.6
	_flashlight.shadow_enabled = true
	_flashlight.shadow_bias = 0.05
	_flashlight.position = Vector3(0.12, -0.08, 0.0)
	_flashlight.rotation_degrees = Vector3(-2.0, 0.0, 0.0)
	_flashlight.visible = flashlight_enabled
	cam.add_child(_flashlight)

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

	if Input.is_action_pressed("look_up"):
		_pitch = clamp(_pitch + key_look_speed * delta, -1.15, 1.15)
	if Input.is_action_pressed("look_down"):
		_pitch = clamp(_pitch - key_look_speed * delta, -1.15, 1.15)

	_player.rotation.y = _yaw
	var player_pos := _player.global_position
	var focus := player_pos + Vector3(0.0, 1.15, 0.0)
	var forward := Vector3(sin(_yaw), 0.0, cos(_yaw)).normalized()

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
