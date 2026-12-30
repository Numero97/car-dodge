class_name BayProps
extends RefCounted
## Things for the Bay Shore Bash track, built from simple shapes in code:
## waterfront obstacles (joggers, pirates, cyclists, scooters, dogs, parade floats,
## treasure chests), flying obstacles for the jump (clouds, gulls, broken masts,
## cannonballs) and the pirate ship sailing under the jump.
## Every model faces -Z (down the road). The node carries metadata:
##   "speed", "voice", "popup_scale"  (same as BeachProps)

const WOOD := Color(0.42, 0.27, 0.14)
const GOLD := Color(1.0, 0.8, 0.1)
const CREAM := Color(0.96, 0.92, 0.78)
const BLACK := Color(0.08, 0.08, 0.1)


static func make(kind: int, rng: RandomNumberGenerator, in_air: bool) -> Node3D:
	var n: Node3D
	var speed := 0.0
	var voice := ""
	var popup := 1.0
	if in_air:
		n = air(rng)
		popup = 1.5
		if n.has_meta("voice"):
			voice = n.get_meta("voice")
	else:
		match kind:
			TrafficDriver.Kind.TRUCK:
				n = treasure_chest()
				popup = 2.0   # it stands still, so show it sooner
			TrafficDriver.Kind.BRAKER:
				n = parade_float()
				speed = 14.0
				voice = "cart"
			TrafficDriver.Kind.WEAVER:
				if rng.randf() < 0.5:
					n = scooter(_bright(rng))
					speed = 12.0
				else:
					n = dog()
					speed = 11.0
			_:
				var roll := rng.randf()
				if roll < 0.4:
					n = jogger(_bright(rng))
					speed = 7.0
				elif roll < 0.7:
					n = pirate()
					speed = 4.0
				else:
					n = cyclist(_bright(rng))
					speed = 13.0
					voice = "cart"
	n.set_meta("prop_node", n.find_child("Prop", true, false))   # a spinning propeller, if it has one
	n.set_meta("speed", speed)
	n.set_meta("voice", voice)
	n.set_meta("popup_scale", popup)
	n.set_meta("air", in_air)
	return n


static func _bright(rng: RandomNumberGenerator) -> Color:
	return BeachProps.BRIGHTS[rng.randi() % BeachProps.BRIGHTS.size()]


# --- On the road ----------------------------------------------------------------

static func jogger(shirt: Color) -> Node3D:
	var n := BeachProps.person(shirt, BeachProps.SKINS[1], false)
	BeachProps._cyl(n, 0.27, 0.27, 0.1, Color.WHITE, Vector3(0, 1.9, 0), 10)   # sweatband
	n.scale = Vector3.ONE * 1.25
	return n


static func pirate() -> Node3D:
	var n := BeachProps.person(Color(0.55, 0.1, 0.12), BeachProps.SKINS[0], false)
	BeachProps._cyl(n, 0.55, 0.6, 0.07, BLACK, Vector3(0, 1.98, 0), 10)        # hat brim
	BeachProps._cyl(n, 0.3, 0.4, 0.35, BLACK, Vector3(0, 2.2, 0), 8)            # hat crown
	BeachProps._ball(n, 0.07, Color.WHITE, Vector3(0, 2.25, -0.38))             # skull dot
	BeachProps._box(n, Vector3(0.12, 0.1, 0.05), BLACK, Vector3(-0.1, 1.8, -0.24))   # eyepatch
	BeachProps._box(n, Vector3(0.7, 0.14, 0.4), Color(0.9, 0.75, 0.1), Vector3(0, 1.0, 0))   # sash
	n.scale = Vector3.ONE * 1.25
	return n


static func cyclist(shirt: Color) -> Node3D:
	var n := Node3D.new()
	for z in [-0.75, 0.75]:
		BeachProps._cyl(n, 0.42, 0.42, 0.12, BLACK, Vector3(0, 0.42, z), 12, Vector3(0, 0, PI / 2.0))
	BeachProps._box(n, Vector3(0.1, 0.1, 1.5), Color(0.9, 0.2, 0.2), Vector3(0, 0.75, 0))
	BeachProps._box(n, Vector3(0.1, 0.7, 0.1), Color(0.9, 0.2, 0.2), Vector3(0, 0.7, 0.35))
	var rider := BeachProps.person(shirt, BeachProps.SKINS[2], false)
	rider.position = Vector3(0, 0.55, 0.3)
	n.add_child(rider)
	BeachProps._cyl(n, 0.3, 0.3, 0.12, Color(0.95, 0.95, 0.2), Vector3(0, 2.4, 0.3), 8)   # helmet
	n.scale = Vector3.ONE * 1.15
	return n


