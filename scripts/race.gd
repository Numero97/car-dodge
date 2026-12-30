extends Node3D
## The referee for stage 1. It places the obstacles, checks for hits, keeps
## the clock, shows the text on screen and handles finish and restart.

const CAR_SCENE := preload("res://scenes/car.tscn")
const HEART_TEXTURE := preload("res://assets/ui/heart.svg")
const BUBBLE_TEXTURE := preload("res://assets/ui/bubble.svg")
const FLAME_TEXTURE := preload("res://assets/ui/flame.svg")
# Which 3D models each kind of traffic uses.
const MODELS := {
	TrafficDriver.Kind.NORMAL: [
		preload("res://assets/car_kit/sedan.glb"),
		preload("res://assets/car_kit/suv.glb"),
		preload("res://assets/car_kit/suv-luxury.glb"),
		preload("res://assets/car_kit/hatchback-sports.glb"),
	],
	TrafficDriver.Kind.TRUCK: [
		preload("res://assets/car_kit/truck.glb"),
		preload("res://assets/car_kit/garbage-truck.glb"),
		preload("res://assets/car_kit/firetruck.glb"),
	],
	TrafficDriver.Kind.WEAVER: [
		preload("res://assets/car_kit/taxi.glb"),
		preload("res://assets/car_kit/police.glb"),
	],
	TrafficDriver.Kind.BRAKER: [
		preload("res://assets/car_kit/van.glb"),
		preload("res://assets/car_kit/delivery.glb"),
	],
}

var _traffic: Array[Car] = []   # traffic is made of the same Car, just slower
var _drivers: Array[TrafficDriver] = []
var _time := 0.0
var _hits := 0
var _finished := false
var _lap_length := 0.0        # length of one lap (set from the track)
var _race_length := 0.0       # LAPS laps: the distance to the finish line
var _lap := 1                 # the lap we are on (1-based)
var _lap_started_at := 0.0    # race time when this lap began
var _lap_times: Array[float] = []
var _hearts := Settings.HEARTS
var _repair_left := 0.0                  # seconds of repair stop remaining (0 = not repairing)
var _pickups: Array[Pickup] = []
var _heart_icons: Array[TextureRect] = []
var _shield_box: Control                 # HUD: bubble icon + seconds left
var _shield_label: Label
var _turbo_box: Control                  # HUD: flame icon + seconds left
var _turbo_label: Label
var _toast_left := 0.0
var _audio: GameAudio
var _board: Leaderboard
var _ignore_taps_until := 0   # milliseconds; stops the tap that closes a menu from restarting the race
var _turbo_factor := 1.0                 # 2 after a mystery box doubles turbos; back to 1 at a repair stop
var _online: OnlineSession               # set when playing an online room
var _remote: RemoteField
var _countdown := 0.0                    # seconds of 3-2-1 left before an online race starts
var _state_timer := 0.0
var _finish_card: PanelContainer           # the results card after a solo finish
var _end_panel: Control                  # buttons shown after the finish
var _again_button: Button
var _leave_button: Button
var _wait_label: Label
var _called := {}                        # obstacles that already made a noise this pass
var _call_rng := RandomNumberGenerator.new()
var _bumped := {}                        # traffic cars that already bumped us through the shield

@onready var _track: Track = $Track
@onready var _car: Car = $Car
@onready var _camera: ChaseCamera = $ChaseCamera
@onready var _input: PlayerInput = $PlayerInput
@onready var _info: Label = $HUD/Info
@onready var _message: Label = $HUD/Message
@onready var _toast: Label = $HUD/Toast
var _top_right: Label   # lap and race time, top right corner


func _ready() -> void:
	_car.track = _track
	_lap_length = _track.total_length
	_race_length = Settings.LAPS * _lap_length
	_camera.target = _car
	_car.set_node_model(F1Car.make(F1Car.TEAM_COLORS[0]))
	_car.enable_effects()
	_car.morphed.connect(_on_morphed)
	_input.car = _car
	_input.restart_requested.connect(_on_restart_request)
	_input.tapped.connect(_on_tap)
	_make_top_right_label()
	_make_end_panel()
	_make_finish_card()
	var touch_hud := TouchHud.new()
	touch_hud.input = _input
	$HUD.add_child(touch_hud)
	_board = Leaderboard.new()
	add_child(_board)
	_audio = GameAudio.new()
	_audio.car = _car
	add_child(_audio)
	_spawn_traffic()
	_spawn_pickups()
	_make_heart_icons()
	_make_status_icons()
	_restart()
	# Title screen: the game stays paused until the player presses something.
	var start := StartScreen.new()
	start.board = _board
	add_child(start)
	start.started.connect(_audio.start_engine)
	start.online_started.connect(_begin_online)


