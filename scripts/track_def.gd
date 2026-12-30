class_name TrackDef
extends RefCounted
## Everything that makes one track different from another: its name, its
## leaderboard id, the shape of the road, what you dodge and how it looks.
## The list of tracks is in tracks.gd.

enum Shape { LOOP, FIGURE_EIGHT, BAYSHORE }
enum Look { HOLMES, CAFE, BAYSHORE }

var id := ""                  # the leaderboard id. Never change it once scores exist
var title := ""
var blurb := ""              # one short line under the name on the track-select screen
var shape := Shape.LOOP
var look := Look.HOLMES
var lap_length := 1700.0
var seed := 20000             # same number = same obstacles and scenery every run
var gap_scale := 1.0          # more than 1 = obstacle rows further apart (easier)
var road_color := Color(0.25, 0.25, 0.28)
# A big jump: a ramp, a flight over the water with no road, and a landing ramp.
# jump_start < 0 means this track has no jump. All distances are along one lap.
var jump_start := -1.0
var jump_ramp := 90.0          # length of each ramp
var jump_air := 400.0          # length of the flight between the ramps
var jump_ramp_height := 9.0    # how high the ramps reach (the flight then arcs higher)
var air_gap := 0.0             # least distance between rows of flying obstacles (0 = no limit)
# Speed of each kind of obstacle on this track (units per second).
# Kinds missing here use Settings.TRAFFIC_SPEED.
var obstacle_speed := {}


## One point of the road's shape, before it is scaled up. angle goes 0 .. TAU once around.
func unit_shape(angle: float) -> Vector3:
	if shape == Shape.FIGURE_EIGHT:
		return Vector3(cos(angle), 0.0, sin(2.0 * angle) * 0.6)   # a figure 8 lying on its side
	if shape == Shape.BAYSHORE:
		# A long rounded rectangle: two straights joined by wide corners.
		var c := cos(angle)
		var s := sin(angle)
		return Vector3(signf(c) * pow(absf(c), 0.5), 0.0, signf(s) * pow(absf(s), 0.5) * 0.3)
	var w := 0.15 * Settings.LOOP_WOBBLE
	var x := cos(angle) + w * cos(3.0 * angle)
	var z := (sin(angle) + 0.8 * w * sin(2.0 * angle)) / Settings.LOOP_RATIO
	return Vector3(x, 0.0, z)


func has_jump() -> bool:
	return jump_start >= 0.0


func jump_end() -> float:
	return jump_start + 2.0 * jump_ramp + jump_air


## The part of the lap with no road at all (you are in the air).
func in_flight(lap_distance: float, margin := 0.0) -> bool:
	return has_jump() and lap_distance > jump_start + jump_ramp - margin and lap_distance < jump_start + jump_ramp + jump_air + margin


## Ground obstacles stay out of here: the run-up, both ramps and the flight.
func in_jump_zone(lap_distance: float) -> bool:
	return has_jump() and lap_distance > jump_start - 70.0 and lap_distance < jump_end() + 40.0


## How high the road (and anything on it) is, at this distance into the lap.
## The ramps curve up, and the flight is a smooth arc that carries on from the ramp's slope.
func height_at(lap_distance: float) -> float:
	if not has_jump():
		return 0.0
	var x := lap_distance - jump_start
	var total := 2.0 * jump_ramp + jump_air
	if x <= 0.0 or x >= total:
		return 0.0
	if x < jump_ramp:
		return jump_ramp_height * pow(x / jump_ramp, 2.0)
	if x > jump_ramp + jump_air:
		return jump_ramp_height * pow((total - x) / jump_ramp, 2.0)
	var half := jump_air / 2.0
	var peak := jump_ramp_height + jump_ramp_height * half / jump_ramp   # slope matches the ramp's
	return peak - (peak - jump_ramp_height) * pow((x - jump_ramp - half) / half, 2.0)


func speed_for(kind: int) -> float:
	return obstacle_speed.get(kind, Settings.TRAFFIC_SPEED)
