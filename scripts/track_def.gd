class_name TrackDef
extends RefCounted
## Everything that makes one track different from another: its name, its
## leaderboard id, the shape of the road, what you dodge and how it looks.
## The list of tracks is in tracks.gd.

enum Shape { LOOP, FIGURE_EIGHT }
enum Look { HOLMES, CAFE }

var id := ""                  # the leaderboard id. Never change it once scores exist
var title := ""
var shape := Shape.LOOP
var look := Look.HOLMES
var lap_length := 1700.0
var seed := 20000             # same number = same obstacles and scenery every run
var gap_scale := 1.0          # more than 1 = obstacle rows further apart (easier)
var road_color := Color(0.25, 0.25, 0.28)
# Speed of each kind of obstacle on this track (units per second).
# Kinds missing here use Settings.TRAFFIC_SPEED.
var obstacle_speed := {}


func speed_for(kind: int) -> float:
	return obstacle_speed.get(kind, Settings.TRAFFIC_SPEED)