## A tap restarts the race, but only once it is over (so a stray tap can't wipe a run).
func _on_tap() -> void:
	if _online == null and _finished and Time.get_ticks_msec() >= _ignore_taps_until:
		_on_restart_request()


## R / Enter / Start / tap. Online, a race can't be restarted: after the
## finish this leaves the room and goes back to the title screen instead.
func _on_restart_request() -> void:
	if _online == null:
		_restart()
	elif _finished and _online.is_host:
		_online.start_race()   # rematch with everybody in the room


func _on_again() -> void:
	if _online == null:
		_restart()
	elif _online.is_host:
		_online.start_race()


## Back to the title screen (leaving the online room if we are in one).
func _on_leave() -> void:
	if _online != null:
		_online.leave()
	get_tree().paused = false
	get_tree().reload_current_scene()


## Everybody in the room goes again from the start line.
func _on_rematch() -> void:
	if _countdown > 0.0:
		return
	_restart()
	_countdown = 3.0
	_car.locked = true
	_state_timer = 0.0


## An online room is full of players and the host pressed START.
func _begin_online(session: OnlineSession) -> void:
	_online = session
	session.reparent(self)
	if not session.start_received.is_connected(_on_rematch):
		session.start_received.connect(_on_rematch)
	session.failed.connect(func(why: String) -> void: _show_toast("Connection lost: " + why))
	_audio.start_engine()
	_remote = RemoteField.new()
	_remote.session = session
	_remote.track = _track
	_remote.local_car = _car
	add_child(_remote)
	_restart()
	_countdown = 3.0
	_car.locked = true
	_state_timer = 0.0


func _restart() -> void:
	_car.reset()
	for t in _traffic:
		t.place(t.get_meta("start_distance"), t.get_meta("start_lane"), t.get_meta("speed"))
		t.visible = false
	for d in _drivers:
		d.reset()
	for p in _pickups:
		p.reset()
	_time = 0.0
	_lap = 1
	_lap_started_at = 0.0
	_lap_times.clear()
	_hits = 0
	_hearts = Settings.HEARTS
	_repair_left = 0.0
	_toast_left = 0.0
	_turbo_factor = 1.0
	_bumped.clear()
	_toast.text = ""
	_finished = false
	_message.text = ""
	_finish_card.visible = false


func _process(delta: float) -> void:
	# The longer the road, the higher the top speed (so less time to decide).
	_car.top_speed = lerpf(Settings.TOP_SPEED_START, Settings.TOP_SPEED, _progress(_car.distance))
	if _countdown > 0.0:
		_run_countdown(delta)
	elif not _finished:
		_time += delta
		_update_laps()
	if _online != null:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_state_timer = OnlineSession.STATE_EVERY
			_online.send_state(_car.distance, _car.lateral, _car.speed)
	_update_repair(delta)
	_update_traffic()
	_update_pickups()
	_update_info()
	_toast_left -= delta
	# Big only for the 3-2-1; any other message is small so you can see the cars through it.
	var msg_size := 64 if _message.text.is_valid_int() else 28
	if _message.label_settings == null or _message.label_settings.font_size != msg_size:
		var ml := LabelSettings.new()
		ml.font_size = msg_size
		ml.outline_size = 8
		ml.outline_color = Color.BLACK
		_message.label_settings = ml
	if _toast_left <= 0.0:
		_toast.text = ""


## 0.0 at the start line, 1.0 at the finish line.
func _progress(distance: float) -> float:
	return clampf(distance / _race_length, 0.0, 1.0)


