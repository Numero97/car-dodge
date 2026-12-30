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
	"SHARKS?\nNAH", "SUNSHINE\nSTATE", "BEAN POINT\nSUNSETS", "CITY PIER\nAHEAD", "FREE TROLLEY\nEVERY 20 MIN",
	"TURTLE NESTING\nSLOW DOWN", "ISLAND TIME:\nNO RUSH", "BRIDGE STREET\nTHIS WAY",
]
const PASTELS := [
	Color(1.0, 0.72, 0.75), Color(0.72, 0.93, 0.85), Color(1.0, 0.9, 0.62),
	Color(0.7, 0.85, 1.0), Color(0.95, 0.78, 0.95), Color(1.0, 0.82, 0.65),
]
const BRIGHTS := [
	Color(1.0, 0.35, 0.3), Color(1.0, 0.8, 0.15), Color(0.1, 0.75, 0.85),
	Color(0.95, 0.4, 0.7), Color(0.4, 0.85, 0.4),
]
const CAFE_SIGNS := [
	"BEACH CAFE\nSUPER LOOP", "COLD DRINKS\nNEXT LAP", "FRESH GROUPER\nSANDWICH", "WATCH FOR\nWALKERS",
	"MIND THE\nCRABS", "SEAGULLS HAVE\nRIGHT OF WAY", "LIVE MUSIC\nTONIGHT", "SUNSET AT\nTHE CAFE",
	"KEY LIME PIE\nSOLD OUT", "FLIP FLOPS\nREQUIRED", "ANNA MARIA\nISLAND", "FREE TROLLEY\nSTOPS HERE", "MANATEE\nCROSSING", "SUNSET\nTAKES 20 MIN",
]
const BAY_SIGNS := [
	"BAY SHORE BLVD\nLONGEST SIDEWALK", "ARRR YOU\nREADY?", "GASPARILLA\nINVASION!", "CUBAN\nSANDWICH",
	"GO BOLTS!", "WATCH FOR\nJOGGERS", "MIND THE\nGATORS", "BEADS\nFOR SALE",
	"DON'T FEED\nTHE PIRATES", "SUNSET\nPARKING", "SWEET TEA\n2 FOR $3", "WALK THE\nPLANK?",
]
const SAND := Color(0.66, 0.57, 0.38)

var track: Track
var _def: TrackDef
var _cafe := false
var _bay := false
var _ship: Node3D             # the pirate ship under the jump
var _ship_spot := Vector3.ZERO
var _ship_basis := Basis.IDENTITY
var _age := 0.0
var _sand := SAND
var _crossing: Array[float] = []   # figure 8: the two distances where the road crosses itself
var _lobes: Array[Dictionary] = []  # figure 8: {center, radii} of the two loops
var _rng := RandomNumberGenerator.new()
var _road_half := 0.0
var _t_palm := 0.55        # chances (cumulative) of each roadside item: palm, umbrella, surfboard, person
var _t_umbrella := 0.68
var _t_board := 0.76
var _t_people := 0.76
var _samples: Array[Vector3] = []   # points along the road, to keep things off it
var _center := Vector3.ZERO
var _half := Vector2.ZERO           # half the size of the loop (x and z)


func build(t: Track) -> void:
	track = t
	_def = Tracks.current()
	_cafe = _def.look == TrackDef.Look.CAFE
	_bay = _def.look == TrackDef.Look.BAYSHORE
	_sand = Color(0.68, 0.58, 0.40) if _cafe else SAND
	_rng.seed = _def.seed + 7
	_road_half = ((Settings.LANES - 1) * Settings.LANE_WIDTH + Settings.LANE_WIDTH) / 2.0 + Settings.ROAD_MARGIN
	_measure()
	if _bay:
		_build_bay()
		track.add_child(self)
		return
	if _cafe:
		_t_palm = 0.28
		_t_umbrella = 0.6
		_t_board = 0.68
		_t_people = 0.8
	_build_ground()
	_build_roadside()
	_build_buildings()
	_build_signs()
	_build_start_area()
	_build_clouds()
	if _cafe:
		_build_cafe_complex()
	track.add_child(self)


