class_name TrafficDriver
extends Node
## The "driver" of one traffic car. It gives the car commands, just like
## PlayerInput does for the player. Normal cars and trucks just cruise
## (the Car does that by itself). Weavers and brakers do one trick each
## when the player gets close.

enum Kind { NORMAL, TRUCK, WEAVER, BRAKER }

var car: Car          # the car this driver controls
var player: Car       # the player's car, so we know when it is close
var kind := Kind.NORMAL

var _triggered := false


func reset() -> void:
	_triggered = false
	car.top_speed = car.get_meta("speed", Tracks.current().speed_for(kind))
	car.set_brake(false)


func _process(_delta: float) -> void:
	if _triggered or car == null or player == null:
		return
	var ahead := car.distance - player.distance
	if ahead < 0.0:
		return
	if kind == Kind.WEAVER and ahead < Settings.WEAVE_TRIGGER:
		_triggered = true
		_weave()
	elif kind == Kind.BRAKER and ahead < Settings.BRAKE_TRIGGER:
		_triggered = true
		car.top_speed = Settings.BRAKER_SPEED   # the car eases down to this


## Move one lane toward the player's lane. If we're already in it, pick a side.
func _weave() -> void:
	var direction := signi(player.lane - car.lane)
	if direction == 0:
		direction = 1 if car.lane == 0 else -1
	car.steer(direction)
