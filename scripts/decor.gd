extends RefCounted
## Builds ground decoration: cottages, fences, bushes, flowers.

const T := 70.0
const H := "res://assets/houses/"
const W := "res://assets/world/"


static func _tile(root: Node2D, path: String, col: float, row: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.position = Vector2(col * T, -T * (row + 1.0))
	root.add_child(s)
	return s


## Returns [node, width]. The node's origin is the bottom-left corner, on the ground.
static func house(rng: RandomNumberGenerator) -> Array:
	var root := Node2D.new()
	var wall: String = ["Beige", "Gray", "Dark"][rng.randi() % 3]
	var roof: String = ["Red", "Yellow", "Grey"][rng.randi() % 3]
	var w := rng.randi_range(2, 4)
	var h := rng.randi_range(2, 3)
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
