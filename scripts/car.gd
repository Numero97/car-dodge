class_name Car
extends Node3D
## A car is just three numbers: distance along the road, lane, and speed.
## The car never reads the keyboard or a controller. Something else (the
## player's input, later an AI or a network message) calls the command
## functions below: steer(), set_accelerate(), set_brake().

signal morphed(flying: bool)   # the player's car became (or stopped being) an airplane

var track: Track           # the road this car drives on (set by race.gd)
var distance := 0.0        # how far along the road (units)
var lane := 1              # the lane we are heading for: 0 = left ... LANES-1 = right
var speed := 0.0           # units per second
var top_speed := Settings.TOP_SPEED   # this car's own speed limit (traffic is slower)
var extra_length := 0.0    # extra length for hit-checking (trucks)
var locked := false        # true = ignores commands and brakes to a stop (used at the finish)

# Not part of the three numbers, just for drawing and for hit-checking:
var lateral := 0.0         # actual sideways position; slides toward the lane's position
var safe_time_left := 0.0  # seconds of "can't be hit" remaining
var turbo_time_left := 0.0 # seconds of turbo remaining
var shield_time_left := 0.0 # seconds of shield remaining
var spin_time_left := 0.0   # seconds of spinning out remaining
var _bubble: MeshInstance3D   # the blue bubble, made the first time a shield is picked up

var _smoke: CPUParticles3D    # tyre smoke (player's car only)
var _flame: CPUParticles3D    # turbo flames (player's car only)
var _plane: Node3D           # the airplane the car turns into over the water
var _flying := false
var _morph_puff := 0.0
var _morph_enabled := false
var _accelerate := true
var _brake := false

@onready var _model: Node3D = $Model


func _ready() -> void:
	reset()


## Give this car tyre smoke and turbo flames (only the player's car needs them).
func enable_effects() -> void:
	_morph_enabled = Tracks.current().has_jump()
	_smoke = _make_puffs(Color(0.9, 0.9, 0.9, 0.7), 0.4, 0.8, Vector3(0, 0.4, 1.6), 1.2)
	_flame = _make_puffs(Color(1.0, 0.55, 0.1, 0.95), 0.28, 0.22, Vector3(0, 0.7, 2.0), 9.0)
	_flame.color_ramp = _fade(Color(1.0, 0.95, 0.4), Color(1.0, 0.2, 0.0, 0.0))
	_flame.amount = 24
	_flame.initial_velocity_min = 8.0
	_flame.initial_velocity_max = 12.0
	_smoke.color_ramp = _fade(Color(0.95, 0.95, 0.95, 0.8), Color(0.8, 0.8, 0.8, 0.0))


