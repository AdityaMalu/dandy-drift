extends Node2D
## The hero: a fluffy dandelion puff ("Dandy"), drawn procedurally.

const Catalog := preload("res://scripts/catalog.gd")
const RADIUS := 24.0
const FILAMENTS := 26

var velocity := Vector2.ZERO
var shield := false
var gust_time := 0.0
var magnet_time := 0.0
var alive := true
## Shop previews: no particle trail, no physics.
var preview := false
## Battery saver: no trail, and simpler fluff.
var low_effects := false:
	set(on):
		low_effects = on
		if _trail != null:
			_trail.emitting = alive and not preview and not on
## Second chance: brief invulnerability, shown as a flicker.
var invuln_time := 0.0

var _lens := PackedFloat32Array()
var _spin := 0.0
var _t := 0.0
var _squash := 0.0
var _squash_dir := Vector2.UP
var _bubble: Sprite2D
var _trail: CPUParticles2D
var _gust_fx: CPUParticles2D
var _magnet_ring := 0.0
var _skin: Dictionary = Catalog.SKINS["classic"]


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 2024
	_lens.resize(FILAMENTS)
	for i in FILAMENTS:
		_lens[i] = r.randf_range(0.8, 1.0)

	_trail = _make_particles(load("res://assets/fx/circle_05.png"), 18, 1.4)
	_trail.scale_amount_min = 0.025
	_trail.scale_amount_max = 0.05
	_trail.initial_velocity_min = 5.0
	_trail.initial_velocity_max = 25.0
	_trail.gravity = Vector2(0, -12)
	_trail.color = _skin["trail"]
	_trail.emitting = not preview
	add_child(_trail)

	_gust_fx = _make_particles(load("res://assets/fx/star_06.png"), 40, 0.7)
	_gust_fx.scale_amount_min = 0.04
	_gust_fx.scale_amount_max = 0.09
	_gust_fx.initial_velocity_min = 20.0
	_gust_fx.initial_velocity_max = 80.0
	_gust_fx.color = Color(1.0, 0.85, 0.3, 0.95)
	_gust_fx.emitting = false
	add_child(_gust_fx)

	_bubble = Sprite2D.new()
	_bubble.texture = load("res://assets/items/bubble.png")
	_bubble.scale = Vector2.ONE * 0.4
	_bubble.modulate = Color(1, 1, 1, 0.8)
	_bubble.visible = false
	add_child(_bubble)


func set_skin(id: String) -> void:
	_skin = Catalog.SKINS.get(id, Catalog.SKINS["classic"])
	if _trail != null:
		_trail.color = _skin["trail"]
		var stars: bool = _skin.get("stars", false)
		_trail.texture = load("res://assets/fx/star_04.png" if stars else "res://assets/fx/circle_05.png")
		_trail.scale_amount_min = 0.035 if stars else 0.025
		_trail.scale_amount_max = 0.08 if stars else 0.05
	queue_redraw()


func _fluff_color(i: int) -> Color:
	if _skin.get("rainbow", false):
		return Color.from_hsv(fmod(float(i) / FILAMENTS + _t * 0.12, 1.0), 0.42, 1.0)
	if _skin.get("galaxy", false):
		return Color.from_hsv(0.72 + 0.17 * sin(TAU * i / FILAMENTS + _t * 1.3), 0.62, 1.0)
	return _skin["fluff2"] if i % 2 == 1 and _skin.has("fluff2") else _skin["fluff"]


