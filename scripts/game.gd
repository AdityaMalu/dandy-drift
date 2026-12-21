extends Node2D
## Dandy Drift: draw vines under a drifting dandelion puff to keep it in the air.

enum State { MENU, PLAY, DYING, OVER, PROMO }

const Puff := preload("res://scripts/puff.gd")
const Vine := preload("res://scripts/vine.gd")
const Entity := preload("res://scripts/entity.gd")
const Backdrop := preload("res://scripts/backdrop.gd")
const Decor := preload("res://scripts/decor.gd")
const GameUI := preload("res://scripts/ui.gd")
const TunePanel := preload("res://scripts/tune_panel.gd")

## Feel values (gravity, bounce, speeds...) live in the Tune autoload (F1 panel).
const GROUND_Y := 640.0
const TAP_VINE_WIDTH := 130.0
const PX_PER_M := 40.0
const PUFF_SCREEN_X := 330.0
const WALL_PAD := 6.0
const COIN_POINTS := 5

var state: int = State.MENU
var puff: Node2D
var vine: Node2D = null
var drawing := false
var entities: Array = []
var ui: CanvasLayer
var cam: Camera2D

var _decor_layer: Node2D
var _entity_layer: Node2D
var _fx_layer: Node2D
var _vine_layer: Node2D
var _next_chunk_x := 0.0
var _next_decor_x := 0.0
var _start_x := 0.0
var _coins := 0
var _meters := 0
var _base_speed := 280.0
var _cam_left := 0.0  # world x of the screen's left edge = the bouncy wall
var _max_x := 0.0
var _tune_panel: CanvasLayer
var _test_mode := false
var _promo_dir := ""
var _ceiling_cue: Node2D


## A soft wavy wind line that fades in as Dandy nears the height limit.
class CeilingCue extends Node2D:
	var y := 40.0
	var left := 0.0
	var width := 1280.0
	var alpha := 0.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if alpha <= 0.01:
			return
		var pts := PackedVector2Array()
		var steps := 48
		for i in steps + 1:
			var x := left + width * i / steps
			pts.append(Vector2(x, y + sin(x * 0.02 + _t * 3.0) * 5.0))
		draw_polyline(pts, Color(1, 1, 1, 0.55 * alpha), 6.0, true)
		draw_polyline(pts, Color(0.85, 0.95, 1.0, 0.9 * alpha), 2.0, true)
		for i in 14:
			var x := left + fmod(i * 97.0 + _t * 140.0, width)
			var wy := y + 14.0 + sin(i * 1.7 + _t * 2.0) * 6.0
			draw_line(Vector2(x, wy), Vector2(x + 26.0, wy), Color(1, 1, 1, 0.5 * alpha), 2.0, true)
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _dying_t := 0.0
var _death_title := ""
var _coin_streak := 0
var _coin_streak_t := 0.0
var _tex := {}

# Automated screenshot / smoke-test mode: --autoshot=<folder>
var _auto := false
var _shot_dir := ""
var _bot := true


func _ready() -> void:
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autoshot="):
			_auto = true
			_shot_dir = a.substr(11)
		if a == "--physics-test":
			_test_mode = true
		if a.begins_with("--promo="):
			_promo_dir = a.substr(8)

	add_child(Backdrop.new())
	_decor_layer = Node2D.new()
	_decor_layer.z_index = -6
	add_child(_decor_layer)
	_build_ground()
	_entity_layer = Node2D.new()
	add_child(_entity_layer)
	_vine_layer = Node2D.new()
	_vine_layer.z_index = 2
	add_child(_vine_layer)
	_fx_layer = Node2D.new()
	_fx_layer.z_index = 5
	add_child(_fx_layer)
	_ceiling_cue = CeilingCue.new()
	_ceiling_cue.z_index = 4
	add_child(_ceiling_cue)

	puff = Puff.new()
	puff.z_index = 3
	add_child(puff)

	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()

	ui = GameUI.new()
	add_child(ui)
	ui.play_pressed.connect(start_game)
	ui.retry_pressed.connect(start_game)
	ui.menu_pressed.connect(go_menu)
	ui.pause_toggled.connect(_on_pause_toggled)

	_tune_panel = TunePanel.new()
	add_child(_tune_panel)
	_tune_panel.toggled.connect(_on_tune_toggled)

	go_menu()
	if _auto:
		_run_autoshot()
	elif _test_mode:
		_run_physics_test()
	elif _promo_dir != "":
		_run_promo()


