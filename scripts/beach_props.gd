class_name BeachProps
extends RefCounted
## Things to dodge on the Beach Cafe track, built from simple shapes in code
## (the same way the palm trees are): umbrellas, sandcastles, people,
## crabs, seagulls and snack carts. Each one stands on the ground at (0,0,0).

const SAND := Color(0.85, 0.72, 0.45)
const BRIGHTS := [
	Color(1.0, 0.35, 0.3), Color(1.0, 0.8, 0.15), Color(0.1, 0.75, 0.85),
	Color(0.95, 0.4, 0.7), Color(0.4, 0.85, 0.4),
]
const SKINS := [Color(0.95, 0.75, 0.6), Color(0.75, 0.52, 0.38), Color(0.5, 0.34, 0.24)]

static var _materials := {}


## A random obstacle of the given traffic kind. The node carries metadata:
##   "speed"       how fast it moves down the road (units per second)
##   "popup_scale" how much earlier than usual it becomes visible (sandcastles)
static func make(kind: int, rng: RandomNumberGenerator) -> Node3D:
	var n: Node3D
	var speed := 0.0
	var voice := ""
	match kind:
		TrafficDriver.Kind.TRUCK:
			n = sandcastle()
			n.set_meta("popup_scale", 2.0)   # stands still, so show it sooner
		TrafficDriver.Kind.BRAKER:
			n = golf_cart(_pick(rng))
			speed = 28.0
			voice = "cart"
		TrafficDriver.Kind.WEAVER:
			var pick := _walker(rng)
			n = pick[0]
			speed = pick[1]
			voice = pick[2]
		_:
			var roll := rng.randf()
			if roll < 0.4:
				n = golf_cart(_pick(rng))
				speed = 28.0
				voice = "cart"
			else:
				var pick := _walker(rng)
				n = pick[0]
				speed = pick[1]
				voice = pick[2]
	n.set_meta("speed", speed)
	n.set_meta("voice", voice)
	return n


## A person, crab or seagull, and how fast it moves.
static func _walker(rng: RandomNumberGenerator) -> Array:
	var roll := rng.randf()
	if roll < 0.45:
		return [person(_pick(rng), SKINS[rng.randi() % SKINS.size()], rng.randf() < 0.5), 7.0, ""]
	elif roll < 0.75:
		return [crab(), 5.0, "crab"]
	return [seagull(), 12.0, "gull"]


static func _pick(rng: RandomNumberGenerator) -> Color:
	return BRIGHTS[rng.randi() % BRIGHTS.size()]


static func umbrella(canopy: Color, towel: Color) -> Node3D:
	var n := Node3D.new()
	_box(n, Vector3(1.5, 0.05, 2.4), towel, Vector3(0, 0.03, 0))
	_cyl(n, 0.05, 0.05, 2.7, Color(0.95, 0.95, 0.9), Vector3(0, 1.35, 0))
	_cyl(n, 0.05, 1.5, 0.7, canopy, Vector3(0, 2.55, 0), 10)
	return n


static func sandcastle() -> Node3D:
	var n := Node3D.new()
	var castle := Color(0.95, 0.62, 0.3)   # warm orange so it stands out on the brown road
	_box(n, Vector3(3.0, 0.9, 2.2), castle, Vector3(0, 0.45, 0))
	_box(n, Vector3(1.3, 1.9, 1.3), castle.darkened(0.08), Vector3(0, 1.2, 0))
	for x in [-1.3, 1.3]:
		for z in [-0.9, 0.9]:
			_cyl(n, 0.4, 0.4, 1.7, castle, Vector3(x, 1.15, z), 8)
			_cyl(n, 0.0, 0.5, 0.6, Color(0.9, 0.25, 0.25), Vector3(x, 2.25, z), 8)   # red roofs
	_cyl(n, 0.04, 0.04, 2.0, Color(0.95, 0.95, 0.95), Vector3(0, 3.1, 0), 5)
	_box(n, Vector3(1.1, 0.7, 0.06), Color(1.0, 0.1, 0.5), Vector3(0.55, 3.8, 0))   # big pink flag
	n.scale = Vector3.ONE * 0.9
	return n


static func person(shirt: Color, skin: Color, hat: bool) -> Node3D:
	var n := Node3D.new()
	for x in [-0.15, 0.15]:
		_box(n, Vector3(0.22, 0.8, 0.24), Color(0.25, 0.3, 0.5), Vector3(x, 0.4, 0))
	_box(n, Vector3(0.62, 0.75, 0.36), shirt, Vector3(0, 1.17, 0))
	for x in [-0.4, 0.4]:
		_box(n, Vector3(0.15, 0.65, 0.17), skin, Vector3(x, 1.15, 0))
	_ball(n, 0.24, skin, Vector3(0, 1.75, 0))
	if hat:
		_cyl(n, 0.55, 0.55, 0.05, Color(0.9, 0.78, 0.45), Vector3(0, 1.95, 0), 10)
		_cyl(n, 0.2, 0.25, 0.18, Color(0.9, 0.78, 0.45), Vector3(0, 2.04, 0), 8)
	n.scale = Vector3.ONE * 1.3
	return n


