class_name Scenery
extends Node3D
## The Florida beach look: sand island, ocean and lagoon, palm trees, beach
## umbrellas, surfboards, pastel hotels, cabanas, joke road signs, a start arch
## and grandstands. Nothing here affects how the game plays: it is all
## decoration placed beside the road from a fixed seed, so it is the same for
## every player. Track.gd builds the road and then calls build().

const KIT := "res://assets/racing_kit/"
const SIGNS := [
	"WELCOME TO\nANNA MARIA\nISLAND", "ORANGES\n2 FOR $1", "GATOR FARM\n5 MILES", "SPRING\nBREAK!",
	"KEY LIME\nPIE", "BEACH BAR\nNEXT EXIT", "WEAR\nSUNSCREEN", "MIND THE\nSEAGULLS",
	"SHARKS?\nNAH", "SUNSHINE\nSTATE",
]
const PASTELS := [
	Color(1.0, 0.72, 0.75), Color(0.72, 0.93, 0.85), Color(1.0, 0.9, 0.62),
	Color(0.7, 0.85, 1.0), Color(0.95, 0.78, 0.95), Color(1.0, 0.82, 0.65),
]
const BRIGHTS := [
	Color(1.0, 0.35, 0.3), Color(1.0, 0.8, 0.15), Color(0.1, 0.75, 0.85),
	Color(0.95, 0.4, 0.7), Color(0.4, 0.85, 0.4),
]
const SAND := Color(0.66, 0.57, 0.38)

var track: Track
var _rng := RandomNumberGenerator.new()
var _road_half := 0.0
var _samples: Array[Vector3] = []   # points along the road, to keep things off it
var _center := Vector3.ZERO
var _half := Vector2.ZERO           # half the size of the loop (x and z)


func build(t: Track) -> void:
	track = t
	_rng.seed = Settings.OBSTACLE_SEED + 7
	_road_half = ((Settings.LANES - 1) * Settings.LANE_WIDTH + Settings.LANE_WIDTH) / 2.0 + Settings.ROAD_MARGIN
	_measure()
	_build_ground()
	_build_roadside()
	_build_buildings()
	_build_signs()
	_build_start_area()
	track.add_child(self)


func _measure() -> void:
	var low := Vector3(INF, 0, INF)
	var high := Vector3(-INF, 0, -INF)
	var d := 0.0
	while d < track.total_length:
		var p := track.place_transform(d, 0.0).origin
		_samples.append(p)
		low = Vector3(minf(low.x, p.x), 0, minf(low.z, p.z))
		high = Vector3(maxf(high.x, p.x), 0, maxf(high.z, p.z))
		d += 10.0
	_center = (low + high) / 2.0
	_half = Vector2(high.x - low.x, high.z - low.z) / 2.0


## Is this spot at least `gap` units away from every part of the road?
func _clear(pos: Vector3, gap: float) -> bool:
	for p in _samples:
		if Vector2(p.x - pos.x, p.z - pos.z).length() < gap:
			return false
	return true


## +1 or -1: which side of the road at `d` faces away from the middle of the loop.
func _outer_side(d: float) -> float:
	var right := track.place_transform(d, 60.0).origin
	var left := track.place_transform(d, -60.0).origin
	return 1.0 if right.distance_to(_center) > left.distance_to(_center) else -1.0


# --- Ground, ocean, lagoon ----------------------------------------------------

func _build_ground() -> void:
	var size := maxf(_half.x, _half.y) * 2.0 + 560.0
	# Ocean far below, a strip of white surf, then the sand on top.
	_slab(Vector3(40000.0, 0.1, 40000.0), Color(0.02, 0.38, 0.55), -0.45)
	_slab(Vector3(size + 60.0, 0.1, size + 60.0), Color(0.8, 0.9, 0.88), -0.3)
	_slab(Vector3(size, 0.1, size), SAND, -0.2)
	# Lagoon in the middle of the loop: as big as fits without touching the road.
	var tightest := INF
	for p in _samples:
		var r := Vector2((p.x - _center.x) / _half.x, (p.z - _center.z) / _half.y).length()
		tightest = minf(tightest, r)
	var s := tightest * 0.6
	var lagoon := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.05
	disc.radial_segments = 48
	disc.rings = 1
	disc.material = _material(Color(0.04, 0.5, 0.6))
	lagoon.mesh = disc
	lagoon.scale = Vector3(_half.x * s, 1.0, _half.y * s)
	lagoon.position = _center + Vector3(0, -0.14, 0)
	add_child(lagoon)


func _slab(size: Vector3, color: Color, y: float) -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = _material(color)
	m.mesh = box
	m.position = _center + Vector3(0, y, 0)
	add_child(m)


# --- Palms, umbrellas, surfboards ---------------------------------------------

