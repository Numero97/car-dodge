class_name F1Car
extends RefCounted
## A little Formula-1 style racing car built from simple shapes (no model file needed).
## It faces down -z like the other models: nose at the front, big wing at the back.

const BLACK := Color(0.08, 0.08, 0.1)
const CARBON := Color(0.16, 0.16, 0.19)

## Colours handed out to players (index = their slot in the room).
const TEAM_COLORS := [
	Color(0.9, 0.12, 0.1),    # red
	Color(0.15, 0.4, 0.95),   # blue
	Color(1.0, 0.8, 0.1),     # yellow
	Color(0.15, 0.7, 0.3),    # green
]


static func make(color: Color) -> Node3D:
	var n := Node3D.new()
	var accent := Color.WHITE
	var tyre := Color(0.07, 0.07, 0.08)
	# Main body: low floor, side pods, engine cover and a long pointed nose.
	BeachProps._box(n, Vector3(0.9, 0.12, 3.6), CARBON, Vector3(0, 0.2, 0.1))                      # floor
	BeachProps._box(n, Vector3(1.0, 0.32, 1.5), color, Vector3(0, 0.42, 0.55))                      # side pods
	BeachProps._box(n, Vector3(0.5, 0.4, 1.9), color, Vector3(0, 0.55, 0.45))                       # engine cover
	BeachProps._box(n, Vector3(0.42, 0.26, 1.5), color, Vector3(0, 0.38, -1.15))                    # body ahead of the driver
	BeachProps._box(n, Vector3(0.28, 0.18, 1.2), color, Vector3(0, 0.3, -2.0))                      # nose
	BeachProps._cyl(n, 0.03, 0.13, 0.6, color, Vector3(0, 0.3, -2.75), 8, Vector3(-PI / 2.0, 0, 0))  # nose tip
	BeachProps._box(n, Vector3(0.12, 0.05, 3.0), accent, Vector3(0, 0.77, 0.3))                      # racing stripe
	# Cockpit, helmet, halo and the air intake above the driver.
	BeachProps._box(n, Vector3(0.4, 0.16, 0.7), BLACK, Vector3(0, 0.55, -0.55))
	BeachProps._ball(n, 0.17, Color(0.95, 0.85, 0.1), Vector3(0, 0.76, -0.45))
	BeachProps._box(n, Vector3(0.36, 0.05, 0.05), CARBON, Vector3(0, 0.98, -0.75))
	BeachProps._box(n, Vector3(0.05, 0.25, 0.05), CARBON, Vector3(0, 0.86, -0.77))
	BeachProps._box(n, Vector3(0.34, 0.34, 0.5), color, Vector3(0, 0.95, 0.15))
	BeachProps._box(n, Vector3(0.3, 0.2, 0.3), BLACK, Vector3(0, 1.0, -0.15))
	# Front wing and its end plates.
	BeachProps._box(n, Vector3(1.9, 0.06, 0.55), CARBON, Vector3(0, 0.12, -2.45))
	BeachProps._box(n, Vector3(1.9, 0.04, 0.2), accent, Vector3(0, 0.17, -2.2))
	for s in [-1.0, 1.0]:
		BeachProps._box(n, Vector3(0.05, 0.22, 0.6), color, Vector3(s * 0.95, 0.2, -2.45))
		# Rear wing: two planes between two end plates, held up by a post.
		BeachProps._box(n, Vector3(0.05, 0.55, 0.6), color, Vector3(s * 0.72, 1.0, 1.95))
	BeachProps._box(n, Vector3(1.44, 0.07, 0.4), color, Vector3(0, 1.18, 1.95))
	BeachProps._box(n, Vector3(1.44, 0.06, 0.3), accent, Vector3(0, 0.95, 2.0))
	BeachProps._box(n, Vector3(0.1, 0.5, 0.15), CARBON, Vector3(0, 0.7, 1.85))
	# Wheels (front smaller than rear) with a grey hub on the outside.
	for s in [-1.0, 1.0]:
		_wheel(n, 0.34, 0.34, tyre, Vector3(s * 0.95, 0.34, -1.35))
		_wheel(n, 0.4, 0.5, tyre, Vector3(s * 0.95, 0.4, 1.25))
		BeachProps._box(n, Vector3(0.6, 0.05, 0.05), CARBON, Vector3(s * 0.6, 0.3, -1.35))
	return n


static func _wheel(n: Node3D, radius: float, width: float, color: Color, pos: Vector3) -> void:
	BeachProps._cyl(n, radius, radius, width, color, pos, 12, Vector3(0, 0, PI / 2.0))
	var side := signf(pos.x)
	BeachProps._cyl(n, radius * 0.5, radius * 0.5, 0.04, Color(0.7, 0.7, 0.72), pos + Vector3(side * (width / 2.0 + 0.01), 0, 0), 8, Vector3(0, 0, PI / 2.0))
