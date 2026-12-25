class_name OnlineLobby
extends CanvasLayer
## The "ONLINE RACE" menus: create a room, or join one with a 4-letter code,
## then wait in the room until the host starts the race.
## It hands the finished OnlineSession to the race with race_start.

signal race_start(session: OnlineSession)
signal closed

var _root: CenterContainer
var _session: OnlineSession
var _player_name := "AAA"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.12, 0.94)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_show_menu()


## Empty the screen and return a fresh column to fill.
func _clear() -> VBoxContainer:
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_root.add_child(box)
	_root.visible = true
	return box


func _show_menu(message := "") -> void:
	var box := _clear()
	_label(box, "MULTIPLAYER", 64)
	_label(box, "Up to 4 players, each on their own screen.", 26)
	if message != "":
		_label(box, message, 28, Color(1.0, 0.45, 0.4))
	_label(box, "", 10)
	var create := _button(box, "CREATE ROOM", func() -> void: _ask_track())
	_button(box, "JOIN ROOM", func() -> void: _ask_name(false))
	_button(box, "BACK", _close)
	create.grab_focus()


## The host picks the track first. Everyone who joins gets the same one.
func _ask_track() -> void:
	_root.visible = false
	var select := TrackSelect.new()
	select.closed.connect(_show_menu)
	select.chosen.connect(func(def: TrackDef) -> void:
		if def == Tracks.current():
			_ask_name(true)
			return
		Tracks.set_current(def)
		Tracks.pending = "create"
		get_tree().paused = false
		get_tree().reload_current_scene())
	add_child(select)


func begin_create() -> void:
	_ask_name(true)


func _ask_name(create: bool) -> void:
	_root.visible = false
	var entry := InitialsEntry.new()
	entry.headline = "YOUR NAME"
	entry.prompt = "Pick 3 letters. Other players will see them."
	add_child(entry)
	entry.skipped.connect(_show_menu)
	entry.submitted.connect(func(initials: String) -> void:
		_player_name = initials
		if create:
			_open(OnlineSession.make_code(), true)
		else:
			_ask_code())


func _ask_code() -> void:
	_root.visible = false
	var entry := InitialsEntry.new()
	entry.slots = 4
	entry.headline = "JOIN A ROOM"
	entry.prompt = "Enter the room code"
	entry.remember = false
	add_child(entry)
	entry.skipped.connect(_show_menu)
	entry.submitted.connect(func(code: String) -> void: _open(code, false))


## Joining straight away (used after switching to the room's track).
func auto_join(code: String, player_name: String) -> void:
	_player_name = player_name
	_open(code, false)


func _open(code: String, host: bool) -> void:
	_session = OnlineSession.new()
	add_child(_session)
	_session.roster_changed.connect(_show_room)
	_session.start_received.connect(func() -> void: race_start.emit(_session))
	_session.failed.connect(_on_failed)
	_session.track_mismatch.connect(_switch_track)
	_session.open(code, _player_name, host)
	var box := _clear()
	_label(box, "Connecting...", 44)
	_button(box, "CANCEL", _leave).grab_focus()


func _show_room() -> void:
	if _session == null or not _session.in_room:
		return
	var box := _clear()
	_label(box, "ROOM CODE", 28)
	_label(box, _session.code, 110, Color(1.0, 0.85, 0.2))
	_label(box, "Track: " + Tracks.current().title + (" (picked by the host)" if not _session.is_host else ""), 28, Color(0.7, 0.9, 1.0))
	_label(box, "Friends choose JOIN ROOM and type this code.", 24)
	_label(box, "", 8)
	for i in _session.order.size():
		var id: String = _session.order[i]
		var text := "%d   %s" % [i + 1, _session.players[id]["name"]]
		if i == 0:
			text += "   (host)"
		if id == _session.my_id:
			text += "   (you)"
		_label(box, text, 36, Color(1.0, 0.85, 0.2) if id == _session.my_id else Color.WHITE)
	_label(box, "", 8)
	var first: Button
	if _session.is_host:
		first = _button(box, "START RACE", _session.start_race)
		_button(box, "LEAVE", _leave)
	else:
		_label(box, "Waiting for the host to start...", 28)
		first = _button(box, "LEAVE", _leave)
	first.grab_focus()


## The room races on another track: switch to it, then join the room again.
func _switch_track(id: String) -> void:
	if _session == null:
		return   # already switching
	var def := Tracks.by_id(id)
	var code := _session.code
	_drop_session()
	if def == null:
		_show_menu("That room uses a track this version doesn't have.")
		return
	Tracks.set_current(def)
	Tracks.rejoin = {"code": code, "name": _player_name}
	var box := _clear()
	_label(box, "Switching track to", 32)
	_label(box, def.title, 48, Color(1.0, 0.85, 0.2))
	await get_tree().create_timer(0.8).timeout
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_failed(reason: String) -> void:
	_drop_session()
	_show_menu(reason)


func _leave() -> void:
	_drop_session()
	_show_menu()


func _drop_session() -> void:
	if _session != null:
		_session.leave()
		_session.queue_free()
		_session = null


func _close() -> void:
	closed.emit()
	queue_free()


func _button(parent: Control, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 36)
	b.custom_minimum_size = Vector2(360, 68)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _label(parent: Control, text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l