static func scooter(shirt: Color) -> Node3D:
	var n := Node3D.new()
	BeachProps._box(n, Vector3(0.5, 0.12, 1.5), Color(0.1, 0.8, 0.5), Vector3(0, 0.3, 0))
	for z in [-0.65, 0.65]:
		BeachProps._cyl(n, 0.2, 0.2, 0.12, BLACK, Vector3(0, 0.2, z), 10, Vector3(0, 0, PI / 2.0))
	BeachProps._box(n, Vector3(0.08, 1.3, 0.08), Color(0.7, 0.7, 0.7), Vector3(0, 0.95, -0.65))
	BeachProps._box(n, Vector3(0.7, 0.08, 0.08), Color(0.7, 0.7, 0.7), Vector3(0, 1.6, -0.65))
	var rider := BeachProps.person(shirt, BeachProps.SKINS[0], false)
	rider.position = Vector3(0, 0.35, 0.3)
	n.add_child(rider)
	n.scale = Vector3.ONE * 1.2
	return n


static func dog() -> Node3D:
	var n := Node3D.new()
	var fur := Color(0.65, 0.42, 0.2)
	BeachProps._box(n, Vector3(0.6, 0.55, 1.3), fur, Vector3(0, 0.75, 0))
	BeachProps._ball(n, 0.32, fur, Vector3(0, 1.15, -0.8))
	BeachProps._box(n, Vector3(0.2, 0.18, 0.3), BLACK, Vector3(0, 1.1, -1.1))
	for s in [-1.0, 1.0]:
		BeachProps._box(n, Vector3(0.1, 0.3, 0.2), fur.darkened(0.25), Vector3(s * 0.25, 1.4, -0.75))
		for z in [-0.45, 0.45]:
			BeachProps._box(n, Vector3(0.14, 0.5, 0.14), fur, Vector3(s * 0.2, 0.25, z))
	BeachProps._box(n, Vector3(0.1, 0.1, 0.6), fur, Vector3(0, 1.05, 0.9), Vector3(-0.6, 0, 0))   # tail
	n.scale = Vector3.ONE * 1.5
	return n


static func treasure_chest() -> Node3D:
	var n := Node3D.new()
	var brown := Color(0.5, 0.3, 0.12)
	BeachProps._box(n, Vector3(2.6, 1.2, 1.7), brown, Vector3(0, 0.6, 0))
	BeachProps._box(n, Vector3(2.5, 0.7, 1.6), brown.lightened(0.1), Vector3(0, 1.5, 0))
	for x in [-0.9, 0.9]:
		BeachProps._box(n, Vector3(0.22, 2.0, 1.78), GOLD, Vector3(x, 0.95, 0))
	BeachProps._ball(n, 0.25, GOLD, Vector3(0, 1.2, -0.9))
	BeachProps._cyl(n, 0.9, 1.0, 0.35, GOLD, Vector3(0, 1.95, 0), 8)   # coins spilling out
	BeachProps._cyl(n, 0.05, 0.05, 3.6, Color(0.9, 0.9, 0.9), Vector3(0.9, 3.6, 0.5), 5)
	BeachProps._box(n, Vector3(1.4, 0.9, 0.06), BLACK, Vector3(1.6, 5.0, 0.5))   # pirate flag
	BeachProps._ball(n, 0.2, Color.WHITE, Vector3(1.6, 5.05, 0.45))
	return n


