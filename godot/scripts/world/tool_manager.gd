extends Node3D

signal barricade_placed
signal beacon_thrown

@export var player_path: NodePath
@export var enemy_manager_path: NodePath
@export var barricade_cooldown: float = 0.35
@export var beacon_cooldown: float = 0.6

var _player: CharacterBody3D
var _enemy_manager: Node3D
var _barricades: Array[Dictionary] = []
var _beacons: Array[Dictionary] = []
var _barricade_cd: float = 0.0
var _beacon_cd: float = 0.0
var _barricade_mesh_paths: Array[String] = [
	"res://models/kenney_roads/construction-barrier.obj",
	"res://models/kenney_roads/road-straight-barrier-end.obj"
]
var _beacon_mesh_paths: Array[String] = [
	"res://models/kenney_roads/construction-light.obj",
	"res://models/kenney_roads/light-square.obj"
]

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_enemy_manager = get_node_or_null(enemy_manager_path) as Node3D

func _physics_process(delta: float) -> void:
	_barricade_cd = max(0.0, _barricade_cd - delta)
	_beacon_cd = max(0.0, _beacon_cd - delta)

	for i in range(_beacons.size() - 1, -1, -1):
		var b := _beacons[i]
		var node: Node3D = b["node"]
		var t: float = float(b["time"]) + delta
		b["time"] = t
		if is_instance_valid(node):
			node.rotate_y(delta * 2.3)
		if t > float(b["ttl"]):
			if is_instance_valid(node):
				node.queue_free()
			_beacons.remove_at(i)
		else:
			_beacons[i] = b

func try_place_barricade() -> bool:
	if _player == null or not bool(_player.get("alive")):
		return false
	if _barricade_cd > 0.0:
		return false
	if not bool(_player.call("consume_stamina", 0.2)):
		return false
	_barricade_cd = barricade_cooldown
	var fwd: Vector3 = _player.call("get_forward_dir")
	var pos := _player.global_position + fwd * 2.3
	pos.y = 0.0

	var body := StaticBody3D.new()
	body.name = "Barricade"
	body.position = pos
	add_child(body)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.0, 1.0)
	shape.shape = box
	shape.position = Vector3(0.0, 0.5, 0.0)
	body.add_child(shape)

	var mesh := MeshInstance3D.new()
	var barricade_mesh: Mesh = _load_random_mesh(_barricade_mesh_paths)
	if barricade_mesh != null:
		mesh.mesh = barricade_mesh
		_fit_mesh_to_size(mesh, box.size)
	else:
		var m := BoxMesh.new()
		m.size = box.size
		mesh.mesh = m
	mesh.position = shape.position
	_style_tool_mesh(mesh, true)
	body.add_child(mesh)

	_barricades.append({
		"node": body,
		"pos": pos,
		"size": box.size
	})
	barricade_placed.emit()
	return true

func try_throw_beacon() -> bool:
	if _player == null or not bool(_player.get("alive")):
		return false
	if _beacon_cd > 0.0:
		return false
	if not bool(_player.call("consume_stamina", 0.15)):
		return false
	_beacon_cd = beacon_cooldown
	var fwd: Vector3 = _player.call("get_forward_dir")
	var pos := _player.global_position + Vector3(0.0, 1.2, 0.0) + fwd * 5.5
	pos.y = 0.2

	var area := Area3D.new()
	area.name = "Beacon"
	area.position = pos
	add_child(area)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.18
	shape.shape = sphere
	shape.position = Vector3.ZERO
	area.add_child(shape)
	var mesh := MeshInstance3D.new()
	var beacon_mesh: Mesh = _load_random_mesh(_beacon_mesh_paths)
	if beacon_mesh != null:
		mesh.mesh = beacon_mesh
		_fit_mesh_to_size(mesh, Vector3(0.36, 0.36, 0.36))
	else:
		var sm := SphereMesh.new()
		sm.radius = 0.18
		sm.height = 0.36
		mesh.mesh = sm
	_style_tool_mesh(mesh, false)
	area.add_child(mesh)

	_beacons.append({
		"node": area,
		"pos": pos,
		"time": 0.0,
		"ttl": 7.5,
		"radius": 8.0
	})
	beacon_thrown.emit()
	return true

func get_beacons_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b in _beacons:
		var node: Node3D = b["node"]
		if is_instance_valid(node):
			out.append(node.global_position)
	return out

func get_debug_beacons() -> Array:
	var out: Array = []
	for b in _beacons:
		var node: Node3D = b["node"]
		if is_instance_valid(node):
			out.append({"pos": node.global_position, "radius": float(b["radius"])})
	return out

func get_enemy_slow_factor(pos: Vector3, kind: String) -> float:
	var slow := 0.94 if kind == "strong" or kind == "lurker" else 0.86
	for b in _barricades:
		var p: Vector3 = b["pos"]
		var s: Vector3 = b["size"]
		if absf(pos.x - p.x) <= s.x * 0.6 and absf(pos.z - p.z) <= s.z * 0.6 and pos.y <= 1.8:
			return slow
	return 0.995

func get_status_line() -> String:
	return "Barricades: %d | Beacons: %d | E cd: %.2f | Q cd: %.2f" % [
		_barricades.size(),
		_beacons.size(),
		_barricade_cd,
		_beacon_cd
	]

func restart() -> void:
	for b in _barricades:
		var n: Node3D = b["node"]
		if is_instance_valid(n):
			n.queue_free()
	_barricades.clear()
	for b in _beacons:
		var bn: Node3D = b["node"]
		if is_instance_valid(bn):
			bn.queue_free()
	_beacons.clear()
	_barricade_cd = 0.0
	_beacon_cd = 0.0

func _load_random_mesh(paths: Array[String]) -> Mesh:
	if paths.is_empty():
		return null
	var path: String = paths[randi() % paths.size()]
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

func _style_tool_mesh(mesh_node: MeshInstance3D, is_barricade: bool) -> void:
	var m := StandardMaterial3D.new()
	if is_barricade:
		m.albedo_color = Color(0.24, 0.22, 0.24)
		m.emission = Color(0.10, 0.03, 0.03)
		m.emission_energy_multiplier = 0.2
	else:
		m.albedo_color = Color(0.22, 0.43, 0.4)
		m.emission = Color(0.06, 0.34, 0.28)
		m.emission_energy_multiplier = 0.48
	m.emission_enabled = true
	m.roughness = 0.55
	m.metallic = 0.25
	mesh_node.material_override = m
