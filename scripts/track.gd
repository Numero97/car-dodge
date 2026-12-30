class_name Track
extends Path3D
## The road: a closed loop. It is a Path3D (a curve). Anything on the road is described by
## "distance along the curve" and "sideways offset", and place_transform()
## turns those two numbers into a real position in the 3D world.
## The loop is generated from a simple formula in _loop_shape().

var total_length := 0.0   # length of one lap (the whole closed curve)
var _center := Vector3.ZERO   # middle of the loop, used to place the ground
var _extent := 0.0            # roughly how far the loop reaches from its middle


func _ready() -> void:
	_build_loop()
	_build_visuals()


## Where is the road at `distance`, shifted `lateral` units to the right?
## The road is a loop, so a distance past the end wraps back to the start:
## distance 1 lap + 10 is the same spot as distance 10.
## Returns a Transform3D whose forward (-Z) points down the road.
func place_transform(distance: float, lateral: float) -> Transform3D:
	var d := fposmod(distance, total_length)
	var def := Tracks.current()
	var here := curve.sample_baked(d)
	var ahead := curve.sample_baked(fposmod(d + 1.0, total_length))
	var behind := curve.sample_baked(fposmod(d - 1.0, total_length))
	if def.has_jump():   # the jump lifts the road, and tilts it along the ramps
		here.y += def.height_at(d)
		ahead.y += def.height_at(d + 1.0)
		behind.y += def.height_at(d - 1.0)
	var basis := Basis.looking_at((ahead - behind).normalized(), Vector3.UP)
	return global_transform * Transform3D(basis, here + basis.x * lateral)


## Same as place_transform but always on the ground (for scenery, which never flies).
func ground_transform(distance: float, lateral: float) -> Transform3D:
	var d := fposmod(distance, total_length)
	var here := curve.sample_baked(d)
	var ahead := curve.sample_baked(fposmod(d + 1.0, total_length))
	var behind := curve.sample_baked(fposmod(d - 1.0, total_length))
	var basis := Basis.looking_at((ahead - behind).normalized(), Vector3.UP)
	return global_transform * Transform3D(basis, here + basis.x * lateral)


## One point on the unit-sized loop shape. angle goes 0 .. TAU once around.
func _loop_shape(angle: float) -> Vector3:
	return Tracks.current().unit_shape(angle)


func _build_loop() -> void:
	# Measure the unit shape, so we can scale it to LAP_LENGTH.
	var measure_steps := 720
	var unit_length := 0.0
	var last := _loop_shape(0.0)
	for i in range(1, measure_steps + 1):
		var p := _loop_shape(TAU * i / measure_steps)
		unit_length += p.distance_to(last)
		last = p
	var shape_scale := Tracks.current().lap_length / unit_length

	# Place control points around the loop and let Godot smooth between them.
	var count := 64
	var points: Array[Vector3] = []
	for i in count:
		points.append(_loop_shape(TAU * i / count) * shape_scale)
	var c := Curve3D.new()
	for i in range(count + 1):   # one extra point to close the loop
		var prev := points[(i - 1 + count) % count]
		var here := points[i % count]
		var next := points[(i + 1) % count]
		var handle := (next - prev) / 6.0
		c.add_point(here, -handle, handle)
	curve = c
	total_length = c.get_baked_length()

	var low := Vector3(INF, 0, INF)
	var high := Vector3(-INF, 0, -INF)
	for p in points:
		low = Vector3(minf(low.x, p.x), 0, minf(low.z, p.z))
		high = Vector3(maxf(high.x, p.x), 0, maxf(high.z, p.z))
	_center = (low + high) / 2.0
	_extent = maxf(high.x - low.x, high.z - low.z)


# --- Everything below only draws grey boxes ----------------------------------

