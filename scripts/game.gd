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
const Catalog := preload("res://scripts/catalog.gd")
const Flower := preload("res://scripts/flower.gd")

## Feel values (gravity, bounce, speeds...) live in the Tune autoload (F1 panel).
const GROUND_Y := 640.0
const TAP_VINE_WIDTH := 130.0
const PX_PER_M := 40.0
const PUFF_SCREEN_X := 330.0
const WALL_PAD := 6.0
const COIN_POINTS := 5
const PERFECT_POINTS := 5         # times the streak
const PERFECT_MAX_STREAK := 5
const PERFECT_BOOST := 1.12       # a perfect bounce leaves this much faster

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
var _features_test := false
var _promo_dir := ""
var _ceiling_cue: Node2D
var _backdrop: Node2D
var _ground: Array = []           # [grass, dirt] sprites, retextured per world
var _world_id := "meadow"
var _world: Dictionary = Catalog.WORLDS["meadow"]
var _level: Dictionary = Catalog.LEVELS["medium"]
var _bounces := 0
var _powers := 0
var _mission_coins := 0           # paid by missions completed during this run
var _revived := false
var _breeze := 0.0                # px/s^2 sideways push (Seaside Cliffs)
var _breeze_goal := 0.0
var _breeze_t := 0.0
var _wind_fx: Node2D


var _thermals: Array = []         # x of each column of warm air (Sunset Dunes)
var _next_thermal_x := 0.0
var _thermal_fx: Node2D
var _soft_landing := false        # the cake can still save Dandy (Candy Hills)

const THERMAL_W := 180.0
const THERMAL_LIFT := 1900.0      # px/s^2, twice gravity
const THERMAL_MAX_UP := 640.0


## Columns of rising warm air: wavy streaks climbing from the ground.
class Thermals extends Node2D:
	var columns: Array = []
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for x: float in columns:
			for k in 4:
				var w := THERMAL_W * (0.28 + k * 0.24)
				draw_rect(Rect2(x - w * 0.5, 40.0, w, GROUND_Y - 40.0), Color(1.0, 0.95, 0.75, 0.05))
			for i in 9:
				var rise := fposmod(_t * (170.0 + (i % 3) * 45.0) + i * 97.0, 600.0)
				var y := GROUND_Y - rise
				var at := x + (i - 4) * THERMAL_W * 0.105
				var a := 0.6 * sin(PI * rise / 600.0)
				var pts := PackedVector2Array()
				for j in 7:
					pts.append(Vector2(at + sin(_t * 3.0 + i + j * 0.9) * 5.0, y + j * 9.0))
				draw_polyline(pts, Color(1.0, 0.97, 0.85, a), 3.5, true)


## Streaks of wind that drift across the screen while a sea breeze blows.
class WindLines extends Node2D:
	var strength := 0.0           # -1..1, sign is the direction
	var left := 0.0
	var width := 1280.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var a := absf(strength)
		if a < 0.03:
			return
		var dir := signf(strength)
		for i in 16:
			var speed := 260.0 + (i % 5) * 70.0
			var x := left + fposmod(i * 131.0 + dir * _t * speed, width)
			var y := 90.0 + fmod(i * 67.0, 480.0) + sin(_t * 2.0 + i) * 10.0
			var length := 40.0 + (i % 3) * 22.0
			draw_line(Vector2(x, y), Vector2(x - dir * length, y), Color(1, 1, 1, 0.55 * a), 3.0, true)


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


## A flag planted at the player's best distance in this world, to chase and pass.
class RecordFlag extends Node2D:
	var text := ""
	var font: Font

	func _draw() -> void:
		for i in 22:
			draw_line(Vector2(0, -90 - i * 26), Vector2(0, -104 - i * 26), Color(1, 1, 1, 0.55), 3.0, true)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var at := Vector2(-w * 0.5, -122)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 8, Color(0.12, 0.25, 0.38))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.92, 0.5))