## Count laps by how far we have driven. Crossing the line starts the next lap.
func _update_laps() -> void:
	var laps_done := int(_car.distance / _lap_length)
	while _lap_times.size() < mini(laps_done, Settings.LAPS):
		_lap_times.append(_time - _lap_started_at)
		_lap_started_at = _time
		if _lap_times.size() < Settings.LAPS:
			_lap = _lap_times.size() + 1
			_audio.play("lap")
			_show_toast("LAP %d / %d   (last %.1f s)" % [_lap, Settings.LAPS, _lap_times.back()])
	if laps_done >= Settings.LAPS:
		_finish()


## 3, 2, 1, GO before an online race. The car waits on the line.
func _run_countdown(delta: float) -> void:
	var before := ceili(_countdown)
	_countdown -= delta
	_car.locked = true
	if _countdown > 0.0:
		_message.text = str(ceili(_countdown))
		if ceili(_countdown) != before:
			_audio.play("lap")
	else:
		_car.locked = false
		_message.text = ""
		_audio.play("turbo")
		_show_toast("GO!")


func _finish() -> void:
	if _online != null:
		_online.send_finish(_time)
	_audio.play("finish")
	_finished = true
	_car.locked = true
	if _online != null:
		_message.text = ""   # _update_online_results fills it in as others finish
	else:
		_show_finish_card()
	if _board.is_configured():
		_offer_score()


## A moment after the finish: ask for initials, send the score, show the leaderboard.
func _offer_score() -> void:
	await get_tree().create_timer(1.2).timeout
	if not _finished:
		return   # the player already restarted
	get_tree().paused = true
	var entry := InitialsEntry.new()
	entry.total_time = _time
	add_child(entry)
	entry.skipped.connect(_close_menus)
	entry.submitted.connect(_on_initials)


func _on_initials(initials: String) -> void:
	var best_lap: float = _lap_times.min() if not _lap_times.is_empty() else _time
	var sent_time := _time
	_board.score_sent.connect(func(_ok: bool) -> void: _show_board(initials, sent_time), CONNECT_ONE_SHOT)
	_board.submit(Tracks.current().id, initials, _time, best_lap)


func _show_board(initials: String, finished_time: float) -> void:
	var view := LeaderboardView.new()
	view.board = _board
	view.highlight_initials = initials
	view.highlight_time = finished_time
	view.closed.connect(_close_menus)
	add_child(view)


func _close_menus() -> void:
	_ignore_taps_until = Time.get_ticks_msec() + 500
	get_tree().paused = false


func _update_traffic() -> void:
	for t in _traffic:
		var ahead := t.distance - _car.distance   # how far in front of the player
		_maybe_call_out(t, ahead)
		var def := Tracks.current()
		if def.has_jump():
			var lap_pos := fposmod(t.distance, _lap_length)
			if not t.get_meta("air", false) and def.in_jump_zone(lap_pos):
				t.visible = false   # a walker that wandered onto the ramp or into the air: out of the picture
				continue
			if t.get_meta("air", false):   # flying things bob up and down a little
				t.get_node("Model").position.y = sin(_time * 1.8 + float(t.get_meta("start_distance")) * 0.37) * 0.7
				var spinner: Node3D = t.get_meta("prop_node", null)
				if spinner != null:
					spinner.rotation.z = _time * 45.0
		# Traffic pops up when close enough, and vanishes once well behind
		# or past the end of the road.
		t.visible = ahead < Settings.POPUP_DISTANCE * t.get_meta("popup_scale", 1.0) and ahead > -15.0
		if _finished:
			continue
		var reach := Settings.HIT_HALF_LENGTH + t.extra_length
		if ahead < -reach:
			_bumped.erase(t)   # we are past it, so it can bump us again next lap
		if _car.safe_time_left > 0.0:
			continue
		if absf(ahead) < reach and absf(_car.lateral - t.lateral) < Settings.HIT_HALF_WIDTH:
			if _car.shield_time_left > 0.0:
				_shield_bump(t)
			else:
				_on_hit(t)


## Crabs click, seagulls squawk and golf carts beep as you get near. Only some do,
## and only once per pass, so it's a treat and not a racket.
func _maybe_call_out(t: Car, ahead: float) -> void:
	var voice: String = t.get_meta("voice", "")
	if voice == "":
		return
	if ahead > 70.0 or ahead < 0.0:
		if ahead < -20.0:
			_called.erase(t)
		return
	if _called.has(t):
		return
	_called[t] = true
	if _call_rng.randf() < 0.5:
		_audio.play(voice, -9.0)


