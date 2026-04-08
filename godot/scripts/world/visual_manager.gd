extends Node3D

@export var player_path: NodePath
@export var world_path: NodePath

@onready var _env: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _titan: MeshInstance3D = $TitanProxy
var _player: CharacterBody3D
var _world: Node3D

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_world = get_node_or_null(world_path) as Node3D
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.06, 0.09, 0.14)
	e.fog_enabled = true
	e.fog_density = 0.014
	e.fog_light_color = Color(0.35, 0.38, 0.45)
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 0.92
	e.glow_enabled = true
	e.glow_strength = 0.38
	e.glow_bloom = 0.05
	_env.environment = e

func set_visual_mix(mood01: float, threat01: float, inside01: float, time_s: float) -> void:
	if _env.environment == null:
		return
	var tension01: float = clamp(mood01 * 0.65 + threat01 * 0.35, 0.0, 1.0)
	var sky := Color(0.10, 0.16, 0.26).lerp(Color(0.03, 0.02, 0.05), tension01)
	_env.environment.background_color = sky
	_env.environment.fog_light_color = Color(0.17, 0.2, 0.27).lerp(Color(0.10, 0.04, 0.04), tension01)
	_env.environment.fog_density = lerp(0.012, 0.033, tension01) * (1.0 + inside01 * 0.18)
	_env.environment.adjustment_saturation = lerp(0.95, 0.84, tension01)
	_env.environment.adjustment_contrast = lerp(1.04, 1.16, tension01)
	_env.environment.glow_strength = lerp(0.22, 0.48, tension01)
	_sun.light_energy = lerp(1.00, 0.62, tension01)
	_sun.light_color = Color(0xdb / 255.0, 0xe6 / 255.0, 1.0).lerp(Color(1.0, 0.54, 0.35), smoothstep(0.35, 1.0, tension01))

	if _player != null:
		var p := _player.global_position
		_titan.global_position = Vector3(lerp(0.0, 18.0, mood01), 4.0 + threat01 * 3.0, p.z + 140.0)
		_titan.rotation.y = sin(time_s * 0.05) * 0.1
		_titan.scale = Vector3.ONE * lerp(1.0, 1.8, mood01)

