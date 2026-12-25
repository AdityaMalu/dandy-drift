extends RefCounted
## Everything coins can buy: worlds, upgrades, skins and boosts, plus the
## daily mission templates. Pure data; Save keeps what the player owns.

const LEVEL_ORDER := ["easy", "medium", "hard"]

## Difficulty. Medium is the original game. pace speeds up or slows down everything in
## a run together, so bounces keep their shape and only the time to react changes.
## points must match LEVELS in server/src/worker.js.
const LEVELS := {
	"easy": {
		"name": "Easy",
		"pace": 0.8,
		"ramp": 0.7,              # times the usual speed-up per metre
		"danger": 0.6,            # times the usual number of critters and spikes
		"points": 50,             # percent of the usual score
		"note": "half points",
	},
	"medium": {"name": "Medium", "pace": 1.0, "ramp": 1.0, "danger": 1.0, "points": 100, "note": ""},
	"hard": {"name": "Hard", "pace": 1.2, "ramp": 1.5, "danger": 1.3, "points": 200, "note": "double points"},
}

const WORLD_ORDER := ["meadow", "seaside", "snowy", "desert", "candy", "moon"]

## Each world: name, price, tagline, and the gameplay twist values game.gd reads.
const WORLDS := {
	"meadow": {
		"name": "Sunny Meadow",
		"cost": 0,
		"tagline": "Where every drift begins.",
		"ceiling_add": 0.0,       # pixels added to the sky ceiling (lower sky)
		"bounce_mul": 1.0,        # vine bounce strength multiplier
		"vine_life": 0.0,         # seconds a finished vine lasts (0 = until used)
		"breeze": false,          # sea breezes that push Dandy back and forth
		"snow": false,
	},
	"seaside": {
		"name": "Seaside Cliffs",
		"cost": 600,
		"tagline": "Sea breezes push you back and forth!",
		"ceiling_add": 0.0,
		"bounce_mul": 1.0,
		"vine_life": 0.0,
		"breeze": true,
		"snow": false,
	},
	"snowy": {
		"name": "Snowy Peaks",
		"cost": 1500,
		"tagline": "Icy vines: extra bouncy, but they crack fast.",
		"ceiling_add": 70.0,
		"bounce_mul": 1.12,
		"vine_life": 1.6,
		"breeze": false,
		"snow": true,
	},
	"desert": {
		"name": "Sunset Dunes",
		"cost": 2200,
		"tagline": "Ride the warm air up into the sky!",
		"ceiling_add": 0.0,
		"bounce_mul": 1.0,
		"vine_life": 0.0,
		"breeze": false,
		"snow": false,
		"thermals": true,         # columns of rising warm air
	},
	"candy": {
		"name": "Candy Hills",
		"cost": 3200,
		"tagline": "Soft cake: your first fall just bounces.",
		"ceiling_add": 0.0,
		"bounce_mul": 1.0,
		"vine_life": 0.0,
		"breeze": false,
		"snow": false,
		"soft_ground": true,      # the ground saves Dandy once a run
	},
	"moon": {
		"name": "Moonlit Vale",
		"cost": 4500,
		"tagline": "Low gravity: float beneath the stars.",
		"ceiling_add": 0.0,
		"bounce_mul": 0.88,
		"vine_life": 0.0,
		"breeze": false,
		"snow": false,
		"gravity_mul": 0.68,
	},
}

## Permanent upgrades: 5 levels each.
const UPGRADE_ORDER := ["vine_len", "power_time", "coin_bonus"]
const UPGRADES := {
	"vine_len": {
		"name": "Longer Vines",
		"desc": "Draw longer vines.",
		"per_level": "+40 px",
		"costs": [120, 250, 450, 750, 1200],
		"icon": "res://assets/world/plant.png",
	},
	"power_time": {
		"name": "Power-up Time",
		"desc": "Gust and magnet last longer.",
		"per_level": "+15%",
		"costs": [150, 300, 500, 800, 1300],
		"icon": "res://assets/items/powerup_wings.png",
	},
	"coin_bonus": {
		"name": "Coin Bonus",
		"desc": "Bank extra coins after each run.",
		"per_level": "+10%",
		"costs": [200, 400, 700, 1100, 1600],
		"icon": "res://assets/ui/coin_gold.png",
	},
}
const MAX_LEVEL := 5

