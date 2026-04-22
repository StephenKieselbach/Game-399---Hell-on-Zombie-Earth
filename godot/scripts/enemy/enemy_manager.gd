extends Node3D

signal player_hurt(amount: int)
signal player_died
signal melee_hit
signal enemy_killed(kind: String)

@export var player_path: NodePath
@export var enemy_seed: int = 1337
@export var tool_manager_path: NodePath

var _player: CharacterBody3D
var _tools: Node3D
var _rng := RandomNumberGenerator.new()
var _enemies: Array[Dictionary] = []
var _spawn_cd: float = 0.0
var _front_spawn_cd: float = 2.5
var _lurker_spawn_cd: float = 4.0
var _damage_cd: float = 0.0
var _distance_max: float = 0.0
var _dead_message: String = ""
var _threat01: float = 0.0
var _frame_flip: bool = false
@export var max_sim_distance: float = 120.0
const ENEMY_MAX_HP := 3
const MELEE_DAMAGE := 1
const MELEE_REACH := 4.8
const MELEE_HEIGHT_REACH := 3.2
const MELEE_FRONT_DOT := -0.65
var _enemy_mesh_paths := {
	"weak": [
		"res://models/kenney_roads/road-straight-barrier-end.obj",
		"res://models/kenney_roads/construction-barrier.obj",
		"res://models/kenney_city/building-skyscraper-c.obj"
	],
	"strong": [
		"res://models/kenney_city/building-skyscraper-a.obj",
		"res://models/kenney_city/building-skyscraper-b.obj",
		"res://models/kenney_city/building-skyscraper-d.obj"
	],
	"lurker": [
		"res://models/kenney_roads/road-side-barrier.obj",
		"res://models/kenney_roads/road-straight-barrier-end.obj",
		"res://models/kenney_city/building-skyscraper-e.obj"
	]
}

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_tools = get_node_or_null(tool_manager_path) as Node3D
	_rng.seed = enemy_seed
	if _player == null:
		push_error("EnemyManager: player_path invalid.")
		return
	for i in range(3):
		_spawn_enemy("weak", 24.0 + float(i) * 8.0, false)

func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_frame_flip = not _frame_flip
	_distance_max = max(_distance_max, _player.global_position.z - 6.0)
	_spawn_cd = max(0.0, _spawn_cd - delta)
	_front_spawn_cd = max(0.0, _front_spawn_cd - delta)
	_lurker_spawn_cd = max(0.0, _lurker_spawn_cd - delta)
	_damage_cd = max(0.0, _damage_cd - delta)

	if _player.get("alive"):
		_update_spawns()
	_update_enemies(delta)

func get_status_line() -> String:
	return "Enemies: %d (strong: %d)  Dist: %dm  HP: %d  Threat: %.2f" % [
		_enemies.size(),
		_count_kind("strong"),
		int(_distance_max),
		int(_player.get("health")) if _player != null else 0,
		_threat01
	]

func get_threat01() -> float:
	return _threat01

func get_debug_enemies() -> Array:
	var out: Array = []
	for e in _enemies:
		var kind: String = e["kind"]
		out.append({
			"pos": e["pos"],
			"kind": kind,
			"aggro": 5.5 if kind == "weak" else (6.5 if kind == "lurker" else 7.2)
		})
	return out

func try_melee_hit() -> bool:
	if _player == null or not _player.get("alive"):
		return false
	var p: Vector3 = _player.global_position
	var fwd: Vector3 = _player.call("get_forward_dir")
	var hit_any := false
	var to_remove: Array[int] = []
	for i in range(_enemies.size()):
		var e := _enemies[i]
		var ep: Vector3 = e["pos"]
		var to_enemy := ep - p
		var horiz := Vector2(to_enemy.x, to_enemy.z)
		var d := horiz.length()
		if d > MELEE_REACH or absf(to_enemy.y) > MELEE_HEIGHT_REACH:
			continue
		var dir := Vector3(to_enemy.x, 0.0, to_enemy.z).normalized()
		var in_front := dir.dot(fwd) > MELEE_FRONT_DOT
		if not in_front and d > 2.2:
			continue
		hit_any = true
		e["hp"] = int(e["hp"]) - MELEE_DAMAGE
		if int(e["hp"]) <= 0:
			to_remove.append(i)
			enemy_killed.emit(String(e["kind"]))
		_enemies[i] = e
		melee_hit.emit()
	for i in range(to_remove.size() - 1, -1, -1):
		_remove_enemy(to_remove[i])
	return hit_any

