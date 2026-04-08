extends Node3D

@export var player_path: NodePath
@export var world_path: NodePath
@export var enemies_path: NodePath
@export var tools_path: NodePath

var _player: CharacterBody3D
var _world: Node3D
var _enemies: Node3D
var _tools: Node3D
var _mi: MeshInstance3D
var _im := ImmediateMesh.new()
var _mat := ORMMaterial3D.new()

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_world = get_node_or_null(world_path) as Node3D
	_enemies = get_node_or_null(enemies_path) as Node3D
	_tools = get_node_or_null(tools_path) as Node3D
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(0.9, 0.95, 0.3, 1.0)
	_mi = MeshInstance3D.new()
	_mi.mesh = _im
	_mi.material_override = _mat
	add_child(_mi)

func _process(_delta: float) -> void:
	if not visible:
		return
	_rebuild()

func _rebuild() -> void:
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_LINES)
	if _player != null:
		var p := _player.global_position
		_box(p + Vector3(0, 0.9, 0), Vector3(0.8, 1.8, 0.8), Color(0.18, 1, 0.6))
		_cone(p + Vector3(0, 1.0, 0), _player.call("get_yaw"), 2.4, 0.95, Color(1.0, 0.95, 0.35))
	if _world != null and _world.has_method("get_debug_world_boxes"):
		for b in _world.call("get_debug_world_boxes"):
			_box(Vector3(b["center"]), Vector3(b["size"]), Color(0.35, 0.82, 1.0))
	if _enemies != null and _enemies.has_method("get_debug_enemies"):
		for e in _enemies.call("get_debug_enemies"):
			var pos: Vector3 = e["pos"]
			_box(pos + Vector3(0, 0.9, 0), Vector3(0.8, 1.8, 0.8), Color(1.0, 0.2, 0.45))
			_ring(pos + Vector3(0, 0.04, 0), float(e["aggro"]), Color(0.56, 0.5, 1.0))
	if _tools != null and _tools.has_method("get_debug_beacons"):
		for b in _tools.call("get_debug_beacons"):
			_ring(Vector3(b["pos"].x, 0.05, b["pos"].z), float(b["radius"]), Color(0.22, 1.0, 0.82))
	_im.surface_end()

func _line(a: Vector3, b: Vector3, c: Color) -> void:
	_im.surface_set_color(c)
	_im.surface_add_vertex(a)
	_im.surface_add_vertex(b)

func _box(center: Vector3, size: Vector3, c: Color) -> void:
	var h := size * 0.5
	var p := [
		center + Vector3(-h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, h.z),
		center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z),
		center + Vector3(h.x, h.y, h.z),
		center + Vector3(-h.x, h.y, h.z)
	]
	var e := [[0,1],[1,2],[2,3],[3,0],[4,5],[5,6],[6,7],[7,4],[0,4],[1,5],[2,6],[3,7]]
	for edge in e:
		_line(p[edge[0]], p[edge[1]], c)

func _ring(center: Vector3, radius: float, c: Color) -> void:
	var seg := 24
	for i in range(seg):
		var a0 := float(i) / float(seg) * TAU
		var a1 := float(i + 1) / float(seg) * TAU
		var p0 := center + Vector3(cos(a0) * radius, 0, sin(a0) * radius)
		var p1 := center + Vector3(cos(a1) * radius, 0, sin(a1) * radius)
		_line(p0, p1, c)

func _cone(origin: Vector3, yaw: float, length: float, radius: float, c: Color) -> void:
	var fwd := Vector3(sin(yaw), 0, cos(yaw)).normalized()
	var tip := origin + fwd * length
	_line(origin, tip, c)
	var seg := 16
	for i in range(seg):
		var a0 := float(i) / float(seg) * TAU
		var a1 := float(i + 1) / float(seg) * TAU
		var b0 := origin + fwd * (length * 0.55) + Vector3(cos(a0) * radius, 0, sin(a0) * radius)
		var b1 := origin + fwd * (length * 0.55) + Vector3(cos(a1) * radius, 0, sin(a1) * radius)
		_line(b0, b1, c)
