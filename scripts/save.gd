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

## The player's best runs, highest first: [{score, meters, coins, world, level, date}].
const MAX_RUNS := 10
var runs: Array = []

var level: String = "medium"          # difficulty, a key of Catalog.LEVELS
var world: String = "meadow"
var worlds_owned: Array = ["meadow"]
var world_best: Dictionary = {}       # best metres, by _best_key()
var upgrades: Dictionary = {}         # upgrade id -> level 0..5
var skin: String = "classic"
var skins_owned: Array = ["classic"]
var second_chances: int = 0
var prizes_taken: Array = []          # leaderboard prizes already paid out, newest last

## The garden: the newest flowers in planting order, and how many of each ever grew.
const MAX_GARDEN := 60
var garden: Array = []
var flower_counts: Dictionary = {}

var vibration: bool = true
var battery_saver: bool = false
var tutorial_done: bool = false
var knows_perfect: bool = false       # has ever made a perfect bounce

var missions: Array = []              # [{kind, text, target, reward, progress, done}]
var missions_date: String = ""

var _path := PATH


## A phone or tablet, in the app or in a browser.
func on_phone() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


## Browsers on iPhones have no vibration.
func can_vibrate() -> bool:
	return on_phone() and not OS.has_feature("web_ios")


## Automated runs: screenshots, physics, store art and leaderboard tests.
func is_test_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--physics-test":
			return true
		for prefix in ["--autoshot=", "--promo=", "--scores-test=", "--features-test="]:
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
		tutorial_done = true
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
	vibration = bool(c.get_value("settings", "vibration", true))
	battery_saver = bool(c.get_value("settings", "battery_saver", false))
	# People who already play don't need the tutorial.
	tutorial_done = bool(c.get_value("player", "tutorial_done", games_played > 0))
	knows_perfect = bool(c.get_value("player", "knows_perfect", false))
	garden = c.get_value("garden", "flowers", [])
	flower_counts = c.get_value("garden", "counts", {})
	if not c.has_section("garden"):
		# First start with a garden: grow one from the best runs so far.
		for i in range(runs.size() - 1, -1, -1):
			plant(pick_flower(int(runs[i]["meters"]), str(runs[i]["world"])))
	level = str(c.get_value("settings", "level", "medium"))
	if not Catalog.LEVELS.has(level):
		level = "medium"
	world = str(c.get_value("shop", "world", "meadow"))
	worlds_owned = c.get_value("shop", "worlds_owned", ["meadow"])
	world_best = c.get_value("shop", "world_best", {})
	upgrades = c.get_value("shop", "upgrades", {})
	skin = str(c.get_value("shop", "skin", "classic"))
	skins_owned = c.get_value("shop", "skins_owned", ["classic"])
	second_chances = int(c.get_value("shop", "second_chances", 0))
	prizes_taken = c.get_value("shop", "prizes_taken", [])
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
	c.set_value("settings", "vibration", vibration)
	c.set_value("settings", "battery_saver", battery_saver)
	c.set_value("settings", "level", level)
	c.set_value("player", "tutorial_done", tutorial_done)
	c.set_value("player", "knows_perfect", knows_perfect)
	c.set_value("garden", "flowers", garden)
	c.set_value("garden", "counts", flower_counts)
	c.set_value("shop", "world", world)
	c.set_value("shop", "worlds_owned", worlds_owned)
	c.set_value("shop", "world_best", world_best)
	c.set_value("shop", "upgrades", upgrades)
	c.set_value("shop", "skin", skin)
	c.set_value("shop", "skins_owned", skins_owned)
	c.set_value("shop", "second_chances", second_chances)
	c.set_value("shop", "prizes_taken", prizes_taken)
	c.set_value("missions", "list", missions)
	c.set_value("missions", "date", missions_date)
	c.save(_path)


# ---------------- difficulty ----------------

func select_level(id: String) -> void:
	level = id
	save_data()


## Each level has its own best distance. Medium keeps the plain world id, which is
## what saves from before there were levels use.
func _best_key(id: String) -> String:
	return id if level == "medium" else id + ":" + level


