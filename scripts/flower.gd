extends Node2D
## A garden flower, drawn in code. The node's origin is where the stem meets the ground.

const Catalog := preload("res://scripts/catalog.gd")

var kind := "daisy"
var locked := false        # drawn as a grey silhouette in the garden book
var sway := true

var _phase := 0.0


func _ready() -> void:
	_phase = randf() * TAU
	set_process(sway)


func _process(_delta: float) -> void:
	# Only the node turns, so the drawing itself is never redone.
	rotation = sin(Time.get_ticks_msec() * 0.0016 + _phase) * 0.05


## Pops out of the ground.
func grow(delay := 0.2) -> void:
	scale = Vector2(0.3, 0.0)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(self, "scale", Vector2.ONE * 1.25, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _c(c: Color) -> Color:
	return Color(0.62, 0.68, 0.74, c.a) if locked else c


func _draw() -> void:
	var f: Dictionary = Catalog.FLOWERS[kind]
	var h: float = f["height"]
	var main := _c(f["color"])
	var mid := _c(f["center"])
	var stem := _c(Color(0.25, 0.55, 0.2))
	var leaf := _c(Color(0.38, 0.7, 0.28))
	var top := Vector2(0, -h)
	var bells: bool = f["shape"] == "bell"
	if bells:
		draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(-1, -h * 0.55), Vector2(5, -h * 0.9), Vector2(16, -h)]), stem, 3.0, true)
	else:
		draw_line(Vector2.ZERO, top, stem, 3.5, true)
	for side in [-1.0, 1.0]:
		var at := Vector2(0, -h * (0.22 if side < 0.0 else 0.36))
		draw_colored_polygon(PackedVector2Array([at, at + Vector2(9 * side, -10), at + Vector2(21 * side, -11), at + Vector2(12 * side, -1)]), leaf)

	match str(f["shape"]):
		"round":
			var n: int = f["petals"]
			var r: float = f["size"]
			for edge in [1.6, 0.0]:  # a slightly darker rim, so white petals show on white
				for i in n:
					draw_circle(top + Vector2.from_angle(TAU * i / n - PI / 2) * r * 0.72, r * 2.0 / n + r * 0.12 + edge, main.darkened(0.2) if edge > 0.0 else main, true, -1.0, true)
			draw_circle(top, r * 0.42, mid, true, -1.0, true)
		"tulip":
			var r: float = f["size"]
			draw_colored_polygon(PackedVector2Array([top + Vector2(-r, -r * 1.5), top + Vector2(-r * 0.45, -r * 0.85), top + Vector2(0, -r * 1.7),
				top + Vector2(r * 0.45, -r * 0.85), top + Vector2(r, -r * 1.5), top + Vector2(r * 0.85, -r * 0.2), top + Vector2(0, r * 0.35), top + Vector2(-r * 0.85, -r * 0.2)]), main)
			draw_line(top + Vector2(0, -r * 1.2), top, mid, 2.0, true)
		"bell":
			for p in [Vector2(16, -h), Vector2(7, -h * 0.86), Vector2(0, -h * 0.68)]:
				var b: Vector2 = p + Vector2(4, 4)
				var bell := PackedVector2Array([b, b + Vector2(7, 5), b + Vector2(9, 16), b + Vector2(4, 12), b + Vector2(0, 17), b + Vector2(-4, 12), b + Vector2(-9, 16), b + Vector2(-7, 5)])
				draw_colored_polygon(bell, main)
				bell.append(b)
				draw_polyline(bell, main.darkened(0.25), 1.3, true)
				draw_circle(b + Vector2(0, 15), 2.2, mid, true, -1.0, true)
		"rose":
			var r: float = f["size"]
			for i in 5:
				draw_circle(top + Vector2.from_angle(TAU * i / 5 - PI / 2) * r * 0.5, r * 0.62, main, true, -1.0, true)
			for i in 3:
				draw_arc(top, r * (0.75 - i * 0.24), i * 1.7, i * 1.7 + 4.4, 20, mid, 2.2, true)
		"puff":
			var r: float = f["size"]
			for i in 22:
				var a := TAU * i / 22.0
				var col := _c(Color.from_hsv(i / 22.0, 0.55, 1.0)) if f.get("rainbow", false) else main
				var tip := top + Vector2.from_angle(a) * r
				draw_line(top, tip, Color(col, 0.75), 1.4, true)
				for k in [-0.5, 0.0, 0.5]:
					draw_line(tip, tip + Vector2.from_angle(a + k) * 6.0, col, 1.4, true)
			draw_circle(top, 5.5, mid, true, -1.0, true)