## Hitting a car with the shield up: no heart lost, but you lose some speed.
## Each car only bumps you once while you drive through it.
func _shield_bump(t: Car) -> void:
	if _bumped.has(t):
		return
	_bumped[t] = true
	_audio.play("bump")
	_car.speed *= 1.0 - Settings.SHIELD_BUMP_SLOWDOWN
	_show_toast("BUMP!  -%d%% SPEED" % roundi(Settings.SHIELD_BUMP_SLOWDOWN * 100.0))


func _on_hit(t: Car) -> void:
	_audio.play("impact")
	_car.hit()
	# Stop dead right behind the car we hit; it drives on without us.
	_car.distance = t.distance - Settings.HIT_GAP_BEHIND - t.extra_length
	_hits += 1
	_hearts -= 1
	if _hearts <= 0:
		_start_repair()


## No hearts left: the car stops and sits for repairs.
func _start_repair() -> void:
	_repair_left = Settings.REPAIR_TIME
	if _turbo_factor > 1.0:
		_turbo_factor = 1.0   # repairs wipe out the double-length turbo
		_show_toast("DOUBLE TURBO LOST")
	_car.locked = true   # the car brakes to a stop and ignores steering
	_car.safe_time_left = Settings.REPAIR_TIME + Settings.SAFE_TIME


## Pick one of four surprises at random.
func _open_mystery_box() -> void:
	var outcomes := [0, 1, 2, 3]
	if _turbo_factor > 1.0:
		outcomes.erase(1)   # turbos are already doubled, so don't waste the box on that
	match outcomes.pick_random():
		0:
			_audio.play("good")
			_hearts = mini(_hearts + Settings.MYSTERY_HEARTS, Settings.HEARTS)
			_show_toast("MYSTERY BOX: +%d HEARTS" % Settings.MYSTERY_HEARTS, true)
		1:
			_audio.play("good")
			_turbo_factor = Settings.MYSTERY_TURBO_FACTOR
			_show_toast("MYSTERY BOX: TURBOS LAST %dx LONGER!" % roundi(_turbo_factor), true)
		2:
			_audio.play("good")
			_car.start_shield(Settings.MYSTERY_SHIELD_TIME)
			_show_toast("MYSTERY BOX: %d SECOND SHIELD!" % roundi(Settings.MYSTERY_SHIELD_TIME), true)
		3:
			_audio.play("bad")
			_car.hit()
			_car.spin_out()
			_hearts = 0
			_start_repair()
			_show_toast("MYSTERY BOX: SPIN OUT! ALL HEARTS LOST", true)


func _update_repair(delta: float) -> void:
	if _repair_left <= 0.0 or _finished:
		return
	_repair_left -= delta
	_message.text = "REPAIRING...  %.1f" % maxf(_repair_left, 0.0)
	if _repair_left <= 0.0:
		_hearts = Settings.HEARTS
		_car.locked = false
		_car.safe_time_left = Settings.SAFE_TIME
		_message.text = ""
		_audio.play("repaired")


func _update_pickups() -> void:
	for p in _pickups:
		if p.collected:
			continue
		var ahead := p.distance - _car.distance
		p.visible = ahead < Settings.POPUP_DISTANCE * 1.5 and ahead > -10.0
		if _repair_left > 0.0 or _finished:
			continue
		if absf(ahead) >= 2.0 or absf(_car.lateral - p.lateral) >= 1.8:
			continue
		match p.kind:
			Pickup.Kind.HEART:
				# Only pick one up if you are missing a heart; otherwise it stays on the road.
				if _hearts < Settings.HEARTS:
					p.collect()
					_hearts += 1
					_audio.play("heart")
					_show_toast("+1 HEART")
			Pickup.Kind.TURBO:
				p.collect()
				_audio.play("turbo")
				_car.start_turbo(Settings.TURBO_LENGTH * _turbo_factor)
				_show_toast("TURBO!")
			Pickup.Kind.SHIELD:
				p.collect()
				_audio.play("shield")
				_car.start_shield(Settings.SHIELD_TIME)
				_show_toast("SHIELD!")
			Pickup.Kind.MYSTERY:
				p.collect()
				_open_mystery_box()


