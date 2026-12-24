class_name ChaseCamera
extends Camera3D
## Sits behind and above the car, looking far down the road.
## The faster the car goes, the further back it sits and the wider it sees.

var target: Car   # the car to follow (set by race.gd)


func _process(_delta: float) -> void:
	if target == null or target.track == null:
		return
	var speed_fraction := clampf(target.speed / Settings.TOP_SPEED, 0.0, 1.4)

	# Follow the car's distance, but only part of the way sideways.
	var spot := target.track.place_transform(
		target.distance, target.lateral * Settings.CAMERA_LATERAL_FOLLOW)
	var back := Settings.CAMERA_BACK + Settings.CAMERA_BACK_EXTRA * speed_fraction

	# In the road's own frame, +Z is behind the car and -Z is ahead.
	global_position = spot * Vector3(0.0, Settings.CAMERA_HEIGHT, back)
	# Look at the road ahead, following the bend (not just straight ahead).
	var look_spot := target.track.place_transform(
		target.distance + Settings.CAMERA_LOOK_AHEAD,
		target.lateral * Settings.CAMERA_LATERAL_FOLLOW)
	look_at(look_spot.origin + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	fov = Settings.CAMERA_FOV + Settings.CAMERA_FOV_EXTRA * speed_fraction
