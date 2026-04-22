extends Node3D

@export var player_path: NodePath
@export var deterministic_seed: bool = true
@export var world_seed: int = 1337
@export var chunk_length: float = 36.0
@export var load_ahead_chunks: int = 6
@export var keep_behind_chunks: int = 2
@export var lane_half_width: float = 8.5
@export var ground_width_multiplier: float = 12.0
@export var visible_ahead_chunks: int = 4
@export var visible_behind_chunks: int = 1

var _player: CharacterBody3D
var _chunks: Dictionary = {}
var _inside_counter: int = 0
var _building_mesh_paths: Array[String] = [
	"res://models/kenney_city/low-detail-building-a.obj",
	"res://models/kenney_city/low-detail-building-b.obj",
	"res://models/kenney_city/low-detail-building-c.obj",
	"res://models/kenney_city/low-detail-building-d.obj",
	"res://models/kenney_city/low-detail-building-e.obj",
	"res://models/kenney_city/low-detail-building-f.obj",
	"res://models/kenney_city/low-detail-building-g.obj",
	"res://models/kenney_city/low-detail-building-h.obj",
	"res://models/kenney_city/low-detail-building-i.obj",
	"res://models/kenney_city/low-detail-building-j.obj",
	"res://models/kenney_city/low-detail-building-k.obj",
	"res://models/kenney_city/low-detail-building-l.obj",
	"res://models/kenney_city/low-detail-building-m.obj",
	"res://models/kenney_city/low-detail-building-n.obj",
	"res://models/kenney_city/low-detail-building-wide-a.obj",
	"res://models/kenney_city/low-detail-building-wide-b.obj"
]
var _obstacle_mesh_paths: Array[String] = [
	"res://models/kenney_roads/construction-cone.obj",
	"res://models/kenney_roads/construction-barrier.obj",
	"res://models/kenney_roads/sign-highway.obj"
]
var _wall_mesh_paths: Array[String] = [
	"res://models/kenney_roads/road-straight-barrier.obj",
	"res://models/kenney_roads/road-side-barrier.obj"
]
var _corridor_mesh_paths: Array[String] = [
	"res://models/kenney_city/low-detail-building-wide-a.obj",
	"res://models/kenney_city/low-detail-building-wide-b.obj"
]

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	if _player == null:
		push_error("ChunkManager: player_path is not set or invalid.")
		return
	_update_chunks(true)

func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	_update_chunks(false)
	_update_chunk_visibility()

func is_inside_building() -> bool:
	return _inside_counter > 0

func get_chunk_count() -> int:
	return _chunks.size()

func get_status_line() -> String:
	return "Chunks: %d | Inside: %s | Seed: %d" % [get_chunk_count(), str(is_inside_building()), world_seed]

func get_debug_world_boxes() -> Array:
	var out: Array = []
	for key in _chunks.keys():
		var chunk: Node3D = _chunks[key]
		if not is_instance_valid(chunk):
			continue
		_collect_boxes_recursive(chunk, out)
	return out

func _collect_boxes_recursive(node: Node, out: Array) -> void:
	if node is CollisionShape3D:
		var cs := node as CollisionShape3D
		if cs.shape is BoxShape3D:
			var box := cs.shape as BoxShape3D
			var center: Vector3 = cs.global_position
			var size: Vector3 = box.size * cs.global_basis.get_scale()
			out.append({"center": center, "size": size})
	for child in node.get_children():
		_collect_boxes_recursive(child, out)

func _update_chunks(force: bool) -> void:
	var pz: float = _player.global_position.z
	var current_chunk: int = int(floor(pz / chunk_length))
	var min_chunk: int = current_chunk - keep_behind_chunks
	var max_chunk: int = current_chunk + load_ahead_chunks

	for i in range(min_chunk, max_chunk + 1):
		if not _chunks.has(i):
			_spawn_chunk(i)

	var to_remove: Array[int] = []
	for key in _chunks.keys():
		var ci: int = int(key)
		if ci < min_chunk or ci > max_chunk:
			to_remove.append(ci)
	for ci in to_remove:
		var chunk_node: Node3D = _chunks[ci] as Node3D
		if is_instance_valid(chunk_node):
			chunk_node.queue_free()
		_chunks.erase(ci)

	if force:
		print("Phase 2 chunk bootstrap: loaded %d chunks." % _chunks.size())