## The car turns into an airplane for the jump, and back again.
func _on_morphed(flying: bool) -> void:
	_show_toast("AIRPLANE MODE!" if flying else "TOUCHDOWN!", true)
	_audio.play("turbo" if flying else "good")


func _show_toast(text: String, mystery := false) -> void:
	_toast.text = text
	# Small, and just above the car (a thumb swiping low would hide it lower down). Mystery results are a bit bigger and gold.
	var look := LabelSettings.new()
	look.font_size = 40 if mystery else 28
	look.font_color = Color(1.0, 0.85, 0.2) if mystery else Color.WHITE
	look.outline_size = 10
	look.outline_color = Color.BLACK
	_toast.label_settings = look
	_toast_left = 1.5


func _update_info() -> void:
	for i in _heart_icons.size():
		_heart_icons[i].modulate = Color.RED if i < _hearts else Color(0.2, 0.2, 0.2, 0.7)
	_shield_box.visible = _car.shield_time_left > 0.0
	_shield_label.text = "%.1f" % _car.shield_time_left
	_turbo_box.visible = _car.turbo_time_left > 0.0
	_turbo_label.text = "%.1f" % _car.turbo_time_left
	_info.text = "Speed %3d   Hits %d   To go %d\n\n\n\n\nA/D, arrows or stick: change lane    S or LT: brake    R or Start: restart" % [
		_car.speed, _hits, maxf(_race_length - _car.distance, 0.0)]
	_top_right.text = "LAP %d / %d\n%s" % [
		mini(_lap, Settings.LAPS), Settings.LAPS, Leaderboard.format_time(_time)]
	_end_panel.visible = _finished and Time.get_ticks_msec() >= _ignore_taps_until
	_again_button.visible = _online == null or _online.is_host
	_leave_button.text = "MENU" if _online == null else "LEAVE ROOM"
	_wait_label.text = "Waiting for the host to start another race..." if _online != null and not _online.is_host else ""
	if _online != null:
		var ranking := _online.standings()
		_top_right.text += "\nPOS %d / %d" % [maxi(ranking.find(_online.my_id) + 1, 1), ranking.size()]
		if _finished:
			_message.text = _online_results(ranking)


## Who has finished and in what order (shown after you cross the line).
func _online_results(ranking: Array) -> String:
	var text := "FINISHED!  %s\n\n" % Leaderboard.format_time(_time)
	for i in ranking.size():
		var p: Dictionary = _online.players[ranking[i]]
		var when := Leaderboard.format_time(p["finish"]) if p["finish"] >= 0.0 else "racing..."
		text += "%d.  %s   %s%s\n" % [i + 1, p["name"], when, "   <- you" if ranking[i] == _online.my_id else ""]
	return text