func _t2d(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path)
	return _tex[path]


func _build_ground() -> void:
	var par := Parallax2D.new()
	par.scroll_scale = Vector2.ONE
	par.repeat_size = Vector2(1400, 0)
	par.repeat_times = 3
	par.z_index = -4
	var grass := Sprite2D.new()
	grass.texture = _t2d("res://assets/world/grassMid.png")
	grass.centered = false
	grass.region_enabled = true
	grass.region_rect = Rect2(0, 0, 1400, 70)
	grass.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	grass.position = Vector2(0, GROUND_Y - 4)
	par.add_child(grass)
	var dirt := Sprite2D.new()
	dirt.texture = _t2d("res://assets/world/grassCenter.png")
	dirt.centered = false
	dirt.region_enabled = true
	dirt.region_rect = Rect2(0, 0, 1400, 700)
	dirt.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	dirt.position = Vector2(0, GROUND_Y + 66)
	par.add_child(dirt)
	add_child(par)


# ---------------- game flow ----------------

func _view_w() -> float:
	return get_viewport_rect().size.x


func _reset_world() -> void:
	for e in entities:
		if is_instance_valid(e):
			e.queue_free()
	entities.clear()
	for layer in [_decor_layer, _fx_layer, _vine_layer]:
		for c in layer.get_children():
			c.queue_free()
	vine = null
	drawing = false
	_ceiling_cue.alpha = 0.0
	puff.reset()
	puff.position = Vector2(0, 360)
	_start_x = 0.0
	_coins = 0
	_meters = 0
	_coin_streak = 0
	_base_speed = Tune.v("start_speed")
	_cam_left = puff.position.x - PUFF_SCREEN_X
	_max_x = puff.position.x
	cam.position = Vector2(_cam_left + _view_w() * 0.5, 360)
	cam.reset_smoothing()
	_next_chunk_x = 1100.0
	_next_decor_x = cam.position.x - _view_w()
	_spawn_decor_until(cam.position.x + _view_w())


func go_menu() -> void:
	get_tree().paused = false
	_reset_world()
	state = State.MENU
	ui.show_menu()
	Sfx.play_music("menu")


func start_game() -> void:
	get_tree().paused = false
	_reset_world()
	state = State.PLAY
	puff.position = Vector2(0, 430)
	puff.velocity = Vector2(_base_speed, -560)
	# A starter vine so the very first bounce teaches the idea.
	vine = Vine.new()
	_vine_layer.add_child(vine)
	vine.setup(Vector2(260, 585))
	vine.set_end(Vector2(560, 600), 1000.0)
	ui.show_hud()
	ui.show_hint(true)
	Sfx.play("start", -4.0)
	Sfx.play_music("game")


func _on_pause_toggled(p: bool) -> void:
	if state != State.PLAY and p:
		return
	get_tree().paused = p or _tune_panel.is_open()
	if p:
		drawing = false


func _on_tune_toggled(open: bool) -> void:
	drawing = false
	get_tree().paused = open or ui.is_pause_open()


func _die(title: String, plant: bool) -> void:
	if state != State.PLAY:
		return
	state = State.DYING
	_dying_t = 0.0
	_death_title = title
	drawing = false
	ui.show_hint(false)
	ui.set_power("")
	var at: Vector2 = puff.position
	_burst(at, "res://assets/fx/circle_05.png", 34, Color(1, 1, 1, 0.95), 260.0, 1.6, 0.03, 0.07, Vector2(0, -30))
	_burst(at, "res://assets/fx/star_04.png", 10, Color(1, 1, 0.85, 0.9), 200.0, 0.8, 0.05, 0.1, Vector2(0, 200))
	puff.hide_puff()
	_ceiling_cue.alpha = 0.0
	if plant:
		_plant_sprout(Vector2(at.x, GROUND_Y + 8))
		Sfx.play("plant")
	else:
		Sfx.play("pop")