func _update_chunk_visibility() -> void:
	var pz: float = _player.global_position.z
	var current_chunk: int = int(floor(pz / chunk_length))
	for key in _chunks.keys():
		var ci: int = int(key)
		var node: Node3D = _chunks[key]
		if not is_instance_valid(node):
			continue
		var vis := ci >= current_chunk - visible_behind_chunks and ci <= current_chunk + visible_ahead_chunks
		node.visible = vis

func _spawn_chunk(index: int) -> void:
	var chunk := Node3D.new()
	chunk.name = "Chunk_%d" % index
	chunk.position = Vector3(0.0, 0.0, float(index) * chunk_length)
	add_child(chunk)

	_add_ground(chunk)
	_add_lane_walls(chunk)
	_add_side_buildings(chunk, index)
	_add_side_skyline(chunk, index)
	_add_side_clutter(chunk, index)
	_add_obstacles(chunk, index)
	if _is_inside_chunk(index):
		_add_inside_segment(chunk, index)

	_chunks[index] = chunk

func _add_ground(parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	parent.add_child(body)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(lane_half_width * ground_width_multiplier, 1.0, chunk_length)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, chunk_length * 0.5)
	body.add_child(shape)

	var mesh := MeshInstance3D.new()
	var mesh_box := BoxMesh.new()
	mesh_box.size = box.size
	mesh.mesh = mesh_box
	mesh.position = shape.position
	_style_mesh(mesh, 0.35)
	body.add_child(mesh)

func _add_lane_walls(parent: Node3D) -> void:
	_add_wall(parent, -lane_half_width - 0.7)
	_add_wall(parent, lane_half_width + 0.7)

func _add_wall(parent: Node3D, x: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_for_chunk(int(parent.position.z / chunk_length) + int(x * 17.0))
	var body := StaticBody3D.new()
	body.name = "LaneWall_%s" % str(x)
	body.position = Vector3(x, 0.0, chunk_length * 0.5)
	parent.add_child(body)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 3.0, chunk_length)
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	body.add_child(shape)

	var mesh := MeshInstance3D.new()
	var wall_mesh: Mesh = _load_random_mesh(_wall_mesh_paths, rng)
	if wall_mesh != null:
		mesh.mesh = wall_mesh
		_fit_mesh_to_size(mesh, box.size)
	else:
		var mesh_box := BoxMesh.new()
		mesh_box.size = box.size
		mesh.mesh = mesh_box
	mesh.position = shape.position
	_style_mesh(mesh, 0.46)
	body.add_child(mesh)

func _add_obstacles(parent: Node3D, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_for_chunk(index)
	var count: int = rng.randi_range(2, 4)
	for i in range(count):
		var obstacle := StaticBody3D.new()
		obstacle.name = "Obstacle_%d" % i
		var x: float = rng.randf_range(-lane_half_width * 0.75, lane_half_width * 0.75)
		var z: float = rng.randf_range(6.0, chunk_length - 5.5)
		var h: float = rng.randf_range(1.1, 2.2)
		var w: float = rng.randf_range(1.0, 2.4)
		obstacle.position = Vector3(x, 0.0, z)
		parent.add_child(obstacle)

		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w, h, w)
		shape.shape = box
		shape.position = Vector3(0.0, h * 0.5, 0.0)
		obstacle.add_child(shape)

		var mesh := MeshInstance3D.new()
		var obstacle_mesh: Mesh = _load_random_mesh(_obstacle_mesh_paths, rng)
		if obstacle_mesh != null:
			mesh.mesh = obstacle_mesh
			_fit_mesh_to_size(mesh, box.size)
			_place_mesh_on_ground(mesh)
		else:
			var mesh_box := BoxMesh.new()
			mesh_box.size = box.size
			mesh.mesh = mesh_box
			mesh.position = shape.position
		_style_mesh(mesh, 0.58)
		obstacle.add_child(mesh)