func _measure() -> void:
	var low := Vector3(INF, 0, INF)
	var high := Vector3(-INF, 0, -INF)
	var d := 0.0
	while d < track.total_length:
		var p := track.ground_transform(d, 0.0).origin
		_samples.append(p)
		low = Vector3(minf(low.x, p.x), 0, minf(low.z, p.z))
		high = Vector3(maxf(high.x, p.x), 0, maxf(high.z, p.z))
		d += 10.0
	_center = (low + high) / 2.0
	_half = Vector2(high.x - low.x, high.z - low.z) / 2.0
	if _def.shape == TrackDef.Shape.FIGURE_EIGHT:
		# Find where the road crosses itself: the two far-apart samples that are closest.
		var n := _samples.size()
		var best := INF
		var pair := [0, n / 2]
		for i in n:
			for j in range(i + n / 4, n - n / 4 + i):
				if j >= n:
					break
				var gap := Vector2(_samples[i].x - _samples[j].x, _samples[i].z - _samples[j].z).length()
				if gap < best:
					best = gap
					pair = [i, j]
		_crossing = [pair[0] * 10.0, pair[1] * 10.0]


## Is this spot at least `gap` units away from every part of the road?
func _clear(pos: Vector3, gap: float) -> bool:
	for p in _samples:
		if Vector2(p.x - pos.x, p.z - pos.z).length() < gap:
			return false
	return true


## +1 or -1: which side of the road at `d` faces away from the middle of the loop.
func _outer_side(d: float) -> float:
	var right := track.ground_transform(d, 60.0).origin
	var left := track.ground_transform(d, -60.0).origin
	return 1.0 if right.distance_to(_center) > left.distance_to(_center) else -1.0


# --- Ground, ocean, lagoon ----------------------------------------------------

func _build_ground() -> void:
	var size := maxf(_half.x, _half.y) * 2.0 + 560.0
	# Ocean far below, a strip of white surf, then the sand on top.
	_slab(Vector3(40000.0, 0.1, 40000.0), Color(0.02, 0.38, 0.55), -0.45)
	_slab(Vector3(size + 60.0, 0.1, size + 60.0), Color(0.8, 0.9, 0.88), -0.3)
	_slab(Vector3(size, 0.1, size), _sand, -0.2)
	if _def.shape == TrackDef.Shape.FIGURE_EIGHT:
		_build_lobes()
		return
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


# --- Figure 8: the two loops and the cafe ---------------------------------------

## Largest ellipse around `c` that still stays clear of the road.
func _fit(c: Vector3) -> Vector2:
	var base := Vector2(_half.x * 0.5, _half.y)
	var tightest := INF
	for p in _samples:
		tightest = minf(tightest, Vector2((p.x - c.x) / base.x, (p.z - c.z) / base.y).length())
	return base * minf(tightest * 0.72, 1.0)


func _build_lobes() -> void:
	var left := Vector3(_center.x - _half.x * 0.5, 0, _center.z)
	var right := Vector3(_center.x + _half.x * 0.5, 0, _center.z)
	_lobes = [{"center": left, "radii": _fit(left)}, {"center": right, "radii": _fit(right)}]
	# The right-hand loop is a lagoon; the left-hand loop is the cafe's beach.
	var pool := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.05
	disc.radial_segments = 48
	disc.rings = 1
	disc.material = _material(Color(0.04, 0.5, 0.6))
	pool.mesh = disc
	var radii: Vector2 = _lobes[1]["radii"]
	pool.scale = Vector3(radii.x, 1.0, radii.y)
	pool.position = right + Vector3(0, -0.14, 0)
	add_child(pool)


