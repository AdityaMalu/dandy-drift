extends Node
## Online leaderboard client. Everything here is opt-in: nothing about the player
## is sent until they pick a name and tap JOIN. The server lives in server/.

const Catalog := preload("res://scripts/catalog.gd")

## Address of the deployed leaderboard (see server/README.md).
## Empty = the game has no online scores and never touches the network.
const SERVER_URL := "https://dandy-drift-leaderboard.dandydrift.workers.dev"

const PATH := "user://online.cfg"
const TEST_PATH := "user://online_test.cfg"
const NAME_MAX := 16
const MAX_AGE_S := 14 * 86400

signal changed

var player_name := ""
var url := SERVER_URL
var busy := 0              # requests waiting for an answer

var _secret := ""          # proves these scores are ours; only its hash is stored online
var _pending := {}         # world id -> best run not sent yet {level, meters, coins, seconds, at}
var _path := PATH


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var test := Save.is_test_run()
	if test:
		_path = TEST_PATH
		url = ""
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	if test or OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--server="):
				url = a.substr(9)
	var c := ConfigFile.new()
	if c.load(_path) == OK:
		_secret = str(c.get_value("online", "secret", ""))
		player_name = str(c.get_value("online", "name", ""))
		_pending = c.get_value("online", "pending", {})


func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("online", "secret", _secret)
	c.set_value("online", "name", player_name)
	c.set_value("online", "pending", _pending)
	c.save(_path)


func available() -> bool:
	return url != ""


func joined() -> bool:
	return available() and player_name != ""


func random_name() -> String:
	var a := ["Breezy", "Sunny", "Fluffy", "Windy", "Merry", "Misty", "Lucky", "Cosy"]
	var b := ["Clover", "Poppy", "Daisy", "Fern", "Willow", "Tulip", "Maple", "Petal"]
	return "%s %s %d" % [a.pick_random(), b.pick_random(), randi_range(10, 99)]


# ---------------- actions ----------------

## Joins the leaderboard, or renames. Returns {ok, error}.
func set_player_name(new_name: String) -> Dictionary:
	if _secret == "":
		_secret = Crypto.new().generate_random_bytes(32).hex_encode()
		_save()
	var r := await _request(HTTPClient.METHOD_POST, "/v1/player", {"name": new_name})
	if r["ok"]:
		player_name = str(r["name"])
		_save()
		changed.emit()
	return r


## Remembers a finished run until it has been sent. Only the best unsent run in
## each world is kept, so playing offline loses nothing that would rank.
func keep_run(world: String, level: String, meters: int, coins: int, bonus: int, seconds: int, score: int) -> void:
	var old: Dictionary = _pending.get(world, {})
	if not old.is_empty() and _age(old) <= MAX_AGE_S and int(old["score"]) >= score:
		return
	_pending[world] = {"level": level, "meters": meters, "coins": coins, "bonus": bonus, "seconds": seconds, "score": score,
		"at": int(Time.get_unix_time_from_system())}
	_save()


## Sends the kept run for one world. Returns the server's answer, which includes
## this week's board, or {ok = false, error}.
func send_run(world: String) -> Dictionary:
	var run: Dictionary = _pending.get(world, {})
	if run.is_empty() or not joined():
		return {"ok": false, "error": "nothing"}
	if _age(run) > MAX_AGE_S:
		_forget(world, run)
		return {"ok": false, "error": "nothing"}
	var r := await _request(HTTPClient.METHOD_POST, "/v1/score", {"world": world, "level": run.get("level", "medium"),
		"meters": run["meters"], "coins": run["coins"], "bonus": run.get("bonus", 0), "seconds": run["seconds"], "age": _age(run)})
	if r["ok"] or r["error"] in ["impossible_run", "bad_run", "bad_world"]:
		_forget(world, run)
	elif r["error"] == "join_first":
		player_name = ""  # the server no longer knows this player
		_save()
		changed.emit()
	return r


func send_all() -> void:
	for world in _pending.keys():
		await send_run(world)


func board(world: String, period: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_GET, "/v1/board?world=%s&period=%s" % [world, period])


## Champion prizes this player has won and not collected: [{id, kind, date, score}].
func prizes() -> Array:
	if not joined():
		return []
	var r := await _request(HTTPClient.METHOD_GET, "/v1/rewards")
	if not r["ok"]:
		return []
	var fresh: Array = []
	var seen: Array = []
	for p in r["rewards"]:
		if Save.prizes_taken.has(str(p["id"])):
			seen.append(str(p["id"]))  # paid out before, but the server didn't hear about it
		elif Catalog.PRIZES.has(str(p["kind"])):
			fresh.append(p)
	if not seen.is_empty():
		take_prizes(seen)
	return fresh


func take_prizes(ids: Array) -> void:
	await _request(HTTPClient.METHOD_POST, "/v1/rewards", {"ids": ids})


func report(pid: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/v1/report", {"pid": pid})


## Deletes the player's name and scores from the server, and forgets them here.
func leave() -> Dictionary:
	var r := await _request(HTTPClient.METHOD_DELETE, "/v1/player")
	if r["ok"]:
		_secret = ""
		player_name = ""
		_pending = {}
		_save()
		changed.emit()
	return r


# ---------------- helpers ----------------

func _age(run: Dictionary) -> int:
	return maxi(int(Time.get_unix_time_from_system()) - int(run["at"]), 0)


## Drops a kept run, unless a newer one replaced it while it was being sent.
func _forget(world: String, run: Dictionary) -> void:
	if is_same(_pending.get(world), run):
		_pending.erase(world)
		_save()


func _request(method: int, path: String, data = null) -> Dictionary:
	if not available():
		return {"ok": false, "error": "offline"}
	var http := HTTPRequest.new()
	http.timeout = 8.0
	# So a low frame rate can't slow the request down. The browser does this by itself.
	http.use_threads = not OS.has_feature("web")
	http.body_size_limit = 65536
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if _secret != "":
		headers.append("Authorization: Bearer " + _secret)
	if http.request(url + path, headers, method, "" if data == null else JSON.stringify(data)) != OK:
		http.queue_free()
		return {"ok": false, "error": "offline"}
	busy += 1
	var res: Array = await http.request_completed
	busy -= 1
	http.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "error": "offline"}
	var parsed = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	var out: Dictionary = parsed if parsed is Dictionary else {"error": "server_error"}
	out["ok"] = int(res[1]) == 200 and not out.has("error")
	if not out["ok"] and not out.has("error"):
		out["error"] = "server_error"
	return out


static func explain(error: String) -> String:
	match error:
		"offline": return "Can't reach the leaderboard. Are you online?"
		"name_length": return "Use 3 to 16 characters."
		"name_invalid": return "Use letters A-Z, numbers, spaces, - and _ only."
		"name_blocked": return "Please pick a different name."
		"name_taken": return "That name is taken. Try another!"
		"slow_down", "too_fast": return "Too many tries. Wait a minute."
	return "The leaderboard had a problem. Try again later."
