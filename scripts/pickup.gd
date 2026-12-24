class_name Pickup
extends Node3D
## Something to drive through. It sits at a fixed distance and lane.
##   HEART  - heals one heart (only picked up if you are missing one)
##   TURBO  - a fireball: a few seconds of extra speed
##   SHIELD - a blue bubble: you can't be hit for a few seconds
##   MYSTERY - a purple box with question marks: a surprise, good or bad
## The 3D models are made from simple shapes in code (no model files).

enum Kind { HEART, TURBO, SHIELD, MYSTERY }

var kind := Kind.HEART
var distance := 0.0
var lane := 0
var lateral := 0.0
var collected := false

var _time := 0.0
var _model: Node3D
var _flicker: Node3D   # the fireball's outer flame, which pulses


func setup(track: Track, at_distance: float, at_lane: int, at_kind: Kind) -> void:
	kind = at_kind
	distance = at_distance
	lane = at_lane
	lateral = Settings.lane_to_lateral(lane)
	global_transform = track.place_transform(distance, lateral)
	_model = Node3D.new()
	add_child(_model)
	_model.scale = Vector3.ONE * Settings.PICKUP_SCALE
	match kind:
		Kind.HEART: _build_heart()
		Kind.TURBO: _build_fireball()
		Kind.SHIELD: _build_bubble()
		Kind.MYSTERY: _build_mystery_box()
	reset()


func reset() -> void:
	collected = false
	visible = false


func collect() -> void:
	collected = true
	visible = false


func _process(delta: float) -> void:
	_time += delta
	_model.position.y = 1.0 + sin(_time * 4.0) * 0.15
	if kind == Kind.HEART or kind == Kind.MYSTERY:
		_model.rotation.y += 2.5 * delta
	if _flicker != null:
		_flicker.scale = Vector3.ONE * (1.0 + 0.12 * sin(_time * 25.0))


# --- Models --------------------------------------------------------------------

func _build_heart() -> void:
	var m := MeshInstance3D.new()
	m.mesh = _heart_mesh(0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.1, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(0.8, 0.0, 0.05)
	mat.emission_energy_multiplier = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	_model.add_child(m)


func _build_fireball() -> void:
	# Outer orange flame, inner yellow core, and flames licking upward.
	_flicker = Node3D.new()
	_model.add_child(_flicker)
	_flicker.add_child(_glow_sphere(0.8, Color(1.0, 0.35, 0.0, 0.7)))
	_model.add_child(_glow_sphere(0.5, Color(1.0, 0.9, 0.3)))

	var flames := CPUParticles3D.new()
	flames.amount = 40
	flames.lifetime = 0.7
	flames.direction = Vector3.UP
	flames.spread = 30.0
	flames.gravity = Vector3.ZERO
	flames.initial_velocity_min = 1.5
	flames.initial_velocity_max = 2.5
	flames.position = Vector3(0, 0.4, 0)
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 0.5
	var puff := SphereMesh.new()
	puff.radius = 0.3
	puff.height = 0.6
	var puff_mat := StandardMaterial3D.new()
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.vertex_color_use_as_albedo = true
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = puff_mat
	flames.mesh = puff
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.8, 0.2, 0.9))
	fade.set_color(1, Color(1.0, 0.2, 0.0, 0.0))
	flames.color_ramp = fade
	flames.scale_amount_min = 0.6
	flames.scale_amount_max = 1.0
	_model.add_child(flames)


func _build_bubble() -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.9
	s.height = 1.8
	m.mesh = s
	m.material_override = Pickup.bubble_material()
	_model.add_child(m)


func _build_mystery_box() -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.2, 1.2, 1.2)
	box.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.2, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(0.4, 0.1, 0.8)
	mat.emission_energy_multiplier = 0.6
	box.material_override = mat
	_model.add_child(box)
	# A question mark on each of the four sides.
	for side in 4:
		var mark := Label3D.new()
		mark.text = "?"
		mark.font_size = 160
		mark.pixel_size = 0.006
		mark.modulate = Color(1.0, 0.9, 0.3)
		mark.outline_size = 12
		mark.rotation.y = side * PI / 2.0
		mark.position = Vector3(0, 0, 0.61).rotated(Vector3.UP, side * PI / 2.0)
		_model.add_child(mark)


func _glow_sphere(radius: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	m.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material_override = mat
	return m


## The see-through blue used by the shield pickup and the bubble around the car.
static func bubble_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.6, 1.0, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.4, 1.0)
	mat.emission_energy_multiplier = 0.6
	return mat


## A heart-shaped block: the classic heart curve, filled in and given depth.
func _heart_mesh(half_depth: float) -> ArrayMesh:
	var outline := PackedVector2Array()
	var steps := 48
	for i in steps:
		var t := TAU * i / steps
		var x := 16.0 * pow(sin(t), 3.0)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		outline.append(Vector2(x, y) / 17.0)   # roughly -1 .. 1 across
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()   # now counter-clockwise, seen from the front
	var triangles := Geometry2D.triangulate_polygon(outline)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front := Vector3(0, 0, 1)
	var back := Vector3(0, 0, -1)
	for i in range(0, triangles.size(), 3):
		var a := outline[triangles[i]]
		var b := outline[triangles[i + 1]]
		var c := outline[triangles[i + 2]]
		_tri(st, Vector3(a.x, a.y, half_depth), Vector3(b.x, b.y, half_depth), Vector3(c.x, c.y, half_depth), front)
		_tri(st, Vector3(a.x, a.y, -half_depth), Vector3(b.x, b.y, -half_depth), Vector3(c.x, c.y, -half_depth), back)
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		var edge := q - p
		var out := Vector3(edge.y, -edge.x, 0.0).normalized()   # points away from the middle
		var p_front := Vector3(p.x, p.y, half_depth)
		var q_front := Vector3(q.x, q.y, half_depth)
		var p_back := Vector3(p.x, p.y, -half_depth)
		var q_back := Vector3(q.x, q.y, -half_depth)
		_tri(st, p_front, q_front, q_back, out)
		_tri(st, p_front, q_back, p_back, out)
	return st.commit()


## Add one triangle, turned the right way round to face `normal`.
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	# Godot draws the side where the corners go clockwise as the front.
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var swap := b
		b = c
		c = swap
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(c)
