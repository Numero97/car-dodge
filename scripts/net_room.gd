class_name NetRoom
extends Node
## A shared "room" that several players' games can talk through.
## It uses Supabase Realtime, which relays small messages between browsers
## over a WebSocket. Anything one player sends with send() arrives at every
## other player in the same room as the message signal.
##
## Messages are plain Dictionaries, for example send("state", {"d": 123.4}).

signal joined                                    # we are in the room
signal message(event: String, data: Dictionary)  # something arrived from another player
signal closed(reason: String)                    # the connection dropped or failed

const HEARTBEAT_SECONDS := 20.0

var is_joined := false

var _socket := WebSocketPeer.new()
var _topic := ""
var _ref := 0
var _join_ref := ""
var _heartbeat_left := HEARTBEAT_SECONDS
var _was_open := false
var _active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep working under menus and pauses


## Connect and join the room with this code (for example "ABCD").
func join_room(code: String) -> void:
	_topic = "realtime:car-dodge-" + code.to_lower()
	var url := "%s/realtime/v1/websocket?apikey=%s&vsn=1.0.0" % [
		Settings.LEADERBOARD_URL.replace("https://", "wss://"), Settings.LEADERBOARD_KEY]
	var err := _socket.connect_to_url(url)
	if err != OK:
		closed.emit("could not start connection (%d)" % err)
		return
	_active = true


func leave() -> void:
	_active = false
	is_joined = false
	_socket.close()


## Send something to everyone else in the room.
func send(event: String, data: Dictionary) -> void:
	if not is_joined:
		return
	_push(_topic, "broadcast", {"type": "broadcast", "event": event, "payload": data})


func _process(delta: float) -> void:
	if not _active:
		return
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _was_open:
				_was_open = true
				_send_join()
			while _socket.get_available_packet_count() > 0:
				_handle(_socket.get_packet().get_string_from_utf8())
			_heartbeat_left -= delta
			if _heartbeat_left <= 0.0:
				_heartbeat_left = HEARTBEAT_SECONDS
				_push("phoenix", "heartbeat", {})
		WebSocketPeer.STATE_CLOSED:
			_active = false
			is_joined = false
			closed.emit("connection closed (%d)" % _socket.get_close_code())


func _send_join() -> void:
	_join_ref = str(_ref + 1)
	_push(_topic, "phx_join", {
		"config": {
			"broadcast": {"ack": false, "self": false},
			"presence": {"key": ""},
			"private": false,
		},
		"access_token": Settings.LEADERBOARD_KEY,
	})


func _push(topic: String, event: String, payload: Dictionary) -> void:
	_ref += 1
	var packet := {"topic": topic, "event": event, "payload": payload, "ref": str(_ref)}
	_socket.send_text(JSON.stringify(packet))


func _handle(text: String) -> void:
	var packet = JSON.parse_string(text)
	if not packet is Dictionary:
		return
	var event: String = packet.get("event", "")
	var payload = packet.get("payload", {})
	match event:
		"phx_reply":
			if packet.get("topic", "") == _topic and not is_joined:
				if payload is Dictionary and payload.get("status", "") == "ok":
					is_joined = true
					joined.emit()
				else:
					closed.emit("could not join the room: %s" % str(payload))
		"phx_error", "phx_close":
			if packet.get("topic", "") == _topic:
				closed.emit("room closed (%s)" % event)
		"broadcast":
			if payload is Dictionary and payload.get("type", "") == "broadcast":
				var data = payload.get("payload", {})
				message.emit(str(payload.get("event", "")), data if data is Dictionary else {})
