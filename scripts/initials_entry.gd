class_name InitialsEntry
extends CanvasLayer
## "Enter your initials" screen after a race. Three letters.
##   Keyboard : type letters (Backspace goes back, Enter confirms)
##   Controller: up/down changes the letter, left/right moves, A confirms, B goes back
##   Touch / mouse: the arrow buttons, then SUBMIT
## The last initials used are remembered between visits.

signal submitted(initials: String)
signal skipped

const SAVE_PATH := "user://player.cfg"

var total_time := 0.0   # shown on screen (after a race)
var slots := 3                       # how many letters (3 for initials, 4 for a room code)
var headline := ""                   # big title; empty = "FINISHED! <time>"
var prompt := "Enter your initials"
var remember := true                 # keep these letters for next time (initials only)

var _letters: Array[int] = []   # 0 = A ... 25 = Z
var _slot := 0
var _slot_labels: Array[Label] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_letters.resize(slots)
	_letters.fill(0)
	if remember:
		_load_saved()

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.12, 0.92)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)

	_label(box, headline if headline != "" else "FINISHED!  %s" % Leaderboard.format_time(total_time), 52)
	_label(box, prompt, 30)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 36)
	box.add_child(row)
	for i in slots:
		var column := VBoxContainer.new()
		row.add_child(column)
		column.add_child(_arrow_button(true, func(): _change(i, 1)))
		var letter := _label(column, "A", 84)
		_slot_labels.append(letter)
		column.add_child(_arrow_button(false, func(): _change(i, -1)))

	var gap := Control.new()   # empty space, so a slip of the thumb on the arrows cannot hit SUBMIT
	gap.custom_minimum_size = Vector2(0, 36)
	box.add_child(gap)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 80)
	box.add_child(buttons)
	buttons.add_child(_button("SUBMIT", _submit, 34, Vector2(260, 72)))
	buttons.add_child(_button("SKIP", _skip, 34, Vector2(260, 72)))
	_label(box, "Type letters, or use the arrows / stick, then press Enter or A", 20)
	_refresh()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		_change(_slot, 1)
	elif event.is_action_pressed("ui_down"):
		_change(_slot, -1)
	elif event.is_action_pressed("ui_left"):
		_slot = maxi(_slot - 1, 0)
	elif event.is_action_pressed("ui_right"):
		_slot = mini(_slot + 1, slots - 1)
	elif event.is_action_pressed("ui_accept"):
		if _slot < slots - 1:
			_slot += 1
		else:
			_submit()
	elif event.is_action_pressed("ui_cancel"):
		if _slot > 0:
			_slot -= 1
		else:
			_skip()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_A and event.keycode <= KEY_Z:
			_letters[_slot] = event.keycode - KEY_A
			_slot = mini(_slot + 1, slots - 1)
		elif event.keycode == KEY_BACKSPACE:
			_slot = maxi(_slot - 1, 0)
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()
	_refresh()


func _change(slot: int, step: int) -> void:
	_slot = slot
	_letters[slot] = posmod(_letters[slot] + step, 26)
	_refresh()


func _refresh() -> void:
	for i in slots:
		_slot_labels[i].text = char(65 + _letters[i])
		_slot_labels[i].add_theme_color_override("font_color",
				Color(1.0, 0.85, 0.2) if i == _slot else Color.WHITE)


func _submit() -> void:
	var initials := ""
	for i in slots:
		initials += char(65 + _letters[i])
	if remember:
		var config := ConfigFile.new()
		config.set_value("player", "initials", initials)
		config.save(SAVE_PATH)
	submitted.emit(initials)
	queue_free()


func _skip() -> void:
	skipped.emit()
	queue_free()


func _load_saved() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	var saved: String = config.get_value("player", "initials", "AAA")
	if saved.length() == 3:
		for i in 3:
			_letters[i] = clampi(saved.unicode_at(i) - 65, 0, 25)


## An up or down arrow button. The triangle is drawn as a shape, not typed as
## a character, because some phones' fonts have no arrow symbols.
func _arrow_button(up: bool, on_press: Callable) -> Button:
	var b := _button("", on_press, 40, Vector2(130, 92))
	var shape := Control.new()
	shape.set_anchors_preset(Control.PRESET_FULL_RECT)
	shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shape.draw.connect(func() -> void:
		var c := shape.size / 2.0
		var w := 30.0
		var h := 18.0
		var dir := -1.0 if up else 1.0
		shape.draw_colored_polygon(PackedVector2Array([
			c + Vector2(-w, -dir * h), c + Vector2(w, -dir * h), c + Vector2(0, dir * h)]),
			Color(0.92, 0.92, 0.92)))
	b.add_child(shape)
	return b


func _button(text: String, on_press: Callable, size: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # keys and the controller are handled in _input
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = min_size
	b.pressed.connect(on_press)
	return b


func _label(parent: Control, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l