static func parade_float() -> Node3D:
	var n := Node3D.new()
	BeachProps._box(n, Vector3(2.8, 0.5, 6.0), Color(0.15, 0.55, 0.85), Vector3(0, 0.7, 0))
	for x in [-1.3, 1.3]:
		for z in [-2.2, 2.2]:
			BeachProps._cyl(n, 0.45, 0.45, 0.3, BLACK, Vector3(x, 0.45, z), 10, Vector3(0, 0, PI / 2.0))
	BeachProps._box(n, Vector3(2.2, 1.0, 4.4), WOOD, Vector3(0, 1.45, 0))        # a little pirate ship
	BeachProps._box(n, Vector3(2.2, 0.9, 1.2), WOOD.lightened(0.1), Vector3(0, 2.3, 1.6))
	BeachProps._cyl(n, 0.1, 0.12, 4.2, WOOD.darkened(0.3), Vector3(0, 3.7, -0.2), 6)
	BeachProps._box(n, Vector3(2.4, 2.4, 0.1), CREAM, Vector3(0, 4.0, -0.2))
	BeachProps._box(n, Vector3(1.0, 0.7, 0.06), BLACK, Vector3(0.6, 5.7, -0.2))
	BeachProps._box(n, Vector3(2.6, 0.2, 0.2), Color(1.0, 0.8, 0.1), Vector3(0, 0.95, -3.05))   # headlight bar
	n.scale = Vector3.ONE * 1.1
	return n


# --- In the air (the jump) ----------------------------------------------------------

static func air(rng: RandomNumberGenerator) -> Node3D:
	var roll := rng.randf()
	var n: Node3D
	if roll < 0.27:
		n = cloud()
	elif roll < 0.52:
		n = BeachProps.seagull()
		n.scale = Vector3.ONE * 1.05   # each one fits inside a single lane
		n.set_meta("voice", "gull")
	elif roll < 0.77:
		n = airplane(Color(1.0, 0.8, 0.15) if rng.randf() < 0.5 else Color(0.2, 0.6, 0.95), true, 1.9)
	elif roll < 0.87:
		n = hot_air_balloon()
	elif roll < 0.94:
		n = parachutist(rng)
	elif roll < 0.98:
		n = blimp()
	else:
		n = cannonball()
	n.position.y = 0.0
	return n


static func cloud() -> Node3D:
	var n := Node3D.new()
	var white := Color(0.98, 0.98, 1.0)
	var grey := Color(0.62, 0.66, 0.75)
	BeachProps._ball(n, 1.5, white, Vector3(0, 1.4, 0), Vector3(1.2, 0.8, 1.0))
	BeachProps._ball(n, 1.2, white, Vector3(-1.2, 1.1, 0.3), Vector3(1.1, 0.8, 1.0))
	BeachProps._ball(n, 1.2, white, Vector3(1.2, 1.1, -0.2), Vector3(1.1, 0.8, 1.0))
	BeachProps._ball(n, 1.0, white, Vector3(0.2, 2.1, 0.0))
	BeachProps._ball(n, 1.4, grey, Vector3(0, 0.6, 0), Vector3(1.5, 0.5, 1.1))   # darker underside
	n.scale = Vector3.ONE * 0.4   # well inside one lane, so it's clear which lane it blocks
	return n


static func cannonball() -> Node3D:
	var n := Node3D.new()
	BeachProps._ball(n, 1.2, BLACK, Vector3(0, 1.4, 0))
	BeachProps._ball(n, 0.28, Color(1.0, 0.5, 0.1), Vector3(0, 2.7, 0))   # the spark
	for i in 3:   # smoke trail behind it
		BeachProps._ball(n, 0.9 - i * 0.2, Color(0.7, 0.7, 0.72), Vector3(0, 1.4, 1.6 + i * 1.1))
	n.scale = Vector3.ONE * 0.85
	return n


