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
	var here := curve.sample_baked(d)
	var ahead := curve.sample_baked(fposmod(d + 1.0, total_length))
	var behind := curve.sample_baked(fposmod(d - 1.0, total_length))
	var basis := Basis.looking_at((ahead - behind).normalized(), Vector3.UP)
	return global_transform * Transform3D(basis, here + basis.x * lateral)


## One point on the unit-sized loop shape. angle goes 0 .. TAU once around.
func _loop_shape(angle: float) -> Vector3:
	if Tracks.current().shape == TrackDef.Shape.FIGURE_EIGHT:
		return Vector3(cos(angle), 0.0, sin(2.0 * angle) * 0.6)   # a figure 8 lying on its side
	var w := 0.15 * Settings.LOOP_WOBBLE
	var x := cos(angle) + w * cos(3.0 * angle)
	var z := (sin(angle) + 0.8 * w * sin(2.0 * angle)) / Settings.LOOP_RATIO
	return Vector3(x, 0.0, z)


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
	var d := 0.0
	while d < total_length:
		var t := place_transform(d + slab / 2.0, 0.0)
		t.origin.y += _lift(d) - 0.05
		slabs.append(t)
		d += slab
	_add_boxes(Vector3(road_width, 0.1, slab + 0.4), Tracks.current().road_color, slabs)

	# Dashed lines between lanes.
	var dashes: Array[Transform3D] = []
	for i in range(1, Settings.LANES):
		var lateral := (Settings.lane_to_lateral(i - 1) + Settings.lane_to_lateral(i)) / 2.0
		d = 0.0
		while d < total_length:
			var t := place_transform(d + Settings.DASH_LENGTH / 2.0, lateral)
			t.origin.y += 0.01 + _lift(d)
			dashes.append(t)
			d += Settings.DASH_LENGTH + Settings.DASH_GAP
	_add_boxes(Vector3(0.15, 0.02, Settings.DASH_LENGTH), Color(0.9, 0.9, 0.9), dashes)

	# Posts at both road edges. They whoosh past, which makes speed visible.
	var posts: Array[Transform3D] = []
	d = 0.0
	while d < total_length:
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