func spawn_silent_break_wave() -> void:
	if _player == null:
		return
	_spawn_enemy("strong", 18.0, false)
	_spawn_enemy("lurker", 22.0, false)

func restart() -> void:
	for e in _enemies:
		var n: Node3D = e["node"]
		if is_instance_valid(n):
			n.queue_free()
	_enemies.clear()
	_spawn_cd = 0.0
	_front_spawn_cd = 2.5
	_lurker_spawn_cd = 4.0
	_damage_cd = 0.0
	_distance_max = 0.0
	_dead_message = ""
	for i in range(3):
		_spawn_enemy("weak", 24.0 + float(i) * 8.0, false)

func get_death_message() -> String:
	return _dead_message

func _update_spawns() -> void:
	if _spawn_cd <= 0.0 and _enemies.size() < 10:
		_spawn_enemy("weak", _rng.randf_range(24.0, 44.0), false)
		_spawn_cd = _rng.randf_range(1.2, 2.3)
	if _distance_max > 120.0 and _lurker_spawn_cd <= 0.0:
		_spawn_enemy("lurker", _rng.randf_range(26.0, 40.0), false)
		_lurker_spawn_cd = _rng.randf_range(4.0, 6.5)
	if _distance_max > 320.0 and _rng.randf() < 0.02 and _enemies.size() < 12:
		_spawn_enemy("strong", _rng.randf_range(34.0, 48.0), false)
	if _distance_max > 70.0 and _front_spawn_cd <= 0.0 and _enemies.size() < 12:
		var roll := _rng.randf()
		if roll < 0.62:
			_spawn_enemy("weak", _rng.randf_range(16.0, 24.0), true)
		elif roll < 0.9:
			_spawn_enemy("lurker", _rng.randf_range(18.0, 28.0), true)
		else:
			_spawn_enemy("strong", _rng.randf_range(22.0, 32.0), true)
		_front_spawn_cd = _rng.randf_range(3.4, 5.2)

