extends RefCounted
## Everything coins can buy: worlds, upgrades, skins and boosts, plus the
## daily mission templates. Pure data; Save keeps what the player owns.

const WORLD_ORDER := ["meadow", "seaside", "snowy"]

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

## Dandy skins: colours used by puff.gd.
const SKIN_ORDER := ["classic", "golden", "blossom", "frost", "rainbow"]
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