func _build_visuals() -> void:
	var road_width := (Settings.LANES - 1) * Settings.LANE_WIDTH + Settings.LANE_WIDTH + Settings.ROAD_MARGIN * 2.0

	# Road surface: many short slabs.
	var slab := 8.0
	var slabs: Array[Transform3D] = []
	var ramp_slabs: Array[Transform3D] = []
	var def := Tracks.current()
	var d := 0.0
	while d < total_length:
		var t := place_transform(d + slab / 2.0, 0.0)
		t.origin.y += _lift(d) - 0.05
		if def.has_jump() and def.in_flight(d + slab / 2.0):
			pass   # no road while you are flying
		elif def.has_jump() and def.height_at(d + slab / 2.0) > 0.0:
			ramp_slabs.append(t)
		else:
			slabs.append(t)
		d += slab
	_add_boxes(Vector3(road_width, 0.1, slab + 0.4), def.road_color, slabs)
	if not ramp_slabs.is_empty():
		_add_boxes(Vector3(road_width, 0.2, slab + 0.4), Color(0.95, 0.5, 0.15), ramp_slabs)
		_build_jump_extras(road_width)

	# Dashed lines between lanes.
	var dashes: Array[Transform3D] = []
	for i in range(1, Settings.LANES):
		var lateral := (Settings.lane_to_lateral(i - 1) + Settings.lane_to_lateral(i)) / 2.0
		d = 0.0
		while d < total_length:
			var t := place_transform(d + Settings.DASH_LENGTH / 2.0, lateral)
			t.origin.y += 0.01 + _lift(d)
			if not (def.has_jump() and def.height_at(d + Settings.DASH_LENGTH / 2.0) > 0.0):
				dashes.append(t)
			d += Settings.DASH_LENGTH + Settings.DASH_GAP
	_add_boxes(Vector3(0.15, 0.02, Settings.DASH_LENGTH), Color(0.9, 0.9, 0.9), dashes)

	# Posts at both road edges. They whoosh past, which makes speed visible.
	var posts: Array[Transform3D] = []
	d = 0.0
	while d < total_length:
		if not (def.has_jump() and def.in_flight(d)):
			for side in [-1.0, 1.0]:
				var t := place_transform(d, side * (road_width / 2.0 + 0.4))
				t.origin.y += 0.6
				posts.append(t)
		d += Settings.POST_SPACING
	_add_boxes(Vector3(0.3, 1.2, 0.3), Color(1.0, 0.5, 0.4), posts)

	# Start/finish line: a white strip across the road.
	var finish := place_transform(0.0, 0.0)
	finish.origin.y += 0.02
	_add_boxes(Vector3(road_width, 0.02, 1.5), Color(1, 1, 1), [finish])

	# Everything else (sand, sea, palm trees, signs...) is decoration, see scenery.gd.
	Scenery.new().build(self)


## What the jump adds: pier legs under the ramps, and thin streaks of cloud that mark
## the lanes while you fly (there is no road up there).
func _build_jump_extras(road_width: float) -> void:
	var def := Tracks.current()
	# Pier legs under both ramps.
	var legs: Array[Transform3D] = []
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.8, 1.0, 0.8)
	leg_mesh.material = _material(Color(0.95, 0.95, 0.95))
	for ramp_start in [def.jump_start, def.jump_start + def.jump_ramp + def.jump_air]:
		var d: float = ramp_start + 10.0
		while d < ramp_start + def.jump_ramp:
			var h := def.height_at(d)
			for side in [-1.0, 1.0]:
				var t := ground_transform(d, side * (road_width / 2.0 - 0.8))
				t.origin.y = h / 2.0 - 0.3
				t.basis = Basis.from_scale(Vector3(1.0, h + 0.6, 1.0))
				legs.append(t)
			d += 14.0
	var leg_mm := MultiMesh.new()
	leg_mm.transform_format = MultiMesh.TRANSFORM_3D
	leg_mm.mesh = leg_mesh
	leg_mm.instance_count = legs.size()
	for i in legs.size():
		leg_mm.set_instance_transform(i, legs[i])
	var leg_node := MultiMeshInstance3D.new()
	leg_node.multimesh = leg_mm
	add_child(leg_node)
	# Cloud streaks along the lane lines, only in the air.
	var streaks: Array[Transform3D] = []
	var lines: Array[float] = []
	for i in range(Settings.LANES + 1):
		lines.append((i - Settings.LANES / 2.0) * Settings.LANE_WIDTH)
	for lateral in lines:
		var d := def.jump_start + def.jump_ramp - 20.0
		while d < def.jump_start + def.jump_ramp + def.jump_air + 20.0:
			var t := place_transform(d + 7.0, lateral)
			t.origin.y -= 0.35
			streaks.append(t)
			d += 22.0
	var cloud := SphereMesh.new()
	cloud.radius = 1.0
	cloud.height = 2.0
	cloud.radial_segments = 8
	cloud.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.9)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud.material = mat
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.mesh = cloud
	cm.instance_count = streaks.size()
	for i in streaks.size():
		var t := streaks[i]
		t.basis = t.basis * Basis.from_scale(Vector3(0.3, 0.16, 6.0))
		cm.set_instance_transform(i, t)
	var cn := MultiMeshInstance3D.new()
	cn.multimesh = cm
	cn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cn)


## On a figure 8 the road around the second crossing sits 3 cm higher, so where the
## two roads cross they don't flicker against each other.
func _lift(distance: float) -> float:
	if Tracks.current().shape != TrackDef.Shape.FIGURE_EIGHT:
		return 0.0
	# Rise gently around the second crossing, so there is no visible step.
	var up := clampf((distance - 0.55 * total_length) / (0.1 * total_length), 0.0, 1.0)
	var down := clampf((distance - 0.85 * total_length) / (0.1 * total_length), 0.0, 1.0)
	return 0.03 * up * (1.0 - down)


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


## Draws many copies of one box with a single MultiMeshInstance3D (fast).
func _add_boxes(size: Vector3, color: Color, transforms: Array[Transform3D]) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _material(color)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)