## Fixed traffic layout: the same seed always gives the same road.
## Each row has one car, or sometimes two. Never all three lanes.
## Rows get closer together, two-car rows more common, and trickier vehicles
## more common as the road goes on.
func _spawn_traffic() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Tracks.current().seed
	var gap_scale := Tracks.current().gap_scale
	# A row that starts at distance d meets the player roughly at d * factor.
	var average_speed := (Settings.TOP_SPEED_START + Settings.TOP_SPEED) / 2.0
	var factor := average_speed / (average_speed - Tracks.current().speed_for(TrafficDriver.Kind.NORMAL))
	if Tracks.current().look == TrackDef.Look.BAYSHORE:
		factor = 1.0   # rows are laid out where you will MEET them (see _start_for_meeting)
	var last_row := (_race_length - 100.0) / factor   # later rows are never reached
	var d := Settings.FIRST_OBSTACLE_AT
	var previous_open := -1   # the open lane of the last two-car row, or -1
	var last_air_row := -1000.0
	while d < last_row:
		var progress := clampf(d * factor / _race_length, 0.0, 1.0)
		var blocked: Array[int] = []
		if rng.randf() < lerpf(Settings.DOUBLE_ROW_START, Settings.DOUBLE_ROW_END, progress):
			# Block all lanes but one. If the last row was also a two-car row,
			# keep the gap within one lane of it so it is always reachable in time.
			var open_choices: Array[int] = []
			for i in Settings.LANES:
				if previous_open < 0 or absi(i - previous_open) <= 1:
					open_choices.append(i)
			var open_lane: int = open_choices[rng.randi() % open_choices.size()]
			for i in Settings.LANES:
				if i != open_lane:
					blocked.append(i)
			previous_open = open_lane
		else:
			blocked.append(rng.randi() % Settings.LANES)
			previous_open = -1
		var def := Tracks.current()
		if def.air_gap > 0.0 and def.in_flight(fposmod(d, _lap_length), 10.0):
			# In the air: one obstacle at a time, well spaced, so each one is easy to read.
			if d - last_air_row < def.air_gap:
				blocked.clear()
			else:
				last_air_row = d
				if blocked.size() > 1:
					blocked = [blocked[rng.randi() % blocked.size()]]
		var gap_min := lerpf(Settings.GAP_MIN_START, Settings.GAP_MIN_END, progress) * gap_scale
		var stagger := minf(lerpf(Settings.STAGGER_START, Settings.STAGGER_END, progress), gap_min / 2.0)
		for lane in blocked:
			_add_traffic_car(d + rng.randf_range(0.0, stagger), lane, _pick_kind(rng, progress, blocked.size() == 1), rng)
		d += rng.randf_range(
			gap_min,
			lerpf(Settings.GAP_MAX_START, Settings.GAP_MAX_END, progress) * gap_scale)


## Weavers and brakers only go in single-car rows, so a row never has more
## than one lane blocked while something is swerving.
func _pick_kind(rng: RandomNumberGenerator, progress: float, single: bool) -> TrafficDriver.Kind:
	var roll := rng.randf()
	if single:
		if roll < Settings.WEAVER_CHANCE_END * progress:
			return TrafficDriver.Kind.WEAVER
		roll -= Settings.WEAVER_CHANCE_END * progress
		if roll < Settings.BRAKER_CHANCE_END * progress:
			return TrafficDriver.Kind.BRAKER
	if rng.randf() < Settings.TRUCK_CHANCE:
		return TrafficDriver.Kind.TRUCK
	return TrafficDriver.Kind.NORMAL


func _add_traffic_car(start_distance: float, lane: int, kind: TrafficDriver.Kind, rng: RandomNumberGenerator) -> void:
	var def := Tracks.current()
	var meet_at := start_distance   # where the player will meet this obstacle (Bay Shore lays rows out this way)
	var lap_pos := fposmod(start_distance, _lap_length)
	var in_air: bool = def.has_jump() and def.in_flight(lap_pos, 10.0)
	if def.has_jump() and not in_air and def.in_jump_zone(lap_pos):
		return   # keep the run-up and both ramps clear
	if in_air:
		kind = TrafficDriver.Kind.NORMAL   # flying things just hang there (no swerving or braking)
	var t: Car = CAR_SCENE.instantiate()
	add_child(t)
	t.track = _track
	t.top_speed = Tracks.current().speed_for(kind)
	if Tracks.current().look == TrackDef.Look.CAFE:
		var prop := BeachProps.make(kind, rng)   # golf carts, walkers, crabs, birds, sandcastles
		t.set_node_model(prop)
		t.top_speed = prop.get_meta("speed")
		t.set_meta("popup_scale", prop.get_meta("popup_scale", 1.0))
		t.set_meta("voice", prop.get_meta("voice", ""))
	elif def.look == TrackDef.Look.BAYSHORE:
		var prop := BayProps.make(kind, rng, in_air)
		t.set_node_model(prop)
		t.top_speed = prop.get_meta("speed")
		t.set_meta("popup_scale", prop.get_meta("popup_scale", 1.0))
		t.set_meta("voice", prop.get_meta("voice", ""))
		t.set_meta("air", in_air)
		t.set_meta("prop_node", prop.get_meta("prop_node", null))
		start_distance = _start_for_meeting(meet_at, t.top_speed)   # a moving obstacle starts earlier so you still meet it on schedule
	else:
		var models: Array = MODELS[kind]
		t.set_model(models[randi() % models.size()])
	if kind == TrafficDriver.Kind.TRUCK and Tracks.current().look == TrackDef.Look.HOLMES:
		t.extra_length = Settings.TRUCK_EXTRA_LENGTH
	t.set_meta("start_distance", start_distance)
	t.set_meta("meet", meet_at)
	t.set_meta("start_lane", lane)
	t.set_meta("kind", kind)
	t.set_meta("speed", t.top_speed)
	var driver := TrafficDriver.new()
	driver.car = t
	driver.player = _car
	driver.kind = kind
	t.add_child(driver)
	_traffic.append(t)
	_drivers.append(driver)