func _update_enemies(delta: float) -> void:
	if _player == null:
		return
	var p: Vector3 = _player.global_position
	var closest := 9999.0
	var remove_idx: Array[int] = []
	for i in range(_enemies.size()):
		var e := _enemies[i]
		var ep: Vector3 = e["pos"]
		var ev: Vector3 = e["vel"]
		var kind: String = e["kind"]

		var target: Vector3 = _choose_target(kind, p)
		var to: Vector3 = target - ep
		to.y = 0.0
		var dist: float = max(0.001, to.length())
		closest = min(closest, Vector2(ep.x - p.x, ep.z - p.z).length())
		if dist > max_sim_distance:
			continue
		var dir: Vector3 = to / dist
		var speed: float = 5.8
		if kind == "weak":
			speed = lerp(4.3, 5.6, clamp(_distance_max / 900.0, 0.0, 1.0))
		elif kind == "strong":
			speed = lerp(4.9, 6.2, clamp(_distance_max / 900.0, 0.0, 1.0))
		elif kind == "lurker":
			speed = lerp(5.2, 6.6, clamp(_distance_max / 900.0, 0.0, 1.0))

		# Player should usually outrun enemies.
		# Only add pressure when the horde is very dense.
		var crowd01: float = clamp((float(_enemies.size()) - 10.0) / 8.0, 0.0, 1.0)
		speed *= lerp(1.0, 1.1, crowd01)

		var lane_bias: float = clamp(p.x - ep.x, -2.5, 2.5) * (0.9 if kind == "lurker" else 0.6)
		dir.x += lane_bias * 0.08
		dir = dir.normalized()
		ev.x = lerp(ev.x, dir.x * speed, clamp(delta * 10.0, 0.0, 1.0))
		ev.z = lerp(ev.z, dir.z * speed, clamp(delta * 10.0, 0.0, 1.0))
		ev.y -= 18.0 * delta
		if _tools != null and _tools.has_method("get_enemy_slow_factor"):
			var slow: float = float(_tools.call("get_enemy_slow_factor", ep, kind))
			ev *= slow
		# If an enemy is stalled by obstacles for too long, give it a brief push
		# so stalled groups eventually rejoin the chase.
		var stuck_t: float = float(e.get("stuck_t", 0.0))
		var horiz_speed := Vector2(ev.x, ev.z).length()
		if dist > 4.0 and horiz_speed < 1.0:
			stuck_t += delta
		else:
			stuck_t = maxf(0.0, stuck_t - delta * 0.5)
		if stuck_t > 1.6:
			ev.x += dir.x * 2.8
			ev.z += dir.z * 2.8
			stuck_t = 0.4
		# Disable old side-dash behavior; it made enemies cling too aggressively.

		ep += ev * delta
		if ep.y < 0.0:
			ep.y = 0.0
			ev.y = 0.0

		var node: Node3D = e["node"]
		if is_instance_valid(node):
			node.global_position = ep
			node.look_at(ep + Vector3(ev.x, 0.0, ev.z), Vector3.UP)
			var visual: Node3D = e.get("visual", null)
			if visual != null and is_instance_valid(visual):
				var t := Time.get_ticks_msec() * 0.001
				var phase: float = float(e.get("hover_phase", 0.0))
				visual.position.y = 1.0 + sin(t * 2.2 + phase) * 0.14

		# Contact damage
		if bool(_player.get("alive")):
			var catch_radius := 0.75
			if kind == "strong":
				catch_radius = 0.9
			elif kind == "lurker":
				catch_radius = 0.85
			var d_catch := Vector2(ep.x - p.x, ep.z - p.z).length()
			if d_catch < catch_radius and absf(ep.y - p.y) < 1.3 and _damage_cd <= 0.0:
				var dmg := 10
				if kind == "strong":
					dmg = 20
				elif kind == "lurker":
					dmg = 12
				_damage_cd = 0.45
				var dead := bool(_player.call("apply_damage", dmg))
				player_hurt.emit(dmg)
				if dead:
					_dead_message = "You died. Click to restart."
					player_died.emit()

		if ep.z < p.z - 80.0:
			remove_idx.append(i)

		e["pos"] = ep
		e["vel"] = ev
		e["stuck_t"] = stuck_t
		_enemies[i] = e

	for i in range(remove_idx.size() - 1, -1, -1):
		_remove_enemy(remove_idx[i])
	_threat01 = clamp(1.0 - closest / 18.0, 0.0, 1.0)

func _choose_target(kind: String, player_pos: Vector3) -> Vector3:
	if _tools == null or not _tools.has_method("get_beacons_positions"):
		return player_pos
	var beacons: Array = _tools.call("get_beacons_positions")
	if beacons.is_empty():
		return player_pos
	var best: Vector3 = player_pos
	var best_score: float = -INF
	for b in beacons:
		var bp: Vector3 = b
		var d := Vector2(bp.x - player_pos.x, bp.z - player_pos.z).length()
		var score := -d + (6.0 if kind == "weak" else 1.5)
		if score > best_score:
			best_score = score
			best = bp
	var pull := 1.0 if kind == "weak" else 0.2
	return player_pos.lerp(best, pull)

func _spawn_enemy(kind: String, z_dist: float, ahead: bool) -> void:
	if _player == null:
		return
	var p := _player.global_position
	var e_node := CharacterBody3D.new()
	e_node.name = "Enemy_%s" % kind
	var capsule := CapsuleMesh.new()
	capsule.height = 1.2 if kind != "strong" else 1.5
	capsule.radius = 0.32 if kind != "strong" else 0.42
	var visual := _build_floating_humanoid(kind)
	e_node.add_child(visual)

	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = capsule.height
	shape.radius = capsule.radius
	col.shape = shape
	col.position = Vector3(0.0, 0.9, 0.0)
	e_node.add_child(col)

	var x := _rng.randf_range(-6.5, 6.5)
	var z := p.z + z_dist if ahead else p.z - z_dist
	e_node.position = Vector3(x, 0.0, z)
	add_child(e_node)

	_enemies.append({
		"node": e_node,
		"kind": kind,
		"hp": ENEMY_MAX_HP,
		"pos": e_node.position,
		"vel": Vector3.ZERO,
		"stuck_t": 0.0,
		"visual": visual,
		"hover_phase": _rng.randf() * TAU
	})