func _build_roadside() -> void:
	var palms: Array[Transform3D] = []
	var umbrellas: Array[Transform3D] = []
	var umbrella_colors: Array[Color] = []
	var boards: Array[Transform3D] = []
	var board_colors: Array[Color] = []
	var d := 0.0
	while d < track.total_length:
		for side in [-1.0, 1.0]:
			var roll := _rng.randf()
			var lateral: float = side * (_road_half + _rng.randf_range(4.0, 16.0))
			var t := track.place_transform(d + _rng.randf_range(-3.0, 3.0), lateral)
			t.origin.y = -0.15
			if not _clear(t.origin, _road_half + 3.0):
				continue
			var yaw := Basis(Vector3.UP, _rng.randf() * TAU)
			if roll < 0.55:
				var k := _rng.randf_range(0.8, 1.35)
				t.basis = yaw * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12)) * Basis.from_scale(Vector3(k, k, k))
				palms.append(t)
			elif roll < 0.68:
				t.basis = yaw
				umbrellas.append(t)
				umbrella_colors.append(BRIGHTS[_rng.randi() % BRIGHTS.size()])
			elif roll < 0.76:
				t.basis = yaw * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
				t.origin.y += 1.1
				boards.append(t)
				board_colors.append(BRIGHTS[_rng.randi() % BRIGHTS.size()])
		d += 8.0
	_add_palms(palms)
	_add_umbrellas(umbrellas, umbrella_colors)
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(0.5, 2.2, 0.08)
	board_mesh.material = _vertex_color_material()
	_multi(board_mesh, boards, board_colors)


func _add_palms(spots: Array[Transform3D]) -> void:
	var trunk_st := SurfaceTool.new()
	trunk_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.36
	cyl.height = 7.0
	cyl.radial_segments = 6
	cyl.rings = 1
	trunk_st.append_from(cyl, 0, Transform3D(Basis.IDENTITY, Vector3(0, 3.5, 0)))
	var trunk := trunk_st.commit()
	trunk.surface_set_material(0, _material(Color(0.5, 0.36, 0.22)))
	_multi(trunk, spots)

	var leaf_st := SurfaceTool.new()
	leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := BoxMesh.new()
	leaf.size = Vector3(1.1, 0.07, 4.6)
	for i in 8:
		var b := Basis(Vector3.UP, TAU * i / 8.0) * Basis(Vector3.RIGHT, 0.5 if i % 2 == 0 else 0.8)
		leaf_st.append_from(leaf, 0, Transform3D(b, b * Vector3(0, 0, 2.2) + Vector3(0, 7.0, 0)))
	var nuts := SphereMesh.new()
	nuts.radius = 0.25
	nuts.height = 0.5
	nuts.radial_segments = 6
	nuts.rings = 3
	leaf_st.append_from(nuts, 0, Transform3D(Basis.IDENTITY, Vector3(0.2, 6.7, 0.2)))
	leaf_st.append_from(nuts, 0, Transform3D(Basis.IDENTITY, Vector3(-0.25, 6.7, 0.1)))
	var fronds := leaf_st.commit()
	fronds.surface_set_material(0, _material(Color(0.1, 0.42, 0.16)))
	_multi(fronds, spots)


func _add_umbrellas(spots: Array[Transform3D], colors: Array[Color]) -> void:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.05
	pole.bottom_radius = 0.05
	pole.height = 2.6
	pole.radial_segments = 5
	pole.rings = 1
	pole.material = _material(Color(0.95, 0.95, 0.9))
	var pole_spots: Array[Transform3D] = []
	var canopy_spots: Array[Transform3D] = []
	for t in spots:
		var p := t
		p.origin.y += 1.3
		pole_spots.append(p)
		var c := t
		c.origin.y += 2.55
		canopy_spots.append(c)
	_multi(pole, pole_spots)
	var canopy := CylinderMesh.new()
	canopy.top_radius = 0.05
	canopy.bottom_radius = 1.7
	canopy.height = 0.7
	canopy.radial_segments = 10
	canopy.rings = 1
	canopy.material = _vertex_color_material()
	_multi(canopy, canopy_spots, colors)


# --- Hotels, cabanas, signs ----------------------------------------------------