func _make_puffs(color: Color, size: float, life: float, at: Vector3, push: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 18
	p.lifetime = life
	p.local_coords = false          # the puffs stay in the world as the car drives on
	p.direction = Vector3(0, 0.2, 1)
	p.spread = 25.0
	p.initial_velocity_min = push * 0.5
	p.initial_velocity_max = push
	p.gravity = Vector3(0, 0.6, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	p.mesh = m
	p.position = at
	add_child(p)
	return p


func _fade(from: Color, to: Color) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([from, to])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	return g


## Put the car anywhere on the road (used for traffic).
func place(at_distance: float, at_lane: int, at_speed: float) -> void:
	distance = at_distance
	lane = at_lane
	lateral = Settings.lane_to_lateral(lane)
	speed = at_speed
	safe_time_left = 0.0
	_update_placement()


## Use a model built in code instead (the beach obstacles).
func set_node_model(node: Node3D) -> void:
	for child in _model.get_children():
		child.queue_free()
	_model.add_child(node)


## Swap the 3D model (traffic uses different vehicles).
func set_model(scene: PackedScene) -> void:
	for child in _model.get_children():
		child.queue_free()
	var body: Node3D = scene.instantiate()
	body.rotation.y = PI   # the kit's models face the other way, so turn them to face down the road
	_model.add_child(body)


## Over the water the car turns into an airplane: it banks into lane changes
## and the propeller spins. On landing it turns back into a car.
func _update_morph(delta: float, target: float) -> void:
	if not _morph_enabled or track == null:
		return
	var up := Tracks.current().in_flight(fposmod(distance, track.total_length))
	if up != _flying:
		_set_flying(up)
		morphed.emit(up)
	_morph_puff = maxf(_morph_puff - delta, 0.0)
	if _flying and _plane != null:
		var bank := clampf((target - lateral) * -0.3, -0.5, 0.5)
		_plane.rotation.z = lerpf(_plane.rotation.z, bank, minf(delta * 8.0, 1.0))
		var prop: Node3D = _plane.find_child("Prop", true, false)
		if prop != null:
			prop.rotation.z += delta * 50.0


func _set_flying(on: bool) -> void:
	_flying = on
	_morph_puff = 0.45
	if on and _plane == null:
		_plane = BayProps.airplane(Color(0.95, 0.35, 0.25))
		_plane.scale = Vector3.ONE * 1.1
		_model.add_child(_plane)
	for child in _model.get_children():
		child.visible = (child == _plane) == on


## Put the car back at the start line, stopped, in the middle lane.
func reset() -> void:
	if _flying:
		_set_flying(false)
	_morph_puff = 0.0
	distance = 0.0
	lane = Settings.LANES / 2
	speed = 0.0
	lateral = Settings.lane_to_lateral(lane)
	safe_time_left = 0.0
	turbo_time_left = 0.0
	shield_time_left = 0.0
	spin_time_left = 0.0
	locked = false
	_accelerate = true
	_brake = false
	_update_placement()


# --- Commands: the only way to tell the car what to do -----------------------

## direction: -1 = one lane left, +1 = one lane right.
func steer(direction: int) -> void:
	if locked:
		return
	lane = clampi(lane + direction, 0, Settings.LANES - 1)


func set_accelerate(on: bool) -> void:
	_accelerate = on


func set_brake(on: bool) -> void:
	_brake = on


## Called by race.gd when this car touches an obstacle.
func hit() -> void:
	speed = Settings.HIT_SPEED
	safe_time_left = Settings.SAFE_TIME
	turbo_time_left = 0.0


## Called by race.gd when a fireball is picked up.
func start_turbo(seconds: float) -> void:
	turbo_time_left = seconds


## Called by race.gd when a mystery box says so: the car spins around for a moment.
func spin_out() -> void:
	spin_time_left = Settings.SPIN_OUT_TIME


## Called by race.gd when a shield is picked up.
func start_shield(seconds: float) -> void:
	shield_time_left = seconds
	if _bubble == null:
		_bubble = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 2.4
		s.height = 4.8
		_bubble.mesh = s
		_bubble.material_override = Pickup.bubble_material()
		_bubble.position = Vector3(0, 0.8, 0)
		add_child(_bubble)


# --- Movement ----------------------------------------------------------------

func _process(delta: float) -> void:
	_update_speed(delta)
	distance += speed * delta

	# Slide sideways toward the target lane at a fixed rate.
	var target := Settings.lane_to_lateral(lane)
	var slide_rate := Settings.LANE_WIDTH / Settings.LANE_CHANGE_TIME
	lateral = move_toward(lateral, target, slide_rate * delta)

	safe_time_left = maxf(safe_time_left - delta, 0.0)
	turbo_time_left = maxf(turbo_time_left - delta, 0.0)
	shield_time_left = maxf(shield_time_left - delta, 0.0)
	spin_time_left = maxf(spin_time_left - delta, 0.0)
	if _bubble != null:
		# Blink in the last second as a warning.
		_bubble.visible = shield_time_left > 1.0 or (shield_time_left > 0.0 and int(shield_time_left * 8.0) % 2 == 0)
	_update_placement()

	# Little visual touches: turn the nose toward where we're sliding, and
	# blink while safe after a hit.
	_model.rotation.y = -clampf((target - lateral) * 0.12, -0.3, 0.3)
	_update_morph(delta, target)
	if spin_time_left > 0.0:   # three full turns over the spin-out
		_model.rotation.y += (1.0 - spin_time_left / Settings.SPIN_OUT_TIME) * TAU * 3.0
	_model.visible = safe_time_left <= 0.0 or int(safe_time_left * 12.0) % 2 == 0
	if _smoke != null:
		# Smoke when sliding between lanes, braking hard, or straight after a hit.
		_smoke.emitting = (absf(target - lateral) > 0.15 and speed > 8.0 and not _flying) \
				or (_brake and speed > 8.0) or (safe_time_left > Settings.SAFE_TIME - 0.5) or _morph_puff > 0.0
		_flame.emitting = turbo_time_left > 0.0 and not locked


func _update_speed(delta: float) -> void:
	var limit := top_speed * (Settings.TURBO_MULTIPLIER if turbo_time_left > 0.0 else 1.0)
	if locked or _brake:
		speed -= Settings.BRAKE_DECEL * delta
	elif _accelerate and speed < limit:
		speed = minf(speed + (limit / Settings.REBUILD_TIME) * delta, limit)
	else:
		# Not accelerating, or already above our limit: ease down.
		speed = maxf(speed - Settings.COAST_DECEL * delta, limit if _accelerate else 0.0)
	speed = maxf(speed, 0.0)


func _update_placement() -> void:
	if track != null:
		global_transform = track.place_transform(distance, lateral)
