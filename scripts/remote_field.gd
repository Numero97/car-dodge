class_name RemoteField
extends Node
## Draws the OTHER players' cars in an online race. Their games tell us a
## distance, a lane position and a speed ten times a second; here we glide
## each car smoothly toward that. These cars are only for looking at:
## nobody can crash into them.

const CAR_SCENE := preload("res://scenes/car.tscn")
const MODELS := [
	preload("res://assets/car_kit/sedan.glb"),
	preload("res://assets/car_kit/hatchback-sports.glb"),
	preload("res://assets/car_kit/suv-luxury.glb"),
	preload("res://assets/car_kit/police.glb"),
]

var session: OnlineSession
var track: Track
var local_car: Car

var _entries := {}   # player id -> {car, d, l}


func _process(delta: float) -> void:
	for slot in session.order.size():
		var id: String = session.order[slot]
		if id == session.my_id:
			continue
		var p: Dictionary = session.players[id]
		var e: Dictionary = _entries.get(id, {})
		if e.is_empty():
			e = _make_entry(slot, p)
			_entries[id] = e
		var age := minf(session.now() - float(p["seen"]), 0.5)
		var target_d: float = p["d"] + p["s"] * age   # guess where they are by now
		var target_l: float = p["l"]
		var smooth := 1.0 - exp(-10.0 * delta)
		e["d"] = lerpf(e["d"], target_d, smooth)
		e["l"] = lerpf(e["l"], target_l, smooth)
		var car: Car = e["car"]
		car.distance = e["d"]
		car.lateral = e["l"]
		car.global_transform = track.place_transform(e["d"], e["l"])
		var ahead: float = e["d"] - local_car.distance
		car.visible = not session.is_gone(id) and ahead < Settings.POPUP_DISTANCE * 1.5 and ahead > -30.0


func _make_entry(slot: int, p: Dictionary) -> Dictionary:
	var car: Car = CAR_SCENE.instantiate()
	car.track = track
	add_child(car)
	car.set_process(false)   # we place it ourselves
	car.set_node_model(F1Car.make(F1Car.TEAM_COLORS[slot % F1Car.TEAM_COLORS.size()]))
	var label := Label3D.new()
	label.text = p["name"]
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.012
	label.font_size = 96
	label.outline_size = 24
	label.position = Vector3(0, 3.0, 0)
	car.add_child(label)
	return {"car": car, "d": p["d"], "l": p["l"]}