## Tutorial: a dashed vine with a finger drawing it, over and over.
class GhostVine extends Node2D:
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var _t := 0.0

	func aim(from: Vector2, to: Vector2) -> void:
		a = from
		b = to
		_t = 0.0

	func _process(delta: float) -> void:
		if visible:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var k := clampf(fmod(_t, 1.7) / 1.1, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var n := 12
		for i in n:
			draw_line(a.lerp(b, (i + 0.15) / n), a.lerp(b, (i + 0.7) / n), Color(1, 1, 1, 0.55), 6.0, true)
		var tip := a.lerp(b, k)
		draw_line(a, tip, Color(0.45, 0.85, 0.3, 0.9), 11.0, true)
		draw_circle(tip, 26.0, Color(1, 1, 1, 0.35), true, -1.0, true)
		draw_circle(tip, 15.0, Color(1, 1, 1, 0.95), true, -1.0, true)


const TUTORIAL := [
	"Drag your finger under Dandy to draw a vine!",
	"Land right in the middle of it for a PERFECT bounce!",
	"Slope it down to the right to launch forward!",
]
var _tut_step := 0                # 1-3 while teaching, 0 = off
var _tut_frozen := false          # the world waits for the player to draw
var _tut_drawn := false           # the vine in play answers the current step
var _ghost: Node2D

var _streak := 0                  # perfect bounces in a row, up to PERFECT_MAX_STREAK
var _perfects := 0
var _bonus := 0
var _flower := ""                 # what this run grew
var _garden_on := false           # the menu shows the garden, runs don't
var _next_flower_x := 0.0
var _flower_i := 0

const MIN_FLAG_M := 25            # too close to the start to be worth a flag
var _record_m := 0                # the flag's distance this run, 0 = none or passed
var _run_time := 0.0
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
		if a.begins_with("--scores-test="):
			_shot_dir = a.substr(14)
		if a.begins_with("--features-test="):
			_shot_dir = a.substr(16)
			_features_test = true
		if a.begins_with("--promo="):
			_promo_dir = a.substr(8)

	_backdrop = Backdrop.new()
	add_child(_backdrop)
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
	_ghost = GhostVine.new()
	_ghost.z_index = 6
	_ghost.visible = false
	add_child(_ghost)
	_ceiling_cue = CeilingCue.new()
	_ceiling_cue.z_index = 4
	add_child(_ceiling_cue)
	_thermal_fx = Thermals.new()
	_thermal_fx.columns = _thermals
	_thermal_fx.z_index = -2
	add_child(_thermal_fx)
	_wind_fx = WindLines.new()
	_wind_fx.z_index = 4
	add_child(_wind_fx)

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
	ui.world_browsed.connect(_on_world_browsed)
	ui.settings_changed.connect(_apply_settings)
	ui.tutorial_wanted.connect(func() -> void:
		Save.tutorial_done = false
		Save.select_world("meadow")
		start_game())
	ui.tutorial_skipped.connect(_end_tutorial)
	ui.skin_changed.connect(func(id: String) -> void: puff.set_skin(id))
	if OS.has_feature("web") and Save.on_phone():
		get_viewport().size_changed.connect(_pause_if_upright)

	_tune_panel = TunePanel.new()
	add_child(_tune_panel)
	_tune_panel.toggled.connect(_on_tune_toggled)

	_apply_world(Save.world)
	go_menu()
	if _auto:
		_run_autoshot()
	elif _test_mode:
		_run_physics_test()
	elif _promo_dir != "":
		_run_promo()
	elif _features_test:
		_run_features_test()
	elif _shot_dir != "":
		_run_scores_test()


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
	_ground.append(grass)
	var dirt := Sprite2D.new()
	dirt.texture = _t2d("res://assets/world/grassCenter.png")
	dirt.centered = false
	dirt.region_enabled = true
	dirt.region_rect = Rect2(0, 0, 1400, 700)
	dirt.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	dirt.position = Vector2(0, GROUND_Y + 66)
	par.add_child(dirt)
	_ground.append(dirt)
	add_child(par)


# ---------------- worlds ----------------

const GROUND_TEX := {
	"meadow": ["res://assets/world/grassMid.png", "res://assets/world/grassCenter.png"],
	"seaside": ["res://assets/worlds/seaside/sandMid.png", "res://assets/worlds/seaside/sandCenter.png"],
	"snowy": ["res://assets/worlds/snowy/tundraMid.png", "res://assets/worlds/snowy/tundraCenter.png"],
	"desert": ["res://assets/worlds/seaside/sandMid.png", "res://assets/worlds/seaside/sandCenter.png"],
	"candy": ["res://assets/worlds/candy/cakeMid.png", "res://assets/worlds/candy/cakeCenter.png"],
	"moon": ["res://assets/worlds/moon/stoneMid.png", "res://assets/worlds/moon/stoneCenter.png"],
}


## Switches the look and the rules (twists) to a world.
func _apply_world(id: String) -> void:
	if not Catalog.WORLDS.has(id):
		id = "meadow"
	_world_id = id
	_world = Catalog.WORLDS[id]
	_backdrop.set_world(id)
	_ground[0].texture = _t2d(GROUND_TEX[id][0])
	_ground[1].texture = _t2d(GROUND_TEX[id][1])
	for g in _ground:
		g.modulate = {"desert": Color(1.0, 0.84, 0.66), "moon": Color(0.6, 0.6, 0.88)}.get(id, Color.WHITE)


func _gravity() -> float:
	return Tune.v("gravity") * float(_world.get("gravity_mul", 1.0))


func _on_world_browsed(id: String) -> void:
	_apply_world(id)
	if state == State.MENU:
		_reset_world()


func _ceiling_y() -> float:
	return Tune.v("ceiling_y") + float(_world["ceiling_add"])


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
	puff.set_skin(Save.skin)
	puff.scale = Vector2.ONE * (1.6 if _garden_on else 1.0)  # the star of the menu
	puff.position = Vector2(0, 360)
	_bounces = 0
	_powers = 0
	_mission_coins = 0
	_revived = false
	_run_time = 0.0
	_record_m = 0
	_streak = 0
	_perfects = 0
	_bonus = 0
	_flower = ""
	_tut_step = 0
	_tut_frozen = false
	_tut_drawn = false
	_ghost.visible = false
	_flower_i = 0
	_breeze = 0.0
	_breeze_goal = 0.0
	_breeze_t = _rng.randf_range(3.0, 5.0)
	_wind_fx.strength = 0.0
	_thermals.clear()
	_next_thermal_x = 1300.0
	_soft_landing = _world.get("soft_ground", false)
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
	_next_flower_x = cam.position.x - _view_w() * 0.5
	_spawn_decor_until(cam.position.x + _view_w())


func go_menu() -> void:
	get_tree().paused = false
	_garden_on = true
	_apply_world(Save.world)
	_reset_world()
	state = State.MENU
	_apply_settings()
	ui.show_menu()
	Sfx.play_music("menu")


func start_game() -> void:
	get_tree().paused = false
	_garden_on = false
	_level = Catalog.LEVELS[Save.level]
	_apply_world(Save.world)
	_reset_world()
	state = State.PLAY
	puff.position = Vector2(0, 430)
	puff.velocity = Vector2(_base_speed, -560)
	# A starter vine so the very first bounce teaches the idea.
	vine = Vine.new()
	vine.icy = _is_icy()
	_vine_layer.add_child(vine)
	vine.setup(Vector2(260, 585))
	vine.set_end(Vector2(560, 600), 1000.0)
	_plant_record_flag()
	ui.show_hud()
	ui.show_hint(Save.tutorial_done and not Save.knows_perfect)
	_tut_step = 0 if Save.tutorial_done else 1
	ui.set_tutorial("", _tut_step > 0)
	_apply_settings()
	Sfx.play("start", -4.0)
	Sfx.play_music("game")


func _plant_record_flag() -> void:
	_record_m = Save.best_in(_world_id)
	if _record_m < MIN_FLAG_M:
		_record_m = 0
		return
	var f := RecordFlag.new()
	f.font = load("res://assets/font/KenneyFuture.ttf")
	f.text = "YOUR BEST %d m" % _record_m
	f.z_index = 1
	f.position = Vector2(_start_x + _record_m * PX_PER_M, GROUND_Y + 6.0)
	var s := Sprite2D.new()
	s.texture = _t2d("res://assets/world/flagRed.png")
	s.offset = Vector2(24, -35)
	s.scale = Vector2.ONE * 1.4
	f.add_child(s)
	_decor_layer.add_child(f)


func _on_pause_toggled(p: bool) -> void:
	if state != State.PLAY and p:
		return
	get_tree().paused = p or _tune_panel.is_open()
	_apply_settings()
	if p:
		drawing = false


func _on_tune_toggled(open: bool) -> void:
	drawing = false
	get_tree().paused = open or ui.is_pause_open()


func _die(title: String, plant: bool) -> void:
	if state != State.PLAY:
		return
	if _try_second_chance(plant):
		return
	state = State.DYING
	_dying_t = 0.0
	_buzz(70, 0.8)
	_death_title = title
	drawing = false
	ui.show_hint(false)
	ui.set_power("")
	var at: Vector2 = puff.position
	_burst(at, "res://assets/fx/circle_05.png", 34, Color(1, 1, 1, 0.95), 260.0, 1.6, 0.03, 0.07, Vector2(0, -30))
	_burst(at, "res://assets/fx/star_04.png", 10, Color(1, 1, 0.85, 0.9), 200.0, 0.8, 0.05, 0.1, Vector2(0, 200))
	puff.hide_puff()
	_ceiling_cue.alpha = 0.0
	# The run grows a flower, right where Dandy (or its seeds) came down.
	_flower = Save.pick_flower(_meters, _world_id)
	if _flower != "":
		_plant_flower(_flower, Vector2(at.x, GROUND_Y + 8), 0.25 if plant else 0.8)
	elif plant:
		_plant_sprout(Vector2(at.x, GROUND_Y + 8))
	if plant:
		Sfx.play("plant")
	else:
		Sfx.play("pop")


## Spends a Second Chance (if the player has one and hasn't used one this run)
## and springs Dandy back up with a moment of invulnerability.
func _try_second_chance(plant: bool) -> bool:
	if _revived or not Save.use_second_chance():
		return false
	_revived = true
	var at: Vector2 = puff.position
	if plant:
		_plant_sprout(Vector2(at.x, GROUND_Y + 8))
	_burst(at, "res://assets/fx/magic_04.png", 16, Color(0.7, 1.0, 0.6), 260.0, 0.8, 0.05, 0.11, Vector2.ZERO)
	puff.position = Vector2(maxf(at.x, _cam_left + 260.0), minf(at.y, GROUND_Y - 90.0))
	puff.velocity = Vector2(_base_speed, -880.0)
	puff.invuln_time = 2.2
	puff.squash(Vector2.UP)
	if vine != null and is_instance_valid(vine):
		vine.fade()
	vine = null
	drawing = false
	Sfx.play("power", -2.0)
	ui.toast("SECOND CHANCE!")
	return true


func _plant_flower(kind: String, at: Vector2, delay: float) -> void:
	var f := Flower.new()
	f.kind = kind
	f.position = at
	_fx_layer.add_child(f)
	f.grow(delay)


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
	_apply_settings()
	var score := Catalog.level_score(_meters + _coins * COIN_POINTS + _bonus, Save.level)
	var stats := _run_stats()
	stats["flower"] = _flower
	var result := Save.record_run(score, stats)
	_announce_missions(result["missions"])
	result["mission_coins"] = _mission_coins
	result["perfects"] = _perfects
	result["perfect_points"] = _bonus
	ui.show_game_over(_death_title, score, _meters, _coins, result)
	ui.send_run(_world_id, Save.level, _meters, _coins, _bonus, ceili(_run_time), score)
	Sfx.play("new_best" if result["best"] or result["world_best"] else "game_over", -2.0)


func _run_stats() -> Dictionary:
	return {"coins": _coins, "meters": _meters, "bounces": _bounces, "powers": _powers}


func _announce_missions(done: Array) -> void:
	for m in done:
		_mission_coins += int(m["reward"])
		ui.mission_popup(m)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android back button: pause during a run, otherwise go to menu / quit.
			if ui.close_panels():
				pass
			elif state == State.PLAY:
				ui.set_paused(not ui.is_pause_open())
			elif state == State.OVER:
				go_menu()
			elif state == State.MENU and not OS.has_feature("web"):
				get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			# Switching apps or losing focus pauses an active run.
			if state == State.PLAY and not ui.is_pause_open() and not Save.is_test_run():
				ui.set_paused(true)


## In a browser, a phone held upright shows "Turn your phone sideways" over the game.
func _pause_if_upright() -> void:
	var size := DisplayServer.window_get_size()
	if size.y > size.x and state == State.PLAY and not ui.is_pause_open():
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
	puff.position.y = 216.0 + sin(_t * 1.8) * 12.0
	puff.velocity = Vector2(70.0, cos(_t * 1.8) * 40.0)
	cam.position.x = puff.position.x
	cam.position.y = 360.0
	_cam_left = cam.position.x - _view_w() * 0.5
	_spawn_decor_until(cam.position.x + _view_w())
	_cleanup()


func _play_update(delta: float) -> void:
	if _tut_step > 0 and _update_tutorial():
		return
	_run_time += delta  # real seconds: the leaderboard compares them with its own clock
	delta *= float(_level["pace"])
	var steps := 4
	for i in steps:
		# The screen scrolls forward on its own; its left edge is a bouncy wall.
		_cam_left += _base_speed * (delta / steps)
		_step_puff(delta / steps)
		if state != State.PLAY:
			return
	_max_x = maxf(_max_x, puff.position.x)
	_meters = int((_max_x - _start_x) / PX_PER_M)
	if _record_m > 0 and _meters > _record_m:
		_record_m = 0
		ui.toast("NEW RECORD!")
		Sfx.play("new_best", -6.0)
	_base_speed = minf(Tune.v("start_speed") + _meters * Tune.v("speed_ramp") * float(_level["ramp"]), maxf(Tune.v("top_speed"), Tune.v("start_speed")))
	_update_camera(delta)
	_update_ceiling_cue(delta)
	_update_breeze(delta)
	_spawn_until(cam.position.x + _view_w() * 0.5 + 500.0)
	_update_entities(delta)
	_cleanup()
	_coin_streak_t -= delta
	if _coin_streak_t <= 0.0:
		_coin_streak = 0
	ui.set_hud(_meters, _coins)
	_announce_missions(Save.finish_missions(_run_stats(), false))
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
		v.y = minf(v.y + _gravity() * dt, Tune.v("max_fall"))
		if _in_thermal(puff.position.x) and v.y > -THERMAL_MAX_UP:
			v.y = maxf(v.y - THERMAL_LIFT * dt, -THERMAL_MAX_UP)
		# A gentle breeze slowly eases Dandy back toward the scroll speed.
		v.x = lerpf(v.x, _base_speed, 1.0 - exp(-Tune.v("wind") * dt))
		v.x += _breeze * dt
	puff.velocity = v
	puff.position += v * dt

	if vine != null and is_instance_valid(vine) and puff.gust_time <= 0.0:
		var n: Vector2 = vine.contact_normal(puff.position, Puff.RADIUS)
		if n != Vector2.ZERO and puff.velocity.dot(n) < 0.0:
			_bounce(n)

	# Sky ceiling: Dandy can't climb above the height limit (no skipping the
	# hazards by flying over everything); it gets knocked back down.
	var ceil_y := _ceiling_y() + Puff.RADIUS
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
		if puff.invuln_time > 0.0:
			puff.position.y = GROUND_Y - 20.0
			puff.velocity.y = -880.0
			puff.squash(Vector2.UP)
		elif puff.gust_time > 0.0:
			puff.position.y = GROUND_Y - 20.0
		elif puff.shield:
			puff.shield = false
			puff.position.y = GROUND_Y - 20.0
			puff.velocity = Vector2(maxf(puff.velocity.x, _base_speed), -900.0)
			puff.squash(Vector2.UP)
			_burst(puff.position, "res://assets/fx/circle_05.png", 16, Color(0.7, 0.9, 1.0, 0.9), 260.0, 0.6, 0.04, 0.08, Vector2.ZERO)
			Sfx.play("shield_pop")
		elif _soft_landing:
			_soft_landing = false
			puff.position.y = GROUND_Y - 20.0
			puff.velocity = Vector2(maxf(puff.velocity.x, _base_speed), -860.0)
			puff.squash(Vector2.UP)
			_burst(puff.position, "res://assets/worlds/candy/heart.png", 12, Color.WHITE, 300.0, 0.9, 0.25, 0.5, Vector2(0, 350))
			_buzz(40, 0.6)
			Sfx.play("shield_pop", 0.0, 0.8)
			ui.toast("SOFT LANDING!")
		else:
			_die("Planted!", true)


func _bounce(n: Vector2) -> void:
	# True reflection off the vine: the vine's slope decides the direction,
	# so a vine rising to the right sends Dandy backward.
	var v_in: Vector2 = puff.velocity
	var v := v_in - (1.0 + Tune.v("restitution")) * v_in.dot(n) * n
	var out := v.dot(n)
	var bmin := Tune.v("bounce_min") * float(_world["bounce_mul"])
	if out < bmin:
		v += n * (bmin - out)
	var perfect: bool = vine.is_middle(puff.position)
	if perfect:
		v *= PERFECT_BOOST
	var cap := Tune.v("max_speed")
	if v.length() > cap:
		v = v.normalized() * cap
	puff.velocity = v
	if _test_mode:
		print("BOUNCE normal=", n.snappedf(0.01), " v_in=", v_in.snappedf(1), " v_out=", v.snappedf(1), " perfect=", perfect)
	puff.position = vine.closest_point(puff.position) + n * (Puff.RADIUS + Vine.HALF_W + 1.0)
	puff.squash(n)
	_burst(puff.position - n * 18.0, "res://assets/fx/circle_05.png", 10, Color(1, 1, 1, 0.9), 160.0, 0.7, 0.025, 0.05, Vector2(0, -40))
	_burst(puff.position - n * 24.0, "res://assets/fx/particle_green.png", 6, Color(1, 1, 1, 0.9), 180.0, 0.6, 0.12, 0.22, Vector2(0, 500))
	vine.snap(n)
	vine = null
	drawing = false
	_bounces += 1
	if perfect:
		_perfect_bounce(n)
	else:
		_streak = 0
		Sfx.play("bounce", -3.0)
		_buzz(12, 0.35)
	ui.show_hint(_tut_step == 0 and not Save.knows_perfect)
	if _tut_step > 0 and _tut_drawn:
		_tut_drawn = false
		_tut_step += 1
		if _tut_step > TUTORIAL.size():
			_end_tutorial()
			ui.toast("You've got it!")


## Hitting the middle of a vine: more height, and points that grow with the streak.
func _perfect_bounce(n: Vector2) -> void:
	_streak = mini(_streak + 1, PERFECT_MAX_STREAK)
	_perfects += 1
	Save.knows_perfect = true
	var points := PERFECT_POINTS * _streak
	_bonus += points
	Sfx.play("bounce", -2.0, 1.0 + _streak * 0.07, 0.0)
	Sfx.play("select", -5.0, 0.9 + _streak * 0.12, 0.0)
	_buzz(28, 0.7)
	_burst(puff.position - n * 20.0, "res://assets/fx/star_04.png", 14, Color(1, 0.9, 0.45), 300.0, 0.6, 0.05, 0.1, Vector2(0, 250))
	var l := Label.new()
	l.text = "PERFECT!  +%d" % points if _streak < 2 else "PERFECT x%d  +%d" % [_streak, points]
	l.add_theme_font_override("font", load("res://assets/font/KenneyFuture.ttf"))
	l.add_theme_font_size_override("font_size", 24 + _streak * 2)
	l.add_theme_color_override("font_color", Color(1, 0.92, 0.45))
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.25, 0.38))
	l.add_theme_constant_override("outline_size", 9)
	l.position = puff.position + Vector2(34, 6)
	_fx_layer.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tw.tween_callback(l.queue_free)