## Dandy skins, drawn by puff.gd. Optional extras: "fluff2" (every other tuft),
## "hat" (crown, antennae or horns), "stars" (a starry trail), "glow" (a halo).
## "prize" skins can't be bought: the day's and week's champions win them.
const SKIN_ORDER := ["classic", "golden", "blossom", "mint", "bumble", "peppermint", "frost",
	"ember", "midnight", "rainbow", "galaxy", "daystar", "champion"]
const SKINS := {
	"classic": {"name": "Classic", "cost": 0,
		"fluff": Color(1, 1, 1), "trail": Color(1, 1, 1, 0.75), "core": Color(0.66, 0.45, 0.25)},
	"golden": {"name": "Golden", "cost": 400,
		"fluff": Color(1.0, 0.85, 0.35), "trail": Color(1.0, 0.85, 0.3, 0.8), "core": Color(0.78, 0.5, 0.16)},
	"blossom": {"name": "Blossom", "cost": 400,
		"fluff": Color(1.0, 0.7, 0.85), "trail": Color(1.0, 0.6, 0.8, 0.8), "core": Color(0.7, 0.36, 0.42)},
	"frost": {"name": "Frost", "cost": 800,
		"fluff": Color(0.72, 0.92, 1.0), "trail": Color(0.7, 0.92, 1.0, 0.85), "core": Color(0.42, 0.55, 0.72)},
	"rainbow": {"name": "Rainbow", "cost": 1500,
		"fluff": Color(1, 1, 1), "trail": Color(1, 1, 1, 0.85), "core": Color(0.66, 0.45, 0.25), "rainbow": true},
	"mint": {"name": "Mint", "cost": 400,
		"fluff": Color(0.56, 0.95, 0.76), "trail": Color(0.55, 0.95, 0.75, 0.8), "core": Color(0.3, 0.56, 0.45)},
	"bumble": {"name": "Bumble", "cost": 600, "hat": "antennae",
		"fluff": Color(1.0, 0.82, 0.2), "fluff2": Color(0.24, 0.19, 0.17), "trail": Color(1.0, 0.85, 0.3, 0.8), "core": Color(0.93, 0.7, 0.16)},
	"peppermint": {"name": "Peppermint", "cost": 700,
		"fluff": Color(1, 1, 1), "fluff2": Color(0.94, 0.27, 0.32), "trail": Color(1.0, 0.6, 0.62, 0.8), "core": Color(0.8, 0.26, 0.3)},
	"ember": {"name": "Ember", "cost": 1000, "hat": "horns", "glow": Color(1.0, 0.45, 0.1),
		"fluff": Color(1.0, 0.42, 0.14), "fluff2": Color(1.0, 0.78, 0.25), "trail": Color(1.0, 0.5, 0.15, 0.9), "core": Color(0.55, 0.16, 0.12)},
	"midnight": {"name": "Midnight", "cost": 1200, "stars": true, "glow": Color(0.45, 0.55, 1.0),
		"fluff": Color(0.27, 0.32, 0.68), "fluff2": Color(0.42, 0.5, 0.92), "trail": Color(1.0, 0.95, 0.65, 0.95), "core": Color(0.95, 0.88, 0.6)},
	"galaxy": {"name": "Galaxy", "cost": 2500, "stars": true, "glow": Color(0.75, 0.35, 1.0), "galaxy": true,
		"fluff": Color(0.7, 0.4, 1.0), "trail": Color(0.8, 0.65, 1.0, 0.95), "core": Color(0.28, 0.18, 0.46)},
	"daystar": {"name": "Daystar", "cost": 0, "prize": "day", "hat": "rays", "glow": Color(1.0, 0.8, 0.2),
		"fluff": Color(1.0, 0.93, 0.55), "fluff2": Color(1.0, 0.72, 0.2), "trail": Color(1.0, 0.85, 0.35, 0.95), "core": Color(1.0, 0.7, 0.2), "stars": true},
	"champion": {"name": "Champion", "cost": 0, "prize": "week", "hat": "crown", "glow": Color(0.7, 0.4, 1.0),
		"fluff": Color(0.66, 0.4, 0.95), "fluff2": Color(1.0, 0.82, 0.3), "trail": Color(1.0, 0.85, 0.35, 0.95), "core": Color(0.72, 0.5, 0.26), "stars": true},
}

## What the leaderboard's champions win: the best run of the day and of the week, over all worlds.
const PRIZES := {
	"day": {"coins": 300, "skin": "daystar"},
	"week": {"coins": 1500, "skin": "champion"},
}

## Garden flowers. A run of at least MIN_FLOWER_M grows one: longer runs, rarer flowers.
## "world" flowers only grow in that world.
const MIN_FLOWER_M := 20
const FLOWER_ORDER := ["daisy", "buttercup", "poppy", "tulip", "bluebell", "sunflower",
	"rose", "moonflower", "golden", "seapink", "snowdrop", "rainbow"]