func _make_particles(tex: Texture2D, amount: int, life: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.spread = 180.0
	p.direction = Vector2(-1, 0)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.z_index = -1
	return p


func reset() -> void:
	velocity = Vector2.ZERO
	shield = false
	gust_time = 0.0
	magnet_time = 0.0
	invuln_time = 0.0
	alive = true
	visible = true
	_squash = 0.0
	scale = Vector2.ONE
	rotation = 0.0
	modulate = Color.WHITE
	_trail.emitting = not preview and not low_effects


func squash(normal: Vector2) -> void:
	_squash = 0.38
	_squash_dir = normal


func hide_puff() -> void:
	alive = false
	visible = false
	_trail.emitting = false
	_gust_fx.emitting = false


func _process(delta: float) -> void:
	_t += delta
	_spin += delta * (0.4 + velocity.length() * 0.0012)
	_squash *= exp(-9.0 * delta)
	_bubble.visible = shield
	if shield:
		_bubble.rotation += delta * 0.8
		_bubble.scale = Vector2.ONE * (0.4 + sin(_t * 5.0) * 0.012)
	_gust_fx.emitting = gust_time > 0.0 and alive
	if magnet_time > 0.0:
		magnet_time = maxf(magnet_time - delta, 0.0)
		_magnet_ring = fmod(_magnet_ring + delta * 1.6, 1.0)
	if invuln_time > 0.0:
		invuln_time = maxf(invuln_time - delta, 0.0)
		modulate.a = 0.45 + 0.55 * absf(sin(_t * 18.0)) if invuln_time > 0.0 else 1.0
	queue_redraw()


func _draw() -> void:
	# Magnet aura.
	if magnet_time > 0.0:
		var ring_r := lerpf(RADIUS * 1.6, RADIUS * 4.5, _magnet_ring)
		draw_arc(Vector2.ZERO, ring_r, 0, TAU, 40, Color(1.0, 0.85, 0.25, 0.45 * (1.0 - _magnet_ring)), 3.0, true)

	# Soft glow.
	var glow: Color = _skin.get("glow", Color.WHITE)
	draw_circle(Vector2.ZERO, RADIUS * 1.55, Color(glow, 0.14 if glow == Color.WHITE else 0.2 + 0.05 * sin(_t * 3.0)))
	draw_circle(Vector2.ZERO, RADIUS * 1.15, Color(glow, 0.12))
	if _skin.get("hat", "") == "rays":
		_draw_rays()

	# Squash along the bounce normal.
	var ang := _squash_dir.angle()
	draw_set_transform(Vector2.ZERO, ang, Vector2(1.0 - _squash, 1.0 + _squash * 0.45))
	for i in FILAMENTS:
		var fluff_col := Color(_fluff_color(i), 0.9)
		if gust_time > 0.0:
			fluff_col = fluff_col.lerp(Color(1.0, 0.95, 0.75, 0.95), 0.6)
		var a := TAU * float(i) / FILAMENTS + _spin * 0.12 + sin(_t * 2.6 + i) * 0.05 - ang
		var dir := Vector2.from_angle(a)
		var tip := dir * RADIUS * 1.25 * _lens[i]
		draw_line(dir * 7.0, tip, Color(fluff_col, 0.7), 1.3, true)
		for k: int in ([1, 3] if low_effects else [0, 1, 2, 3, 4]):
			var fa := a + (k - 2) * 0.42
			draw_line(tip, tip + Vector2.from_angle(fa) * 9.5 * _lens[i], Color(fluff_col, 0.8), 1.2, true)
		draw_circle(tip, 1.8, fluff_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Seed core with a little face.
	var core: Color = _skin["core"]
	draw_circle(Vector2(0, 1.2), 11.8, core.darkened(0.45))
	draw_circle(Vector2.ZERO, 10.6, core)
	draw_circle(Vector2(-3.6, -4.2), 3.4, core.lightened(0.35))
	var blink := fmod(_t, 3.4) < 0.13
	for sx in [-1.0, 1.0]:
		var e := Vector2(3.8 * sx, 0.2)
		if blink:
			draw_line(e + Vector2(-1.8, 0), e + Vector2(1.8, 0), Color(0.12, 0.07, 0.05), 1.4, true)
		else:
			draw_circle(e, 2.2, Color(0.12, 0.07, 0.05))
			draw_circle(e + Vector2(-0.7, -0.8), 0.75, Color.WHITE)
		draw_circle(Vector2(6.6 * sx, 3.8), 1.9, Color(1.0, 0.5, 0.55, 0.65))
	draw_arc(Vector2(0, 3.2), 2.1, 0.25, PI - 0.25, 8, Color(0.12, 0.07, 0.05), 1.2, true)
	_draw_hat(str(_skin.get("hat", "")))


## Sun rays behind the fluff, slowly turning.
func _draw_rays() -> void:
	for i in 10:
		var d := Vector2.from_angle(TAU * i / 10.0 + _t * 0.5)
		var side := d.orthogonal() * 5.0
		var tip := d * (RADIUS * 1.95 + sin(_t * 4.0 + i * 2.0) * 2.5)
		draw_colored_polygon(PackedVector2Array([d * RADIUS * 1.35 + side, tip, d * RADIUS * 1.35 - side]), Color(1.0, 0.78, 0.2, 0.9))


func _draw_hat(kind: String) -> void:
	match kind:
		"crown":
			var gold := Color(1.0, 0.8, 0.2)
			var rim := Color(0.55, 0.34, 0.05)
			var pts := PackedVector2Array([Vector2(-10, -8), Vector2(-12, -22), Vector2(-5.5, -15.5), Vector2(0, -25),
				Vector2(5.5, -15.5), Vector2(12, -22), Vector2(10, -8)])
			draw_colored_polygon(pts, gold)
			pts.append(pts[0])
			draw_polyline(pts, rim, 1.6, true)
			for p in [Vector2(-12, -22), Vector2(0, -25), Vector2(12, -22)]:
				draw_circle(p, 2.4, rim, true, -1.0, true)
				draw_circle(p, 1.6, Color(1.0, 0.95, 0.7), true, -1.0, true)
			draw_circle(Vector2(0, -12), 2.2, Color(0.9, 0.2, 0.35), true, -1.0, true)
		"antennae":
			for sx in [-1.0, 1.0]:
				var tip := Vector2(9.0 * sx + sin(_t * 5.0 + sx) * 1.2, -24)
				draw_polyline(PackedVector2Array([Vector2(3.5 * sx, -9), Vector2(5.0 * sx, -17), tip]), Color(0.2, 0.15, 0.13), 2.0, true)
				draw_circle(tip, 3.0, Color(0.2, 0.15, 0.13), true, -1.0, true)
		"horns":
			for sx in [-1.0, 1.0]:
				var horn := PackedVector2Array([Vector2(3.0 * sx, -9.5), Vector2(9.5 * sx, -5.0), Vector2(12.0 * sx, -18)])
				draw_colored_polygon(horn, Color(1.0, 0.86, 0.5))
				horn.append(horn[0])
				draw_polyline(horn, Color(0.45, 0.14, 0.08), 1.4, true)
