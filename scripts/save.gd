extends Node
## Persistent player data: scores, banked coins, the shop (worlds, upgrades,
## skins, boosts), daily missions and settings.

const Catalog := preload("res://scripts/catalog.gd")

const PATH := "user://save.cfg"
## Automated test runs use a throwaway file so they never touch real progress.
const TEST_PATH := "user://save_test.cfg"

signal coins_changed(total: int)

var best_score: int = 0
var best_distance: int = 0
var total_coins: int = 0
var muted: bool = false
var games_played: int = 0

## The player's best runs, highest first: [{score, meters, coins, world, date}].
const MAX_RUNS := 10
var runs: Array = []

var world: String = "meadow"
var worlds_owned: Array = ["meadow"]
var world_best: Dictionary = {}       # world id -> best metres
var upgrades: Dictionary = {}         # upgrade id -> level 0..5
var skin: String = "classic"
var skins_owned: Array = ["classic"]
var second_chances: int = 0

var missions: Array = []              # [{kind, text, target, reward, progress, done}]
var missions_date: String = ""

var _path := PATH


## Automated runs: screenshots, physics, store art and leaderboard tests.
func is_test_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--physics-test":
			return true
		for prefix in ["--autoshot=", "--promo=", "--scores-test="]:
			if a.begins_with(prefix):
				return true
	return false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var test_coins := -1
	if is_test_run():
		_path = TEST_PATH
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--coins="):
			test_coins = int(a.substr(8))
	if _path == TEST_PATH:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
		if test_coins >= 0:
			total_coins = test_coins
	else:
		load_data()
	ensure_missions()


func load_data() -> void:
	var c := ConfigFile.new()
	if c.load(_path) != OK:
		return
	best_score = int(c.get_value("player", "best_score", 0))
	best_distance = int(c.get_value("player", "best_distance", 0))
	total_coins = int(c.get_value("player", "total_coins", 0))
	games_played = int(c.get_value("player", "games_played", 0))
	runs = c.get_value("player", "runs", [])
	if runs.is_empty() and best_score > 0:
		# Saves from before the high score list only remember the best score.
		runs.append({"score": best_score, "meters": -1, "coins": -1, "world": "", "date": ""})
	muted = bool(c.get_value("settings", "muted", false))
	world = str(c.get_value("shop", "world", "meadow"))
	worlds_owned = c.get_value("shop", "worlds_owned", ["meadow"])
	world_best = c.get_value("shop", "world_best", {})
	upgrades = c.get_value("shop", "upgrades", {})
	skin = str(c.get_value("shop", "skin", "classic"))
	skins_owned = c.get_value("shop", "skins_owned", ["classic"])
	second_chances = int(c.get_value("shop", "second_chances", 0))
	missions = c.get_value("missions", "list", [])
	missions_date = str(c.get_value("missions", "date", ""))
	# Guard against stale or hand-edited data.
	if not Catalog.WORLDS.has(world) or not worlds_owned.has(world):
		world = "meadow"
	if not Catalog.SKINS.has(skin) or not skins_owned.has(skin):
		skin = "classic"
	if not worlds_owned.has("meadow"):
		worlds_owned.append("meadow")
	if not skins_owned.has("classic"):
		skins_owned.append("classic")


func save_data() -> void:
	var c := ConfigFile.new()
	c.set_value("player", "best_score", best_score)
	c.set_value("player", "best_distance", best_distance)
	c.set_value("player", "total_coins", total_coins)
	c.set_value("player", "games_played", games_played)
	c.set_value("player", "runs", runs)
	c.set_value("settings", "muted", muted)
	c.set_value("shop", "world", world)
	c.set_value("shop", "worlds_owned", worlds_owned)
	c.set_value("shop", "world_best", world_best)
	c.set_value("shop", "upgrades", upgrades)
	c.set_value("shop", "skin", skin)
	c.set_value("shop", "skins_owned", skins_owned)
	c.set_value("shop", "second_chances", second_chances)
	c.set_value("missions", "list", missions)
	c.set_value("missions", "date", missions_date)
	c.save(_path)


# ---------------- shop ----------------

## Takes coins if the player has enough. Returns false (and spends nothing) otherwise.
func spend(amount: int) -> bool:
	if amount < 0 or total_coins < amount:
		return false
	total_coins -= amount
	save_data()
	coins_changed.emit(total_coins)
	return true


func add_coins(amount: int) -> void:
	total_coins += amount
	save_data()
	coins_changed.emit(total_coins)


func upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))