## Pickups sit at fixed places, one lane each. Mostly fireballs, some hearts,
## and the odd shield (set the odds in settings.gd).
func _spawn_pickups() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Tracks.current().seed + 1
	var d := Settings.PICKUP_FIRST_AT
	while d < _race_length - 100.0:
		var roll := rng.randf()
		var kind := Pickup.Kind.TURBO
		if roll < Settings.SHIELD_CHANCE:
			kind = Pickup.Kind.SHIELD
		elif roll < Settings.SHIELD_CHANCE + Settings.MYSTERY_CHANCE:
			kind = Pickup.Kind.MYSTERY
		elif roll < Settings.SHIELD_CHANCE + Settings.MYSTERY_CHANCE + Settings.HEART_CHANCE:
			kind = Pickup.Kind.HEART
		var p := Pickup.new()
		add_child(p)
		var lane := rng.randi() % Settings.LANES
		var spot := _clear_spot_for_pickup(d, lane)
		p.setup(_track, spot.x, int(spot.y), kind)
		_pickups.append(p)
		d += Settings.PICKUP_SPACING


## Where an obstacle moving at `speed` must start so that a player driving the usual
## speed-up (TOP_SPEED_START to TOP_SPEED over the race) reaches it at distance `meet`.
func _start_for_meeting(meet: float, speed: float) -> float:
	if speed <= 0.0:
		return meet
	var a := Settings.TOP_SPEED_START
	var b := Settings.TOP_SPEED
	var time := meet / a
	if absf(b - a) > 0.01:
		var at_meet := lerpf(a, b, clampf(meet / _race_length, 0.0, 1.0))
		time = _race_length / (b - a) * log(at_meet / a)   # time to drive `meet` while speeding up
	return maxf(meet - speed * time, 0.0)


## Where, roughly, the player will meet this obstacle. Parked ones are where they start;
## moving ones are met earlier or later depending on how fast they go.
func _meeting_distance(t: Car) -> float:
	if t.has_meta("meet"):
		return t.get_meta("meet")
	var average_speed := (Settings.TOP_SPEED_START + Settings.TOP_SPEED) / 2.0
	var v: float = t.get_meta("speed", 0.0)
	return float(t.get_meta("start_distance")) * average_speed / maxf(average_speed - v, 5.0)


## Keep every pickup fair: no obstacle in the pickup's lane just before or after it
## (you couldn't grab it and still dodge). Try other lanes, then slide it down the road.
## Returns (distance, lane).
func _clear_spot_for_pickup(d: float, lane: int) -> Vector2:
	var meets: Array = []
	for t in _traffic:
		meets.append([_meeting_distance(t), int(t.get_meta("start_lane"))])
	for shift in 8:
		var dist := d + shift * 20.0
		var order: Array[int] = [lane]
		for i in Settings.LANES:
			if i != lane:
				order.append(i)
		for l in order:
			var free := true
			for m in meets:
				var gap: float = m[0] - dist
				if m[1] == l and gap > -12.0 and gap < 55.0:
					free = false
					break
			if free:
				return Vector2(dist, l)
	return Vector2(d, lane)


## A row of heart pictures under the info text.
func _make_heart_icons() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(16, 44)
	$HUD.add_child(row)
	for i in Settings.HEARTS:
		var icon := TextureRect.new()
		icon.texture = HEART_TEXTURE
		icon.custom_minimum_size = Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		_heart_icons.append(icon)