static func crab() -> Node3D:
	var n := Node3D.new()
	var red := Color(0.95, 0.3, 0.2)
	_ball(n, 0.6, red, Vector3(0, 0.45, 0), Vector3(1.0, 0.5, 0.75))
	for s in [-1.0, 1.0]:
		_box(n, Vector3(0.12, 0.12, 0.5), red, Vector3(s * 0.55, 0.55, -0.45))
		_ball(n, 0.26, red, Vector3(s * 0.62, 0.6, -0.78), Vector3(1.0, 0.7, 1.2))
		_cyl(n, 0.03, 0.03, 0.3, red, Vector3(s * 0.2, 0.85, -0.3), 4)
		_ball(n, 0.08, Color.BLACK, Vector3(s * 0.2, 1.02, -0.3))
		for i in 3:
			_box(n, Vector3(0.5, 0.06, 0.06), red.darkened(0.15), Vector3(s * 0.7, 0.3, -0.25 + i * 0.22), Vector3(0, 0, s * 0.4))
	n.scale = Vector3.ONE * 1.7
	return n


static func seagull() -> Node3D:
	var n := Node3D.new()
	var white := Color(0.97, 0.97, 0.97)
	_ball(n, 0.38, white, Vector3(0, 0.75, 0), Vector3(0.8, 0.8, 1.3))
	_ball(n, 0.2, white, Vector3(0, 1.1, -0.4))
	_box(n, Vector3(0.07, 0.07, 0.25), Color(1.0, 0.75, 0.1), Vector3(0, 1.08, -0.65))
	for s in [-1.0, 1.0]:
		_box(n, Vector3(0.7, 0.05, 0.45), Color(0.6, 0.65, 0.7), Vector3(s * 0.55, 0.85, -0.05), Vector3(0, 0, s * 0.35))
		_cyl(n, 0.025, 0.025, 0.5, Color(1.0, 0.55, 0.15), Vector3(s * 0.1, 0.25, 0.0), 4)
	_box(n, Vector3(0.25, 0.05, 0.4), Color(0.6, 0.65, 0.7), Vector3(0, 0.8, 0.6), Vector3(-0.3, 0, 0))
	n.scale = Vector3.ONE * 1.8
	return n


static func golf_cart(body: Color) -> Node3D:
	var n := Node3D.new()
	_box(n, Vector3(1.5, 0.55, 2.5), body, Vector3(0, 0.65, 0))
	_box(n, Vector3(1.3, 0.25, 0.6), Color(0.95, 0.95, 0.95), Vector3(0, 1.1, 0.55))   # seat back
	_box(n, Vector3(1.3, 0.3, 0.2), Color(0.2, 0.2, 0.25), Vector3(0, 1.15, -0.8))     # windscreen
	for x in [-0.65, 0.65]:
		for z in [-0.95, 0.9]:
			_cyl(n, 0.3, 0.3, 0.2, Color(0.12, 0.12, 0.14), Vector3(x, 0.3, z), 10, Vector3(0, 0, PI / 2))
			_cyl(n, 0.04, 0.04, 1.2, Color(0.85, 0.85, 0.85), Vector3(x, 1.5, z), 5)
	_box(n, Vector3(1.6, 0.08, 2.3), Color(0.97, 0.97, 0.92), Vector3(0, 2.1, 0))
	_box(n, Vector3(0.5, 0.35, 0.05), Color(1.0, 0.9, 0.3), Vector3(0, 0.75, 1.27))   # back plate
	n.scale = Vector3.ONE * 1.15
	return n


static func snack_cart(canopy: Color) -> Node3D:
	var n := Node3D.new()
	_box(n, Vector3(1.8, 1.0, 1.1), Color(0.97, 0.97, 0.95), Vector3(0, 0.85, 0))
	for x in [-0.8, 0.8]:
		_cyl(n, 0.35, 0.35, 0.15, Color(0.2, 0.2, 0.22), Vector3(x, 0.35, 0.0), 10, Vector3(0, 0, PI / 2))
	for x in [-0.8, 0.8]:
		_cyl(n, 0.04, 0.04, 1.5, Color(0.9, 0.9, 0.9), Vector3(x, 2.1, -0.45), 5)
	_box(n, Vector3(2.2, 0.12, 1.5), canopy, Vector3(0, 2.8, -0.2), Vector3(0.12, 0, 0))
	_box(n, Vector3(1.9, 0.5, 0.2), Color(1.0, 0.85, 0.3), Vector3(0, 1.0, 0.6))
	return n


static func _mat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		_materials[color] = m
	return _materials[color]


static func _add(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
	mesh.material = _mat(color)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	m.scale = scl
	parent.add_child(m)


static func _box(parent: Node3D, size: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	_add(parent, b, color, pos, rot)


static func _ball(parent: Node3D, radius: float, color: Color, pos: Vector3, scl := Vector3.ONE) -> void:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 10
	s.rings = 5
	_add(parent, s, color, pos, Vector3.ZERO, scl)


static func _cyl(parent: Node3D, top: float, bottom: float, height: float, color: Color, pos: Vector3, segments := 8, rot := Vector3.ZERO) -> void:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = segments
	c.rings = 1
	_add(parent, c, color, pos, rot)
