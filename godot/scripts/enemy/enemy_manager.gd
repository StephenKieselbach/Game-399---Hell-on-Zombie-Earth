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
var _enemy_mesh_paths := {
	"weak": [
		"res://models/kenney_roads/construction-cone.obj",
		"res://models/kenney_roads/construction-light.obj"
	],
	"strong": [
		"res://models/kenney_city/building-skyscraper-a.obj",
		"res://models/kenney_city/building-skyscraper-b.obj"
	],
	"lurker": [
		"res://models/kenney_roads/sign-highway-detailed.obj",
		"res://models/kenney_roads/road-straight-barrier-end.obj"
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
		if d > 3.2 or absf(to_enemy.y) > 2.2:
			continue
		var dir := Vector3(to_enemy.x, 0.0, to_enemy.z).normalized()
		var in_front := dir.dot(fwd) > -0.2
		if not in_front:
			continue
		hit_any = true
		var kind: String = e["kind"]
		var damage := 3
		if kind == "lurker":
			damage = 2
		elif kind == "strong":
			damage = 2
		e["hp"] = int(e["hp"]) - damage
		if int(e["hp"]) <= 0:
			to_remove.append(i)
			enemy_killed.emit(kind)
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
		if dist > max_sim_distance:
			continue
		var dir: Vector3 = to / dist
		var speed: float = 7.2
		if kind == "weak":
			speed = lerp(5.8, 8.8, clamp(_distance_max / 900.0, 0.0, 1.0))
		elif kind == "strong":
			speed = lerp(7.0, 10.8, clamp(_distance_max / 900.0, 0.0, 1.0))
		elif kind == "lurker":
			speed = lerp(8.0, 11.8, clamp(_distance_max / 900.0, 0.0, 1.0))

		var lane_bias: float = clamp(p.x - ep.x, -2.5, 2.5) * (0.9 if kind == "lurker" else 0.6)
		dir.x += lane_bias * 0.08
		dir = dir.normalized()
		ev.x = lerp(ev.x, dir.x * speed, clamp(delta * 10.0, 0.0, 1.0))
		ev.z = lerp(ev.z, dir.z * speed, clamp(delta * 10.0, 0.0, 1.0))
		ev.y -= 18.0 * delta
		if _tools != null and _tools.has_method("get_enemy_slow_factor"):
			var slow: float = float(_tools.call("get_enemy_slow_factor", ep, kind))
			ev *= slow
		if kind == "lurker" and dist > 6.0 and dist < 18.0 and _rng.randf() < delta * 0.8:
			var side := -1.0 if p.x > 0.0 else 1.0
			ev.x += side * 8.0

		ep += ev * delta
		if ep.y < 0.0:
			ep.y = 0.0
			ev.y = 0.0

		var node: Node3D = e["node"]
		if is_instance_valid(node):
			node.global_position = ep
			node.look_at(ep + Vector3(ev.x, 0.0, ev.z), Vector3.UP)
		closest = min(closest, Vector2(ep.x - p.x, ep.z - p.z).length())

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
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.height = 1.2 if kind != "strong" else 1.5
	capsule.radius = 0.32 if kind != "strong" else 0.42
	var visual_mesh: Mesh = _load_enemy_mesh(kind)
	if visual_mesh != null:
		mesh.mesh = visual_mesh
		_fit_mesh_to_size(mesh, Vector3(capsule.radius * 2.0, capsule.height + capsule.radius * 2.0, capsule.radius * 2.0))
	else:
		mesh.mesh = capsule
	_style_enemy_mesh(mesh, kind)
	mesh.position = Vector3(0.0, 0.9, 0.0)
	e_node.add_child(mesh)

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

	var hp := 2
	if kind == "lurker":
		hp = 4
	elif kind == "strong":
		hp = 10
	_enemies.append({
		"node": e_node,
		"kind": kind,
		"hp": hp,
		"pos": e_node.position,
		"vel": Vector3.ZERO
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