## Two small icons (shield bubble, turbo flame) that show while active, with seconds left.
func _make_status_icons() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(16, 84)
	row.add_theme_constant_override("separation", 24)
	$HUD.add_child(row)
	var shield := _make_status_icon(BUBBLE_TEXTURE)
	_shield_box = shield[0]
	_shield_label = shield[1]
	row.add_child(_shield_box)
	var turbo := _make_status_icon(FLAME_TEXTURE)
	_turbo_box = turbo[0]
	_turbo_label = turbo[1]
	row.add_child(_turbo_box)


func _make_status_icon(texture: Texture2D) -> Array:
	var box := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(36, 36)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(icon)
	var label := Label.new()
	box.add_child(label)
	box.visible = false
	return [box, label]


## Big lap counter and race clock in the top right corner.
func _make_top_right_label() -> void:
	_top_right = Label.new()
	_top_right.anchor_left = 1.0
	_top_right.anchor_right = 1.0
	_top_right.offset_left = -360.0
	_top_right.offset_right = -20.0
	_top_right.offset_top = 12.0
	_top_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_top_right.add_theme_font_size_override("font_size", 44)
	_top_right.add_theme_color_override("font_outline_color", Color.BLACK)
	_top_right.add_theme_constant_override("outline_size", 10)
	$HUD.add_child(_top_right)


## RACE AGAIN and MENU buttons for after the finish (so phones need no keyboard).
func _make_end_panel() -> void:
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -220.0
	box.offset_right = 220.0
	box.offset_top = -250.0
	box.offset_bottom = -24.0
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 12)
	box.visible = false
	$HUD.add_child(box)
	_end_panel = box
	_wait_label = Label.new()
	_wait_label.add_theme_font_size_override("font_size", 24)
	_wait_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_wait_label.add_theme_constant_override("outline_size", 8)
	_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_wait_label)
	_again_button = _end_button(box, "RACE AGAIN", _on_again)
	_leave_button = _end_button(box, "MENU", _on_leave)


## The results card: total time, personal best, hits and each lap (best lap in gold).
func _make_finish_card() -> void:
	_finish_card = PanelContainer.new()
	_finish_card.visible = false
	_finish_card.anchor_left = 0.5
	_finish_card.anchor_right = 0.5
	_finish_card.offset_left = -230.0
	_finish_card.offset_right = 230.0
	_finish_card.offset_top = 90.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.06, 0.16, 0.86)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(22)
	style.border_color = Color(1.0, 0.85, 0.2)
	style.set_border_width_all(3)
	_finish_card.add_theme_stylebox_override("panel", style)
	$HUD.add_child(_finish_card)


func _show_finish_card() -> void:
	for c in _finish_card.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_finish_card.add_child(box)
	_card_label(box, "FINISHED!", 54, Color(1.0, 0.85, 0.2))
	_card_label(box, Leaderboard.format_time(_time), 44, Color.WHITE)
	var best := _personal_best()
	if best < 0.0 or _time < best:
		_card_label(box, "NEW PERSONAL BEST!", 28, Color(0.4, 1.0, 0.5))
		_save_personal_best(_time)
	else:
		_card_label(box, "Your best: " + Leaderboard.format_time(best), 24, Color(0.75, 0.85, 1.0))
	var fastest: float = _lap_times.min() if not _lap_times.is_empty() else -1.0
	for i in _lap_times.size():
		var gold: bool = is_equal_approx(_lap_times[i], fastest)
		_card_label(box, "Lap %d    %s%s" % [i + 1, Leaderboard.format_time(_lap_times[i]), "   fastest" if gold else ""],
				26, Color(1.0, 0.85, 0.2) if gold else Color.WHITE)
	_card_label(box, "Hits: %d" % _hits, 24, Color(0.75, 0.85, 1.0))
	_finish_card.visible = true


func _card_label(parent: Control, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)


func _personal_best() -> float:
	var cfg := ConfigFile.new()
	if cfg.load("user://best.cfg") != OK:
		return -1.0
	return cfg.get_value("best", Tracks.current().id, -1.0)


func _save_personal_best(seconds: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://best.cfg")
	cfg.set_value("best", Tracks.current().id, seconds)
	cfg.save("user://best.cfg")


func _end_button(parent: Control, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # keys are handled elsewhere; this is for fingers and the mouse
	b.add_theme_font_size_override("font_size", 36)
	b.custom_minimum_size = Vector2(440, 76)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b
