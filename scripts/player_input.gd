class_name PlayerInput
extends Node
## Reads the keyboard and Xbox controller, and turns them into commands for a car.
## This is the ONLY script that knows about keys and buttons. Later, an AI
## script can send the same commands to a different car.
##
## Controls
##   Change lane : A / D, Left / Right arrows, left stick, D-pad
##   Brake       : S, Down arrow, left trigger (LT), B button
##   Accelerate  : W, Up arrow, right trigger (RT), A button
##                 (only needed if Settings.AUTO_ACCELERATE is false)
##   Restart     : R, Enter, Start button
##
## Touch screen (phones, tablets; a mouse drag works as a finger too)
##   Change lane : swipe left or right anywhere on the screen (one swipe = one lane)
##   Brake       : hold your finger on the BRAKE button (bottom left)
##   Restart     : tap, once the race is over (race.gd decides)

signal restart_requested
signal tapped   # a finger touched and lifted without swiping

@export var car: Car   # which car this input drives (set in main.tscn)


var _anchors := {}         # finger number -> where its current swipe started
var _swiped := {}          # finger number -> true once it has changed lane
var _brake_fingers := {}   # finger numbers resting on the BRAKE button


func _ready() -> void:
	_make_actions()


## Where the BRAKE button is on screen. (TouchHud draws it in the same place.)
static func brake_rect(screen_size: Vector2) -> Rect2:
	return Rect2(24.0, screen_size.y - 24.0 - 130.0, 230.0, 130.0)


func is_braking_by_touch() -> bool:
	return not _brake_fingers.is_empty()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var finger: int = event.index
		if event.pressed:
			if brake_rect(get_viewport().get_visible_rect().size).has_point(event.position):
				_brake_fingers[finger] = true
			else:
				_anchors[finger] = event.position
				_swiped[finger] = false
		else:
			if _brake_fingers.has(finger):
				_brake_fingers.erase(finger)
			elif _anchors.has(finger):
				if not _swiped[finger]:
					tapped.emit()
				_anchors.erase(finger)
				_swiped.erase(finger)
	elif event is InputEventScreenDrag:
		var finger: int = event.index
		if car == null or not _anchors.has(finger):
			return
		# One swipe = one lane. Lift your finger and swipe again for another.
		if _swiped[finger]:
			return
		var slide: float = event.position.x - _anchors[finger].x
		if absf(slide) >= Settings.SWIPE_DISTANCE:
			car.steer(1 if slide > 0.0 else -1)
			_swiped[finger] = true


func _process(_delta: float) -> void:
	if car == null:
		return
	# "just_pressed" fires once per press, which gives one lane change per tap.
	# It also fires once when the stick is pushed past the dead zone.
	if Input.is_action_just_pressed("steer_left"):
		car.steer(-1)
	if Input.is_action_just_pressed("steer_right"):
		car.steer(1)
	car.set_accelerate(Settings.AUTO_ACCELERATE or Input.is_action_pressed("accelerate"))
	car.set_brake(Input.is_action_pressed("brake") or is_braking_by_touch())

	if Input.is_action_just_pressed("restart"):
		restart_requested.emit()


# --- Setting up the buttons --------------------------------------------------
# Godot calls these "actions". We create them here in code so every key and
# button is listed in one readable place.

func _make_actions() -> void:
	_add_action("steer_left", Settings.STICK_DEADZONE, [
		_key(KEY_A), _key(KEY_LEFT),
		_button(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0),
	])
	_add_action("steer_right", Settings.STICK_DEADZONE, [
		_key(KEY_D), _key(KEY_RIGHT),
		_button(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0),
	])
	_add_action("accelerate", Settings.TRIGGER_DEADZONE, [
		_key(KEY_W), _key(KEY_UP),
		_button(JOY_BUTTON_A), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0),
	])
	_add_action("brake", Settings.TRIGGER_DEADZONE, [
		_key(KEY_S), _key(KEY_DOWN),
		_button(JOY_BUTTON_B), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0),
	])
	_add_action("restart", 0.5, [
		_key(KEY_R), _key(KEY_ENTER), _button(JOY_BUTTON_START),
	])


func _add_action(action_name: String, deadzone: float, events: Array) -> void:
	if InputMap.has_action(action_name):
		InputMap.erase_action(action_name)
	InputMap.add_action(action_name, deadzone)
	for e in events:
		InputMap.action_add_event(action_name, e)


func _key(keycode: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = keycode
	return e


func _button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e