func _remove_enemy(index: int) -> void:
	var e := _enemies[index]
	var n: Node3D = e["node"]
	if is_instance_valid(n):
		n.queue_free()
	_enemies.remove_at(index)

func _count_kind(kind: String) -> int:
	var count := 0
	for e in _enemies:
		if String(e["kind"]) == kind:
			count += 1
	return count

func _load_enemy_mesh(kind: String) -> Mesh:
	var options: Array = _enemy_mesh_paths.get(kind, [])
	if options.is_empty():
		return null
	var path: String = String(options[_rng.randi_range(0, options.size() - 1)])
	var res: Resource = load(path)
	if res is Mesh:
		return res as Mesh
	return null

func _fit_mesh_to_size(mesh_node: MeshInstance3D, target_size: Vector3) -> void:
	if mesh_node.mesh == null:
		return
	var aabb: AABB = mesh_node.mesh.get_aabb()
	var src_size: Vector3 = aabb.size
	if src_size.x <= 0.001 or src_size.y <= 0.001 or src_size.z <= 0.001:
		return
	var scale3: Vector3 = Vector3(target_size.x / src_size.x, target_size.y / src_size.y, target_size.z / src_size.z)
	var s: float = min(scale3.x, min(scale3.y, scale3.z))
	mesh_node.scale = Vector3.ONE * s

func _style_enemy_mesh(mesh_node: MeshInstance3D, kind: String) -> void:
	var m := StandardMaterial3D.new()
	if kind == "weak":
		m.albedo_color = Color(0.42, 0.12, 0.14)
		m.emission = Color(0.18, 0.04, 0.04)
		m.emission_energy_multiplier = 0.34
	elif kind == "strong":
		m.albedo_color = Color(0.16, 0.05, 0.06)
		m.emission = Color(0.32, 0.05, 0.04)
		m.emission_energy_multiplier = 0.52
	else:
		m.albedo_color = Color(0.24, 0.09, 0.33)
		m.emission = Color(0.22, 0.06, 0.3)
		m.emission_energy_multiplier = 0.44
	m.emission_enabled = true
	m.roughness = 0.7
	m.metallic = 0.12
	mesh_node.material_override = m

func _build_floating_humanoid(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "FloatingHumanoid"
	root.position = Vector3(0.0, 1.0, 0.0)

	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.34 if kind == "strong" else (0.29 if kind == "lurker" else 0.26)
	torso_mesh.height = 0.9 if kind == "strong" else (0.78 if kind == "lurker" else 0.7)
	torso.mesh = torso_mesh
	torso.position = Vector3(0.0, 0.42, 0.0)
	_style_enemy_mesh(torso, kind)
	root.add_child(torso)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.24 if kind == "strong" else 0.2
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.06 if kind == "strong" else 0.95, 0.0)
	_style_enemy_mesh(head, kind)
	root.add_child(head)

	var arm_l := MeshInstance3D.new()
	var arm_l_mesh := CapsuleMesh.new()
	arm_l_mesh.radius = 0.085 if kind == "strong" else 0.07
	arm_l_mesh.height = 0.5 if kind == "strong" else 0.44
	arm_l.mesh = arm_l_mesh
	arm_l.position = Vector3(-0.34, 0.5, 0.0)
	arm_l.rotation_degrees = Vector3(0.0, 0.0, 13.0)
	_style_enemy_mesh(arm_l, kind)
	root.add_child(arm_l)

	var arm_r := MeshInstance3D.new()
	var arm_r_mesh := CapsuleMesh.new()
	arm_r_mesh.radius = 0.085 if kind == "strong" else 0.07
	arm_r_mesh.height = 0.5 if kind == "strong" else 0.44
	arm_r.mesh = arm_r_mesh
	arm_r.position = Vector3(0.34, 0.5, 0.0)
	arm_r.rotation_degrees = Vector3(0.0, 0.0, -13.0)
	_style_enemy_mesh(arm_r, kind)
	root.add_child(arm_r)

	return root
