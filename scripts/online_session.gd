class_name OnlineSession
extends Node
## One online race room, seen from one player's game.
## It sits on top of NetRoom (which only moves messages) and adds the rules:
##   - the player who CREATES the room is the host and keeps the guest list
##   - guests say "hello", the host answers with the full roster
##   - the host sends "start"; everyone counts down and races
##   - during the race everybody sends their car's distance, lane position and
##     speed about ten times a second, and all games draw the others from that
## Nobody's car can touch anyone else's. Each game runs its own traffic from the
## same fixed seed, so everyone drives the same road.

signal roster_changed
signal start_received
signal failed(reason: String)
signal track_mismatch(track_id: String)   # the host's room is on a different track

const MAX_PLAYERS := 4
const STATE_EVERY := 0.1      # seconds between position messages
const GONE_AFTER := 6.0       # no news for this long = the player left
const CODE_LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"

var my_id := ""
var my_name := "AAA"
var code := ""
var is_host := false
var race_started := false
var track_id := ""
var in_room := false              # the host accepted us (or we are the host)
var order: Array[String] = []     # player ids; the host is first
var players := {}                 # id -> {name, d, l, s, finish, seen}

var _room: NetRoom
var _waited := 0.0
var _hello_in := 0.0
var _done := false


static func make_code() -> String:
	var c := ""
	for i in 4:
		c += CODE_LETTERS[randi() % CODE_LETTERS.length()]
	return c


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func open(room_code: String, player_name: String, host: bool) -> void:
	code = room_code.to_upper()
	my_name = player_name
	is_host = host
	track_id = Tracks.current().id
	my_id = "%08x" % randi()
	_room = NetRoom.new()
	add_child(_room)
	_room.joined.connect(_on_joined)
	_room.message.connect(_on_message)
	_room.closed.connect(_fail)
	_room.join_room(code)


func leave() -> void:
	if _room != null and _room.is_joined:
		_room.send("bye", {"i": my_id})
	_done = true
	if _room != null:
		_room.leave()


func _fail(reason: String) -> void:
	if _done:
		return
	_done = true
	if _room != null:
		_room.leave()
	failed.emit(reason)


func _new_player(player_name: String) -> Dictionary:
	return {"name": player_name, "d": 0.0, "l": 0.0, "s": 0.0, "finish": -1.0, "seen": now()}


func _on_joined() -> void:
	if is_host:
		order = [my_id]
		players[my_id] = _new_player(my_name)
		in_room = true
		roster_changed.emit()


func _process(delta: float) -> void:
	if _done or is_host or in_room or _room == null or not _room.is_joined:
		return
	# Guest: keep saying hello until the host puts us on the roster.
	_waited += delta
	_hello_in -= delta
	if _hello_in <= 0.0:
		_hello_in = 1.0
		_room.send("hello", {"i": my_id, "n": my_name})
	if _waited > 4.0:
		_fail("Room not found. Check the code.")


func _on_message(event: String, data: Dictionary) -> void:
	if _done:
		return
	match event:
		"hello":
			if is_host:
				_host_hello(data)
		"roster":
			if not is_host:
				_apply_roster(data)
		"reject":
			if data.get("i", "") == my_id:
				_fail(str(data.get("why", "Can't join this room.")))
		"start":
			if not is_host and in_room:
				_begin_race()   # also used for a rematch in the same room
		"state":
			var p: Dictionary = players.get(data.get("i", ""), {})
			if not p.is_empty():
				p["d"] = float(data.get("d", 0.0))
				p["l"] = float(data.get("l", 0.0))
				p["s"] = float(data.get("s", 0.0))
				p["seen"] = now()
		"finish":
			var p: Dictionary = players.get(data.get("i", ""), {})
			if not p.is_empty():
				p["finish"] = float(data.get("t", 0.0))
				p["seen"] = now()
		"bye":
			_on_bye(str(data.get("i", "")))


func _host_hello(data: Dictionary) -> void:
	var id := str(data.get("i", ""))
	if id == "":
		return
	if not players.has(id):
		if race_started:
			_room.send("reject", {"i": id, "why": "That race has already started."})
			return
		if order.size() >= MAX_PLAYERS:
			_room.send("reject", {"i": id, "why": "That room is full (4 players)."})
			return
		order.append(id)
		players[id] = _new_player(str(data.get("n", "???")))
		roster_changed.emit()
	_send_roster()


func _send_roster() -> void:
	var list := []
	for id in order:
		list.append([id, players[id]["name"]])
	_room.send("roster", {"list": list, "track": track_id})


func _apply_roster(data: Dictionary) -> void:
	if race_started:
		return
	var list: Array = data.get("list", [])
	var ids: Array[String] = []
	for entry in list:
		ids.append(str(entry[0]))
	if not ids.has(my_id):
		return
	track_id = str(data.get("track", Tracks.current().id))
	if track_id != Tracks.current().id:
		track_mismatch.emit(track_id)
		return
	for entry in list:
		var id := str(entry[0])
		if not players.has(id):
			players[id] = _new_player(str(entry[1]))
		else:
			players[id]["name"] = str(entry[1])
	for id in players.keys():
		if not ids.has(id):
			players.erase(id)
	order = ids
	in_room = true
	roster_changed.emit()


func _on_bye(id: String) -> void:
	if not players.has(id):
		return
	if race_started:
		players[id]["seen"] = -1000.0   # counts as gone
	elif order.size() > 0 and order[0] == id:
		_fail("The host left the room.")
	elif is_host:
		order.erase(id)
		players.erase(id)
		_send_roster()
		roster_changed.emit()


## Host only: tell everybody to start counting down. (After a race this is a rematch.)
func start_race() -> void:
	if not is_host:
		return
	_room.send("start", {})
	_begin_race()


func _begin_race() -> void:
	race_started = true
	for id in players:
		players[id]["seen"] = now()
		players[id]["finish"] = -1.0
		players[id]["d"] = 0.0
		players[id]["s"] = 0.0
	start_received.emit()


## Called about ten times a second during the race.
func send_state(distance: float, lateral: float, speed: float) -> void:
	if not in_room or _done:
		return
	var me: Dictionary = players[my_id]
	me["d"] = distance
	me["seen"] = now()
	_room.send("state", {"i": my_id, "d": snappedf(distance, 0.01),
			"l": snappedf(lateral, 0.01), "s": snappedf(speed, 0.1)})


func send_finish(race_time: float) -> void:
	if not in_room or _done:
		return
	players[my_id]["finish"] = race_time
	_room.send("finish", {"i": my_id, "t": race_time})


func is_gone(id: String) -> bool:
	var p: Dictionary = players[id]
	return id != my_id and p["finish"] < 0.0 and now() - float(p["seen"]) > GONE_AFTER


## Player ids from first place to last. Finishers come first, by time,
## then everyone else by how far they have driven. Players who left are left out.
func standings() -> Array:
	var ids: Array = []
	for id in order:
		if not is_gone(id):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var pa: Dictionary = players[a]
		var pb: Dictionary = players[b]
		var fa: bool = pa["finish"] >= 0.0
		var fb: bool = pb["finish"] >= 0.0
		if fa and fb:
			return pa["finish"] < pb["finish"]
		if fa != fb:
			return fa
		return pa["d"] > pb["d"])
	return ids