## Someone floating down under a striped parachute.
static func parachutist(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var col: Color = BeachProps.BRIGHTS[rng.randi() % BeachProps.BRIGHTS.size()]
	BeachProps._ball(n, 1.0, col, Vector3(0, 3.6, 0), Vector3(1.0, 0.55, 1.0))
	BeachProps._ball(n, 0.55, Color.WHITE, Vector3(0, 3.7, 0), Vector3(1.05, 0.5, 0.6))
	for x in [-0.7, 0.7]:
		BeachProps._cyl(n, 0.015, 0.015, 2.0, Color(0.2, 0.2, 0.2), Vector3(x * 0.5, 2.4, 0), 4, Vector3(0, 0, -x * 0.5))
	BeachProps._box(n, Vector3(0.4, 0.6, 0.25), col.darkened(0.2), Vector3(0, 1.3, 0))
	BeachProps._ball(n, 0.2, BeachProps.SKINS[rng.randi() % BeachProps.SKINS.size()], Vector3(0, 1.8, 0))
	BeachProps._box(n, Vector3(0.12, 0.6, 0.15), Color(0.15, 0.15, 0.3), Vector3(-0.12, 0.7, 0))
	BeachProps._box(n, Vector3(0.12, 0.6, 0.15), Color(0.15, 0.15, 0.3), Vector3(0.12, 0.7, 0))
	return n


## A small round blimp (kept narrow enough for one lane).
static func blimp() -> Node3D:
	var n := Node3D.new()
	BeachProps._ball(n, 1.0, Color(0.85, 0.85, 0.9), Vector3(0, 1.6, 0), Vector3(0.95, 0.9, 2.2))
	BeachProps._box(n, Vector3(0.1, 1.0, 0.8), Color(0.9, 0.2, 0.2), Vector3(0, 1.8, 1.9))
	BeachProps._box(n, Vector3(1.6, 0.08, 0.7), Color(0.9, 0.2, 0.2), Vector3(0, 1.6, 1.9))
	BeachProps._box(n, Vector3(0.4, 0.3, 0.9), Color(0.25, 0.25, 0.3), Vector3(0, 0.5, -0.2))
	BeachProps._box(n, Vector3(1.6, 0.25, 1.2), Color(0.9, 0.2, 0.2), Vector3(0, 1.6, -0.2))
	n.scale = Vector3.ONE * 0.95
	return n


## A little propeller plane. The player's car turns into one while it flies.
## `towing` adds a banner trailing behind (for the planes that just hang in the sky).
static func airplane(body: Color, towing := false, span := 3.2) -> Node3D:
	var n := Node3D.new()
	BeachProps._cyl(n, 0.5, 0.5, 3.4, body, Vector3(0, 0.9, 0), 10, Vector3(PI / 2.0, 0, 0))        # body
	BeachProps._cyl(n, 0.08, 0.5, 0.9, body.darkened(0.15), Vector3(0, 0.9, -2.1), 10, Vector3(-PI / 2.0, 0, 0))   # nose
	BeachProps._ball(n, 0.42, Color(0.6, 0.85, 1.0), Vector3(0, 1.4, -0.3), Vector3(1.0, 0.8, 1.7))   # cockpit
	BeachProps._box(n, Vector3(span, 0.14, 1.4), Color.WHITE, Vector3(0, 0.95, 0.0))                  # wings
	for s in [-1.0, 1.0]:
		BeachProps._box(n, Vector3(0.5, 0.16, 1.42), body, Vector3(s * (span / 2.0 - 0.25), 0.95, 0.0))   # coloured wing tips
	BeachProps._box(n, Vector3(0.12, 1.2, 1.0), body, Vector3(0, 1.6, 1.55))                         # tail fin
	BeachProps._box(n, Vector3(minf(2.2, span * 0.6), 0.1, 0.7), Color.WHITE, Vector3(0, 1.0, 1.6))   # tail wings
	var prop := Node3D.new()
	prop.name = "Prop"
	prop.position = Vector3(0, 0.9, -2.6)
	n.add_child(prop)
	BeachProps._box(prop, Vector3(0.16, 2.2, 0.06), BLACK, Vector3.ZERO)
	BeachProps._box(prop, Vector3(2.2, 0.16, 0.06), BLACK, Vector3.ZERO)
	if towing:
		BeachProps._cyl(n, 0.02, 0.02, 3.0, Color(0.3, 0.3, 0.3), Vector3(0, 0.9, 3.3), 4, Vector3(PI / 2.0, 0, 0))
		for i in 4:   # a striped banner flapping behind
			BeachProps._box(n, Vector3(0.06, 1.0, 1.1), Color(0.9, 0.15, 0.15) if i % 2 == 0 else Color(0.98, 0.95, 0.85), Vector3(0, 0.9, 5.2 + i * 1.1))
	return n


static func hot_air_balloon() -> Node3D:
	var n := Node3D.new()
	var colors := [Color(0.95, 0.25, 0.25), Color(1.0, 0.85, 0.2), Color(0.2, 0.6, 0.95)]
	for i in 3:   # a striped balloon from three overlapping ovals
		BeachProps._ball(n, 2.0, colors[i], Vector3((i - 1) * 0.9, 5.4, 0), Vector3(0.55, 1.1, 1.0))
	BeachProps._box(n, Vector3(1.4, 1.0, 1.4), WOOD, Vector3(0, 1.0, 0))
	for x in [-0.6, 0.6]:
		BeachProps._cyl(n, 0.03, 0.03, 3.0, Color(0.3, 0.3, 0.3), Vector3(x, 2.8, 0), 4)
	n.scale = Vector3.ONE * 0.5
	return n


# --- The pirate ship under the jump -------------------------------------------------

static func pirate_ship() -> Node3D:
	var n := Node3D.new()
	var dark := Color(0.3, 0.18, 0.1)
	BeachProps._box(n, Vector3(9.0, 3.4, 28.0), dark, Vector3(0, 0.6, 0))                 # hull
	BeachProps._box(n, Vector3(9.6, 1.6, 27.0), WOOD, Vector3(0, 3.1, 0))                 # bulwark
	BeachProps._box(n, Vector3(5.6, 3.0, 7.0), dark, Vector3(0, 0.8, -16.5), Vector3(0, 0, 0))   # bow
	BeachProps._box(n, Vector3(3.0, 2.4, 6.0), dark, Vector3(0, 1.2, -20.5))
	BeachProps._box(n, Vector3(9.8, 3.4, 8.0), WOOD.lightened(0.08), Vector3(0, 5.2, 11.0))   # stern castle
	BeachProps._box(n, Vector3(8.6, 0.2, 26.0), Color(0.6, 0.45, 0.28), Vector3(0, 3.95, -1.0))   # deck
	BeachProps._cyl(n, 0.3, 0.35, 11.0, WOOD.darkened(0.3), Vector3(0, 6.0, -24.0), 6, Vector3(-1.2, 0, 0))   # bowsprit
	# Three masts with square sails.
	var masts := [[0.0, 16.0, 3], [-9.0, 13.0, 2], [9.5, 10.0, 1]]
	for m in masts:
		var z: float = m[0]
		var h: float = m[1]
		BeachProps._cyl(n, 0.3, 0.4, h, WOOD.darkened(0.3), Vector3(0, 4.0 + h / 2.0, z), 6)
		var tiers: int = m[2]
		for i in tiers:
			var y := 4.0 + h * (0.3 + 0.27 * i)
			var w := 10.0 - i * 2.2
			BeachProps._cyl(n, 0.14, 0.14, w + 1.0, WOOD.darkened(0.3), Vector3(0, y + 2.2, z), 6, Vector3(0, 0, PI / 2.0))
			BeachProps._box(n, Vector3(w, 4.0, 0.25), CREAM, Vector3(0, y, z))
			BeachProps._box(n, Vector3(w, 0.5, 0.3), Color(0.75, 0.12, 0.12), Vector3(0, y - 0.9, z))
	BeachProps._cyl(n, 1.1, 0.9, 0.9, WOOD, Vector3(0, 4.0 + 16.0 - 2.5, 0), 8)           # crow's nest
	BeachProps._box(n, Vector3(3.2, 2.0, 0.1), BLACK, Vector3(1.8, 4.0 + 16.0 + 1.0, 0))   # skull flag
	BeachProps._ball(n, 0.38, Color.WHITE, Vector3(1.8, 4.0 + 16.0 + 1.2, -0.08))
	for s in [-1.0, 1.0]:   # cannons
		for i in 5:
			BeachProps._cyl(n, 0.4, 0.5, 1.8, BLACK, Vector3(s * 5.0, 3.2, -9.0 + i * 4.5), 8, Vector3(0, 0, PI / 2.0))
	for s in [-1.0, 1.0]:   # stern lanterns
		BeachProps._box(n, Vector3(0.5, 0.8, 0.5), Color(1.0, 0.85, 0.3), Vector3(s * 4.2, 7.6, 15.2))
	for side in [-1.0, 1.0]:   # the ship's name on both sides of the hull
		var label := Label3D.new()
		label.text = "JOSE GASPARILLA"
		label.font_size = 90
		label.pixel_size = 0.03
		label.outline_size = 14
		label.modulate = GOLD
		label.outline_modulate = BLACK
		label.position = Vector3(side * 5.0, 3.3, 3.0)
		label.rotation.y = side * PI / 2.0
		n.add_child(label)
	return n


static func sailboat() -> Node3D:
	var n := Node3D.new()
	BeachProps._box(n, Vector3(1.8, 0.9, 5.5), Color.WHITE, Vector3(0, 0.3, 0))
	BeachProps._cyl(n, 0.07, 0.07, 7.0, Color(0.8, 0.8, 0.8), Vector3(0, 4.0, 0), 5)
	BeachProps._box(n, Vector3(0.08, 5.5, 3.0), Color(0.98, 0.95, 0.9), Vector3(0, 4.0, 1.3))
	return n