func buy_upgrade(id: String) -> bool:
	var lvl := upgrade_level(id)
	if lvl >= Catalog.MAX_LEVEL:
		return false
	if not spend(Catalog.upgrade_cost(id, lvl)):
		return false
	upgrades[id] = lvl + 1
	save_data()
	return true


func owns_world(id: String) -> bool:
	return worlds_owned.has(id)


func buy_world(id: String) -> bool:
	if owns_world(id) or not spend(int(Catalog.WORLDS[id]["cost"])):
		return false
	worlds_owned.append(id)
	world = id
	save_data()
	return true


func select_world(id: String) -> void:
	if owns_world(id):
		world = id
		save_data()


func owns_skin(id: String) -> bool:
	return skins_owned.has(id)


func buy_skin(id: String) -> bool:
	if owns_skin(id) or not spend(int(Catalog.SKINS[id]["cost"])):
		return false
	skins_owned.append(id)
	skin = id
	save_data()
	return true


func select_skin(id: String) -> void:
	if owns_skin(id):
		skin = id
		save_data()


func buy_second_chance() -> bool:
	if second_chances >= Catalog.SECOND_CHANCE_MAX or not spend(Catalog.SECOND_CHANCE_COST):
		return false
	second_chances += 1
	save_data()
	return true


func use_second_chance() -> bool:
	if second_chances <= 0:
		return false
	second_chances -= 1
	save_data()
	return true


# ---------------- upgrade effects ----------------

func vine_bonus() -> float:
	return 40.0 * upgrade_level("vine_len")


func power_mul() -> float:
	return 1.0 + 0.15 * upgrade_level("power_time")


func coin_bonus(coins: int) -> int:
	return int(round(coins * 0.1 * upgrade_level("coin_bonus")))


# ---------------- daily missions ----------------

func ensure_missions() -> void:
	var today := Time.get_date_string_from_system()
	if missions_date == today and missions.size() == Catalog.MISSIONS_PER_DAY:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("dandy-" + today)
	var pool: Array = range(Catalog.MISSION_TYPES.size())
	missions = []
	for i in Catalog.MISSIONS_PER_DAY:
		var pick: int = pool.pop_at(rng.randi() % pool.size())
		var t: Dictionary = Catalog.MISSION_TYPES[pick]
		var tier := rng.randi_range(0, 2)
		missions.append({
			"kind": t["kind"],
			"text": t["text"] % t["targets"][tier],
			"target": t["targets"][tier],
			"reward": t["rewards"][tier],
			"progress": 0,
			"done": false,
		})
	missions_date = today
	save_data()


## Updates mission progress with one run's stats and pays out any that just
## finished. Returns the missions completed by this run.
func _apply_missions(stats: Dictionary) -> Array:
	ensure_missions()
	var finished: Array = []
	for m in missions:
		if m["done"]:
			continue
		var p: int = int(m["progress"])
		match str(m["kind"]):
			"coins_run": p = maxi(p, int(stats["coins"]))
			"dist_run": p = maxi(p, int(stats["meters"]))
			"bounces_run": p = maxi(p, int(stats["bounces"]))
			"coins_day": p += int(stats["coins"])
			"powers_day": p += int(stats["powers"])
			"runs_day": p += 1
		m["progress"] = mini(p, int(m["target"]))
		if p >= int(m["target"]):
			m["done"] = true
			total_coins += int(m["reward"])
			finished.append(m)
	return finished


# ---------------- runs ----------------

## Records a finished run. stats: coins, meters, bounces, powers.
## Returns {best, bonus, missions, world_best, place} (place: 1-10 in the
## player's own top 10, or 0).
func record_run(score: int, stats: Dictionary) -> Dictionary:
	var coins: int = int(stats["coins"])
	var meters: int = int(stats["meters"])
	games_played += 1
	var bonus := coin_bonus(coins)
	total_coins += coins + bonus
	best_distance = maxi(best_distance, meters)
	var wb := meters > int(world_best.get(world, 0))
	if wb:
		world_best[world] = meters
	var is_best := score > best_score
	if is_best:
		best_score = score
	var place := _add_run({"score": score, "meters": meters, "coins": coins,
		"world": world, "date": Time.get_date_string_from_system()})
	var done := _apply_missions(stats)
	save_data()
	coins_changed.emit(total_coins)
	return {"best": is_best, "bonus": bonus, "missions": done, "world_best": wb, "place": place}


func _add_run(run: Dictionary) -> int:
	if int(run["score"]) <= 0:
		return 0
	var i := 0
	while i < runs.size() and int(runs[i]["score"]) >= int(run["score"]):
		i += 1
	if i >= MAX_RUNS:
		return 0
	runs.insert(i, run)
	runs.resize(mini(runs.size(), MAX_RUNS))
	return i + 1