## The beach cafe in the middle of the left-hand loop, with tiki huts,
## tables and umbrellas, plus palms and sunbathers around the lagoon.
func _build_cafe_complex() -> void:
	if _lobes.is_empty():
		return
	var c: Vector3 = _lobes[0]["center"]
	var radii: Vector2 = _lobes[0]["radii"]
	var width := minf(radii.x * 1.1, 34.0)
	var depth := minf(radii.y * 0.45, 14.0)
	var root := Node3D.new()
	root.position = c + Vector3(0, -0.15, 0)
	add_child(root)
	_part(root, Vector3(width, 5.0, depth), Color(0.98, 0.93, 0.8), Vector3(0, 2.5, 0))
	_part(root, Vector3(width + 3.0, 0.5, depth + 3.0), Color(0.1, 0.55, 0.6), Vector3(0, 5.2, 0))
	var stripes := int(width / 3.0)
	for i in stripes:   # striped awning along the front
		var x := -width / 2.0 + (i + 0.5) * width / stripes
		_part(root, Vector3(width / stripes, 0.2, 4.0), Color(1.0, 0.4, 0.35) if i % 2 == 0 else Color.WHITE,
				Vector3(x, 3.9, depth / 2.0 + 1.8)).rotation.x = 0.35
	for z_sign in [1.0, -1.0]:   # the name on both sides
		var label := Label3D.new()
		label.text = "THE BEACH CAFE"
		label.font_size = 150
		label.pixel_size = 0.012
		label.outline_size = 20
		label.modulate = Color(1, 0.95, 0.85)
		label.outline_modulate = Color(0.05, 0.3, 0.35)
		label.position = Vector3(0, 6.4, z_sign * (depth / 2.0 + 1.6))
		label.rotation.y = 0.0 if z_sign > 0.0 else PI
		root.add_child(label)
	for i in 6:   # tiki huts and tables around it
		var a := TAU * i / 6.0 + 0.3
		var p := Vector3(cos(a) * radii.x * 0.62, 0, sin(a) * radii.y * 0.7)
		if absf(p.x) < width * 0.6 and absf(p.z) < depth * 1.4:
			continue
		_add_tiki(root, p)
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in 14:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.45, 0.85)
		var p := c + Vector3(cos(a) * radii.x * r, -0.15, sin(a) * radii.y * r)
		if absf(p.x - c.x) < width * 0.6 and absf(p.z - c.z) < depth * 1.5:
			continue
		spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p))
		colors.append(BRIGHTS[_rng.randi() % BRIGHTS.size()])
	_add_umbrellas(spots, colors)
	var palms: Array[Transform3D] = []
	for lobe in _lobes:
		var lc: Vector3 = lobe["center"]
		var lr: Vector2 = lobe["radii"]
		for i in 10:
			var a := TAU * i / 10.0 + _rng.randf() * 0.3
			var p := lc + Vector3(cos(a) * lr.x * 0.92, -0.15, sin(a) * lr.y * 0.92)
			var k := _rng.randf_range(0.9, 1.3)
			palms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(k, k, k)), p))
	_add_palms(palms)


func _add_tiki(parent: Node3D, pos: Vector3) -> void:
	var hut := Node3D.new()
	hut.position = pos
	parent.add_child(hut)
	for x in [-1.6, 1.6]:
		for z in [-1.6, 1.6]:
			_part(hut, Vector3(0.25, 2.6, 0.25), Color(0.45, 0.32, 0.2), Vector3(x, 1.3, z))
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 3.0
	cone.height = 1.8
	cone.radial_segments = 8
	cone.rings = 1
	cone.material = _material(Color(0.7, 0.55, 0.25))
	roof.mesh = cone
	roof.position = Vector3(0, 3.4, 0)
	hut.add_child(roof)
	_part(hut, Vector3(1.6, 0.1, 1.6), Color(0.9, 0.9, 0.85), Vector3(0, 0.9, 0))   # a table


# --- Palms, umbrellas, surfboards ---------------------------------------------

func _build_roadside() -> void:
	var palms: Array[Transform3D] = []
	var umbrellas: Array[Transform3D] = []
	var umbrella_colors: Array[Color] = []
	var boards: Array[Transform3D] = []
	var board_colors: Array[Color] = []
	var people: Array[Transform3D] = []
	var people_colors: Array[Color] = []
	var d := 0.0
	while d < track.total_length:
		for side in [-1.0, 1.0]:
			var roll := _rng.randf()
			var lateral: float = side * (_road_half + _rng.randf_range(4.0, 16.0))
			var t := track.ground_transform(d + _rng.randf_range(-3.0, 3.0), lateral)
			t.origin.y = -0.15
			if not _clear(t.origin, _road_half + 3.0):
				continue
			var yaw := Basis(Vector3.UP, _rng.randf() * TAU)
			if roll < _t_palm:
				var k := _rng.randf_range(0.8, 1.35)
				t.basis = yaw * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12)) * Basis.from_scale(Vector3(k, k, k))
				palms.append(t)
			elif roll < _t_umbrella:
				t.basis = yaw
				umbrellas.append(t)
				umbrella_colors.append(BRIGHTS[_rng.randi() % BRIGHTS.size()])
			elif roll < _t_board:
				t.basis = yaw * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
				t.origin.y += 1.1
				boards.append(t)
				board_colors.append(BRIGHTS[_rng.randi() % BRIGHTS.size()])
			elif roll < _t_people:
				t.basis = yaw
				people.append(t)
				people_colors.append(BRIGHTS[_rng.randi() % BRIGHTS.size()])
		d += 8.0
	_add_palms(palms)
	_add_umbrellas(umbrellas, umbrella_colors)
	_add_people(people, people_colors)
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


