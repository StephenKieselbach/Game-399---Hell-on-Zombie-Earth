extends CharacterBody3D

signal jumped
signal mantled

@export var base_forward_speed: float = 6.0
@export var strafe_speed: float = 5.2
@export var sprint_multiplier: float = 1.45
@export var jump_velocity: float = 6.8
@export var gravity_strength: float = 22.0
@export var air_control: float = 0.35
@export var lane_half_width: float = 8.5
@export var max_health: int = 100
@export var max_stamina: float = 1.0
@export var sprint_drain_per_sec: float = 0.42
@export var stamina_regen_ground: float = 0.18
@export var stamina_regen_air: float = 0.08
@export var auto_forward_when_idle: bool = true

var mantle_active: bool = false
var mantle_timer: float = 0.0
var mantle_duration: float = 0.22
var _mantle_from: Vector3 = Vector3.ZERO
var _mantle_to: Vector3 = Vector3.ZERO
var health: int = 100
var alive: bool = true
var stamina: float = 1.0

func _ready() -> void:
	health = max_health
	stamina = max_stamina

func _physics_process(delta: float) -> void:
	if not alive:
		velocity = velocity.lerp(Vector3.ZERO, clamp(delta * 10.0, 0.0, 1.0))
		move_and_slide()
		return

	_update_mantle(delta)
	if mantle_active:
		move_and_slide()
		return

	var move_forward_axis := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var move_strafe_axis := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var sprinting := Input.is_action_pressed("sprint") and stamina > 0.08
	var speed_mul := sprint_multiplier if sprinting else 1.0

	# Alternate WASD control scheme:
	# - W/S/A/D directly drive movement axes
	# - Optional idle auto-forward keeps endless-runner feel when no directional key is held
	var has_directional_input: bool = absf(move_forward_axis) > 0.01 or absf(move_strafe_axis) > 0.01
	var desired_forward: float = move_forward_axis
	if auto_forward_when_idle and not has_directional_input:
		desired_forward = 0.45
	var target_local_x: float = move_strafe_axis * strafe_speed * speed_mul
	var target_local_z: float = desired_forward * base_forward_speed * speed_mul

	var facing_basis: Basis = global_transform.basis
	var wish_velocity := facing_basis.x * target_local_x + facing_basis.z * target_local_z
	wish_velocity.y = 0.0

	var control := 1.0 if is_on_floor() else air_control
	velocity.x = lerp(velocity.x, wish_velocity.x, clamp(delta * 12.0 * control, 0.0, 1.0))
	velocity.z = lerp(velocity.z, wish_velocity.z, clamp(delta * 12.0 * control, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= gravity_strength * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity
		jumped.emit()
		_try_start_mantle_probe()

	var drain := sprint_drain_per_sec if sprinting else 0.0
	var regen := 0.0 if sprinting else (stamina_regen_ground if is_on_floor() else stamina_regen_air)
	stamina = clamp(stamina - drain * delta + regen * delta, 0.0, max_stamina)

	move_and_slide()
	global_position.x = clamp(global_position.x, -lane_half_width, lane_half_width)

func _update_mantle(delta: float) -> void:
	if not mantle_active:
		return
	mantle_timer = max(0.0, mantle_timer - delta)
	var t := 1.0 - (mantle_timer / mantle_duration)
	global_position = _mantle_from.lerp(_mantle_to, _smoothstep(t))
	velocity = Vector3.ZERO
	if mantle_timer <= 0.0:
		mantle_active = false
		global_position.x = clamp(global_position.x, -lane_half_width, lane_half_width)

func _try_start_mantle_probe() -> void:
	# Prototype mantle check for Phase 1:
	# Cast a short ray forward and one slightly higher to estimate a low ledge.
	var origin := global_position + Vector3(0.9, 0.9, 0.0).rotated(Vector3.UP, rotation.y)
	var forward := -global_transform.basis.z.normalized()
	var low_from := origin
	var low_to := origin + forward * 1.1
	var high_from := origin + Vector3.UP * 0.9
	var high_to := high_from + forward * 1.1
	var state := get_world_3d().direct_space_state
	var low_hit := state.intersect_ray(PhysicsRayQueryParameters3D.create(low_from, low_to, 1))
	var high_hit := state.intersect_ray(PhysicsRayQueryParameters3D.create(high_from, high_to, 1))
	if low_hit.is_empty() or not high_hit.is_empty():
		return
	if velocity.y < -1.8:
		return
	_mantle_from = global_position
	_mantle_to = global_position + forward * 0.7 + Vector3.UP * 0.8
	mantle_active = true
	mantle_timer = mantle_duration
	mantled.emit()

func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func get_forward_dir() -> Vector3:
	return -global_transform.basis.z.normalized()

func get_yaw() -> float:
	return rotation.y

func apply_damage(amount: int) -> bool:
	if not alive:
		return true
	health = max(0, health - amount)
	if health <= 0:
		alive = false
	return not alive

func revive(at_position: Vector3) -> void:
	alive = true
	health = max_health
	stamina = max_stamina
	global_position = at_position
	velocity = Vector3.ZERO
	mantle_active = false
	mantle_timer = 0.0

func get_health01() -> float:
	return float(health) / float(max(1, max_health))

func get_stamina01() -> float:
	return stamina / max(0.001, max_stamina)

func consume_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina = max(0.0, stamina - amount)
	return true

func _smoothstep(x: float) -> float:
	var t: float = clamp(x, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