func _build_buildings() -> void:
	# Three sizes of pastel hotel, all drawn with a window-grid texture.
	var shapes := [Vector3(16, 14, 16), Vector3(14, 26, 14), Vector3(20, 40, 14)]
	var spots: Array = [[], [], []]
	var colors: Array = [[], [], []]
	var cabanas: Array[Transform3D] = []
	var d := 30.0
	while d < track.total_length:
		var side := _outer_side(d)
		var kind := _rng.randi() % 3
		var shape: Vector3 = shapes[kind]
		var t := track.place_transform(d, side * (_road_half + _rng.randf_range(70.0, 110.0)))
		t.origin.y = -0.15 + shape.y / 2.0
		if _clear(t.origin, _road_half + 45.0):
			t.basis = Basis(Vector3.UP, track.place_transform(d, 0.0).basis.get_euler().y + _rng.randf_range(-0.2, 0.2))
			spots[kind].append(t)
			colors[kind].append(PASTELS[_rng.randi() % PASTELS.size()])
		d += _rng.randf_range(35.0, 70.0)
	for k in 3:
		var box := BoxMesh.new()
		box.size = shapes[k]
		var m := _vertex_color_material()
		m.albedo_texture = _window_texture()
		m.uv1_scale = Vector3(shapes[k].x / 5.0, shapes[k].y / 4.0, 1.0)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		box.material = m
		var typed_spots: Array[Transform3D] = []
		typed_spots.assign(spots[k])
		var typed_colors: Array[Color] = []
		typed_colors.assign(colors[k])
		_multi(box, typed_spots, typed_colors)
	# Cabanas (the kit's tents) on the beach side of the road.
	d = 60.0
	var tent: PackedScene = load(KIT + "tent.glb")
	while d < track.total_length:
		var t := track.place_transform(d, _outer_side(d) * (_road_half + 22.0))
		if _clear(t.origin, _road_half + 12.0):
			var n: Node3D = tent.instantiate()
			n.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * 7.0), t.origin + Vector3(0, -0.15, 0))
			add_child(n)
		d += _rng.randf_range(90.0, 160.0)


func _window_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1))
	for y in range(14, 46):
		for x in range(12, 52):
			img.set_pixel(x, y, Color(0.25, 0.4, 0.55))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_signs() -> void:
	var d := 140.0
	var i := 0
	while d < track.total_length - 60.0:
		var side := _outer_side(d)
		var t := track.place_transform(d, side * (_road_half + 7.0))
		if _clear(t.origin, _road_half + 5.0):
			_add_sign(t, side, SIGNS[i % SIGNS.size()], BRIGHTS[i % BRIGHTS.size()])
			i += 1
		d += 190.0


## A wooden board on two posts, turned to face the oncoming cars.
func _add_sign(t: Transform3D, side: float, text: String, color: Color) -> void:
	var forward := -t.basis.z
	var toward_road := -t.basis.x * side
	var face := (toward_road * 0.8 - forward * 0.6).normalized()   # where the front points
	var root := Node3D.new()
	root.transform = Transform3D(Basis.looking_at(-face, Vector3.UP), t.origin + Vector3(0, -0.15, 0))
	add_child(root)
	for x in [-4.0, 4.0]:
		_part(root, Vector3(0.3, 3.5, 0.3), Color(0.45, 0.32, 0.2), Vector3(x, 1.75, 0))
	_part(root, Vector3(10.5, 4.8, 0.3), color, Vector3(0, 4.6, 0))
	var label := Label3D.new()
	label.text = text
	label.font_size = 130
	label.pixel_size = 0.0115
	label.outline_size = 18
	label.modulate = Color(1, 1, 1)
	label.outline_modulate = Color(0.1, 0.1, 0.15)
	label.position = Vector3(0, 4.6, 0.2)
	root.add_child(label)


func _part(parent: Node3D, size: Vector3, color: Color, pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = _material(color)
	m.mesh = box
	m.position = pos
	parent.add_child(m)


# --- Start line ----------------------------------------------------------------

func _build_start_area() -> void:
	var arch: Node3D = load(KIT + "overhead.glb").instantiate()
	var k := (_road_half * 2.0 + 2.0) / 1.26
	var t := track.place_transform(0.0, 0.0)
	arch.transform = Transform3D(t.basis * Basis.from_scale(Vector3.ONE * k),
			t.origin + t.basis * Vector3(-0.15 * k, 0, 0))
	add_child(arch)
	var side := _outer_side(0.0)
	for i in 2:
		var flag: Node3D = load(KIT + "flagCheckers.glb").instantiate()
		var ft := track.place_transform(6.0 + i * 8.0, side * (_road_half + 2.0))
		flag.transform = Transform3D(ft.basis * Basis.from_scale(Vector3.ONE * 5.0), ft.origin)
		add_child(flag)
	for i in 3:   # grandstands for the crowd
		var stand: Node3D = load(KIT + "grandStandCovered.glb").instantiate()
		var st := track.place_transform(-30.0 + i * 18.0, side * (_road_half + 26.0))
		var face := -st.basis.x * side
		stand.transform = Transform3D(Basis.looking_at(-face, Vector3.UP) * Basis.from_scale(Vector3.ONE * 10.0),
				st.origin + Vector3(0, -0.15, 0))
		add_child(stand)


# --- Helpers -------------------------------------------------------------------

func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func _vertex_color_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	return m


## Draw many copies of one mesh with a single node (fast), optionally tinted.
func _multi(mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color] = []) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)