## Standing beach-goers just for decoration (they are not obstacles).
func _add_people(spots: Array[Transform3D], shirts: Array[Color]) -> void:
	if spots.is_empty():
		return
	var scaled: Array[Transform3D] = []
	for t in spots:
		var p := t
		p.basis = t.basis * Basis.from_scale(Vector3.ONE * 1.3)
		scaled.append(p)
	var legs := BoxMesh.new()
	legs.size = Vector3(0.45, 0.8, 0.25)
	legs.material = _material(Color(0.25, 0.3, 0.5))
	_multi(legs, _raised(scaled, 0.4))
	var body := BoxMesh.new()
	body.size = Vector3(0.62, 0.75, 0.36)
	body.material = _vertex_color_material()
	_multi(body, _raised(scaled, 1.17), shirts)
	var head := SphereMesh.new()
	head.radius = 0.24
	head.height = 0.48
	head.radial_segments = 8
	head.rings = 4
	head.material = _material(Color(0.9, 0.7, 0.55))
	_multi(head, _raised(scaled, 1.75))


func _raised(spots: Array[Transform3D], height: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for t in spots:
		var p := t
		p.origin += t.basis.y * height
		out.append(p)
	return out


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
		var t := track.ground_transform(d, side * (_road_half + _rng.randf_range(70.0, 110.0)))
		t.origin.y = -0.15 + shape.y / 2.0
		if _clear(t.origin, _road_half + 45.0):
			t.basis = Basis(Vector3.UP, track.ground_transform(d, 0.0).basis.get_euler().y + _rng.randf_range(-0.2, 0.2))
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
		var t := track.ground_transform(d, _outer_side(d) * (_road_half + 22.0))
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
	var signs: Array = BAY_SIGNS if _bay else (CAFE_SIGNS if _cafe else SIGNS)
	for crossing_d in _crossing:   # warn drivers before the crossing
		var ct := track.ground_transform(crossing_d - 75.0, _road_half + 7.0)
		if _clear(ct.origin, _road_half + 5.0):
			_add_sign(ct, 1.0, "CAUTION\nCROSSING", Color(0.95, 0.75, 0.1))
	var d := 140.0
	var i := 0
	while d < track.total_length - 60.0:
		var side := _outer_side(d)
		var t := track.ground_transform(d, side * (_road_half + 7.0))
		if _clear(t.origin, _road_half + 5.0) and not _in_gap(d, 30.0):
			_add_sign(t, side, signs[i % signs.size()], BRIGHTS[i % BRIGHTS.size()])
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
	label.pixel_size = 0.0115
	# Shrink the letters until every line fits on the board.
	var lines := text.split("\n")
	var longest := 1
	for line in lines:
		longest = maxi(longest, line.length())
	var by_height := 4.5 / (lines.size() * 1.15 * label.pixel_size)
	var by_width := 9.6 / (longest * 0.68 * label.pixel_size)
	label.font_size = int(minf(130.0, minf(by_height, by_width)))
	label.outline_size = 18
	label.modulate = Color(1, 1, 1)
	label.outline_modulate = Color(0.1, 0.1, 0.15)
	label.position = Vector3(0, 4.6, 0.2)
	root.add_child(label)


func _part(parent: Node3D, size: Vector3, color: Color, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = _material(color)
	m.mesh = box
	m.position = pos
	parent.add_child(m)
	return m


# --- Start line ----------------------------------------------------------------

func _build_start_area() -> void:
	_build_arch()
	var side := _outer_side(0.0)
	for i in 2:
		var flag: Node3D = load(KIT + "flagCheckers.glb").instantiate()
		var ft := track.ground_transform(6.0 + i * 8.0, side * (_road_half + 2.0))
		flag.transform = Transform3D(ft.basis * Basis.from_scale(Vector3.ONE * 5.0), ft.origin)
		add_child(flag)
	for i in 3:   # grandstands for the crowd
		var stand: Node3D = load(KIT + "grandStandCovered.glb").instantiate()
		var st := track.ground_transform(-30.0 + i * 18.0, side * (_road_half + 26.0))
		var face := -st.basis.x * side
		stand.transform = Transform3D(Basis.looking_at(-face, Vector3.UP) * Basis.from_scale(Vector3.ONE * 10.0),
				st.origin + Vector3(0, -0.15, 0))
		add_child(stand)


## A bigger, brighter start arch: two striped pillars, a checkered beam,
## a START / FINISH banner and a string of pennant flags.
func _build_arch() -> void:
	var arch := Node3D.new()
	var half := _road_half + 1.2
	var tall := 9.0
	var stripes := Image.create(2, 2, false, Image.FORMAT_RGB8)
	stripes.set_pixel(0, 0, Color.WHITE)
	stripes.set_pixel(1, 1, Color.WHITE)
	stripes.set_pixel(1, 0, Color(0.08, 0.08, 0.1))
	stripes.set_pixel(0, 1, Color(0.08, 0.08, 0.1))
	var checks := StandardMaterial3D.new()
	checks.albedo_texture = ImageTexture.create_from_image(stripes)
	checks.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	checks.uv1_scale = Vector3(half * 2.0, 1.0, 1.0)
	for side in [-1.0, 1.0]:
		_part(arch, Vector3(1.4, tall, 1.4), Color(1.0, 0.35, 0.3), Vector3(side * half, tall / 2.0, 0))
		_part(arch, Vector3(1.6, 1.0, 1.6), Color.WHITE, Vector3(side * half, 0.5, 0))
		_part(arch, Vector3(1.6, 0.8, 1.6), Color(0.1, 0.75, 0.85), Vector3(side * half, tall, 0))
	var beam := _part(arch, Vector3(half * 2.0 + 1.6, 1.2, 1.2), Color.WHITE, Vector3(0, tall + 0.2, 0))
	beam.material_override = checks
	_part(arch, Vector3(half * 2.0 - 1.0, 3.0, 0.4), Color(0.1, 0.75, 0.85), Vector3(0, tall - 1.8, 0))
	for z in [0.25, -0.25]:
		var l := Label3D.new()
		l.text = "START / FINISH"
		l.font_size = 105
		l.pixel_size = 0.012
		l.outline_size = 24
		l.modulate = Color.WHITE
		l.position = Vector3(0, tall - 1.8, z * 1.0)
		if z < 0:
			l.rotation.y = PI
		arch.add_child(l)
	# Pennant flags strung along the beam.
	var n := 14
	for i in n:
		var x := lerpf(-half, half, float(i) / (n - 1))
		var flag := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(1.0, 1.4, 0.05)
		flag.mesh = prism
		flag.material_override = _material(BRIGHTS[i % BRIGHTS.size()])
		flag.rotation.z = PI
		flag.position = Vector3(x, tall - 3.8 - 0.1 * sin(i * 0.9), 0)
		arch.add_child(flag)
	var t := track.ground_transform(0.0, 0.0)
	arch.transform = Transform3D(t.basis, t.origin)
	add_child(arch)


## Puffy white clouds high above, drifting slowly round the island.
func _build_clouds() -> void:
	var sky := Node3D.new()
	sky.name = "Clouds"
	add_child(sky)
	sky.position = _center
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(1, 1, 1)
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = _def.seed + 99
	for c in 26:
		var cloud := Node3D.new()
		var a := rng.randf() * TAU
		var r := rng.randf_range(250.0, 900.0)
		cloud.position = Vector3(cos(a) * r, rng.randf_range(110.0, 190.0), sin(a) * r)
		var puffs := rng.randi_range(3, 6)
		for p in puffs:
			var m := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 1.0
			sph.height = 2.0
			sph.radial_segments = 10
			sph.rings = 5
			m.mesh = sph
			m.material_override = white
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var w := rng.randf_range(18.0, 34.0)
			m.scale = Vector3(w, w * 0.4, w * 0.7)
			m.position = Vector3((p - puffs / 2.0) * w * 0.9, rng.randf_range(-3.0, 4.0), rng.randf_range(-8.0, 8.0))
			cloud.add_child(m)
		sky.add_child(cloud)
	set_process(true)


func _process(delta: float) -> void:
	var sky := get_node_or_null("Clouds")
	if sky != null:
		sky.rotate_y(delta * 0.004)   # a very slow drift
	if _ship != null:
		# The pirate ship sails a slow circle in the cove, passing under the jump.
		_age += delta
		var a := _age * 0.075
		var local := Vector3(cos(a) * 95.0, 0.0, sin(a) * 70.0)
		_ship.position = _ship_spot + _ship_basis * local
		var heading := _ship_basis * Vector3(-sin(a) * 95.0, 0.0, cos(a) * 70.0)
		_ship.rotation.y = atan2(-heading.x, -heading.z)
		_ship.position.y = -0.1 + sin(_age * 1.3) * 0.25
		_ship.rotation.z = sin(_age * 0.9) * 0.03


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


# --- Bay Shore Bash -----------------------------------------------------------------

## Is `d` (distance along the lap) inside the cove, where the road flies over water?
func _in_gap(d: float, extra := 0.0) -> bool:
	return _def.has_jump() and d > _def.jump_start + 30.0 - extra and d < _def.jump_end() - 30.0 + extra


## The waterfront: a ribbon of park land along the road with the bay all around it,
## a balustrade and palms along the water, condos on the park side, a skyline across the
## water, sailboats, and a cove with a pirate ship where the road flies over the water.
func _build_bay() -> void:
	_slab(Vector3(40000.0, 0.1, 40000.0), Color(0.05, 0.42, 0.6), -0.45)
	var inner: Array[Transform3D] = []
	var outer: Array[Transform3D] = []
	var walk: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var d := 0.0
	while d < track.total_length:
		if not _in_gap(d, 12.0):
			var side := _outer_side(d)
			inner.append(_lowered(track.ground_transform(d + 6.0, -side * (_road_half + 95.0)), -0.35))
			outer.append(_lowered(track.ground_transform(d + 6.0, side * (_road_half + 20.0)), -0.35))
			walk.append(_lowered(track.ground_transform(d + 6.0, side * (_road_half + 3.0)), -0.03))
		d += 12.0
	_multi(_slab_mesh(Vector3(190.0, 0.5, 22.0), Color(0.3, 0.52, 0.26)), inner)
	_multi(_slab_mesh(Vector3(40.0, 0.5, 22.0), Color(0.3, 0.52, 0.26)), outer)
	_multi(_slab_mesh(Vector3(6.0, 0.12, 22.0), Color(0.86, 0.84, 0.78)), walk)
	# The famous white balustrade along the water.
	d = 0.0
	while d < track.total_length:
		if not _in_gap(d, 30.0):
			var side := _outer_side(d)
			var t := track.ground_transform(d, side * (_road_half + 5.8))
			t.origin.y = 0.55
			posts.append(t)
			var r := track.ground_transform(d + 1.6, side * (_road_half + 5.8))
			r.origin.y = 0.95
			rails.append(r)
		d += 3.2
	_multi(_slab_mesh(Vector3(0.45, 1.1, 0.45), Color.WHITE), posts)
	_multi(_slab_mesh(Vector3(0.2, 0.2, 3.3), Color.WHITE), rails)
	_build_bay_trees()
	_build_bay_condos()
	_build_skyline()
	_build_sailboats()
	_build_cove()
	_build_signs()
	_build_start_area()
	_build_clouds()


func _lowered(t: Transform3D, y: float) -> Transform3D:
	t.origin.y = y
	return t


func _slab_mesh(size: Vector3, color: Color) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	box.material = _material(color)
	return box


func _build_bay_trees() -> void:
	var palms: Array[Transform3D] = []
	var d := 8.0
	while d < track.total_length:
		if not _in_gap(d, 25.0):
			var side := _outer_side(d)
			# Palms along the water side, a loose scatter in the park on the other.
			var t := track.ground_transform(d, side * (_road_half + 9.0))
			var k := _rng.randf_range(0.9, 1.3)
			t.origin.y = -0.1
			t.basis = Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(k, k, k))
			palms.append(t)
			if _rng.randf() < 0.55:
				var p := track.ground_transform(d, -side * (_road_half + _rng.randf_range(8.0, 30.0)))
				var k2 := _rng.randf_range(0.8, 1.4)
				p.origin.y = -0.1
				p.basis = Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(k2, k2, k2))
				palms.append(p)
		d += 14.0
	_add_palms(palms)