const FLOWERS := {
	"daisy": {"name": "Daisy", "min": 20, "shape": "round", "petals": 9, "size": 15.0, "height": 44.0,
		"color": Color(1, 1, 1), "center": Color(1.0, 0.8, 0.2)},
	"buttercup": {"name": "Buttercup", "min": 100, "shape": "round", "petals": 5, "size": 14.0, "height": 48.0,
		"color": Color(1.0, 0.86, 0.2), "center": Color(0.9, 0.62, 0.1)},
	"poppy": {"name": "Poppy", "min": 200, "shape": "round", "petals": 4, "size": 17.0, "height": 60.0,
		"color": Color(0.93, 0.27, 0.22), "center": Color(0.2, 0.13, 0.16)},
	"tulip": {"name": "Tulip", "min": 300, "shape": "tulip", "size": 15.0, "height": 58.0,
		"color": Color(1.0, 0.5, 0.66), "center": Color(0.86, 0.32, 0.5)},
	"bluebell": {"name": "Bluebell", "min": 450, "shape": "bell", "height": 66.0,
		"color": Color(0.42, 0.48, 0.95), "center": Color(0.93, 0.95, 1.0)},
	"sunflower": {"name": "Sunflower", "min": 600, "shape": "round", "petals": 14, "size": 24.0, "height": 88.0,
		"color": Color(1.0, 0.76, 0.12), "center": Color(0.42, 0.26, 0.13)},
	"rose": {"name": "Rose", "min": 800, "shape": "rose", "size": 17.0, "height": 70.0,
		"color": Color(0.88, 0.15, 0.32), "center": Color(0.62, 0.06, 0.2)},
	"moonflower": {"name": "Moonflower", "min": 1100, "shape": "round", "petals": 6, "size": 21.0, "height": 76.0,
		"color": Color(0.8, 0.74, 1.0), "center": Color(1.0, 0.97, 0.7)},
	"golden": {"name": "Golden Puff", "min": 1500, "shape": "puff", "size": 20.0, "height": 74.0,
		"color": Color(1.0, 0.8, 0.22), "center": Color(0.62, 0.4, 0.12)},
	"seapink": {"name": "Sea Pink", "min": 150, "world": "seaside", "shape": "round", "petals": 11, "size": 16.0, "height": 40.0,
		"color": Color(1.0, 0.56, 0.78), "center": Color(1.0, 0.76, 0.88)},
	"snowdrop": {"name": "Snowdrop", "min": 150, "world": "snowy", "shape": "bell", "height": 46.0,
		"color": Color(1, 1, 1), "center": Color(0.45, 0.78, 0.4)},
	"rainbow": {"name": "Rainbow Puff", "min": 2500, "shape": "puff", "rainbow": true, "size": 24.0, "height": 84.0,
		"color": Color(1, 1, 1), "center": Color(0.5, 0.34, 0.2)},
}

## One-run boosts you stock up on.
const SECOND_CHANCE_COST := 150
const SECOND_CHANCE_MAX := 5

## Daily missions: kind, text (with %d for the target), targets, rewards.
## "_run" kinds count one run's best; "_day" kinds add up over the day.
const MISSION_TYPES := [
	{"kind": "coins_run", "text": "Collect %d coins in one run", "targets": [30, 50, 80], "rewards": [40, 70, 110]},
	{"kind": "dist_run", "text": "Drift %d m in one run", "targets": [200, 400, 700], "rewards": [40, 70, 110]},
	{"kind": "bounces_run", "text": "Bounce %d times in one run", "targets": [20, 35, 55], "rewards": [40, 70, 110]},
	{"kind": "coins_day", "text": "Collect %d coins today", "targets": [100, 200, 350], "rewards": [50, 80, 120]},
	{"kind": "powers_day", "text": "Grab %d power-ups today", "targets": [3, 5, 8], "rewards": [40, 70, 110]},
	{"kind": "runs_day", "text": "Play %d runs today", "targets": [4, 7, 10], "rewards": [40, 60, 90]},
]
const MISSIONS_PER_DAY := 3


static func upgrade_cost(id: String, level: int) -> int:
	var costs: Array = UPGRADES[id]["costs"]
	return costs[level] if level < costs.size() else -1


## What a run is worth on a difficulty level.
static func level_score(points: int, level: String) -> int:
	return points * int(LEVELS[level]["points"]) / 100
