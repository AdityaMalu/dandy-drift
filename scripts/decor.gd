extends RefCounted
## Builds ground decoration per world: cottages and fences in the meadow,
## umbrellas and beach huts by the sea, pines and igloos in the snow, cacti in the
## desert, sweets in Candy Hills, and mushrooms and sleeping cottages at night.

const T := 70.0
const H := "res://assets/houses/"
const W := "res://assets/world/"
const SEA := "res://assets/worlds/seaside/"
const SNOW := "res://assets/worlds/snowy/"
const DESERT := "res://assets/worlds/desert/"
const CANDY := "res://assets/worlds/candy/"
const MOON := "res://assets/worlds/moon/"


## Returns [node, width] for the next piece of scenery in a world.
static func piece(rng: RandomNumberGenerator, world: String) -> Array:
	match world:
		"seaside":
			return house(rng, true) if rng.randf() < 0.14 else beach_prop(rng)
		"snowy":
			var r := rng.randf()
			if r < 0.18:
				return igloo(rng)
			if r < 0.45:
				return pine(rng)
			return snow_prop(rng)
		"desert":
			return desert_prop(rng)
		"candy":
			return candy_prop(rng)
		"moon":
			if rng.randf() < 0.2:
				var cottage := house(rng)
				cottage[0].modulate = Color(0.5, 0.52, 0.82)
				return cottage
			return moon_prop(rng)
	return house(rng) if rng.randf() < 0.32 else prop(rng)


