class_name StartScreen
extends CanvasLayer
## The title screen. The game is paused behind it until the player presses
## any key, button, mouse click or screen tap. Browsers also need that first
## press before they will allow any sound to play.

signal started

var _done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep running while the game is paused
	layer = 10
	get_tree().paused = true

	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.1, 0.75)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)

	_add_label(box, "CAR DODGE", 72)
	_add_label(box, "3 laps. Dodge the traffic. Grab pickups.", 28)
	_add_label(box, "Change lane: A / D, arrows, stick or D-pad     Brake: S / LT", 22)
	_add_label(box, "Hearts heal  |  Fireballs give turbo  |  Bubbles shield you  |  ? boxes are a gamble", 22)
	_add_label(box, "Phone: swipe left / right to change lane, hold BRAKE to brake", 22)
	_add_label(box, "\nPress any key, button or tap to start", 32)


func _add_label(parent: Control, text: String, size: int) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed)
	if not pressed or _done:
		return
	_done = true
	get_viewport().set_input_as_handled()
	get_tree().paused = false
	started.emit()
	queue_free()
