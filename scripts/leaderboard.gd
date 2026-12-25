class_name Leaderboard
extends Node
## Talks to the online score table (Supabase). It only sends and fetches
## scores; other scripts decide when and show the results.
## Everything is "fire and forget": call fetch() or submit(), then listen
## for the signal that says how it went.

signal scores_loaded(rows: Array)   # rows: [{initials, race_time, best_lap}, ...] best first
signal scores_failed
signal score_sent(ok: bool)

var last_error := ""   # a short reason for the latest failure, shown to help find problems


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep working while the game is paused


func is_configured() -> bool:
	return Settings.LEADERBOARD_URL != "" and Settings.LEADERBOARD_KEY != ""


## Ask for the best scores on a track.
func fetch(track: String) -> void:
	var url := "%s/rest/v1/scores?track=eq.%s&select=initials,race_time,best_lap&order=race_time.asc&limit=%d" % [
		Settings.LEADERBOARD_URL, track.uri_encode(), Settings.LEADERBOARD_ROWS]
	var request := _new_request()
	request.request_completed.connect(_on_fetch_done.bind(request))
	var started := request.request(url, _headers())
	if started != OK:
		request.queue_free()
		last_error = "could not start request (%d)" % started
		scores_failed.emit()


## Send a finished race. Times are rounded to hundredths of a second.
func submit(track: String, initials: String, race_time: float, best_lap: float) -> void:
	var body := JSON.stringify({
		"track": track,
		"initials": initials,
		"race_time": snappedf(race_time, 0.01),
		"best_lap": snappedf(best_lap, 0.01),
	})
	var request := _new_request()
	request.request_completed.connect(_on_submit_done.bind(request))
	var headers := _headers()
	headers.append("Content-Type: application/json")
	headers.append("Prefer: return=minimal")
	var started := request.request(Settings.LEADERBOARD_URL + "/rest/v1/scores", headers, HTTPClient.METHOD_POST, body)
	if started != OK:
		request.queue_free()
		last_error = "could not start request (%d)" % started
		score_sent.emit(false)


## 83.456 -> "1:23.46"
static func format_time(seconds: float) -> String:
	return "%d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60.0)]


## Plain-words reason for a failed request, e.g. "can't connect (result 2, code 0)".
func _describe(result: int, code: int) -> String:
	var words := {
		HTTPRequest.RESULT_CANT_CONNECT: "can't connect",
		HTTPRequest.RESULT_CANT_RESOLVE: "can't find the server",
		HTTPRequest.RESULT_CONNECTION_ERROR: "connection error",
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: "secure connection failed",
		HTTPRequest.RESULT_NO_RESPONSE: "no response",
		HTTPRequest.RESULT_TIMEOUT: "timed out",
		HTTPRequest.RESULT_REQUEST_FAILED: "request failed",
	}
	var what: String = words.get(result, "server said no" if result == HTTPRequest.RESULT_SUCCESS else "error")
	return "%s (result %d, code %d)" % [what, result, code]


func _new_request() -> HTTPRequest:
	var request := HTTPRequest.new()
	request.timeout = 10.0
	# In a browser, the browser already unpacks compressed replies. If Godot tried
	# to unpack them again too, the request would fail, so Godot must not ask for gzip.
	request.accept_gzip = false
	add_child(request)
	return request


func _headers() -> PackedStringArray:
	return PackedStringArray(["apikey: " + Settings.LEADERBOARD_KEY])


func _on_fetch_done(result: int, code: int, _headers_in: PackedStringArray, body: PackedByteArray, request: HTTPRequest) -> void:
	request.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		last_error = _describe(result, code)
		scores_failed.emit()
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if data is Array:
		scores_loaded.emit(data)
	else:
		last_error = "unexpected reply"
		scores_failed.emit()


func _on_submit_done(result: int, code: int, _headers_in: PackedStringArray, _body: PackedByteArray, request: HTTPRequest) -> void:
	request.queue_free()
	var ok := result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	if not ok:
		last_error = _describe(result, code)
	score_sent.emit(ok)
