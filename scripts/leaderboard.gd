class_name Leaderboard
extends Node
## Talks to the online score table (Supabase). It only sends and fetches
## scores; other scripts decide when and show the results.
## Everything is "fire and forget": call fetch() or submit(), then listen
## for the signal that says how it went.

signal scores_loaded(rows: Array)   # rows: [{initials, race_time, best_lap}, ...] best first
signal scores_failed
signal score_sent(ok: bool)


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
	if request.request(url, _headers()) != OK:
		request.queue_free()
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
	if request.request(Settings.LEADERBOARD_URL + "/rest/v1/scores", headers, HTTPClient.METHOD_POST, body) != OK:
		request.queue_free()
		score_sent.emit(false)


## 83.456 -> "1:23.46"
static func format_time(seconds: float) -> String:
	return "%d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60.0)]


func _new_request() -> HTTPRequest:
	var request := HTTPRequest.new()
	request.timeout = 10.0
	add_child(request)
	return request


func _headers() -> PackedStringArray:
	return PackedStringArray(["apikey: " + Settings.LEADERBOARD_KEY])


func _on_fetch_done(result: int, code: int, _headers_in: PackedStringArray, body: PackedByteArray, request: HTTPRequest) -> void:
	request.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		scores_failed.emit()
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if data is Array:
		scores_loaded.emit(data)
	else:
		scores_failed.emit()


func _on_submit_done(result: int, code: int, _headers_in: PackedStringArray, _body: PackedByteArray, request: HTTPRequest) -> void:
	request.queue_free()
	score_sent.emit(result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300)