# ---------------- comfort: vibration and battery ----------------

func _buzz(ms: int, strength: float) -> void:
	if Save.vibration and Save.can_vibrate():
		Input.vibrate_handheld(ms, strength)


## Menus don't need 60 frames a second, and the game itself never needs more:
## its physics runs at 60. Computers are left alone unless battery saver is on.
func _apply_settings() -> void:
	puff.low_effects = Save.battery_saver
	if not (Save.on_phone() or Save.battery_saver):
		Engine.max_fps = 0
	elif state == State.PLAY and not get_tree().paused or state == State.DYING:
		Engine.max_fps = 60
	else:
		Engine.max_fps = 30


# ---------------- tutorial ----------------

## Freezes the world when Dandy needs a vine, and shows how to draw it. Returns
## true while frozen.
func _update_tutorial() -> bool:
	if not _tut_frozen:
		if puff.velocity.y > 60.0 and puff.position.y > 290.0 and not _will_catch():
			_tut_frozen = true
			_tut_drawn = false
			var arm := Vector2(105, 34) if _tut_step == 3 else Vector2(105, 0)
			# Dandy touches the vine side-on, so the middle lies along the vine's normal.
			var down := Vector2(-arm.y, arm.x).normalized()
			var at := _path_point(minf(puff.position.y + 135.0, GROUND_Y - 60.0)) + down * (Puff.RADIUS + Vine.HALF_W)
			_ghost.aim(at - arm, at + arm)
			_ghost.visible = true
			ui.set_tutorial(TUTORIAL[_tut_step - 1], true)
		return _tut_frozen
	if vine == null or not is_instance_valid(vine) or drawing:
		return true
	if _will_catch():
		_tut_frozen = false
		_tut_drawn = true
		_ghost.visible = false
		ui.set_tutorial("", true)
		return false
	ui.set_tutorial("Not quite! Draw it right under Dandy.", true)
	vine.fade()
	vine = null
	return true


