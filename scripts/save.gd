extends Node
## Persistent player data: best score, banked coins, settings.

const PATH := "user://save.cfg"

var best_score: int = 0
var best_distance: int = 0
var total_coins: int = 0
var muted: bool = false
var games_played: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_data()


func load_data() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	best_score = int(c.get_value("player", "best_score", 0))
	best_distance = int(c.get_value("player", "best_distance", 0))
	total_coins = int(c.get_value("player", "total_coins", 0))
	games_played = int(c.get_value("player", "games_played", 0))
	muted = bool(c.get_value("settings", "muted", false))


func save_data() -> void:
	var c := ConfigFile.new()
	c.set_value("player", "best_score", best_score)
	c.set_value("player", "best_distance", best_distance)
	c.set_value("player", "total_coins", total_coins)
	c.set_value("player", "games_played", games_played)
	c.set_value("settings", "muted", muted)
	c.save(PATH)


## Records a finished run. Returns true when it is a new best score.
func record_run(score: int, distance: int, coins: int) -> bool:
	games_played += 1
	total_coins += coins
	best_distance = maxi(best_distance, distance)
	var is_best := score > best_score
	if is_best:
		best_score = score
	save_data()
	return is_best