func _plant_sprout(at: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = _t2d("res://assets/world/plant.png")
	s.offset = Vector2(0, -35)
	s.position = at
	s.scale = Vector2(0.3, 0.0)
	_fx_layer.add_child(s)
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(s, "scale", Vector2(1.5, 1.5), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish_run() -> void:
	state = State.OVER
	var score := _meters + _coins * COIN_POINTS
	var best := Save.record_run(score, _meters, _coins)
	ui.show_game_over(_death_title, score, _meters, _coins, best)
	Sfx.play("new_best" if best else "game_over", -2.0)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android back button: pause during a run, otherwise go to menu / quit.
			if state == State.PLAY:
				ui.set_paused(not ui.is_pause_open())
			elif state == State.OVER:
				go_menu()
			elif state == State.MENU:
				get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			# Switching apps or losing focus pauses an active run.
			if state == State.PLAY and not ui.is_pause_open() and not _auto and not _test_mode:
				ui.set_paused(true)


# ---------------- per-frame ----------------

func _physics_process(delta: float) -> void:
	_t += delta
	match state:
		State.MENU:
			_menu_update(delta)
		State.PLAY:
			_play_update(delta)
		State.DYING:
			_dying_t += delta
			_update_entities(delta)
			if _dying_t > 1.5:
				_finish_run()
		State.OVER, State.PROMO:
			_update_entities(delta)


func _menu_update(delta: float) -> void:
	puff.position.x += 70.0 * delta
	puff.position.y = 330.0 + sin(_t * 1.8) * 22.0
	puff.velocity = Vector2(70.0, cos(_t * 1.8) * 40.0)
	cam.position.x = puff.position.x
	cam.position.y = 360.0
	_cam_left = cam.position.x - _view_w() * 0.5
	_spawn_decor_until(cam.position.x + _view_w())
	_cleanup()


func _play_update(delta: float) -> void:
	var steps := 4
	for i in steps:
		# The screen scrolls forward on its own; its left edge is a bouncy wall.
		_cam_left += _base_speed * (delta / steps)
		_step_puff(delta / steps)
		if state != State.PLAY:
			return
	_max_x = maxf(_max_x, puff.position.x)
	_meters = int((_max_x - _start_x) / PX_PER_M)
	_base_speed = minf(Tune.v("start_speed") + _meters * Tune.v("speed_ramp"), maxf(Tune.v("top_speed"), Tune.v("start_speed")))
	_update_camera(delta)
	_update_ceiling_cue(delta)
	_spawn_until(cam.position.x + _view_w() * 0.5 + 500.0)
	_update_entities(delta)
	_cleanup()
	_coin_streak_t -= delta
	if _coin_streak_t <= 0.0:
		_coin_streak = 0
	ui.set_hud(_meters, _coins)
	if puff.gust_time > 0.0:
		ui.set_power("GUST  %d" % ceili(puff.gust_time))
	elif puff.magnet_time > 0.0:
		ui.set_power("MAGNET  %d" % ceili(puff.magnet_time))
	elif puff.shield:
		ui.set_power("BUBBLE SHIELD")
	else:
		ui.set_power("")
	if _auto and _bot:
		_bot_draw()


func _step_puff(dt: float) -> void:
	var v: Vector2 = puff.velocity
	if puff.gust_time > 0.0:
		puff.gust_time -= dt
		v.x = lerpf(v.x, _base_speed * 2.1, 1.0 - exp(-4.0 * dt))
		v.y = lerpf(v.y, (300.0 - puff.position.y) * 3.0, 1.0 - exp(-5.0 * dt))
		if puff.gust_time <= 0.0:
			puff.gust_time = 0.0
			v.y = -420.0
	else:
		v.y = minf(v.y + Tune.v("gravity") * dt, Tune.v("max_fall"))
		# A gentle breeze slowly eases Dandy back toward the scroll speed.
		v.x = lerpf(v.x, _base_speed, 1.0 - exp(-Tune.v("wind") * dt))
	puff.velocity = v
	puff.position += v * dt

	if vine != null and is_instance_valid(vine) and puff.gust_time <= 0.0:
		var n: Vector2 = vine.contact_normal(puff.position, Puff.RADIUS)
		if n != Vector2.ZERO and puff.velocity.dot(n) < 0.0:
			_bounce(n)

	# Sky ceiling: Dandy can't climb above the height limit (no skipping the
	# hazards by flying over everything); it gets knocked back down.
	var ceil_y := Tune.v("ceiling_y") + Puff.RADIUS
	if puff.position.y < ceil_y:
		puff.position.y = ceil_y
		if puff.velocity.y < 0.0:
			var vy_in: float = puff.velocity.y
			puff.velocity.y = -vy_in * Tune.v("ceiling_bounce")
			puff.squash(Vector2.DOWN)
			_burst(puff.position + Vector2(0, -22), "res://assets/fx/circle_05.png", 8, Color(0.85, 0.95, 1.0, 0.9), 140.0, 0.6, 0.025, 0.05, Vector2(0, 60))
			Sfx.play("knock", -6.0, 1.4)
			if _test_mode:
				print("CEILING y=", snappedf(puff.position.y, 1), " vy_in=", snappedf(vy_in, 1), " vy_out=", snappedf(puff.velocity.y, 1))

	# Left screen edge: reflect the on-screen horizontal speed, same intensity.
	var wall_x := _cam_left + Puff.RADIUS + WALL_PAD
	if puff.position.x < wall_x:
		puff.position.x = wall_x
		var rel: float = puff.velocity.x - _base_speed
		if rel < 0.0:
			puff.velocity.x = _base_speed - rel * Tune.v("wall_bounce")
			puff.squash(Vector2.RIGHT)
			_burst(puff.position + Vector2(-20, 0), "res://assets/fx/circle_05.png", 8, Color(1, 1, 1, 0.9), 140.0, 0.6, 0.025, 0.05, Vector2(0, -30))
			Sfx.play("knock", -4.0, 1.2)
			if _test_mode:
				print("WALL screen_vx_in=", snappedf(rel, 0.1), " screen_vx_out=", snappedf(puff.velocity.x - _base_speed, 0.1))

	if puff.position.y + Puff.RADIUS * 0.5 >= GROUND_Y + 8.0:
		if puff.gust_time > 0.0:
			puff.position.y = GROUND_Y - 20.0
		elif puff.shield:
			puff.shield = false
			puff.position.y = GROUND_Y - 20.0
			puff.velocity = Vector2(maxf(puff.velocity.x, _base_speed), -900.0)
			puff.squash(Vector2.UP)
			_burst(puff.position, "res://assets/fx/circle_05.png", 16, Color(0.7, 0.9, 1.0, 0.9), 260.0, 0.6, 0.04, 0.08, Vector2.ZERO)
			Sfx.play("shield_pop")
		else:
			_die("Planted!", true)


func _bounce(n: Vector2) -> void:
	# True reflection off the vine: the vine's slope decides the direction,
	# so a vine rising to the right sends Dandy backward.
	var v_in: Vector2 = puff.velocity
	var v := v_in - (1.0 + Tune.v("restitution")) * v_in.dot(n) * n
	var out := v.dot(n)
	var bmin := Tune.v("bounce_min")
	if out < bmin:
		v += n * (bmin - out)
	var cap := Tune.v("max_speed")
	if v.length() > cap:
		v = v.normalized() * cap
	puff.velocity = v
	if _test_mode:
		print("BOUNCE normal=", n.snappedf(0.01), " v_in=", v_in.snappedf(1), " v_out=", v.snappedf(1))
	puff.position = vine.closest_point(puff.position) + n * (Puff.RADIUS + Vine.HALF_W + 1.0)
	puff.squash(n)
	_burst(puff.position - n * 18.0, "res://assets/fx/circle_05.png", 10, Color(1, 1, 1, 0.9), 160.0, 0.7, 0.025, 0.05, Vector2(0, -40))
	_burst(puff.position - n * 24.0, "res://assets/fx/particle_green.png", 6, Color(1, 1, 1, 0.9), 180.0, 0.6, 0.12, 0.22, Vector2(0, 500))
	vine.snap(n)
	vine = null
	drawing = false
	ui.show_hint(false)
	Sfx.play("bounce", -3.0)


func _update_camera(delta: float) -> void:
	# The camera only jumps ahead when Dandy outruns the follow point.
	var follow := _view_w() * Tune.v("follow_x")
	if puff.position.x - _cam_left > follow:
		_cam_left = puff.position.x - follow
	cam.position.x = _cam_left + _view_w() * 0.5
	# Follow Dandy upward only as far as the sky ceiling allows.
	var target_y := clampf(puff.position.y + 150.0, Tune.v("ceiling_y") + 320.0, 360.0)
	cam.position.y = lerpf(cam.position.y, target_y, 1.0 - exp(-4.0 * delta))


func _update_ceiling_cue(delta: float) -> void:
	var gap: float = puff.position.y - Puff.RADIUS - Tune.v("ceiling_y")
	var target := clampf(1.0 - gap / 180.0, 0.0, 1.0) if state == State.PLAY else 0.0
	_ceiling_cue.alpha = lerpf(_ceiling_cue.alpha, target, 1.0 - exp(-8.0 * delta))
	_ceiling_cue.y = Tune.v("ceiling_y")
	_ceiling_cue.left = _cam_left - 40.0
	_ceiling_cue.width = _view_w() + 80.0


# ---------------- input ----------------

func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAY or get_tree().paused:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_vine(get_global_mouse_position())
		else:
			_end_vine()
	elif event is InputEventMouseMotion and drawing:
		_drag_vine(get_global_mouse_position())


func _begin_vine(p: Vector2) -> void:
	if vine != null and is_instance_valid(vine):
		vine.fade()
	vine = Vine.new()
	_vine_layer.add_child(vine)
	vine.setup(p)
	drawing = true
	Sfx.play("draw", -6.0)


func _drag_vine(p: Vector2) -> void:
	if vine != null and is_instance_valid(vine) and drawing:
		vine.set_end(p, Tune.v("vine_max_len"))


func _end_vine() -> void:
	if not drawing:
		return
	drawing = false
	if vine != null and is_instance_valid(vine) and vine.length() < Vine.MIN_LEN:
		vine.make_tap_platform(TAP_VINE_WIDTH)


# ---------------- spawning ----------------

func _spawn_until(limit_x: float) -> void:
	while _next_chunk_x < limit_x:
		_next_chunk_x += _spawn_chunk(_next_chunk_x)
	_spawn_decor_until(limit_x + 300.0)


func _spawn_decor_until(limit_x: float) -> void:
	while _next_decor_x < limit_x:
		var res: Array
		if _rng.randf() < 0.32:
			res = Decor.house(_rng)
		else:
			res = Decor.prop(_rng)
		var node: Node2D = res[0]
		node.position = Vector2(_next_decor_x, GROUND_Y + 12.0)
		_decor_layer.add_child(node)
		_next_decor_x += float(res[1]) + _rng.randf_range(40.0, 260.0)


func _spawn_chunk(x0: float) -> float:
	var d := clampf((x0 - _start_x) / PX_PER_M / 1500.0, 0.0, 1.0)
	var w := 0.0
	match _rng.randi_range(0, 5):
		0, 1:  # arc
			var n := _rng.randi_range(7, 10)
			w = 480.0
			var by := _rng.randf_range(430.0, 560.0)
			var h := _rng.randf_range(150.0, 280.0)
			for i in n:
				var t := float(i) / (n - 1)
				_coin(Vector2(x0 + t * w, by - sin(t * PI) * h))
		2:  # straight line
			var n := _rng.randi_range(6, 10)
			var y := _rng.randf_range(170.0, 520.0)
			for i in n:
				_coin(Vector2(x0 + i * 56.0, y))
			w = n * 56.0
		3:  # wave
			var n := 12
			var y := _rng.randf_range(280.0, 460.0)
			for i in n:
				_coin(Vector2(x0 + i * 50.0, y + sin(i * 0.7) * 80.0))
			w = n * 50.0
		4:  # diagonal
			var n := _rng.randi_range(6, 9)
			var y := _rng.randf_range(250.0, 520.0)
			var dy := 34.0 if y < 380.0 else -34.0
			for i in n:
				_coin(Vector2(x0 + i * 52.0, y + i * dy))
			w = n * 52.0
		5:  # ring
			var c := Vector2(x0 + 110.0, _rng.randf_range(220.0, 440.0))
			for i in 10:
				_coin(c + Vector2.from_angle(TAU * i / 10.0) * 100.0)
			_coin(c)
			w = 220.0

	var gap := _rng.randf_range(260.0, 460.0) - d * 90.0
	var hazard_x := x0 + w + gap * 0.5
	var placed_hazard := false
	if x0 - _start_x > 1800.0 and _rng.randf() < 0.22 + 0.5 * d:
		_critter(Vector2(hazard_x + 200.0, _rng.randf_range(160.0, 520.0)))
		placed_hazard = true
	if d > 0.25 and _rng.randf() < 0.35 * d:
		_spike(Vector2(x0 + w * 0.5, _rng.randf_range(200.0, 520.0)))
	if not placed_hazard and x0 - _start_x > 2400.0 and _rng.randf() < 0.16:
		var kinds := ["gust", "shield", "magnet"]
		_power(Vector2(hazard_x, _rng.randf_range(220.0, 460.0)), kinds[_rng.randi() % 3])
	return w + gap


func _new_entity(kind: int, pos: Vector2, r: float) -> Node2D:
	var e: Node2D = Entity.new()
	e.kind = kind
	e.position = pos
	e.base_y = pos.y
	e.radius = r
	_entity_layer.add_child(e)
	entities.append(e)
	return e


func _coin(pos: Vector2) -> void:
	var e := _new_entity(Entity.Kind.COIN, pos, 20.0)
	var spr := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 9.0)
	for i in [1, 2, 3, 4, 3, 2]:
		frames.add_frame("default", _t2d("res://assets/items/gold_%d.png" % i))
	spr.sprite_frames = frames
	spr.scale = Vector2.ONE * 0.48
	spr.play("default")
	spr.frame = _rng.randi_range(0, 5)
	e.add_child(spr)
	e.sprite = spr


func _critter(pos: Vector2) -> void:
	var e := _new_entity(Entity.Kind.CRITTER, pos, 24.0)
	e.drift = _rng.randf_range(40.0, 120.0)
	e.bob = _rng.randf_range(20.0, 60.0)
	var spr := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	if _rng.randf() < 0.6:
		frames.set_animation_speed("default", 12.0)
		for i in [1, 2, 3, 4, 5, 4, 3, 2]:
			frames.add_frame("default", _t2d("res://assets/critters/wingMan%d.png" % i))
		spr.scale = Vector2.ONE * 0.42
	else:
		frames.set_animation_speed("default", 8.0)
		frames.add_frame("default", _t2d("res://assets/critters/flyMan_fly.png"))
		frames.add_frame("default", _t2d("res://assets/critters/flyMan_still_fly.png"))
		spr.scale = Vector2.ONE * 0.42
	spr.sprite_frames = frames
	spr.play("default")
	e.add_child(spr)
	e.sprite = spr


func _spike(pos: Vector2) -> void:
	var e := _new_entity(Entity.Kind.SPIKE, pos, 22.0)
	e.bob = _rng.randf_range(0.0, 40.0)
	var spr := Sprite2D.new()
	spr.texture = _t2d("res://assets/critters/spikeBall1.png")
	spr.scale = Vector2.ONE * 0.5
	e.add_child(spr)
	e.sprite = spr


func _power(pos: Vector2, kind: String) -> void:
	var e := _new_entity(Entity.Kind.POWER, pos, 30.0)
	e.power = kind
	var holder := Node2D.new()
	var spr := Sprite2D.new()
	match kind:
		"gust":
			spr.texture = _t2d("res://assets/items/powerup_wings.png")
		"shield":
			spr.texture = _t2d("res://assets/items/powerup_bubble.png")
		_:
			spr.texture = _t2d("res://assets/items/powerup_empty.png")
			var star := Sprite2D.new()
			star.texture = _t2d("res://assets/items/star.png")
			star.scale = Vector2.ONE * 0.55
			spr.add_child(star)
	holder.add_child(spr)
	holder.scale = Vector2.ONE * 0.75
	e.add_child(holder)
	e.sprite = holder


func _update_entities(delta: float) -> void:
	var alive: bool = state == State.PLAY and puff.alive
	for e in entities:
		if not is_instance_valid(e):
			continue
		e.tick(delta)
		if e.dead or not alive:
			continue
		var d: float = e.position.distance_to(puff.position)
		match e.kind:
			Entity.Kind.COIN:
				if puff.magnet_time > 0.0 and d < 300.0:
					e.position = e.position.move_toward(puff.position, (700.0 + (300.0 - d) * 4.0) * delta)
				if d < Puff.RADIUS + 22.0:
					_collect_coin(e)
			Entity.Kind.CRITTER, Entity.Kind.SPIKE:
				if d < Puff.RADIUS * 0.75 + e.radius:
					if puff.gust_time > 0.0 or puff.shield:
						if puff.gust_time <= 0.0:
							puff.shield = false
							Sfx.play("shield_pop")
						e.knock(puff.position)
						Sfx.play("knock")
						_burst(e.position, "res://assets/fx/star_04.png", 8, Color(1, 1, 0.8), 220.0, 0.6, 0.05, 0.1, Vector2(0, 300))
					else:
						_die("Popped!", false)
						return
			Entity.Kind.POWER:
				if d < Puff.RADIUS + e.radius:
					_apply_power(e.power)
					e.collect()
					_burst(e.position, "res://assets/fx/magic_04.png", 12, Color(1, 0.95, 0.6), 220.0, 0.7, 0.05, 0.1, Vector2.ZERO)


func _collect_coin(e: Node2D) -> void:
	e.collect()
	_coins += 1
	_coin_streak = mini(_coin_streak + 1, 12)
	_coin_streak_t = 0.6
	Sfx.play("coin", -8.0, 1.0 + _coin_streak * 0.04, 0.0)
	_burst(e.position, "res://assets/fx/star_06.png", 5, Color(1, 0.9, 0.4), 120.0, 0.45, 0.03, 0.06, Vector2.ZERO)


func _apply_power(kind: String) -> void:
	match kind:
		"gust":
			puff.gust_time = 4.5
			Sfx.play("gust", -3.0)
		"shield":
			puff.shield = true
			Sfx.play("power", -3.0)
		"magnet":
			puff.magnet_time = 9.0
			Sfx.play("power", -3.0)


func _cleanup() -> void:
	var left := cam.position.x - _view_w() * 0.5 - 500.0
	var keep: Array = []
	for e in entities:
		if not is_instance_valid(e):
			continue
		if e.position.x < left or e.position.y > GROUND_Y + 600.0:
			e.queue_free()
		else:
			keep.append(e)
	entities = keep
	for c in _decor_layer.get_children():
		if c.position.x < left - 400.0:
			c.queue_free()


func _burst(pos: Vector2, tex: String, amount: int, color: Color, speed: float, life: float,
		smin: float, smax: float, grav: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.texture = _t2d(tex)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = grav
	p.damping_min = 40.0
	p.damping_max = 120.0
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	p.color = color
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.position = pos
	_fx_layer.add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


# ---------------- automated smoke test ----------------

func _bot_draw() -> void:
	if vine != null or drawing:
		return
	if puff.velocity.y > 0.0 and puff.position.y > 380.0:
		var c: Vector2 = puff.position + Vector2(puff.velocity.x * 0.18, 120.0)
		_begin_vine(c + Vector2(-100, -14))
		_drag_vine(c + Vector2(100, 14))
		_end_vine()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot_dir.path_join(name + ".png"))
	print("shot ", name, " meters=", _meters, " coins=", _coins, " state=", state)


func _run_autoshot() -> void:
	var tree := get_tree()
	await tree.create_timer(1.5).timeout
	await _shot("01_menu")
	start_game()
	await tree.create_timer(1.2).timeout
	await _shot("02_start")
	await tree.create_timer(5.0).timeout
	await _shot("03_play")
	puff.magnet_time = 6.0
	puff.shield = true
	await tree.create_timer(6.0).timeout
	await _shot("04_play")
	puff.gust_time = 3.0
	await tree.create_timer(1.0).timeout
	await _shot("05_gust")
	await tree.create_timer(4.0).timeout
	ui.set_paused(true)
	await tree.create_timer(0.4).timeout
	await _shot("06_pause")
	ui.set_paused(false)
	_tune_panel.set_open(true)
	await tree.create_timer(0.4).timeout
	await _shot("06b_tuning")
	_tune_panel.set_open(false)
	_bot = false
	puff.shield = false
	var waited := 0.0
	while state != State.OVER and waited < 12.0:
		await tree.create_timer(0.25).timeout
		waited += 0.25
	await tree.create_timer(0.6).timeout
	await _shot("07_over")
	tree.quit()


func _test_vine(from: Vector2, to: Vector2) -> void:
	if vine != null and is_instance_valid(vine):
		vine.fade()
	vine = Vine.new()
	_vine_layer.add_child(vine)
	vine.setup(from)
	vine.set_end(to, 1000.0)


## --physics-test: checks a backward bounce and the left-wall bounce, then quits.
func _run_physics_test() -> void:
	var tree := get_tree()
	_bot = false
	start_game()
	await tree.physics_frame
	# Vine from top-right down to bottom-left, under Dandy.
	puff.position = Vector2(_cam_left + 500.0, 250.0)
	puff.velocity = Vector2(_base_speed, 200.0)
	var c: Vector2 = puff.position + Vector2(10, 90)
	_test_vine(c + Vector2(110, -55), c + Vector2(-110, 55))
	print("TEST backward vine placed; screen_x=", snappedf(puff.position.x - _cam_left, 1))
	var t := 0.0
	while t < 3.0 and state == State.PLAY:
		await tree.physics_frame
		t += get_physics_process_delta_time()
		if fmod(t, 0.25) < get_physics_process_delta_time():
			print("  t=", snappedf(t, 0.01), " screen_x=", snappedf(puff.position.x - _cam_left, 1), " y=", snappedf(puff.position.y, 1), " vx=", snappedf(puff.velocity.x, 1))
		if puff.position.y > 450.0 and puff.velocity.y > 0.0 and vine == null:
			_test_vine(puff.position + Vector2(-150, 80), puff.position + Vector2(150, 80))
	# Ceiling: launch Dandy straight up, hard.
	puff.position = Vector2(_cam_left + 400.0, 300.0)
	puff.velocity = Vector2(_base_speed, -1500.0)
	var top := 9999.0
	t = 0.0
	while t < 1.0 and state == State.PLAY:
		await tree.physics_frame
		t += get_physics_process_delta_time()
		top = minf(top, puff.position.y)
	print("TEST ceiling: highest y=", snappedf(top, 1), " limit=", Tune.v("ceiling_y") + Puff.RADIUS, " cam_y=", snappedf(cam.position.y, 1))
	print("TEST done state=", state)
	tree.quit()


## --promo=<folder>: stages a scene for the Play Store feature graphic and saves it.
func _run_promo() -> void:
	var tree := get_tree()
	await tree.create_timer(0.5).timeout
	Sfx.stop_music()
	state = State.PROMO
	_cam_left = 0.0
	var vw := _view_w()
	cam.position = Vector2(vw * 0.5, 360)
	_next_decor_x = -200.0
	for c in _decor_layer.get_children():
		c.queue_free()
	_rng.seed = 11
	_spawn_decor_until(vw + 200.0)
	var p := Vector2(vw * 0.73, 260)
	puff.reset()
	puff.position = p
	puff.velocity = Vector2(300, -200)
	puff.scale = Vector2.ONE * 1.9
	_test_vine(p + Vector2(-150, 120), p + Vector2(110, 175))
	for i in 6:
		var t := i / 5.0
		_coin(Vector2(p.x + 110 + t * 300, 330 - sin(t * PI * 0.5) * 150))
	for e in entities:
		if e.kind == Entity.Kind.COIN:
			e.sprite.stop()
			e.sprite.frame = 0
	_critter(Vector2(p.x - 330, 170))
	ui.show_promo()
	await tree.create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_promo_dir.path_join("feature_raw.png"))
	img.resize(1024, 500, Image.INTERPOLATE_LANCZOS)
	img.save_png(_promo_dir.path_join("feature-graphic-1024x500.png"))
	print("promo saved ", img.get_size())
	tree.quit()