func _tall_boxes(shapes: Array, spots: Array, colors: Array) -> void:
	for k in shapes.size():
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


func _build_bay_condos() -> void:
	var shapes := [Vector3(18, 36, 16), Vector3(16, 56, 16), Vector3(22, 76, 18)]
	var spots: Array = [[], [], []]
	var colors: Array = [[], [], []]
	var tints := [Color(0.95, 0.95, 0.92), Color(1.0, 0.85, 0.7), Color(0.75, 0.9, 0.95),
			Color(0.9, 0.8, 0.95), Color(0.98, 0.92, 0.7)]
	var d := 20.0
	while d < track.total_length:
		var kind := _rng.randi() % 3
		var shape: Vector3 = shapes[kind]
		var side := _outer_side(d)
		var t := track.ground_transform(d, -side * (_road_half + _rng.randf_range(55.0, 80.0)))
		t.origin.y = -0.1 + shape.y / 2.0
		if _clear(t.origin, _road_half + 45.0) and not _in_gap(d, 90.0):
			t.basis = Basis(Vector3.UP, track.ground_transform(d, 0.0).basis.get_euler().y)
			spots[kind].append(t)
			colors[kind].append(tints[_rng.randi() % tints.size()])
		d += _rng.randf_range(40.0, 75.0)
	_tall_boxes(shapes, spots, colors)