## Best metres in a world on the chosen level.
func best_in(id: String) -> int:
	return int(world_best.get(_best_key(id), 0))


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
	if owns_skin(id) or Catalog.SKINS[id].has("prize") or not spend(int(Catalog.SKINS[id]["cost"])):
		return false
	skins_owned.append(id)
	skin = id
	save_data()
	return true


func select_skin(id: String) -> void:
	if owns_skin(id):
		skin = id
		save_data()


## Pays out a champion's prize, once: coins, and its skin. Returns true when the skin is new.
func take_prize(id: String, kind: String) -> bool:
	if prizes_taken.has(id):
		return false
	prizes_taken.append(id)
	prizes_taken = prizes_taken.slice(-100)
	var prize: Dictionary = Catalog.PRIZES[kind]
	var is_new := not owns_skin(prize["skin"])
	if is_new:
		skins_owned.append(prize["skin"])
		skin = prize["skin"]
	add_coins(int(prize["coins"]))
	return is_new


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


# ---------------- garden ----------------

## The flower a run earns, or "" when it was too short. A kind you have earned but
## never grown always comes first; after that it is usually your rarest.
func pick_flower(meters: int, in_world: String) -> String:
	var can: Array = []
	for id in Catalog.FLOWER_ORDER:
		var f: Dictionary = Catalog.FLOWERS[id]
		if meters >= int(f["min"]) and str(f.get("world", in_world)) == in_world:
			can.append(id)
	if can.is_empty():
		return ""
	can.sort_custom(func(a: String, b: String) -> bool: return int(Catalog.FLOWERS[a]["min"]) > int(Catalog.FLOWERS[b]["min"]))
	for id in can:
		if not flower_counts.has(id):
			return id
	return can[0] if randf() < 0.6 else can.pick_random()


## Adds a flower to the garden. Returns true when it is the first of its kind.
func plant(id: String) -> bool:
	if id == "":
		return false
	garden.append(id)
	if garden.size() > MAX_GARDEN:
		garden = garden.slice(-MAX_GARDEN)
	flower_counts[id] = int(flower_counts.get(id, 0)) + 1
	return int(flower_counts[id]) == 1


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


## Pays out the missions that a run completes, and returns them. Called while the run
## is still going, and once more when it is over: only then does progress towards the
## missions that need several runs count for good.
func finish_missions(stats: Dictionary, over: bool) -> Array:
	if over:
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
			"runs_day": p += 1 if over else 0
		if over or p >= int(m["target"]):
			m["progress"] = mini(p, int(m["target"]))
		if p >= int(m["target"]):
			m["done"] = true
			total_coins += int(m["reward"])
			finished.append(m)
	if not over and not finished.is_empty():
		save_data()
	return finished


# ---------------- runs ----------------

## Records a finished run. stats: coins, meters, bounces, powers.
## Returns {best, bonus, missions, world_best, place} (missions: those that only the
## end of the run completed; place: 1-10 in the
## player's own top 10, or 0).
func record_run(score: int, stats: Dictionary) -> Dictionary:
	var coins: int = int(stats["coins"])
	var meters: int = int(stats["meters"])
	games_played += 1
	var bonus := coin_bonus(coins)
	total_coins += coins + bonus
	best_distance = maxi(best_distance, meters)
	var wb := meters > best_in(world)
	if wb:
		world_best[_best_key(world)] = meters
	var is_best := score > best_score
	if is_best:
		best_score = score
	var place := _add_run({"score": score, "meters": meters, "coins": coins,
		"world": world, "level": level, "date": Time.get_date_string_from_system()})
	var done := finish_missions(stats, true)
	var flower := str(stats.get("flower", ""))
	var new_flower := plant(flower)
	save_data()
	coins_changed.emit(total_coins)
	return {"best": is_best, "bonus": bonus, "missions": done, "world_best": wb, "place": place,
		"flower": flower, "new_flower": new_flower}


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
