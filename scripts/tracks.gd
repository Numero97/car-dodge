class_name Tracks
extends RefCounted
## The list of tracks, and which one is selected right now.
## To add a track: make another TrackDef in _make_all() below, then give it a
## look in scenery.gd.

static var pending := ""   # what to do right after the scene reloads for a track change: "single" or "create"
static var rejoin := {}   # set when a room made us switch tracks: the code and name to join again
static var _all: Array[TrackDef] = []
static var _current: TrackDef


static func all() -> Array[TrackDef]:
	if _all.is_empty():
		_make_all()
	return _all


static func current() -> TrackDef:
	if _current == null:
		_current = all()[0]
	return _current


static func set_current(def: TrackDef) -> void:
	_current = def


static func by_id(id: String) -> TrackDef:
	for def in all():
		if def.id == id:
			return def
	return null


static func _make_all() -> void:
	var holmes := TrackDef.new()
	holmes.id = "loop-1"
	holmes.title = "Holmes Beach Raceway"
	holmes.blurb = "A classic loop. Dodge the traffic."
	holmes.shape = TrackDef.Shape.LOOP
	holmes.look = TrackDef.Look.HOLMES
	holmes.lap_length = Settings.LAP_LENGTH
	holmes.seed = Settings.OBSTACLE_SEED
	_all.append(holmes)

	# Beach Cafe Super Loop: a figure 8 where you dodge beach-goers, not cars.
	var cafe := TrackDef.new()
	cafe.id = "beach-cafe-8"
	cafe.title = "Beach Cafe Super Loop"
	cafe.blurb = "Figure 8! Dodge golf carts, crabs, birds and beach-goers."
	cafe.shape = TrackDef.Shape.FIGURE_EIGHT
	cafe.look = TrackDef.Look.CAFE
	cafe.lap_length = 1700.0
	cafe.seed = 31337
	cafe.gap_scale = 1.15
	cafe.road_color = Color(0.42, 0.33, 0.24)   # boardwalk planks
	cafe.obstacle_speed = {
		TrafficDriver.Kind.NORMAL: 8.0,    # golf carts, people, crabs, birds all move
		TrafficDriver.Kind.TRUCK: 0.0,     # sandcastles stay put
		TrafficDriver.Kind.WEAVER: 8.0,    # these dart across the lanes
		TrafficDriver.Kind.BRAKER: 28.0,   # golf carts that slam on the brakes
	}
	_all.append(cafe)

	# Bay Shore Bash: a long waterfront boulevard with a huge jump over the bay.
	var bay := TrackDef.new()
	bay.id = "bay-shore-bash"
	bay.title = "Bay Shore Bash"
	bay.blurb = "Race the waterfront, then launch over the bay!"
	bay.shape = TrackDef.Shape.BAYSHORE
	bay.look = TrackDef.Look.BAYSHORE
	bay.lap_length = 3000.0
	bay.seed = 70707
	bay.gap_scale = 1.1
	bay.road_color = Color(0.22, 0.22, 0.26)
	bay.jump_start = 900.0   # the ramp is at the end of the first straight; the flight then sweeps round the whole far corner
	bay.jump_ramp = 100.0
	bay.jump_air = 700.0
	bay.jump_ramp_height = 6.0
	bay.air_gap = 75.0   # flying obstacles: one at a time, at least this far apart
	bay.obstacle_speed = {
		TrafficDriver.Kind.NORMAL: 6.0,    # joggers, pirates and dogs
		TrafficDriver.Kind.TRUCK: 0.0,     # treasure chests stay put
		TrafficDriver.Kind.WEAVER: 9.0,    # scooters and dogs dart about
		TrafficDriver.Kind.BRAKER: 14.0,   # parade floats that stop short
	}
	_all.append(bay)