## Downtown Tampa across the water at one end of the loop.
func _build_skyline() -> void:
	var base := Vector3(_center.x - _half.x - 520.0, 0.0, _center.z)
	var pad := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(380.0, 0.5, 300.0)
	slab.material = _material(Color(0.6, 0.6, 0.62))
	pad.mesh = slab
	pad.position = base + Vector3(0, -0.35, 0)
	add_child(pad)
	var shapes := [Vector3(26, 90, 26), Vector3(30, 150, 30), Vector3(24, 210, 24), Vector3(34, 120, 28)]
	var spots: Array = [[], [], [], []]
	var colors: Array = [[], [], [], []]
	var glass := [Color(0.65, 0.8, 0.92), Color(0.55, 0.7, 0.85), Color(0.8, 0.85, 0.9), Color(0.9, 0.75, 0.65)]
	for i in 22:
		var kind := _rng.randi() % 4
		var shape: Vector3 = shapes[kind]
		var t := Transform3D(Basis(Vector3.UP, _rng.randf() * 0.3),
				base + Vector3(_rng.randf_range(-160.0, 160.0), shape.y / 2.0 - 0.1, _rng.randf_range(-120.0, 120.0)))
		spots[kind].append(t)
		colors[kind].append(glass[_rng.randi() % glass.size()])
	_tall_boxes(shapes, spots, colors)


