class_name Obstacle
extends Node3D
## One obstacle: it sits at a fixed distance and lane on the road.
## When a car hits it, it "breaks away": it flies off, spins, then disappears.

var distance := 0.0     # distance along the road
var lane := 0           # lane number
var lateral := 0.0      # sideways position, used for hit-checking
var broken := false     # true once it has been hit

var _velocity := Vector3.ZERO
var _fly_time := 0.0

@onready var _model: Node3D = $Model


## Put this obstacle on the road. Call after adding it to the scene.
func setup(track: Track, at_distance: float, at_lane: int) -> void:
	distance = at_distance
	lane = at_lane
	lateral = Settings.lane_to_lateral(lane)
	global_transform = track.place_transform(distance, lateral)
	_model.scale = Vector3.ONE * Settings.OBSTACLE_SCALE
	repair()


func repair() -> void:
	broken = false
	_fly_time = 0.0
	_model.position = Vector3.ZERO
	_model.rotation = Vector3.ZERO


func break_away() -> void:
	broken = true
	# Up and off to the side the car is NOT heading, plus a spin.
	_velocity = Vector3(randf_range(-6.0, 6.0), 9.0, -12.0)


func _process(delta: float) -> void:
	if not broken:
		return
	_fly_time += delta
	_velocity.y -= 25.0 * delta
	_model.position += _velocity * delta
	_model.rotation += Vector3(8.0, 5.0, 3.0) * delta
	if _fly_time > 1.2:
		visible = false