func _add_side_buildings(parent: Node3D, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_for_chunk(index + 777)
	for side in [-1.0, 1.0]:
		var count: int = rng.randi_range(3, 5)
		for i in range(count):
			var body := StaticBody3D.new()
			body.name = "Building_%d_%d" % [int(side), i]
			var w: float = rng.randf_range(5.0, 11.0)
			var d: float = rng.randf_range(6.0, 12.0)
			var h: float = rng.randf_range(6.0, 18.0)
			var x: float = side * (9.0 + w * 0.5 + rng.randf_range(0.0, 5.0))
			var z: float = rng.randf_range(4.0, chunk_length - 4.0)
			body.position = Vector3(x, 0.0, z)
			parent.add_child(body)

			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(w, h, d)
			shape.shape = box
			shape.position = Vector3(0.0, h * 0.5, 0.0)
			body.add_child(shape)

			var mesh := MeshInstance3D.new()
			var building_mesh: Mesh = _load_random_mesh(_building_mesh_paths, rng)
			if building_mesh != null:
				mesh.mesh = building_mesh
				_fit_mesh_to_size(mesh, box.size)
				_place_mesh_on_ground(mesh)
			else:
				var mesh_box := BoxMesh.new()
				mesh_box.size = box.size
				mesh.mesh = mesh_box
				mesh.position = shape.position
			_style_mesh(mesh, 0.28 + rng.randf() * 0.38)
			body.add_child(mesh)

func _add_side_skyline(parent: Node3D, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_for_chunk(index + 1601)
	for side in [-1.0, 1.0]:
		var towers: int = rng.randi_range(3, 5)
		for i in range(towers):
			var n := Node3D.new()
			n.name = "Skyline_%d_%d" % [int(side), i]
			var w: float = rng.randf_range(10.0, 20.0)
			var d: float = rng.randf_range(10.0, 22.0)
			var h: float = rng.randf_range(18.0, 40.0)
			var x: float = side * rng.randf_range(24.0, 52.0)
			var z: float = rng.randf_range(-8.0, chunk_length + 8.0)
			n.position = Vector3(x, 0.0, z)
			parent.add_child(n)
			var mesh := MeshInstance3D.new()
			var building_mesh: Mesh = _load_random_mesh(_building_mesh_paths, rng)
			if building_mesh != null:
				mesh.mesh = building_mesh
				_fit_mesh_to_size(mesh, Vector3(w, h, d))
				_place_mesh_on_ground(mesh)
			else:
				var box := BoxMesh.new()
				box.size = Vector3(w, h, d)
				mesh.mesh = box
				mesh.position = Vector3(0.0, h * 0.5, 0.0)
			_style_mesh(mesh, 0.42 + rng.randf() * 0.42)
			n.add_child(mesh)

func _add_side_clutter(parent: Node3D, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_for_chunk(index + 2407)
	for side in [-1.0, 1.0]:
		var count: int = rng.randi_range(4, 8)
		for i in range(count):
			var n := Node3D.new()
			n.name = "Clutter_%d_%d" % [int(side), i]
			var x: float = side * rng.randf_range(12.0, 22.0)
			var z: float = rng.randf_range(1.0, chunk_length - 1.0)
			var scale_size := Vector3(rng.randf_range(0.8, 2.8), rng.randf_range(0.9, 3.2), rng.randf_range(0.8, 2.8))
			n.position = Vector3(x, 0.0, z)
			parent.add_child(n)
			var mesh := MeshInstance3D.new()
			var clutter_mesh: Mesh = _load_random_mesh(_obstacle_mesh_paths, rng)
			if clutter_mesh != null:
				mesh.mesh = clutter_mesh
				_fit_mesh_to_size(mesh, scale_size)
				_place_mesh_on_ground(mesh)
			else:
				var box := BoxMesh.new()
				box.size = scale_size
				mesh.mesh = box
				mesh.position = Vector3(0.0, scale_size.y * 0.5, 0.0)
			_style_mesh(mesh, 0.35 + rng.randf() * 0.4)
			n.add_child(mesh)

func _add_inside_segment(parent: Node3D, index: int) -> void:
	var segment := Node3D.new()
	segment.name = "InsideSegment"
	segment.position = Vector3(0.0, 0.0, chunk_length * 0.5)
	parent.add_child(segment)

	# Simple corridor proxy: side walls + roof.
	_add_corridor_wall(segment, -3.4)
	_add_corridor_wall(segment, 3.4)
	_add_corridor_roof(segment)

	var area := Area3D.new()
	area.name = "InsideArea"
	segment.add_child(area)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.4, 2.6, chunk_length * 0.66)
	shape.shape = box
	shape.position = Vector3(0.0, 1.3, 0.0)
	area.add_child(shape)
	area.body_entered.connect(_on_inside_body_entered.bind(index))
	area.body_exited.connect(_on_inside_body_exited.bind(index))

func _add_corridor_wall(parent: Node3D, x: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_for_chunk(int(parent.global_position.z / chunk_length) + int(x * 29.0))
	var body := StaticBody3D.new()
	body.position = Vector3(x, 0.0, 0.0)
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 2.6, chunk_length * 0.66)
	shape.shape = box
	shape.position = Vector3(0.0, 1.3, 0.0)
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var corridor_mesh: Mesh = _load_random_mesh(_corridor_mesh_paths, rng)
	if corridor_mesh != null:
		mesh.mesh = corridor_mesh
		_fit_mesh_to_size(mesh, box.size)
	else:
		var mesh_box := BoxMesh.new()
		mesh_box.size = box.size
		mesh.mesh = mesh_box
	mesh.position = shape.position
	_style_mesh(mesh, 0.72)
	body.add_child(mesh)

func _add_corridor_roof(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_for_chunk(int(parent.global_position.z / chunk_length) + 313)
	var body := StaticBody3D.new()
	body.position = Vector3(0.0, 2.7, 0.0)
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.8, 0.4, chunk_length * 0.66)
	shape.shape = box
	shape.position = Vector3(0.0, 0.2, 0.0)
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var roof_mesh: Mesh = _load_random_mesh(_corridor_mesh_paths, rng)
	if roof_mesh != null:
		mesh.mesh = roof_mesh
		_fit_mesh_to_size(mesh, box.size)
	else:
		var mesh_box := BoxMesh.new()
		mesh_box.size = box.size
		mesh.mesh = mesh_box
	mesh.position = shape.position
	_style_mesh(mesh, 0.78)
	body.add_child(mesh)

func _on_inside_body_entered(body: Node3D, chunk_index: int) -> void:
	if body != _player:
		return
	_inside_counter += 1
	print("Inside segment entered (chunk %d)." % chunk_index)

func _on_inside_body_exited(body: Node3D, chunk_index: int) -> void:
	if body != _player:
		return
	_inside_counter = max(0, _inside_counter - 1)
	print("Inside segment exited (chunk %d)." % chunk_index)

func _is_inside_chunk(index: int) -> bool:
	return abs(index) % 7 == 3

func _seed_for_chunk(index: int) -> int:
	if not deterministic_seed:
		return randi()
	return int(abs(world_seed * 1009 + index * 92821 + 17))

func _load_random_mesh(paths: Array[String], rng: RandomNumberGenerator) -> Mesh:
	if paths.is_empty():
		return null
	var path: String = paths[rng.randi_range(0, paths.size() - 1)]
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

func _style_mesh(mesh_node: MeshInstance3D, corruption01: float) -> void:
	var m := StandardMaterial3D.new()
	var dark_base := Color(0.17, 0.17, 0.2).lerp(Color(0.09, 0.08, 0.1), corruption01)
	var ember := Color(0.28, 0.08, 0.07).lerp(Color(0.45, 0.11, 0.09), corruption01 * 0.8)
	m.albedo_color = dark_base.lerp(ember, 0.28 + corruption01 * 0.3)
	m.emission_enabled = true
	m.emission = Color(0.08, 0.02, 0.02).lerp(Color(0.25, 0.05, 0.03), corruption01)
	m.emission_energy_multiplier = 0.18 + corruption01 * 0.25
	m.roughness = 0.86
	m.metallic = 0.08
	mesh_node.material_override = m

func _place_mesh_on_ground(mesh_node: MeshInstance3D) -> void:
	if mesh_node.mesh == null:
		return
	var aabb: AABB = mesh_node.mesh.get_aabb()
	var s: Vector3 = mesh_node.scale
	mesh_node.position = Vector3(
		-(aabb.position.x + aabb.size.x * 0.5) * s.x,
		-aabb.position.y * s.y,
		-(aabb.position.z + aabb.size.z * 0.5) * s.z
	)