func _build_sailboats() -> void:
	for i in 9:
		var a := _rng.randf() * TAU
		var p := _center + Vector3(cos(a) * (_half.x + _rng.randf_range(120.0, 380.0)), 0.0,
				sin(a) * (_half.y + _rng.randf_range(90.0, 260.0)))
		if not _clear(p, 140.0) or p.x < _center.x - _half.x - 300.0:
			continue
		var boat := BayProps.sailboat()
		boat.position = p + Vector3(0, -0.1, 0)
		boat.rotation.y = _rng.randf() * TAU
		boat.scale = Vector3.ONE * _rng.randf_range(1.2, 2.0)
		add_child(boat)


## The cove under the jump: a pirate ship sailing slow circles, and warning signs before it.
func _build_cove() -> void:
	var mid := _def.jump_start + _def.jump_ramp + _def.jump_air / 2.0
	var t := track.ground_transform(mid, 0.0)
	_ship_spot = t.origin
	_ship_basis = Basis(Vector3.UP, t.basis.get_euler().y)
	_ship = BayProps.pirate_ship()
	add_child(_ship)
	for off in [-190.0, -110.0]:
		var side := _outer_side(_def.jump_start + off)
		var st := track.ground_transform(_def.jump_start + off, side * (_road_half + 7.0))
		_add_sign(st, side, "BIG JUMP\nAHEAD!" if off < -150.0 else "HOLD ON TO\nYOUR HATS!", Color(0.95, 0.45, 0.1))
	# Warning lights along the ramp lip.
	var lip := track.place_transform(_def.jump_start + _def.jump_ramp - 2.0, 0.0)
	for s in [-1.0, 1.0]:
		var lamp := _part(self, Vector3(0.6, 0.6, 0.6), Color(1.0, 0.3, 0.2),
				lip.origin + lip.basis.x * s * (_road_half - 0.6) + Vector3(0, 1.0, 0))
		lamp.material_override = _unshaded(Color(1.0, 0.25, 0.2))


func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
