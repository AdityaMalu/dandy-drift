extends Node2D
## A springy vine the player draws. The puff bounces off it once, then it snaps.

const HALF_W := 7.0
const MIN_LEN := 24.0

var a := Vector2.ZERO
var b := Vector2.ZERO
var collidable := false
var snapped := false
## Snowy Peaks: an icy vine that cracks a moment after it is drawn.
var icy := false
var _life := 0.0
var _life_max := 0.0

var _sag := 0.0
var _sag_v := 0.0
var _sag_n := Vector2.DOWN


func setup(p: Vector2) -> void:
	a = p
	b = p
	queue_redraw()


func set_end(p: Vector2, max_len: float) -> void:
	var d := p - a
	if d.length() > max_len:
		d = d.normalized() * max_len
	b = a + d
	collidable = not snapped and d.length() >= MIN_LEN
	queue_redraw()


## Turns a tap into a short flat vine centred on the tap point.
func make_tap_platform(width: float) -> void:
	var c := a
	a = c - Vector2(width * 0.5, 0)
	b = c + Vector2(width * 0.5, 0)
	collidable = true
	queue_redraw()


## Starts the crack timer: the vine breaks after sec seconds if not used.
func start_life(sec: float) -> void:
	_life = sec
	_life_max = sec


func cracking() -> float:
	if _life_max <= 0.0:
		return 0.0
	return 1.0 - _life / _life_max


func length() -> float:
	return a.distance_to(b)


## Is this point close enough to the flower in the middle for a perfect bounce?
func is_middle(p: Vector2) -> bool:
	return closest_point(p).distance_to((a + b) * 0.5) <= clampf(length() * 0.1, 16.0, 28.0)


func closest_point(p: Vector2) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(p, a, b)


## Returns the contact normal (pointing toward the puff) or ZERO when not touching.
func contact_normal(p: Vector2, r: float) -> Vector2:
	if not collidable:
		return Vector2.ZERO
	var c := closest_point(p)
	var d := p - c
	var dist := d.length()
	if dist > r + HALF_W:
		return Vector2.ZERO
	if dist < 0.001:
		var n := (b - a).orthogonal().normalized()
		if n.y > 0.0:
			n = -n
		return n
	return d / dist


func snap(normal: Vector2) -> void:
	collidable = false
	snapped = true
	_sag_n = -normal
	_sag_v = 650.0
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)


func fade() -> void:
	collidable = false
	snapped = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)


func _process(delta: float) -> void:
	if _life_max > 0.0 and not snapped:
		_life -= delta
		queue_redraw()
		if _life <= 0.0:
			_life_max = 0.0
			fade()
	if absf(_sag) > 0.01 or absf(_sag_v) > 0.01:
		# After a long frame, a full step would overshoot and fling the vine off screen.
		var step := minf(delta, 1.0 / 30.0)
		_sag_v += (-320.0 * _sag - 7.0 * _sag_v) * step
		_sag += _sag_v * step
		queue_redraw()


func _point(t: float) -> Vector2:
	return a.lerp(b, t) + _sag_n * _sag * sin(t * PI)


func _draw() -> void:
	var dark := Color(0.16, 0.34, 0.1)
	var mid := Color(0.36, 0.7, 0.22)
	var light := Color(0.62, 0.9, 0.4)
	if icy:
		dark = Color(0.25, 0.45, 0.62)
		mid = Color(0.62, 0.86, 0.98)
		light = Color(0.92, 0.98, 1.0)
	if a.distance_to(b) < 2.0:
		draw_circle(a, HALF_W, mid)
		return
	var pts := PackedVector2Array()
	for i in 17:
		pts.append(_point(i / 16.0))
	var dir := (b - a).normalized()
	var perp := dir.orthogonal()
	if perp.y > 0.0:
		perp = -perp
	draw_polyline(pts, dark, HALF_W * 2.0 + 4.0, true)
	draw_circle(pts[0], HALF_W + 2.0, dark)
	draw_circle(pts[pts.size() - 1], HALF_W + 2.0, dark)
	draw_polyline(pts, mid, HALF_W * 2.0 - 1.0, true)
	var hl := PackedVector2Array()
	for p in pts:
		hl.append(p + perp * 3.0)
	draw_polyline(hl, light, 2.5, true)
	draw_circle(pts[0], HALF_W - 0.5, mid)
	draw_circle(pts[pts.size() - 1], HALF_W - 0.5, mid)

	if length() >= MIN_LEN * 2.0:
		_draw_target()
	if icy:
		_draw_cracks(pts, perp)
		return
	# Little leaves along the vine.
	var count := int(length() / 42.0)
	for j in count:
		var t := (j + 0.5) / float(count)
		var side := 1.0 if j % 2 == 0 else -1.0
		var base := _point(t) + perp * side * HALF_W * 0.6
		var leaf_dir := (perp * side + dir * 0.6).normalized()
		_draw_leaf(base, leaf_dir, 13.0, dark, mid)


func _draw_leaf(base: Vector2, dir: Vector2, size: float, edge: Color, fill: Color) -> void:
	var side := dir.orthogonal()
	var poly := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		poly.append(base + dir * size * t + side * sin(t * PI) * size * 0.38)
	for i in range(7, 0, -1):
		var t := i / 8.0
		poly.append(base + dir * size * t - side * sin(t * PI) * size * 0.38)
	draw_colored_polygon(poly, fill.lightened(0.15))
	draw_polyline(poly, edge, 1.2, true)
	draw_line(base, base + dir * size * 0.85, edge, 1.0, true)


## The flower in the middle: hit it for a perfect bounce.
func _draw_target() -> void:
	var c := _point(0.5)
	for i in 5:
		draw_circle(c + Vector2.from_angle(TAU * i / 5.0 - PI / 2) * 6.5, 5.2, Color(0.16, 0.25, 0.3, 0.5), true, -1.0, true)
	for i in 5:
		draw_circle(c + Vector2.from_angle(TAU * i / 5.0 - PI / 2) * 6.0, 4.4, Color(1, 1, 1) if icy else Color(1.0, 0.72, 0.85), true, -1.0, true)
	draw_circle(c, 3.6, Color(1.0, 0.82, 0.25), true, -1.0, true)


## Frost crystals along an icy vine, and cracks that spread as it runs out of time.
func _draw_cracks(pts: PackedVector2Array, perp: Vector2) -> void:
	var dir := (b - a).normalized()
	var count := int(length() / 38.0)
	for j in count:
		var t := (j + 0.5) / float(count)
		var p := _point(t) + perp * HALF_W * 0.9
		var s := 5.0 if j % 2 == 0 else 3.5
		draw_line(p - dir * s, p + dir * s, Color(1, 1, 1, 0.9), 1.4, true)
		draw_line(p - perp * s, p + perp * s, Color(1, 1, 1, 0.9), 1.4, true)
	var c := cracking()
	if c <= 0.25:
		return
	var n := int(c * 7.0)
	for j in n:
		var t := (j + 0.5) / 7.0
		var p := _point(t)
		var zig := PackedVector2Array([p + perp * HALF_W, p + perp * 2.0 + dir * 3.0, p - perp * 2.0 - dir * 2.0, p - perp * HALF_W + dir * 2.0])
		draw_polyline(zig, Color(0.15, 0.3, 0.45, c), 1.6, true)