func _end_tutorial() -> void:
	_tut_step = 0
	_tut_frozen = false
	_ghost.visible = false
	ui.set_tutorial("", false)
	Save.tutorial_done = true
	Save.save_data()


## Where Dandy will be when it has fallen to this height.
func _path_point(y: float) -> Vector2:
	var pos: Vector2 = puff.position
	var v: Vector2 = puff.velocity
	for i in 240:
		if pos.y >= y:
			break
		v.y = minf(v.y + _gravity() / 120.0, Tune.v("max_fall"))
		pos += v / 120.0
	return pos


## Will the vine in play catch Dandy before the ground does?
func _will_catch() -> bool:
	if vine == null or not is_instance_valid(vine) or not vine.collidable:
		return false
	var pos: Vector2 = puff.position
	var v: Vector2 = puff.velocity
	for i in 240:
		v.y = minf(v.y + _gravity() / 120.0, Tune.v("max_fall"))
		pos += v / 120.0
		var n: Vector2 = vine.contact_normal(pos, Puff.RADIUS)
		if n != Vector2.ZERO and v.dot(n) < 0.0:
			return true
		if pos.y > GROUND_Y:
			break
	return false


func _update_camera(delta: float) -> void:
	# The camera only jumps ahead when Dandy outruns the follow point.
	var follow := _view_w() * Tune.v("follow_x")
	if puff.position.x - _cam_left > follow:
		_cam_left = puff.position.x - follow
	cam.position.x = _cam_left + _view_w() * 0.5
	# Follow Dandy upward only as far as the sky ceiling allows.
	var target_y := clampf(puff.position.y + 150.0, minf(_ceiling_y() + 320.0, 360.0), 360.0)
	cam.position.y = lerpf(cam.position.y, target_y, 1.0 - exp(-4.0 * delta))


func _update_ceiling_cue(delta: float) -> void:
	var gap: float = puff.position.y - Puff.RADIUS - _ceiling_y()
	var target := clampf(1.0 - gap / 180.0, 0.0, 1.0) if state == State.PLAY else 0.0
	_ceiling_cue.alpha = lerpf(_ceiling_cue.alpha, target, 1.0 - exp(-8.0 * delta))
	_ceiling_cue.y = _ceiling_y()
	_ceiling_cue.left = _cam_left - 40.0
	_ceiling_cue.width = _view_w() + 80.0