static func _tile(root: Node2D, path: String, col: float, row: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.position = Vector2(col * T, -T * (row + 1.0))
	root.add_child(s)
	return s


## Returns [node, width]. The node's origin is the bottom-left corner, on the ground.
static func house(rng: RandomNumberGenerator, hut := false) -> Array:
	var root := Node2D.new()
	var wall: String = ["Beige", "Gray", "Dark"][rng.randi() % 3]
	var roof: String = ["Red", "Yellow", "Grey"][rng.randi() % 3]
	var w := rng.randi_range(2, 4)
	var h := rng.randi_range(2, 3)
	if hut:
		# Small beach huts: light walls, bright roofs.
		wall = "Beige"
		roof = ["Red", "Yellow"][rng.randi() % 2]
		w = rng.randi_range(2, 3)
		h = 2
	for row in h:
		for col in w:
			var vert := "Bottom" if row == 0 else ("Top" if row == h - 1 else "Mid")
			var horiz := "Left" if col == 0 else ("Right" if col == w - 1 else "Mid")
			var name := "house" + wall
			if not (vert == "Mid" and horiz == "Mid"):
				name += vert + horiz
			_tile(root, H + name + ".png", col, row)
	# Door on the ground floor, windows elsewhere.
	var door_col := rng.randi_range(0, w - 1)
	_tile(root, H + "doorKnob.png", door_col, 0)
	_tile(root, H + "doorTop.png", door_col, 1)
	var win: String = ["window", "windowCheckered", "windowLeadlight", "windowOpen"][rng.randi() % 4]
	for row in h:
		for col in w:
			if col == door_col and row <= 1:
				continue
			if rng.randf() < 0.75:
				_tile(root, H + win + ".png", col, row)
	if rng.randf() < 0.35 and w >= 3:
		var awning: String = ["awningGreen", "awningRed", "awningGreenRed"][rng.randi() % 3]
		for col in w:
			if col != door_col:
				_tile(root, H + awning + ".png", col, 1)
	# Roof: two rows, chimney on top.
	# Roof: full shingle tiles across, plus Kenney's thin edge strips as a small overhang.
	var over := 12.0 / T
	for r in 2:
		var top := "Top" if r == 1 else ""
		for col in w:
			_tile(root, H + "roof" + roof + top + "Mid.png", col, h + r)
		_tile(root, H + "roof" + roof + top + "Left.png", -over, h + r)
		_tile(root, H + "roof" + roof + top + "Right.png", w - 1 + over, h + r)
	var ch: String = ["chimney", "chimneyLow", "chimneyThin"][rng.randi() % 3]
	_tile(root, H + ch + ".png", rng.randi_range(0, w - 1), h + 2)
	var s := rng.randf_range(0.72, 0.85)
	root.scale = Vector2.ONE * s
	return [root, w * T * s]


static func prop(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	var roll := rng.randf()
	var width := T
	if roll < 0.3:
		var n := rng.randi_range(2, 5)
		for i in n:
			_tile(root, W + ("fenceBroken.png" if rng.randf() < 0.15 else "fence.png"), i, 0)
		width = n * T
	elif roll < 0.55:
		var n := rng.randi_range(1, 3)
		for i in n:
			_tile(root, W + "bush.png", i * 0.7, 0)
		width = (n * 0.7 + 0.3) * T
	elif roll < 0.75:
		var f: String = ["plant.png", "mushroomRed.png", "mushroomBrown.png", "rock.png"][rng.randi() % 4]
		_tile(root, W + f, 0, 0)
	elif roll < 0.85:
		_tile(root, W + ("flagGreen.png" if rng.randf() < 0.5 else "flagRed.png"), 0, 0)
	else:
		var tuft := Sprite2D.new()
		tuft.texture = load(W + ("grass1.png" if rng.randf() < 0.5 else "grass2.png"))
		tuft.centered = false
		tuft.scale = Vector2.ONE * 0.5
		tuft.position = Vector2(0, -tuft.texture.get_height() * 0.5)
		root.add_child(tuft)
		width = tuft.texture.get_width() * 0.5
	var s := rng.randf_range(0.75, 0.95)
	root.scale = Vector2.ONE * s
	return [root, width * s]


static func beach_prop(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	var roll := rng.randf()
	var width := T
	if roll < 0.35:
		var u := _tile(root, SEA + ("umbrellaOpen.png" if rng.randf() < 0.75 else "umbrellaClosed.png"), 0, 0)
		u.modulate = [Color.WHITE, Color(0.7, 0.85, 1.0), Color(1.0, 0.9, 0.5)][rng.randi() % 3]
		root.scale = Vector2.ONE * rng.randf_range(1.2, 1.5)
		return [root, width * root.scale.x]
	elif roll < 0.55:
		_tile(root, SEA + ("flagBlue.png" if rng.randf() < 0.5 else "flagYellow.png"), 0, 0)
	elif roll < 0.75:
		_tile(root, W + "rock.png", 0, 0)
	elif roll < 0.9:
		var n := rng.randi_range(2, 4)
		for i in n:
			_tile(root, W + "fenceBroken.png" if rng.randf() < 0.3 else W + "fence.png", i, 0)
		width = n * T
	else:
		var tuft := _tile(root, W + "bush.png", 0, 0)
		tuft.modulate = Color(0.85, 0.9, 0.6)
	var s := rng.randf_range(0.75, 0.95)
	root.scale = Vector2.ONE * s
	return [root, width * s]


static func pine(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	if rng.randf() < 0.4:
		_tile(root, SNOW + ("pineSapling.png" if rng.randf() < 0.5 else "pineSaplingAlt.png"), 0, 0)
		var s0 := rng.randf_range(1.0, 1.4)
		root.scale = Vector2.ONE * s0
		return [root, T * s0]
	# A tall pine: trunk, snowy branch tiers, a snowy tip.
	var tiers := rng.randi_range(2, 4)
	_tile(root, SNOW + "treeTrunkBottom.png", 0.5, 0)
	_tile(root, SNOW + "treeTrunk.png", 0.5, 1)
	for r in tiers:
		_tile(root, SNOW + "treeBranchesSnowLeft.png", 0, 1 + r)
		_tile(root, SNOW + "treeBranchesSnowRight.png", 1, 1 + r)
	_tile(root, SNOW + "treeTopSnow.png", 0.5, 1 + tiers)
	var s := rng.randf_range(0.7, 0.85)
	root.scale = Vector2.ONE * s
	return [root, 2.0 * T * s]


static func igloo(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	_tile(root, SNOW + "igloo.png", 0, 0)
	_tile(root, SNOW + "iglooDoor.png", 1, 0)
	_tile(root, SNOW + "igloo.png", 2, 0)
	_tile(root, SNOW + "iglooRoofLeft.png", 0, 1)
	_tile(root, SNOW + "iglooRoof.png", 1, 1)
	_tile(root, SNOW + "iglooRoofRight.png", 2, 1)
	var s := rng.randf_range(0.75, 0.9)
	root.scale = Vector2.ONE * s
	return [root, 3.0 * T * s]


static func snow_prop(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	var roll := rng.randf()
	var width := T
	if roll < 0.2:
		_tile(root, SNOW + "caneRed.png", 0, 0)
		_tile(root, SNOW + "caneRedTop.png", 0, 1)
	elif roll < 0.45:
		_tile(root, SNOW + ("snowBallBig.png" if rng.randf() < 0.5 else "snowBall.png"), 0, 0)
	elif roll < 0.65:
		_tile(root, SNOW + "snowHill.png", 0, 0)
	elif roll < 0.8:
		_tile(root, SNOW + "rock.png", 0, 0)
	elif roll < 0.9:
		_tile(root, SNOW + "deadTree.png", 0, 0)
	else:
		var n := rng.randi_range(2, 4)
		for i in n:
			var f := _tile(root, W + "fence.png", i, 0)
			f.modulate = Color(0.9, 0.95, 1.0)
		width = n * T
	var s := rng.randf_range(0.8, 1.0)
	root.scale = Vector2.ONE * s
	return [root, width * s]


static func desert_prop(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	var roll := rng.randf()
	var width := T
	var s := rng.randf_range(0.8, 1.0)
	if roll < 0.5:
		_tile(root, DESERT + "cactus.png", 0, 0)
		s = rng.randf_range(1.0, 2.3)
	elif roll < 0.8:
		# Sandstone rocks, sometimes a pair.
		for i in rng.randi_range(1, 2):
			_tile(root, W + "rock.png", i * 0.8, 0)
			width = (i * 0.8 + 1.0) * T
		root.modulate = Color(1.0, 0.76, 0.56)
		s = rng.randf_range(0.9, 1.7)
	else:
		var n := rng.randi_range(2, 4)
		for i in n:
			_tile(root, W + ("fenceBroken.png" if rng.randf() < 0.5 else "fence.png"), i, 0)
		width = n * T
	root.scale = Vector2.ONE * s
	return [root, width * s]


static func candy_prop(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	var roll := rng.randf()
	var width := T
	if roll < 0.32:
		# A lollipop tree.
		var h := rng.randi_range(1, 2)
		for r in h:
			_tile(root, CANDY + "lollipopBase.png", 0, r)
		var top: String = ["lollipopGreen", "lollipopRed", "lollipopWhiteRed", "lollipopFruitGreen", "lollipopFruitRed", "lollipopFruitYellow"][rng.randi() % 6]
		_tile(root, CANDY + top + ".png", 0, h - 0.15)
		root.scale = Vector2.ONE * rng.randf_range(1.1, 1.5)
		return [root, width * root.scale.x]
	elif roll < 0.5:
		# Striped candy hills with smooth tops.
		var n := rng.randi_range(1, 2)
		for i in n:
			var h := rng.randi_range(1, 2)
			for r in h:
				_tile(root, CANDY + "hillCanePink.png", i, r)
			_tile(root, CANDY + "hillCanePinkTop.png", i, h)
		width = n * T
	elif roll < 0.62:
		_tile(root, CANDY + "canePink.png", 0, 0)
		_tile(root, CANDY + "canePinkTop.png", 0, 1)
	elif roll < 0.76:
		# A cupcake with cream and a cherry.
		_tile(root, CANDY + "cupCake.png", 0, 0)
		_tile(root, CANDY + ["creamPink", "creamVanilla", "creamMocca"][rng.randi() % 3] + ".png", 0, 1)
		_tile(root, CANDY + "cherry.png", 0.1, 1.55)
		root.scale = Vector2.ONE * rng.randf_range(0.9, 1.2)
		return [root, width * root.scale.x]
	elif roll < 0.9:
		var n := rng.randi_range(2, 3)
		for i in n:
			_tile(root, CANDY + ["candyBlue", "candyGreen", "candyRed", "candyYellow"][rng.randi() % 4] + ".png", i * 0.65, 0)
		width = (n * 0.65 + 0.35) * T
	else:
		_tile(root, CANDY + ("waffleChoco.png" if rng.randf() < 0.5 else "wafflePink.png"), 0, 0)
	var s := rng.randf_range(0.8, 1.05)
	root.scale = Vector2.ONE * s
	return [root, width * s]


static func moon_prop(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	var roll := rng.randf()
	var width := T
	var s := rng.randf_range(0.9, 1.3)
	if roll < 0.4:
		# Tall glowing mushrooms.
		var tall := _tile(root, MOON + ("tallShroom_red.png" if rng.randf() < 0.5 else "tallShroom_tan.png"), 0, 0)
		tall.position.y = -tall.texture.get_height()
		var glow := Sprite2D.new()
		glow.texture = load("res://assets/fx/circle_05.png")
		glow.position = Vector2(tall.texture.get_width() * 0.5, tall.position.y + 14)
		glow.scale = Vector2.ONE * 0.38
		glow.modulate = Color(0.75, 0.85, 1.0, 0.28)
		root.add_child(glow)
		width = tall.texture.get_width()
	elif roll < 0.65:
		for i in rng.randi_range(1, 3):
			var tiny := _tile(root, MOON + ("tinyShroom_red.png" if rng.randf() < 0.5 else "tinyShroom_tan.png"), i * 0.6, 0)
			tiny.position.y = -tiny.texture.get_height()
			width = (i * 0.6 + 1.0) * T
	elif roll < 0.85:
		_tile(root, MOON + "plantPurple.png", 0, 0)
	else:
		var rock := _tile(root, W + "rock.png", 0, 0)
		rock.modulate = Color(0.62, 0.62, 0.9)
	root.scale = Vector2.ONE * s
	return [root, width * s]
