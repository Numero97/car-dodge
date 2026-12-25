class_name StartScreen
extends CanvasLayer
## The title screen with a small menu: SINGLE PLAYER, MULTIPLAYER and LEADERBOARD.
## The game is paused behind it until you start. Browsers also need that
## first press before they will allow any sound to play.
## Menu: up/down + Enter/A on keyboard and controller, or tap/click.

signal started
signal online_started(session: OnlineSession)   # an online room is ready to race

var board: Leaderboard   # set before adding; used by the LEADERBOARD button

var _menu: Control
var _lobby: OnlineLobby
var _start_button: Button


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
	_menu = center
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)

	_add_label(box, "CAR DODGE", 64)
	_add_label(box, "3 laps. Dodge the traffic. Grab pickups.", 28)
	_add_label(box, "Change lane: A / D, arrows, stick or D-pad     Brake: S / LT", 22)
	_add_label(box, "Hearts heal  |  Fireballs give turbo  |  Bubbles shield you  |  ? boxes are a gamble", 22)
	_add_label(box, "Phone: swipe left / right to change lane, hold BRAKE to brake", 22)

	_start_button = _add_button(box, "SINGLE PLAYER", _on_single)
	if board != null and board.is_configured():
		_add_button(box, "MULTIPLAYER", _on_online)
		_add_button(box, "LEADERBOARD", _on_leaderboard)
	_start_button.grab_focus()
	# The scene just reloaded because a track was chosen: carry on from there.
	match Tracks.pending:
		"single":
			Tracks.pending = ""
			call_deferred("_on_start")
		"create":
			Tracks.pending = ""
			call_deferred("_resume_create")
	# A room on another track sent us here: join it again now.
	if not Tracks.rejoin.is_empty():
		var again: Dictionary = Tracks.rejoin
		Tracks.rejoin = {}
		_on_online()
		_lobby.auto_join(again["code"], again["name"])


## SINGLE PLAYER: choose a track, then race.
func _on_single() -> void:
	var select := TrackSelect.new()
	select.closed.connect(func() -> void:
		_menu.visible = true
		_start_button.grab_focus())
	select.chosen.connect(_start_single)
	add_child(select)
	_menu.visible = false


func _start_single(def: TrackDef) -> void:
	if def == Tracks.current():
		_on_start()
		return
	# The track is built when the scene loads, so load it again with the new track.
	Tracks.set_current(def)
	Tracks.pending = "single"
	get_tree().paused = false
	get_tree().reload_current_scene()


func _resume_create() -> void:
	_on_online()
	_lobby.begin_create()


func _on_start() -> void:
	get_tree().paused = false
	started.emit()
	queue_free()


func _on_online() -> void:
	var lobby := OnlineLobby.new()
	_lobby = lobby
	lobby.race_start.connect(_on_online_start)
	lobby.closed.connect(func() -> void:
		_menu.visible = true
		_start_button.grab_focus())
	add_child(lobby)
	_menu.visible = false


func _on_online_start(session: OnlineSession) -> void:
	get_tree().paused = false
	online_started.emit(session)   # race.gd takes the session over
	queue_free()


func _on_leaderboard() -> void:
	var view := LeaderboardView.new()
	view.board = board
	view.closed.connect(_start_button.grab_focus)
	add_child(view)


func _add_button(parent: Control, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 36)
	b.custom_minimum_size = Vector2(360, 60)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _add_label(parent: Control, text: String, size: int) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