## Seaside Cliffs: every few seconds a sea breeze blows forward or back.
func _update_breeze(delta: float) -> void:
	if not _world["breeze"]:
		return
	_breeze_t -= delta
	if _breeze_t <= 0.0:
		if _breeze_goal == 0.0:
			_breeze_goal = (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(120.0, 180.0)
			_breeze_t = _rng.randf_range(2.5, 4.0)
		else:
			_breeze_goal = 0.0
			_breeze_t = _rng.randf_range(3.5, 6.0)
	_breeze = lerpf(_breeze, _breeze_goal, 1.0 - exp(-2.5 * delta))
	_wind_fx.strength = clampf(_breeze / 200.0, -1.0, 1.0)
	_wind_fx.left = _cam_left - 40.0
	_wind_fx.width = _view_w() + 80.0
	if absf(_breeze) > 40.0:
		ui.set_breeze("BREEZE  >>>" if _breeze > 0.0 else "<<<  BREEZE")
	else:
		ui.set_breeze("")


func _in_thermal(x: float) -> bool:
	for t: float in _thermals:
		if absf(x - t) < THERMAL_W * 0.5:
			return true
	return false


func _is_icy() -> bool:
	return float(_world["vine_life"]) > 0.0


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
	vine.icy = _is_icy()
	_vine_layer.add_child(vine)
	vine.setup(p)
	drawing = true
	Sfx.play("draw", -6.0)


func _drag_vine(p: Vector2) -> void:
	if vine != null and is_instance_valid(vine) and drawing:
		vine.set_end(p, Tune.v("vine_max_len") + Save.vine_bonus())


func _end_vine() -> void:
	if not drawing:
		return
	drawing = false
	if vine != null and is_instance_valid(vine) and vine.length() < Vine.MIN_LEN:
		vine.make_tap_platform(TAP_VINE_WIDTH)
	if vine != null and is_instance_valid(vine) and _is_icy():
		vine.start_life(float(_world["vine_life"]) / float(_level["pace"]))


# ---------------- spawning ----------------

func _spawn_until(limit_x: float) -> void:
	while _next_chunk_x < limit_x:
		_next_chunk_x += _spawn_chunk(_next_chunk_x)
	while _world.get("thermals", false) and _next_thermal_x < limit_x:
		_thermals.append(_next_thermal_x)
		_next_thermal_x += _rng.randf_range(1000.0, 1700.0)
	while not _thermals.is_empty() and _thermals[0] < _cam_left - THERMAL_W:
		_thermals.pop_front()
	_spawn_decor_until(limit_x + 300.0)


func _spawn_decor_until(limit_x: float) -> void:
	while _next_decor_x < limit_x:
		var res: Array = Decor.piece(_rng, _world_id)
		var node: Node2D = res[0]
		node.position = Vector2(_next_decor_x, GROUND_Y + 12.0)
		_decor_layer.add_child(node)
		_next_decor_x += float(res[1]) + _rng.randf_range(40.0, 260.0)
	# The menu strolls through the player's garden, newest flowers first.
	while _garden_on and not Save.garden.is_empty() and _next_flower_x < limit_x:
		var f := Flower.new()
		f.kind = Save.garden[Save.garden.size() - 1 - _flower_i]
		f.position = Vector2(_next_flower_x, GROUND_Y + 8.0)
		f.scale = Vector2.ONE * _rng.randf_range(0.9, 1.15)
		f.z_index = 1
		_decor_layer.add_child(f)
		_next_flower_x += _rng.randf_range(44.0, 84.0)
		_flower_i += 1
		if _flower_i >= Save.garden.size():
			_flower_i = 0
			_next_flower_x += 260.0


func _spawn_chunk(x0: float) -> float:
	var danger := float(_level["danger"])
	var d := clampf((x0 - _start_x) / PX_PER_M / 1500.0 * danger, 0.0, 1.0)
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
	if x0 - _start_x > 1800.0 and _rng.randf() < (0.22 + 0.5 * d) * danger:
		_critter(Vector2(hazard_x + 200.0, _rng.randf_range(160.0, 520.0)))
		placed_hazard = true
	if d > 0.25 and _rng.randf() < 0.35 * d * danger:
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


const LOCAL_CRITTERS := {
	"desert": ["res://assets/worlds/desert/ladyBug_fly.png", "res://assets/worlds/desert/ladyBug.png"],
	"candy": ["res://assets/worlds/candy/bee_fly.png", "res://assets/worlds/candy/bee.png"],
	"moon": ["res://assets/worlds/moon/bat_fly.png", "res://assets/worlds/moon/bat.png"],
}


func _critter(pos: Vector2) -> void:
	var e := _new_entity(Entity.Kind.CRITTER, pos, 24.0)
	e.drift = _rng.randf_range(40.0, 120.0)
	e.bob = _rng.randf_range(20.0, 60.0)
	var spr := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	if _world_id == "seaside" and _rng.randf() < 0.65:
		# Flying fish leap out of the sea.
		frames.set_animation_speed("default", 6.0)
		if _rng.randf() < 0.5:
			frames.add_frame("default", _t2d("res://assets/worlds/seaside/fishSwim1.png"))
			frames.add_frame("default", _t2d("res://assets/worlds/seaside/fishSwim2.png"))
		else:
			frames.add_frame("default", _t2d("res://assets/worlds/seaside/fishPink.png"))
			frames.add_frame("default", _t2d("res://assets/worlds/seaside/fishPink_swim.png"))
		spr.scale = Vector2.ONE * 0.8
	elif LOCAL_CRITTERS.has(_world_id) and _rng.randf() < 0.65:
		frames.set_animation_speed("default", 9.0)
		for path in LOCAL_CRITTERS[_world_id]:
			frames.add_frame("default", _t2d(path))
		spr.scale = Vector2.ONE * 0.8
	elif _rng.randf() < 0.6:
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
					if puff.invuln_time > 0.0:
						continue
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
	_buzz(6, 0.2)
	_coins += 1
	_coin_streak = mini(_coin_streak + 1, 12)
	_coin_streak_t = 0.6
	Sfx.play("coin", -8.0, 1.0 + _coin_streak * 0.04, 0.0)
	_burst(e.position, "res://assets/fx/star_06.png", 5, Color(1, 0.9, 0.4), 120.0, 0.45, 0.03, 0.06, Vector2.ZERO)


func _apply_power(kind: String) -> void:
	_powers += 1
	match kind:
		"gust":
			puff.gust_time = 4.5 * Save.power_mul()
			Sfx.play("gust", -3.0)
		"shield":
			puff.shield = true
			Sfx.play("power", -3.0)
		"magnet":
			puff.magnet_time = 9.0 * Save.power_mul()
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
	if Save.battery_saver:
		amount = maxi(amount / 3, 2)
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
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	img.save_png(_shot_dir.path_join(name + ".png"))
	print("shot ", name, " meters=", _meters, " coins=", _coins, " state=", state)


func _run_autoshot() -> void:
	var tree := get_tree()
	await tree.create_timer(1.5).timeout
	await _shot("01_menu")
	# Shop: upgrades, skins, boosts (the test save starts with --coins=N).
	ui.open_shop()
	await tree.create_timer(0.4).timeout
	await _shot("01b_shop_upgrades")
	Save.buy_upgrade("vine_len")
	Save.buy_upgrade("vine_len")
	Save.buy_upgrade("power_time")
	Save.buy_upgrade("coin_bonus")
	ui._set_tab("upgrades")
	await tree.create_timer(0.3).timeout
	await _shot("01c_shop_upgrades_bought")
	Save.buy_skin("golden")
	puff.set_skin(Save.skin)
	ui._set_tab("skins")
	await tree.create_timer(0.4).timeout
	await _shot("01d_shop_skins")
	Save.buy_second_chance()
	ui._set_tab("boosts")
	await tree.create_timer(0.3).timeout
	await _shot("01e_shop_boosts")
	ui.close_panels()
	ui.open_missions()
	await tree.create_timer(0.3).timeout
	await _shot("01f_missions")
	ui.close_panels()
	# Worlds: preview a locked world, unlock it, play it.
	ui._browse(1)
	await tree.create_timer(0.8).timeout
	await _shot("01g_menu_seaside_locked")
	ui._on_play()
	await tree.create_timer(0.5).timeout
	await _shot("01h_menu_seaside_unlocked")
	start_game()
	await tree.create_timer(3.0).timeout
	_breeze_goal = -200.0
	_breeze_t = 4.0
	await tree.create_timer(1.6).timeout
	await _shot("02a_seaside_breeze")
	print("BREEZE breeze=", snappedf(_breeze, 1), " screen_x=", snappedf(puff.position.x - _cam_left, 1))
	go_menu()
	ui._browse(1)
	ui._on_play()
	await tree.create_timer(0.8).timeout
	await _shot("01i_menu_snowy")
	start_game()
	await tree.create_timer(5.0).timeout
	await _shot("02b_snowy_play")
	go_menu()
	Save.add_coins(20000)
	for id in ["desert", "candy", "moon"]:
		ui._browse(1)
		await tree.create_timer(0.3).timeout
		await _shot("01j_menu_%s" % id)
		ui._on_play()
		start_game()
		for i in 2:
			await tree.create_timer(3.0).timeout
			await _shot("02c_%s_%d" % [id, i + 1])
		go_menu()
	ui.open_shop()
	ui._set_tab("skins")
	for i in 4:
		ui._skin_page = i
		ui._fill_shop()
		await tree.create_timer(0.25).timeout
		await _shot("01k_skins_%d" % (i + 1))
	ui.close_panels()
	ui._browse(1)
	await tree.create_timer(0.5).timeout
	# The original meadow run.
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
	# Let Dandy fall: the Second Chance revives it once, then the run ends.
	_bot = false
	puff.shield = false
	Save.buy_second_chance()
	var waited := 0.0
	while not _revived and waited < 8.0:
		await tree.create_timer(0.05).timeout
		waited += 0.05
	await tree.create_timer(0.3).timeout
	await _shot("07a_second_chance")
	print("SECOND CHANCE revived=", _revived, " left=", Save.second_chances, " state=", state)
	waited = 0.0
	while state != State.OVER and waited < 12.0:
		await tree.create_timer(0.25).timeout
		waited += 0.25
	await tree.create_timer(0.6).timeout
	await _shot("07_over")
	print("SAVE coins=", Save.total_coins, " missions=", Save.missions)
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


## --scores-test=<folder> --server=http://127.0.0.1:8787: plays through the high
## score screens against a local leaderboard (node server/dev/dev.mjs --seed).
func _run_scores_test() -> void:
	var tree := get_tree()
	var fails := 0
	# Results also go to a file: a phone or simulator has no console to read.
	var results: PackedStringArray = []
	var check := func(what: String, good: bool) -> int:
		results.append(("ok    " if good else "FAIL  ") + what)
		print(results[-1])
		return 0 if good else 1
	var finish := func(meters: int, coins: int, bonus := 0) -> void:
		start_game()
		state = State.OVER
		_meters = meters
		_coins = coins
		_bonus = bonus
		_run_time = 25.0
		_finish_run()
	if OS.has_feature("mobile"):
		# Simulators draw without a graphics chip: use fewer pixels.
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	# Waits for online requests to finish, however slow the device is.
	var settle := func() -> void:
		var limit := Time.get_ticks_msec() + 30000
		while Online.busy > 0 and Time.get_ticks_msec() < limit:
			await tree.process_frame
		await tree.create_timer(0.3).timeout
	await tree.create_timer(0.5).timeout
	ui.open_scores(false)
	fails += check.call("no runs yet", Save.runs.is_empty())
	ui.close_panels()

	# A run before joining is kept, and sent after joining.
	finish.call(420, 30)
	await tree.create_timer(0.3).timeout
	await _shot("s1_over_not_joined")
	fails += check.call("run in my top 10", Save.runs.size() == 1 and Save.runs[0]["score"] == 570)
	ui.open_scores(true)
	ui._ask_name()
	await tree.create_timer(0.2).timeout
	var edit: LineEdit = ui._popup.find_children("*", "LineEdit", true, false)[0]
	if OS.has_feature("mobile"):
		# Show the on-screen keyboard long enough for the test script's photo.
		edit.grab_focus()
		edit.edit()
		await tree.create_timer(3.0).timeout
		print("KEYBOARD height=", DisplayServer.virtual_keyboard_get_height())
		await _shot("s0_keyboard")
		await tree.create_timer(12.0).timeout
		edit.unedit()
		edit.release_focus()
	edit.text = "Admin"
	edit.text_submitted.emit(edit.text)
	await settle.call()
	await _shot("s2_name_refused")
	fails += check.call("bad name refused", not Online.joined() and ui._popup != null)
	edit.text = "Test Dandy"
	edit.text_submitted.emit(edit.text)
	await settle.call()
	await _shot("s3_week")
	fails += check.call("joined", Online.player_name == "Test Dandy" and ui._popup == null)
	var b: Dictionary = await Online.board("meadow", "week")
	fails += check.call("earlier run was sent", b["me"] != null and int(b["me"]["score"]) == 570)
	ui.close_panels()
	fails += check.call("back returns to game over", ui._over.visible and not ui._scores.visible)

	# A better run climbs, even though the server only trusts metres and coins.
	await tree.create_timer(1.1).timeout
	finish.call(700, 45, 75)
	await settle.call()
	await _shot("s4_over_ranked")
	b = await Online.board("meadow", "week")
	fails += check.call("better run ranked", int(b["me"]["score"]) == 1000)

	# Offline: the run is kept and sent later.
	var good_url: String = Online.url
	Online.url = "http://127.0.0.1:9"
	await tree.create_timer(1.1).timeout
	finish.call(800, 80)
	await settle.call()
	await _shot("s5_over_offline")
	fails += check.call("offline run kept", Online._pending.has("meadow"))
	Online.url = good_url
	ui.open_scores(true)
	await settle.call()
	ui._set_score_tab("all")
	await settle.call()
	await _shot("s6_all_time")
	b = await Online.board("meadow", "all")
	fails += check.call("offline run sent later", int(b["me"]["score"]) == 1200 and Online._pending.is_empty())
	ui._ask_report(str(b["top"][0]["pid"]), str(b["top"][0]["name"]))
	await tree.create_timer(0.2).timeout
	await _shot("s7_report")
	fails += check.call("report accepted", (await Online.report(str(b["top"][0]["pid"])))["ok"])
	ui.close_panels()
	ui._set_score_tab("mine")
	await tree.create_timer(0.2).timeout
	await _shot("s8_my_runs")
	fails += check.call("my runs sorted", Save.runs.map(func(r: Dictionary) -> int: return r["score"]) == [1200, 1000, 570])

	# A Hard run is worth double, on the device and on the server.
	Save.select_level("hard")
	await tree.create_timer(1.1).timeout
	finish.call(700, 60)
	await settle.call()
	await _shot("s8b_over_hard")
	b = await Online.board("meadow", "all")
	fails += check.call("hard run counts double online", int(b["me"]["score"]) == 2000 and Save.runs[0]["score"] == 2000)
	Save.select_level("medium")

	# Changed F1 tuning keeps scores offline.
	Tune.values["gravity"] = 400.0
	finish.call(900, 90)
	fails += check.call("tuned run stays offline", Online._pending.is_empty())
	Tune.reset_defaults(false)

	# Lead today's board over all worlds, then let the day and the week end.
	await tree.create_timer(1.1).timeout
	finish.call(900, 100, 700)
	await settle.call()
	await _shot("s12_leads_today")
	ui.open_scores(true)
	await settle.call()
	await _shot("s13_today")
	b = await Online.board("any", "day")
	fails += check.call("leads today over all worlds", int(b["me"]["rank"]) == 1 and int(b["me"]["score"]) == 2100)
	var skip := HTTPRequest.new()
	add_child(skip)
	skip.request(Online.url + "/dev/skip?days=7", [], HTTPClient.METHOD_POST)
	await skip.request_completed
	ui.close_panels()
	var coins_before := Save.total_coins
	ui._prizes_checked = -INF
	go_menu()
	await settle.call()
	await _shot("s14_weekly_prize")
	fails += check.call("champion is told", ui._popup != null)
	for i in 3:
		if ui._popup == null:
			break
		ui._popup.find_child("Collect", true, false).pressed.emit()
		await settle.call()
	fails += check.call("weekly prize paid once", Save.total_coins == coins_before + 1500 and Save.owns_skin("champion") and ui._popup == null)
	fails += check.call("prize is collected for good", (await Online.prizes()).is_empty())
	ui._prizes = [{"id": "d:test", "kind": "day", "date": "2026-12-23", "score": 2100}]
	ui.check_prizes()
	await tree.create_timer(0.3).timeout
	await _shot("s15_daily_prize")
	ui._popup.find_child("Collect", true, false).pressed.emit()
	await settle.call()
	fails += check.call("daily prize skin", Save.skin == "daystar" and not Save.take_prize("d:test", "day"))
	ui.open_scores(false)
	ui._set_score_tab("week")
	await settle.call()
	await _shot("s16_last_champion")
	ui.close_panels()

	fails += check.call("leave deletes scores", (await Online.leave())["ok"] and not Online.joined())
	b = await Online.board("meadow", "all")
	fails += check.call("server forgot the player", b["me"] == null and int(b["total"]) == 40)

	# The record flag: plant it close, let the bot fly past it.
	Save.world_best["meadow"] = 40
	_auto = true
	start_game()
	await tree.create_timer(3.4).timeout
	await _shot("s9_flag")
	var waited := 0.0
	while _record_m > 0 and state == State.PLAY and waited < 6.0:
		await tree.create_timer(0.1).timeout
		waited += 0.1
	await tree.create_timer(0.3).timeout
	await _shot("s10_new_record")
	fails += check.call("passed the record flag", _record_m == 0 and _meters > 40)
	go_menu()
	await tree.create_timer(0.3).timeout
	await _shot("s11_menu")
	results.append("SCORES TEST " + ("PASSED" if fails == 0 else "FAILED (%d)" % fails))
	print(results[-1])
	var out := FileAccess.open(_shot_dir.path_join("result.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results) + "\n")
	out.close()
	tree.quit(fails)


## --features-test=<folder>: perfect bounces, the garden, settings and the tutorial.
func _run_features_test() -> void:
	var tree := get_tree()
	var fails: Array = []
	var results: PackedStringArray = []
	var check := func(what: String, good: bool) -> void:
		results.append(("ok    " if good else "FAIL  ") + what)
		print(results[-1])
		if not good:
			fails.append(what)
	# Limits count physics frames, not seconds: a phone simulator may draw one frame a second.
	# Drops Dandy on a flat vine, this far from its middle.
	var drop := func(off: float) -> void:
		puff.position = Vector2(_cam_left + 480.0, 330.0)
		puff.velocity = Vector2(0, 300)
		var c: Vector2 = puff.position + Vector2(-off, 60)
		_test_vine(c - Vector2(120, 0), c + Vector2(120, 0))
		var before := _bounces
		var limit := Engine.get_physics_frames() + 300
		while _bounces == before and Engine.get_physics_frames() < limit:
			await tree.physics_frame

	# Perfect bounces.
	await tree.create_timer(0.3).timeout
	start_game()
	await drop.call(70.0)
	check.call("off-centre bounce is not perfect", _perfects == 0 and _bounces == 1)
	var plain: float = -puff.velocity.y
	await drop.call(0.0)
	check.call("middle bounce is perfect", _perfects == 1 and _bonus == 5)
	check.call("perfect bounces higher", -puff.velocity.y > plain * 1.05)
	await drop.call(-8.0)
	await tree.create_timer(0.12).timeout
	await _shot("f1_perfect")
	check.call("streak pays more", _streak == 2 and _bonus == 15)
	for i in 5:
		await drop.call(4.0)
	check.call("streak stops at x5", _streak == 5 and _bonus == 15 + 15 + 20 + 25 * 3)
	await drop.call(60.0)
	check.call("a miss ends the streak", _streak == 0 and _perfects == 7)

	# The run grows a flower.
	_max_x = _start_x + 250.0 * PX_PER_M
	_meters = 250
	_run_time = 60.0
	puff.position = Vector2(_cam_left + 420.0, 560.0)
	_die("Planted!", true)
	check.call("250 m grows a poppy", _flower == "poppy")
	while state != State.OVER:
		await tree.create_timer(0.1).timeout
	await tree.create_timer(0.3).timeout
	await _shot("f2_over_flower")
	check.call("flower is in the garden", Save.garden == ["poppy"] and Save.flower_counts == {"poppy": 1})
	check.call("bonus is in the score", Save.runs[0]["score"] == 250 + _coins * COIN_POINTS + 125)
	check.call("too short grows nothing", Save.pick_flower(19, "meadow") == "")
	check.call("new kinds come first", Save.pick_flower(250, "meadow") == "buttercup")
	check.call("snowdrops only in the snow", Save.pick_flower(160, "snowy") == "snowdrop" and Save.pick_flower(160, "meadow") != "snowdrop")
	for i in 40:
		Save.plant(Save.pick_flower([60, 150, 260, 500, 700, 1200][i % 6], ["meadow", "seaside", "snowy"][i % 3]))
	go_menu()
	await tree.create_timer(0.4).timeout
	await _shot("f3_menu_garden")
	ui.open_garden()
	await tree.create_timer(0.3).timeout
	await _shot("f4_garden_book")
	ui.close_panels()

	# Settings.
	ui.open_settings()
	await tree.create_timer(0.3).timeout
	await _shot("f5_settings")
	var saver: Button = ui._popup.find_child("Batterysaver", true, false)
	saver.pressed.emit()
	check.call("battery saver on: calm menu", Save.battery_saver and Engine.max_fps == 30 and puff.low_effects)
	ui.close_panels()
	start_game()
	check.call("battery saver on: game stays smooth", Engine.max_fps == 60)
	await tree.create_timer(0.8).timeout
	await _shot("f6_low_effects")
	ui.set_paused(true)
	check.call("paused: calm again", Engine.max_fps == 30)
	await tree.create_timer(0.2).timeout
	await _shot("f7_pause")
	ui.open_settings()
	ui._popup.find_child("Batterysaver", true, false).pressed.emit()
	var sound: Button = ui._popup.find_child("Sound", true, false)
	sound.pressed.emit()
	var was_muted := Save.muted
	sound.pressed.emit()
	check.call("sound switch works", was_muted and not Save.muted)
	check.call("battery saver off again", not Save.battery_saver and not puff.low_effects)
	check.call("back closes settings, not the game", ui.close_panels() and ui.is_pause_open())

	# Difficulty: the pace changes, the shape of a bounce doesn't.
	var scroll := {}
	var top := {}
	for id in Catalog.LEVEL_ORDER:
		Save.select_level(id)
		start_game()
		vine.fade()
		vine = null
		puff.invuln_time = 99.0
		puff.position.y = 500.0
		puff.velocity.y = -700.0
		var left := _cam_left
		top[id] = 999.0
		for i in 60:
			await tree.physics_frame
			top[id] = minf(top[id], puff.position.y)
		scroll[id] = _cam_left - left
		if id == "medium":
			await _shot("f10_medium")
	check.call("easy is slower, hard is faster", absf(scroll["easy"] / scroll["medium"] - 0.8) < 0.03 and absf(scroll["hard"] / scroll["medium"] - 1.2) < 0.03)
	check.call("bounces reach the same height", absf(top["easy"] - top["medium"]) < 5.0 and absf(top["hard"] - top["medium"]) < 5.0)
	Save.world_best = {"meadow": 500}
	Save.select_level("hard")
	check.call("each level has its own best", Save.best_in("meadow") == 0)
	start_game()
	check.call("no flag from another level", _record_m == 0)
	_meters = 300
	_coins = 20
	_finish_run()
	check.call("hard pays double", Save.runs[0]["score"] == 800 and Save.runs[0]["level"] == "hard")
	check.call("hard best is kept apart", Save.best_in("meadow") == 300 and Save.world_best["meadow"] == 500)
	await tree.create_timer(0.3).timeout
	await _shot("f11_over_hard")
	go_menu()
	await tree.create_timer(0.4).timeout
	await _shot("f12_menu_hard")
	ui.open_scores(false)
	await tree.create_timer(0.2).timeout
	await _shot("f13_runs_hard")
	ui.close_panels()
	ui._level_btns["easy"].pressed.emit()
	var c := ConfigFile.new()
	c.load(Save.TEST_PATH)
	check.call("the menu picks and saves the level", Save.level == "easy" and c.get_value("settings", "level") == "easy")
	ui._level_btns["medium"].pressed.emit()

	# Missions pay during the run, with a popup, and the run's coins fly into the total.
	var kept := Save.missions
	Save.missions = [
		{"kind": "dist_run", "text": "Fly 50 m in one run", "target": 50, "reward": 40, "progress": 0, "done": false},
		{"kind": "coins_day", "text": "Collect 30 coins today", "target": 30, "reward": 60, "progress": 15, "done": false},
		{"kind": "runs_day", "text": "Finish 1 run today", "target": 1, "reward": 25, "progress": 0, "done": false},
	]
	Save.total_coins = 100
	start_game()
	puff.invuln_time = 99.0
	_max_x = _start_x + 60.0 * PX_PER_M
	await tree.physics_frame
	await tree.physics_frame
	check.call("a mission pays during the run", Save.missions[0]["done"] and Save.total_coins == 140)
	check.call("with a popup", ui._mission_card != null and _mission_coins == 40)
	check.call("running totals wait for the end", int(Save.missions[1]["progress"]) == 15 and not Save.missions[2]["done"])
	for i in 45:
		await tree.physics_frame
	await _shot("f14_mission_popup")
	check.call("it pays only once", Save.total_coins == 140)
	_coins = 10
	_bounces = 0
	_finish_run()
	check.call("the end counts today's coins and runs", int(Save.missions[1]["progress"]) == 25 and Save.missions[2]["done"])
	check.call("the total has everything", Save.total_coins == 100 + 40 + 10 + Save.coin_bonus(10) + 25)
	check.call("the coin counter starts from before the run", ui._coin_badge_label.text == "100")
	await tree.create_timer(1.1).timeout
	await _shot("f15_coins_flying")
	await tree.create_timer(1.6).timeout
	await _shot("f16_popup_after_run")
	var coin_limit := Time.get_ticks_msec() + 20000
	while not ui._flying.is_empty() and Time.get_ticks_msec() < coin_limit:
		await tree.create_timer(0.1).timeout
	check.call("the counter ends on the real total", ui._flying.is_empty() and ui._coin_badge_label.text == str(Save.total_coins))
	Save.missions = kept
	go_menu()

	# The newer worlds and their twists.
	Save.worlds_owned = Catalog.WORLD_ORDER.duplicate()
	var fall := func(world: String) -> float:
		Save.select_world(world)
		start_game()
		puff.velocity = Vector2(_base_speed, 0)
		puff.position.y = 200.0
		for i in 20:
			await tree.physics_frame
		return puff.velocity.y
	var normal: float = await fall.call("meadow")
	var floaty: float = await fall.call("moon")
	check.call("the moon pulls less", floaty < normal * 0.8 and floaty > 0.0)
	await fall.call("desert")
	_thermals.append(puff.position.x + 60.0)
	var lifted := 0.0
	for i in 40:
		await tree.physics_frame
		lifted = minf(lifted, puff.velocity.y)
	check.call("warm air lifts Dandy", lifted < -100.0)
	await fall.call("candy")
	Save.second_chances = 0
	var landings := 0
	for i in 600:
		await tree.physics_frame
		if landings == 0 and not _soft_landing:
			landings = 1
			check.call("the cake saves Dandy", state == State.PLAY and puff.velocity.y < 0.0)
			await _shot("f9_soft_landing")
		if state != State.PLAY:
			break
	check.call("but only once", landings == 1 and state != State.PLAY)
	while state != State.OVER:
		await tree.create_timer(0.1).timeout
	Save.total_coins = 9999
	check.call("prize skins can't be bought", not Save.buy_skin("champion") and Save.total_coins == 9999)
	Save.select_world("meadow")

	# The tutorial, from a new player's first PLAY.
	Save.tutorial_done = false
	start_game()
	for step in 3:
		var limit := Engine.get_physics_frames() + 540
		while not _tut_frozen and Engine.get_physics_frames() < limit:
			await tree.physics_frame
		check.call("tutorial step %d waits" % (step + 1), _tut_frozen and _tut_step == step + 1)
		await tree.create_timer(0.9).timeout
		await _shot("f8_tutorial_%d" % (step + 1))
		if step == 0:
			var at: Vector2 = puff.position
			_begin_vine(at + Vector2(300, -200))
			_drag_vine(at + Vector2(420, -200))
			_end_vine()
			await tree.create_timer(0.2).timeout
			check.call("a useless vine doesn't count", _tut_frozen and vine == null and puff.position == at)
		_begin_vine(_ghost.a)
		_drag_vine(_ghost.b)
		_end_vine()
		var before := _bounces
		limit = Engine.get_physics_frames() + 300
		while _bounces == before and Engine.get_physics_frames() < limit:
			await tree.physics_frame
	check.call("tutorial finishes and is remembered", _tut_step == 0 and Save.tutorial_done and state == State.PLAY)
	check.call("following it gives perfect bounces (%d)" % _perfects, _perfects >= 3)
	if "--https-check" in OS.get_cmdline_user_args():
		# Reads the live leaderboard, to prove this engine can make secure connections.
		Online.url = Online.SERVER_URL
		var live: Dictionary = await Online.board("meadow", "week")
		Online.url = ""
		check.call("secure connection to the live leaderboard", live["ok"])
	results.append("FEATURES TEST " + ("PASSED" if fails.is_empty() else "FAILED (%d)" % fails.size()))
	print(results[-1])
	var out := FileAccess.open(_shot_dir.path_join("result.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results) + "\n")
	out.close()
	tree.quit(fails.size())
