class_name TouchHud
extends Control
## Draws the BRAKE button for touch screens. It only draws; PlayerInput does
## the actual reading of fingers. Hidden on computers without a touch screen
## (unless Settings.TOUCH_CONTROLS_ALWAYS is true).

var input: PlayerInput


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = Settings.TOUCH_CONTROLS_ALWAYS or DisplayServer.is_touchscreen_available()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if input == null:
		return
	var rect := PlayerInput.brake_rect(get_viewport_rect().size)
	var pressed := input.is_braking_by_touch()
	var fill := Color(1.0, 0.2, 0.2, 0.6) if pressed else Color(1.0, 1.0, 1.0, 0.25)
	draw_rect(rect, fill, true)
	draw_rect(rect, Color(1, 1, 1, 0.8), false, 4.0)
	var font := ThemeDB.fallback_font
	var text := "BRAKE"
	var size := 44
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	draw_string(font, rect.get_center() + Vector2(-text_size.x / 2.0, size * 0.35), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)
