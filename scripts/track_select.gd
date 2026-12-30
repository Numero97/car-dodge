class_name TrackSelect
extends CanvasLayer
## "Choose your track": one card per track showing the shape of the road
## and its name. Pick with left/right + Enter/A, or tap / click a card.

signal chosen(def: TrackDef)
signal closed   # BACK was pressed (nothing chosen)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 18
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.12, 0.96)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	center.add_child(box)

	_label(box, "CHOOSE YOUR TRACK", 52)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	var focus_card: Button
	var cards: Array[Button] = []
	for def in Tracks.all():
		var card := _card(def)
		row.add_child(card)
		cards.append(card)
		if def == Tracks.current():
			focus_card = card
	var back := Button.new()
	back.text = "BACK"
	back.add_theme_font_size_override("font_size", 32)
	back.custom_minimum_size = Vector2(240, 60)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back)
	box.add_child(back)
	# Say exactly where each arrow key goes, so it can't wander off.
	for i in cards.size():
		cards[i].focus_neighbor_left = cards[i].get_path_to(cards[maxi(i - 1, 0)])
		cards[i].focus_neighbor_right = cards[i].get_path_to(cards[mini(i + 1, cards.size() - 1)])
		cards[i].focus_neighbor_top = cards[i].get_path_to(cards[i])
		cards[i].focus_neighbor_bottom = cards[i].get_path_to(back)
	back.focus_neighbor_top = back.get_path_to(focus_card)
	back.focus_neighbor_left = back.get_path_to(back)
	back.focus_neighbor_right = back.get_path_to(back)
	back.focus_neighbor_bottom = back.get_path_to(back)
	focus_card.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	closed.emit()
	queue_free()


func _card(def: TrackDef) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(360, 380)
	b.pressed.connect(func() -> void:
		chosen.emit(def)
		queue_free())
	var map := Control.new()
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.anchor_right = 1.0
	map.offset_left = 14.0
	map.offset_right = -14.0
	map.offset_top = 14.0
	map.offset_bottom = 240.0
	map.draw.connect(func() -> void: _draw_map(map, def))
	b.add_child(map)
	var name_label := _label(b, def.title, 32)
	name_label.anchor_right = 1.0
	name_label.anchor_top = 1.0
	name_label.anchor_bottom = 1.0
	name_label.offset_top = -120.0
	name_label.offset_bottom = -70.0
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blurb := _label(b, def.blurb, 20)
	blurb.anchor_right = 1.0
	blurb.anchor_top = 1.0
	blurb.anchor_bottom = 1.0
	blurb.offset_top = -64.0
	blurb.offset_bottom = -16.0
	blurb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b


## A small map of the road, drawn from the same formula the real track uses.
func _draw_map(map: Control, def: TrackDef) -> void:
	var pts := PackedVector2Array()
	var steps := 140
	for i in steps + 1:
		var p := def.unit_shape(TAU * i / steps)
		pts.append(Vector2(p.x, p.z))
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for p in pts:
		low = low.min(p)
		high = high.max(p)
	var size := high - low
	var area := map.size - Vector2(50, 40)
	var k := minf(area.x / size.x, area.y / size.y)
	var offset := (map.size - size * k) / 2.0 - low * k
	var line := PackedVector2Array()
	for p in pts:
		line.append(p * k + offset)
	map.draw_polyline(line, Color(0, 0, 0, 0.7), 22.0, true)
	map.draw_polyline(line, def.road_color.lightened(0.45), 14.0, true)
	if def.has_jump():   # show where the jump is, in orange
		var total := 0.0
		var cumulative: Array[float] = [0.0]
		for i in range(1, line.size()):
			total += line[i].distance_to(line[i - 1])
			cumulative.append(total)
		var from_f := def.jump_start / def.lap_length
		var to_f := def.jump_end() / def.lap_length
		var piece := PackedVector2Array()
		for i in line.size():
			var fr := cumulative[i] / total
			if fr >= from_f and fr <= to_f:
				piece.append(line[i])
		if piece.size() >= 2:
			map.draw_polyline(piece, Color(1.0, 0.55, 0.1), 14.0, true)
			var mid := piece[piece.size() / 2]
			map.draw_string(ThemeDB.fallback_font, mid + Vector2(-26, 32), "JUMP!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.7, 0.2))
	map.draw_circle(line[0], 11.0, Color.WHITE)
	map.draw_circle(line[0], 7.0, Color(0.9, 0.2, 0.2))
	var font := ThemeDB.fallback_font
	map.draw_string(font, line[0] + Vector2(-26, -18), "START", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


func _label(parent: Control, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l
