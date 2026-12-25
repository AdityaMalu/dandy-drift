extends CanvasLayer
## Menus, shop, missions and HUD, built with the Kenney UI pack and Kenney Future font.

const Catalog := preload("res://scripts/catalog.gd")
const Puff := preload("res://scripts/puff.gd")
const Vine := preload("res://scripts/vine.gd")
const Flower := preload("res://scripts/flower.gd")

signal play_pressed
signal retry_pressed
signal menu_pressed
signal pause_toggled(paused: bool)
## The menu's world picker moved: preview that world's look (owned or not).
signal world_browsed(id: String)
signal skin_changed(id: String)
signal settings_changed
signal tutorial_wanted
signal tutorial_skipped

const UI := "res://assets/ui/"
const INK := Color(0.2, 0.26, 0.33)

var _font: Font
var _theme: Theme
var _menu: Control
var _hud: Control
var _pause: Control
var _over: Control
var _shop: Control
var _missions: Control
var _hint: Label
var _dist_label: Label
var _coin_label: Label
var _power_label: Label
var _breeze_label: Label
var _menu_best: Label
var _gear_btn: Button
var _garden: Control
var _garden_grid: GridContainer
var _garden_note: Label
var _tut_box: Control
var _tut_label: Label
var _over_title: Label
var _over_score: Label
var _over_stats: Label
var _over_best: Label
var _over_extra: Label
var _coin_badge: Control
var _coin_badge_label: Label
var _toast: Label
var _toast_tw: Tween
var _mission_queue: Array = []    # completed missions waiting for their popup
var _mission_card: Control
var _coin_tw: Tween               # coins flying into the total after a run
var _flying: Array = []
var _corners: Array = []          # [control, side, left offset, right offset]
var _test_notch := 0.0
var _pause_btn: Button
var _world_idx := 0
var _world_name: Label
var _world_sub: Label
var _play_btn: Button
var _level_btns := {}
var _shop_tab := "upgrades"
var _shop_cards: HBoxContainer
var _shop_note: Label
var _tab_btns := {}
var _missions_list: VBoxContainer
var _missions_left_dot: Label     # how many of today's missions are still open
var _scores: Control
var _score_tabs := {}
var _score_tab := "mine"          # mine | day | week | all
var _score_world := "any"         # a world, or "any" for the best run over all of them
var _skin_page := 0
var _prizes: Array = []           # champion prizes waiting to be shown
var _prizes_checked := -INF       # when we last asked for them
var _score_world_btn: Button
var _score_title: Label
var _score_list: VBoxContainer
var _score_side: VBoxContainer
var _scores_from_over := false
var _popup: Control               # name entry or a yes/no question
var _over_rank: Label
var _ticket := 0                  # ignores answers to requests the player moved on from
var _t := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://assets/font/KenneyFuture.ttf")
	_theme = _make_theme()
	_build_menu()
	_build_hud()
	_build_pause()
	_build_over()
	_build_shop()
	_build_missions()
	_build_scores()
	_build_garden()
	_build_coin_badge()
	_build_toast()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--notch="):
			_test_notch = float(a.substr(8))
	_corners = [[_coin_badge, -1], [_menu_best, -1], [_dist_label.get_parent(), -1], [_gear_btn, 1], [_pause_btn, 1]]
	for c in _corners:
		c.append_array([c[0].offset_left, c[0].offset_right])
	get_viewport().size_changed.connect(_fit_notch)
	_fit_notch()
	Save.coins_changed.connect(func(_c: int) -> void: _update_coins())


## Moves the corner items clear of a phone's camera notch or rounded corners.
func _fit_notch() -> void:
	var view_w := get_viewport().get_visible_rect().size.x
	var inset := Vector2(_test_notch, _test_notch)
	if OS.has_feature("mobile"):
		var win_w := float(DisplayServer.window_get_size().x)
		var safe := DisplayServer.get_display_safe_area()
		if win_w > 0.0 and safe.size.x > 0:
			inset = Vector2(maxf(safe.position.x, 0.0), maxf(win_w - safe.end.x, 0.0)) * view_w / win_w
	for c in _corners:
		var move: float = inset.x if c[1] < 0 else -inset.y
		c[0].offset_left = c[2] + move
		c[0].offset_right = c[3] + move


# ---------- theme helpers ----------

func _box(tex_name: String, modulate := Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(UI + tex_name)
	sb.texture_margin_left = 14
	sb.texture_margin_right = 14
	sb.texture_margin_top = 14
	sb.texture_margin_bottom = 18
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 10
	sb.content_margin_bottom = 16
	sb.modulate_color = modulate
	return sb


func _flat(color: Color, radius := 18, border := Color.TRANSPARENT, border_bottom := 0, pad := 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.border_width_bottom = border_bottom
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.7
	sb.content_margin_bottom = pad * 0.7
	sb.anti_aliasing = true
	return sb


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = _font
	th.default_font_size = 30
	th.set_stylebox("normal", "Button", _box("button_rectangle_depth_gloss.png"))
	th.set_stylebox("hover", "Button", _box("button_rectangle_depth_gloss.png", Color(1.12, 1.12, 1.12)))
	th.set_stylebox("pressed", "Button", _box("button_rectangle_depth_gloss.png", Color(0.82, 0.82, 0.82)))
	th.set_stylebox("disabled", "Button", _box("button_rectangle_grey.png"))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color.WHITE)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color(0.9, 0.95, 0.9))
	th.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.85))
	th.set_color("font_outline_color", "Button", Color(0.1, 0.3, 0.1))
	th.set_constant("outline_size", "Button", 8)
	th.set_constant("icon_max_width", "Button", 30)
	th.set_constant("h_separation", "Button", 8)
	th.set_font_size("font_size", "Button", 34)
	th.set_color("font_outline_color", "Label", Color(0.12, 0.25, 0.38))
	th.set_constant("outline_size", "Label", 10)
	return th


func _label(text: String, size: int, color := Color.WHITE, outline := 10) -> Label:
	var l := Label.new()
	l.text = text
	l.theme = _theme
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Dark text without an outline, for the white cards.
func _ink(text: String, size: int, color := INK) -> Label:
	return _label(text, size, color, 0)


func _button(text: String, tex := "button_rectangle_depth_gloss.png", min_size := Vector2(320, 86)) -> Button:
	var b := Button.new()
	b.text = text
	b.theme = _theme
	b.custom_minimum_size = min_size
	if tex != "button_rectangle_depth_gloss.png":
		_restyle(b, tex)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	return b


func _restyle(b: Button, tex: String) -> void:
	b.add_theme_stylebox_override("normal", _box(tex))
	b.add_theme_stylebox_override("hover", _box(tex, Color(1.12, 1.12, 1.12)))
	b.add_theme_stylebox_override("pressed", _box(tex, Color(0.82, 0.82, 0.82)))


func _small_box(tex: String, modulate := Color.WHITE) -> StyleBoxTexture:
	var sb := _box(tex, modulate)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	return sb


func _icon_button(tex: String, icon_tex: String, flip := false) -> Button:
	var b := _button("", tex, Vector2(84, 84))
	b.add_theme_stylebox_override("normal", _small_box(tex))
	b.add_theme_stylebox_override("hover", _small_box(tex, Color(1.12, 1.12, 1.12)))
	b.add_theme_stylebox_override("pressed", _small_box(tex, Color(0.82, 0.82, 0.82)))
	var ic := TextureRect.new()
	var img: Image = (load(UI + icon_tex) as Texture2D).get_image()
	if flip:
		img.flip_x()
	ic.texture = ImageTexture.create_from_image(img)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_bottom = -5
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	return b


func _coin_button(text: String, price: int, tex := "button_rectangle_yellow.png", min_size := Vector2(200, 70)) -> Button:
	var b := _button(text if price < 0 else "%s%d" % [text, price], tex, min_size)
	b.add_theme_font_size_override("font_size", 28)
	if price >= 0:
		b.icon = load(UI + "coin_gold.png")
	return b


func _screen() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _dim(parent: Control, alpha := 0.45) -> void:
	var d := ColorRect.new()
	d.color = Color(0.05, 0.12, 0.2, alpha)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(d)


func _centered_column(parent: Control, sep := 18) -> VBoxContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(v)
	return v


func _row(sep := 20) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", sep)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _spacer(h: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## Puts a full-width control at a height in the menu's box.
func _place(box: Control, c: Control, y: float, h: float) -> void:
	box.add_child(c)
	c.position = Vector2(0, y)
	c.size = Vector2(1280, h)


## The world picker's arrows: quiet, so PLAY stays the only big green button.
func _arrow(step: int) -> Button:
	var b := _icon_button("button_round_depth_gloss.png", "icon_play_light.png", step < 0)
	for st in [["normal", 0.55], ["hover", 0.7], ["pressed", 0.85]]:
		b.add_theme_stylebox_override(st[0], _flat(Color(0.05, 0.15, 0.25, st[1]), 42))
	(b.get_child(0) as Control).offset_bottom = 0
	b.pressed.connect(_browse.bind(step))
	return b


## The smaller buttons along the bottom of the menu, all alike.
func _dock_button(text: String, on_press: Callable) -> Button:
	var b := _button(text, "button_rectangle_blue.png", Vector2(204, 62))
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(on_press)
	return b


func _dot_box() -> StyleBoxFlat:
	var sb := _flat(Color(0.9, 0.27, 0.3), 17, Color.WHITE, 0, 0)
	sb.set_border_width_all(2)
	return sb


# ---------- screens ----------

## One clear path down the middle: world, difficulty, PLAY. Everything else is small and
## out of the way. Positions are in a 1280x720 box that stays centred on any screen, so
## they line up with the world behind it.
func _build_menu() -> void:
	_menu = _screen()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(cc)
	var box := Control.new()
	box.custom_minimum_size = Vector2(1280, 720)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(box)

	var title := _label("DANDY DRIFT", 80, Color(1.0, 0.97, 0.82), 18)
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.42, 0.14))
	_place(box, title, 28, 100)

	# World picker: < name / one line about it >
	var picker := _row(8)
	picker.add_child(_arrow(-1))
	var card := VBoxContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_name = _label("", 40, Color.WHITE, 12)
	card.add_child(_world_name)
	_world_sub = _label("", 22, Color.WHITE, 6)
	card.add_child(_world_sub)
	picker.add_child(card)
	picker.add_child(_arrow(1))
	_place(box, picker, 304, 88)

	# Difficulty: one switch with three positions.
	var pill := PanelContainer.new()
	var pill_box := _flat(Color(0.05, 0.15, 0.25, 0.55), 30, Color.TRANSPARENT, 0, 5)
	pill_box.set_content_margin_all(5)
	pill.add_theme_stylebox_override("panel", pill_box)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var levels := _row(2)
	for id in Catalog.LEVEL_ORDER:
		var b := _button(str(Catalog.LEVELS[id]["name"]).to_upper(), "button_rectangle_blue.png", Vector2(150, 50))
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_constant_override("outline_size", 0)
		b.pressed.connect(_pick_level.bind(id))
		levels.add_child(b)
		_level_btns[id] = b
	pill.add_child(levels)
	_place(box, _center(pill), 410, 60)

	_play_btn = _button("PLAY", "button_rectangle_depth_gloss.png", Vector2(380, 96))
	_play_btn.add_theme_font_size_override("font_size", 44)
	_play_btn.pressed.connect(_on_play)
	_place(box, _center(_play_btn), 490, 96)

	var row := _row(14)
	row.add_child(_dock_button("SHOP", open_shop))
	var missions := _dock_button("MISSIONS", open_missions)
	row.add_child(missions)
	row.add_child(_dock_button("GARDEN", open_garden))
	row.add_child(_dock_button("SCORES", open_scores.bind(false)))
	_place(box, row, 636, 62)
	_missions_left_dot = _label("", 20, Color.WHITE, 0)
	_missions_left_dot.add_theme_stylebox_override("normal", _dot_box())
	_missions_left_dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_missions_left_dot.size = Vector2(34, 34)
	_missions_left_dot.position = Vector2(180, -12)
	missions.add_child(_missions_left_dot)

	_menu_best = _label("", 24, Color(1, 0.95, 0.7), 8)
	_menu_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_menu_best.position = Vector2(30, 92)
	_menu.add_child(_menu_best)

	_gear_btn = _button("", "button_round_depth_gloss.png", Vector2(84, 84))
	_gear_btn.tooltip_text = "Settings"
	_gear_btn.pressed.connect(open_settings)
	var gear := Gear.new()
	gear.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear_btn.add_child(gear)
	_menu.add_child(_gear_btn)
	_gear_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_gear_btn.offset_left = -112
	_gear_btn.offset_right = -24
	_gear_btn.offset_top = 24
	_gear_btn.offset_bottom = 112


func _build_coin_badge() -> void:
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _flat(Color(0.05, 0.15, 0.25, 0.55), 30, Color.TRANSPARENT, 0, 14))
	badge.position = Vector2(24, 24)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := _row(10)
	var icon := TextureRect.new()
	icon.texture = load(UI + "coin_gold.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(40, 40)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(icon)
	_coin_badge_label = _label("0", 32, Color(1, 0.92, 0.5), 8)
	r.add_child(_coin_badge_label)
	badge.add_child(r)
	add_child(badge)
	_coin_badge = badge
	_update_coins()


func _build_toast() -> void:
	_toast = _label("", 44, Color(1, 0.95, 0.6), 12)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 232
	_toast.offset_left = -600
	_toast.offset_right = 600
	_toast.modulate.a = 0.0
	add_child(_toast)


func _build_hud() -> void:
	_hud = _screen()
	var top := HBoxContainer.new()
	top.position = Vector2(28, 18)
	top.add_theme_constant_override("separation", 26)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(top)
	_dist_label = _label("0 m", 46, Color.WHITE, 10)
	_dist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(_dist_label)
	var coin_icon := TextureRect.new()
	coin_icon.texture = load(UI + "coin_gold.png")
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.custom_minimum_size = Vector2(44, 44)
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(coin_icon)
	_coin_label = _label("0", 40, Color(1, 0.92, 0.5), 10)
	top.add_child(_coin_label)

	_power_label = _label("", 30, Color(1, 0.9, 0.4), 8)
	_power_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_power_label.offset_top = 90
	_power_label.offset_left = -300
	_power_label.offset_right = 300
	_hud.add_child(_power_label)

	_breeze_label = _label("", 28, Color(0.85, 0.97, 1.0), 8)
	_breeze_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_breeze_label.offset_top = 130
	_breeze_label.offset_left = -300
	_breeze_label.offset_right = 300
	_hud.add_child(_breeze_label)

	_pause_btn = _button("II", "button_square_depth_gloss.png", Vector2(76, 76))
	_pause_btn.add_theme_font_size_override("font_size", 30)
	_pause_btn.add_theme_stylebox_override("normal", _small_box("button_square_depth_gloss.png"))
	_pause_btn.add_theme_stylebox_override("hover", _small_box("button_square_depth_gloss.png", Color(1.12, 1.12, 1.12)))
	_pause_btn.add_theme_stylebox_override("pressed", _small_box("button_square_depth_gloss.png", Color(0.82, 0.82, 0.82)))
	_hud.add_child(_pause_btn)
	_pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.offset_left = -100
	_pause_btn.offset_right = -24
	_pause_btn.offset_top = 22
	_pause_btn.offset_bottom = 98
	_pause_btn.pressed.connect(func() -> void: set_paused(true))

	_hint = _label("NEW!  Land in the middle of a vine for a perfect bounce", 27, Color.WHITE, 10)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_top = -72
	_hint.offset_bottom = -28
	_hint.offset_left = -620
	_hint.offset_right = 620
	_hud.add_child(_hint)

	_tut_box = Control.new()
	_tut_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tut_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_tut_box)
	_tut_label = _label("", 30, Color(1, 0.95, 0.7), 12)
	_tut_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tut_label.offset_top = 150
	_tut_label.offset_left = -610
	_tut_label.offset_right = 610
	_tut_box.add_child(_tut_label)
	var skip := _button("SKIP", "button_rectangle_grey.png", Vector2(150, 58))
	skip.add_theme_font_size_override("font_size", 22)
	skip.pressed.connect(func() -> void: tutorial_skipped.emit())
	_tut_box.add_child(skip)
	skip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	skip.offset_left = -75
	skip.offset_right = 75
	skip.offset_top = 26
	skip.offset_bottom = 84


## The settings button's cog wheel.
class Gear extends Control:
	func _draw() -> void:
		var c := size * 0.5 - Vector2(0, 3)
		for pass_ in 2:
			var grow := 3.0 if pass_ == 0 else 0.0
			var col := Color(0.1, 0.3, 0.1) if pass_ == 0 else Color.WHITE
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0)
				draw_line(c + d * 10.0, c + d * (22.0 + grow), col, 9.0 + grow * 2.0, true)
			draw_arc(c, 13.0, 0, TAU, 32, col, 9.0 + grow * 2.0, true)


func _build_pause() -> void:
	_pause = _screen()
	_dim(_pause)
	var col := _centered_column(_pause, 16)
	col.add_child(_label("PAUSED", 80, Color.WHITE, 14))
	var resume := _button("RESUME")
	resume.pressed.connect(func() -> void: set_paused(false))
	col.add_child(resume)
	var retry := _button("RETRY", "button_rectangle_yellow.png")
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	col.add_child(retry)
	var settings := _button("SETTINGS", "button_rectangle_blue.png")
	settings.pressed.connect(open_settings)
	col.add_child(settings)
	var menu := _button("MENU", "button_rectangle_blue.png")
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	col.add_child(menu)


func _build_over() -> void:
	_over = _screen()
	_dim(_over, 0.35)
	var col := _centered_column(_over, 8)
	_over_title = _label("", 62, Color(1.0, 0.97, 0.82), 14)
	col.add_child(_over_title)
	_over_score = _label("", 88, Color(1, 0.92, 0.45), 16)
	col.add_child(_over_score)
	_over_stats = _label("", 30, Color.WHITE, 8)
	col.add_child(_over_stats)
	_over_best = _label("", 32, Color(1, 0.6, 0.35), 9)
	col.add_child(_over_best)
	_over_rank = _label("", 26, Color(0.8, 0.95, 1.0), 8)
	col.add_child(_over_rank)
	_over_extra = _label("", 24, Color(0.85, 1.0, 0.8), 7)
	col.add_child(_over_extra)
	var row := _row(20)
	var retry := _button("RETRY", "button_rectangle_depth_gloss.png", Vector2(280, 86))
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	row.add_child(retry)
	var scores := _button("SCORES", "button_rectangle_yellow.png", Vector2(280, 86))
	scores.pressed.connect(open_scores.bind(true))
	row.add_child(scores)
	var menu := _button("MENU", "button_rectangle_blue.png", Vector2(280, 86))
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(menu)
	col.add_child(_spacer(10))
	col.add_child(row)


func _build_shop() -> void:
	_shop = _screen()
	_dim(_shop, 0.55)
	var col := _centered_column(_shop, 18)
	col.add_child(_label("SHOP", 72, Color(1.0, 0.97, 0.82), 14))
	var tabs := _row(14)
	for id in ["upgrades", "skins", "boosts"]:
		var b := _button(id.to_upper(), "button_rectangle_blue.png", Vector2(230, 66))
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(func() -> void: _set_tab(id))
		tabs.add_child(b)
		_tab_btns[id] = b
	col.add_child(tabs)
	_shop_cards = _row(18)
	_shop_cards.custom_minimum_size = Vector2(0, 360)
	col.add_child(_shop_cards)
	_shop_note = _label("", 22, Color.WHITE, 6)
	col.add_child(_shop_note)
	var back := _button("BACK", "button_rectangle_red.png", Vector2(240, 70))
	back.add_theme_font_size_override("font_size", 28)
	back.pressed.connect(close_panels)
	var bc := CenterContainer.new()
	bc.add_child(back)
	col.add_child(bc)
	_shop.visible = false


func _build_missions() -> void:
	_missions = _screen()
	_dim(_missions, 0.55)
	var col := _centered_column(_missions, 18)
	col.add_child(_label("DAILY MISSIONS", 64, Color(1.0, 0.97, 0.82), 14))
	col.add_child(_label("Finish them for coins. New missions every day!", 24, Color.WHITE, 6))
	_missions_list = VBoxContainer.new()
	_missions_list.add_theme_constant_override("separation", 14)
	_missions_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_missions_list)
	var back := _button("BACK", "button_rectangle_red.png", Vector2(240, 70))
	back.add_theme_font_size_override("font_size", 28)
	back.pressed.connect(close_panels)
	var bc := CenterContainer.new()
	bc.add_child(back)
	col.add_child(bc)
	_missions.visible = false


# ---------- world picker ----------

func _current_world() -> String:
	return Catalog.WORLD_ORDER[_world_idx]


func _browse(step: int) -> void:
	_world_idx = posmod(_world_idx + step, Catalog.WORLD_ORDER.size())
	var id := _current_world()
	Save.select_world(id)
	_refresh_picker()
	world_browsed.emit(id)


func _pick_level(id: String) -> void:
	Save.select_level(id)
	_refresh_picker()


func _refresh_picker() -> void:
	for l in _level_btns:
		var on: bool = l == Save.level
		var look := _flat(Color(1.0, 0.8, 0.2) if on else Color.TRANSPARENT, 25, Color.TRANSPARENT, 0, 4)
		for st in ["normal", "hover", "pressed"]:
			_level_btns[l].add_theme_stylebox_override(st, look)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			_level_btns[l].add_theme_color_override(c, INK if on else Color.WHITE)
	var id := _current_world()
	var w: Dictionary = Catalog.WORLDS[id]
	_world_name.text = str(w["name"]).to_upper()
	if Save.owns_world(id):
		# The world's twist until there is a record to beat.
		var best := Save.best_in(id)
		var note := str(Catalog.LEVELS[Save.level]["note"]).capitalize()
		_world_sub.text = "Your best: %d m" % best if best > 0 else str(w["tagline"])
		if note != "":
			_world_sub.text = "%s.  %s" % [note, _world_sub.text if best > 0 else "No best here yet."]
		_play_btn.text = "PLAY"
		_play_btn.icon = null
		_play_btn.remove_theme_stylebox_override("normal")
		_play_btn.remove_theme_stylebox_override("hover")
		_play_btn.remove_theme_stylebox_override("pressed")
		_play_btn.add_theme_font_size_override("font_size", 44)
	else:
		_world_sub.text = str(w["tagline"])
		_play_btn.text = "UNLOCK  %d" % int(w["cost"])
		_play_btn.icon = load(UI + "coin_gold.png")
		_restyle(_play_btn, "button_rectangle_yellow.png")
		_play_btn.add_theme_font_size_override("font_size", 34)


func _on_play() -> void:
	var id := _current_world()
	if Save.owns_world(id):
		play_pressed.emit()
		return
	var cost := int(Catalog.WORLDS[id]["cost"])
	if Save.buy_world(id):
		Sfx.play("new_best", -2.0)
		toast("%s unlocked!" % Catalog.WORLDS[id]["name"])
		_refresh_picker()
		world_browsed.emit(id)
	else:
		toast("You need %d more coins" % (cost - Save.total_coins))


# ---------- shop ----------

func open_shop() -> void:
	_menu.visible = false
	_missions.visible = false
	_shop.visible = true
	_set_tab(_shop_tab)


func open_missions() -> void:
	Save.ensure_missions()
	_menu.visible = false
	_shop.visible = false
	_missions.visible = true
	_fill_missions()


## Closes the shop, missions, scores or a dialog. Returns true when one was open.
func close_panels() -> bool:
	if _popup != null:
		_close_popup()
		return true
	if _scores.visible and _scores_from_over:
		_hide_scores()
		_over.visible = true
		_coin_badge.visible = true
		return true
	if not (_shop.visible or _missions.visible or _scores.visible or _garden.visible):
		return false
	_garden.visible = false
	_shop.visible = false
	_missions.visible = false
	show_menu()
	# The picker snaps back to the selected world; show its look again.
	world_browsed.emit(_current_world())
	return true


func _set_tab(id: String) -> void:
	_shop_tab = id
	for k in _tab_btns:
		_restyle(_tab_btns[k], "button_rectangle_yellow.png" if k == id else "button_rectangle_blue.png")
	_fill_shop()


func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _card(width := 300.0) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _flat(Color(1, 1, 1, 0.94), 20, Color(0.7, 0.78, 0.86), 7, 18))
	card.custom_minimum_size = Vector2(width, 340)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	_shop_cards.add_child(card)
	return v


func _icon(path: String, size := 90.0) -> Control:
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _pips(level: int) -> HBoxContainer:
	var r := _row(6)
	for i in Catalog.MAX_LEVEL:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(32, 14)
		p.add_theme_stylebox_override("panel", _flat(Color(0.4, 0.75, 0.3) if i < level else Color(0.82, 0.86, 0.9), 6, Color.TRANSPARENT, 0, 0))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(p)
	return r


func _desc(text: String) -> Label:
	var l := _ink(text, 19, Color(0.35, 0.4, 0.47))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(250, 52)
	return l


func _fill_shop() -> void:
	_clear(_shop_cards)
	match _shop_tab:
		"upgrades":
			_shop_note.text = "Upgrades are permanent and work in every world."
			for id in Catalog.UPGRADE_ORDER:
				_upgrade_card(id)
		"skins":
			_fill_skins()
		"boosts":
			_shop_note.text = "A second chance is used up automatically the first time you fall in a run."
			_second_chance_card()


const SKINS_PER_PAGE := 4

func _fill_skins() -> void:
	var for_sale: Array = Catalog.SKIN_ORDER.filter(func(id: String) -> bool: return not Catalog.SKINS[id].has("prize"))
	# The champions' skins get the last page to themselves.
	var pages := ceili(float(for_sale.size()) / SKINS_PER_PAGE) + 1
	var show: Array = for_sale.slice(_skin_page * SKINS_PER_PAGE, (_skin_page + 1) * SKINS_PER_PAGE)
	_shop_note.text = "Page %d of %d.   Skins only change how Dandy looks." % [_skin_page + 1, pages]
	if _skin_page == pages - 1:
		show = Catalog.SKIN_ORDER.filter(func(id: String) -> bool: return Catalog.SKINS[id].has("prize"))
		_shop_note.text = "Champion skins: get the best run of the day or week in SCORES to win them!"
	for step in [-1, 1]:
		var b := _icon_button("button_round_depth_gloss.png", "icon_play_light.png", step < 0)
		b.pressed.connect(func() -> void:
			_skin_page = posmod(_skin_page + step, pages)
			_fill_shop())
		if step > 0:
			for id: String in show:
				_skin_card(id)
		_shop_cards.add_child(_center(b))


func _upgrade_card(id: String) -> void:
	var u: Dictionary = Catalog.UPGRADES[id]
	var lvl := Save.upgrade_level(id)
	var v := _card(320)
	if id == "vine_len":
		# A little drawn vine makes a clearer icon than any sprite.
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(160, 84)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vn: Node2D = Vine.new()
		holder.add_child(vn)
		vn.setup(Vector2(14, 62))
		vn.set_end(Vector2(146, 26), 1000.0)
		v.add_child(holder)
	else:
		v.add_child(_icon(u["icon"], 84))
	v.add_child(_ink(str(u["name"]), 26))
	v.add_child(_desc("%s\n%s per level" % [u["desc"], u["per_level"]]))
	v.add_child(_pips(lvl))
	var b: Button
	if lvl >= Catalog.MAX_LEVEL:
		b = _coin_button("MAXED", -1)
		b.disabled = true
	else:
		var cost := Catalog.upgrade_cost(id, lvl)
		b = _coin_button("", cost)
		b.disabled = Save.total_coins < cost
		b.pressed.connect(func() -> void:
			if Save.buy_upgrade(id):
				Sfx.play("power", -3.0)
				toast("%s  level %d" % [u["name"], Save.upgrade_level(id)])
				_fill_shop())
	v.add_child(_center(b))


func _skin_card(id: String) -> void:
	var s: Dictionary = Catalog.SKINS[id]
	var v := _card(204)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(150, 130)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p: Node2D = Puff.new()
	p.preview = true
	p.position = Vector2(75, 65)
	p.scale = Vector2.ONE * 1.7
	holder.add_child(p)
	p.set_skin(id)
	v.add_child(holder)
	v.add_child(_ink(str(s["name"]), 26))
	var b: Button
	if Save.skin == id:
		b = _coin_button("WEARING", -1, "button_rectangle_depth_gloss.png", Vector2(170, 66))
		b.disabled = true
	elif Save.owns_skin(id):
		b = _coin_button("WEAR", -1, "button_rectangle_depth_gloss.png", Vector2(170, 66))
		b.pressed.connect(func() -> void:
			Save.select_skin(id)
			skin_changed.emit(id)
			_fill_shop())
	elif s.has("prize"):
		b = _coin_button("DAILY PRIZE" if s["prize"] == "day" else "WEEKLY PRIZE", -1, "button_rectangle_grey.png", Vector2(170, 66))
		b.tooltip_text = "Win the online leaderboard to get this skin"
		b.pressed.connect(func() -> void: toast("Lead ALL WORLDS when the %s ends!" % s["prize"]))
		b.add_theme_font_size_override("font_size", 16)
		v.add_child(_center(b))
		return
	else:
		var cost := int(s["cost"])
		b = _coin_button("", cost, "button_rectangle_yellow.png", Vector2(170, 66))
		b.disabled = Save.total_coins < cost
		b.pressed.connect(func() -> void:
			if Save.buy_skin(id):
				Sfx.play("power", -3.0)
				toast("%s Dandy!" % s["name"])
				skin_changed.emit(id)
				_fill_shop())
	b.add_theme_font_size_override("font_size", 24)
	v.add_child(_center(b))


func _second_chance_card() -> void:
	var v := _card(420)
	v.add_child(_icon("res://assets/world/plant.png", 120))
	v.add_child(_ink("SECOND CHANCE", 28))
	v.add_child(_desc("Planted or popped? Dandy springs back up once and keeps drifting."))
	v.add_child(_ink("You have %d / %d" % [Save.second_chances, Catalog.SECOND_CHANCE_MAX], 24, Color(0.2, 0.5, 0.25)))
	var b: Button
	if Save.second_chances >= Catalog.SECOND_CHANCE_MAX:
		b = _coin_button("FULL", -1)
		b.disabled = true
	else:
		b = _coin_button("", Catalog.SECOND_CHANCE_COST)
		b.disabled = Save.total_coins < Catalog.SECOND_CHANCE_COST
		b.pressed.connect(func() -> void:
			if Save.buy_second_chance():
				Sfx.play("power", -3.0)
				_fill_shop())
	v.add_child(_center(b))


func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(c)
	return cc


# ---------- missions ----------

func _fill_missions() -> void:
	_clear(_missions_list)
	for m in Save.missions:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _flat(Color(1, 1, 1, 0.94), 20, Color(0.7, 0.78, 0.86), 7, 22))
		card.custom_minimum_size = Vector2(820, 0)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 24)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_theme_constant_override("separation", 8)
		left.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := _ink(str(m["text"]), 26)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		left.add_child(t)
		var bar := ProgressBar.new()
		bar.max_value = float(m["target"])
		bar.value = float(m["progress"])
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 22)
		bar.add_theme_stylebox_override("background", _flat(Color(0.86, 0.9, 0.93), 11, Color.TRANSPARENT, 0, 0))
		bar.add_theme_stylebox_override("fill", _flat(Color(0.42, 0.78, 0.32) if m["done"] else Color(0.98, 0.76, 0.2), 11, Color.TRANSPARENT, 0, 0))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left.add_child(bar)
		var p := _ink("%d / %d" % [int(m["progress"]), int(m["target"])], 19, Color(0.4, 0.45, 0.5))
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		left.add_child(p)
		r.add_child(left)
		var reward := _row(8)
		reward.custom_minimum_size = Vector2(150, 0)
		if m["done"]:
			reward.add_child(_icon(UI + "icon_check.png", 34))
			reward.add_child(_ink("DONE", 26, Color(0.25, 0.55, 0.25)))
		else:
			reward.add_child(_icon(UI + "coin_gold.png", 36))
			reward.add_child(_ink("+%d" % int(m["reward"]), 30, Color(0.75, 0.52, 0.05)))
		r.add_child(reward)
		card.add_child(r)
		_missions_list.add_child(card)


func _missions_left() -> int:
	var n := 0
	for m in Save.missions:
		if not m["done"]:
			n += 1
	return n


# ---------- garden ----------

func _build_garden() -> void:
	_garden = _screen()
	_dim(_garden, 0.55)
	var col := _centered_column(_garden, 14)
	col.add_child(_label("YOUR GARDEN", 54, Color(1.0, 0.97, 0.82), 14))
	_garden_note = _label("", 23, Color.WHITE, 7)
	col.add_child(_garden_note)
	_garden_grid = GridContainer.new()
	_garden_grid.columns = 6
	_garden_grid.add_theme_constant_override("h_separation", 12)
	_garden_grid.add_theme_constant_override("v_separation", 12)
	_garden_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_garden_grid)
	var back := _button("BACK", "button_rectangle_red.png", Vector2(240, 66))
	back.add_theme_font_size_override("font_size", 28)
	back.pressed.connect(close_panels)
	col.add_child(_center(back))
	_garden.visible = false


func open_garden() -> void:
	_menu.visible = false
	_garden.visible = true
	_garden_note.text = "Every run of %d m or more grows a flower.   Found %d of %d" % [Catalog.MIN_FLOWER_M, Save.flower_counts.size(), Catalog.FLOWER_ORDER.size()]
	_clear(_garden_grid)
	for id in Catalog.FLOWER_ORDER:
		var f: Dictionary = Catalog.FLOWERS[id]
		var count := int(Save.flower_counts.get(id, 0))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _flat(Color(1, 1, 1, 0.95) if count > 0 else Color(0.86, 0.9, 0.93, 0.9), 16, Color(0.7, 0.78, 0.86), 5, 10))
		card.custom_minimum_size = Vector2(178, 214)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(150, 124)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fl := Flower.new()
		fl.kind = id
		fl.locked = count == 0
		fl.sway = count > 0
		fl.position = Vector2(79, 120)
		holder.add_child(fl)
		v.add_child(holder)
		v.add_child(_ink(str(f["name"]) if count > 0 else "???", 17))
		var how := "Grown  %d" % count
		if count == 0:
			how = "Drift %d m" % int(f["min"])
			if f.has("world"):
				how += "\nin %s" % Catalog.WORLDS[f["world"]]["name"]
		var how_l := _ink(how, 14, Color(0.42, 0.47, 0.54))
		how_l.custom_minimum_size = Vector2(0, 38)
		v.add_child(how_l)
		card.add_child(v)
		_garden_grid.add_child(card)


# ---------- settings ----------

func open_settings() -> void:
	var v := _open_popup()
	v.add_child(_ink("SETTINGS", 32, Color(0.18, 0.4, 0.2)))
	v.add_child(_toggle("Sound", "", not Save.muted, func(on: bool) -> void: Sfx.set_muted(not on)))
	if Save.can_vibrate() or Save.is_test_run():
		v.add_child(_toggle("Vibration", "A light buzz on every bounce.", Save.vibration, func(on: bool) -> void:
			Save.vibration = on
			if on:
				Input.vibrate_handheld(30, 0.7)))
	v.add_child(_toggle("Battery saver", "Fewer sparkles, and calmer menus.", Save.battery_saver, func(on: bool) -> void: Save.battery_saver = on))
	var r := _row(16)
	var how := _button("HOW TO PLAY", "button_rectangle_yellow.png", Vector2(300, 66))
	how.add_theme_font_size_override("font_size", 23)
	how.pressed.connect(func() -> void:
		_close_popup()
		tutorial_wanted.emit())
	r.add_child(how)
	var done := _button("DONE", "button_rectangle_depth_gloss.png", Vector2(240, 66))
	done.add_theme_font_size_override("font_size", 26)
	done.pressed.connect(_close_popup)
	r.add_child(done)
	v.add_child(r)


## A settings line with an ON/OFF button.
func _toggle(title: String, note: String, on: bool, changed: Callable) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 20)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 0)
	for t in [[title, 25, INK], [note, 16, Color(0.45, 0.5, 0.56)]]:
		if t[0] != "":
			var l := _ink(t[0], t[1], t[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			text.add_child(l)
	r.add_child(text)
	var b := _button("", "button_rectangle_grey.png", Vector2(140, 62))
	b.name = title.replace(" ", "")
	b.add_theme_font_size_override("font_size", 24)
	var show := func(is_on: bool) -> void:
		b.text = "ON" if is_on else "OFF"
		_restyle(b, "button_rectangle_depth_gloss.png" if is_on else "button_rectangle_grey.png")
	show.call(on)
	b.pressed.connect(func() -> void:
		var now_on := b.text != "ON"
		show.call(now_on)
		changed.call(now_on)
		Save.save_data()
		settings_changed.emit())
	r.add_child(b)
	return r


# ---------- high scores ----------

const SCORE_WORLDS := ["any"] + Catalog.WORLD_ORDER

func _build_scores() -> void:
	_scores = _screen()
	_dim(_scores, 0.55)
	var col := _centered_column(_scores, 14)
	_score_title = _label("", 54, Color(1.0, 0.97, 0.82), 14)
	_score_title.custom_minimum_size = Vector2(0, 68)
	_score_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_say("")
	col.add_child(_score_title)
	var tabs := _row(12)
	for t in [["mine", "MY RUNS"], ["day", "TODAY"], ["week", "THIS WEEK"], ["all", "ALL TIME"]]:
		var b := _button(t[1], "button_rectangle_blue.png", Vector2(186, 62))
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_set_score_tab.bind(t[0]))
		tabs.add_child(b)
		_score_tabs[t[0]] = b
	_score_world_btn = _button("", "button_rectangle_depth_gloss.png", Vector2(310, 62))
	_score_world_btn.add_theme_font_size_override("font_size", 20)
	_score_world_btn.add_theme_constant_override("icon_max_width", 20)
	_score_world_btn.icon = load(UI + "icon_play_light.png")
	_score_world_btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_world_btn.pressed.connect(func() -> void:
		var i := SCORE_WORLDS.find(_score_world)
		_score_world = SCORE_WORLDS[(i + 1) % SCORE_WORLDS.size()]
		_load_scores())
	tabs.add_child(_score_world_btn)
	col.add_child(tabs)

	var body := _row(16)
	_score_list = _score_panel(body, 716, 4)
	_score_side = _score_panel(body, 370, 8)
	col.add_child(body)
	var back := _button("BACK", "button_rectangle_red.png", Vector2(240, 66))
	back.add_theme_font_size_override("font_size", 28)
	back.pressed.connect(close_panels)
	col.add_child(_center(back))
	_scores.visible = false


func _score_panel(parent: Control, width: float, sep: int) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _flat(Color(1, 1, 1, 0.95), 20, Color(0.7, 0.78, 0.86), 7, 16))
	card.custom_minimum_size = Vector2(width, 446)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	parent.add_child(card)
	return v


func open_scores(from_over: bool) -> void:
	_scores_from_over = from_over
	_update_coins()
	_menu.visible = false
	_over.visible = false
	_coin_badge.visible = false
	_scores.visible = true
	_score_world = "any"
	for id in ["day", "week", "all"]:
		_score_tabs[id].visible = Online.available()
	_set_score_tab("day" if Online.joined() else "mine")


func _hide_scores() -> void:
	_ticket += 1
	_scores.visible = false
	_say("")
	_close_popup()


func _set_score_tab(id: String) -> void:
	_score_tab = id
	for k in _score_tabs:
		_restyle(_score_tabs[k], "button_rectangle_yellow.png" if k == id else "button_rectangle_blue.png")
	_score_world_btn.visible = id != "mine"
	_load_scores()


func _load_scores() -> void:
	_ticket += 1
	var ticket := _ticket
	_clear(_score_list)
	_clear(_score_side)
	if _score_tab == "mine":
		_fill_my_runs()
		return
	_score_world_btn.text = "ALL WORLDS" if _score_world == "any" else str(Catalog.WORLDS[_score_world]["name"]).to_upper()
	_note(_score_list, "Loading...")
	if Online.joined():
		await Online.send_all()
	var r := await Online.board(_score_world, _score_tab)
	if ticket != _ticket:
		return
	_clear(_score_list)
	_clear(_score_side)
	if r["ok"]:
		_fill_board(r)
		return
	_note(_score_list, Online.explain(r["error"]))
	var again := _button("TRY AGAIN", "button_rectangle_blue.png", Vector2(260, 66))
	again.add_theme_font_size_override("font_size", 24)
	again.pressed.connect(_load_scores)
	_score_list.add_child(_center(again))


## Shows a short message in place of the title, where it covers no scores.
func _say(text: String) -> void:
	_score_title.text = text if text != "" else "HIGH SCORES"
	_score_title.add_theme_font_size_override("font_size", 34 if text != "" else 54)
	if text != "":
		get_tree().create_timer(2.5).timeout.connect(func() -> void:
			if _score_title.text == text:
				_say(""))


## A message in the middle of a score panel.
func _note(parent: VBoxContainer, text: String, size := 22) -> void:
	var l := _ink(text, size, Color(0.35, 0.4, 0.47))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(l)


## One line of a score list. Tapping it calls on_tap when given.
func _score_row(parent: VBoxContainer, rank: int, who: String, score: int, detail: String, mine := false, on_tap := Callable(), small := false) -> void:
	var bg := Color(1.0, 0.9, 0.55) if mine else (Color(0.93, 0.95, 0.97) if rank % 2 == 1 else Color(1, 1, 1, 0))
	var line := PanelContainer.new()
	var sb := _flat(bg, 9, Color.TRANSPARENT, 0, 10)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	line.add_theme_stylebox_override("panel", sb)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6 if small else 10)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var medal := {1: Color(0.82, 0.58, 0.05), 2: Color(0.45, 0.5, 0.58), 3: Color(0.7, 0.42, 0.22)}
	var num_w := 66 if small else 100
	var cells := [
		[str(rank), 52, medal.get(rank, INK), HORIZONTAL_ALIGNMENT_LEFT],
		[who, 0, INK, HORIZONTAL_ALIGNMENT_LEFT],
		[detail, num_w, Color(0.45, 0.5, 0.56), HORIZONTAL_ALIGNMENT_RIGHT],
		[str(score), num_w, INK, HORIZONTAL_ALIGNMENT_RIGHT],
	]
	for c in cells:
		if c[0] == "":
			continue
		var l := _ink(c[0], 15 if small else 19, c[2])
		l.custom_minimum_size = Vector2(c[1], 0)
		l.horizontal_alignment = c[3]
		if c[1] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
		r.add_child(l)
	line.add_child(r)
	if on_tap.is_valid():
		line.mouse_filter = Control.MOUSE_FILTER_STOP
		line.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
				on_tap.call())
	parent.add_child(line)


func _fill_my_runs() -> void:
	for i in Save.runs.size():
		var run: Dictionary = Save.runs[i]
		var where := "Earlier best"
		if Catalog.WORLDS.has(run["world"]):
			where = "%s  %s" % [Catalog.WORLDS[run["world"]]["name"], _short_date(str(run["date"]))]
			var level := str(run.get("level", "medium"))
			if level != "medium" and Catalog.LEVELS.has(level):
				where += "  " + str(Catalog.LEVELS[level]["name"])
		_score_row(_score_list, i + 1, where, int(run["score"]), "%d m" % int(run["meters"]) if int(run["meters"]) >= 0 else "")
	if Save.runs.is_empty():
		_note(_score_list, "No runs yet. Go drift!")

	_score_side.add_child(_ink("BEST SCORE", 20, Color(0.45, 0.5, 0.56)))
	_score_side.add_child(_ink(str(Save.best_score), 50, Color(0.82, 0.58, 0.05)))
	_score_side.add_child(_ink("Longest drift  %d m" % Save.best_distance, 19))
	_score_side.add_child(_ink("Runs played  %d" % Save.games_played, 19))
	_score_side.add_child(_grow())
	if not Online.available():
		return
	if Online.joined():
		_name_controls()
	else:
		_join_pitch()


func _short_date(iso: String) -> String:
	var d := iso.split("-")
	if d.size() != 3:
		return ""
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s" % [int(d[2]), months[clampi(int(d[1]) - 1, 0, 11)]]


func _fill_board(b: Dictionary) -> void:
	for row in b["top"]:
		_board_row(_score_list, row)
	if b["top"].is_empty():
		_note(_score_list, "Nobody is here yet. Be the first!")
	var tips: Array = []
	if _score_world == "any" and Catalog.PRIZES.has(_score_tab):
		var prize: Dictionary = Catalog.PRIZES[_score_tab]
		tips.append(["%s best run wins %d coins and the %s skin!" % ["Today's" if _score_tab == "day" else "This week's",
			prize["coins"], Catalog.SKINS[prize["skin"]]["name"]], 16, Color(0.72, 0.48, 0.02)])
		var champ = b.get("champion")
		if champ != null:
			tips.append(["%s champion:  %s  %d" % ["Yesterday's" if _score_tab == "day" else "Last week's", champ["name"], int(champ["score"])], 15, INK])
	elif Online.joined() and not b["top"].is_empty():
		tips.append(["Tap a player to report a rude name.", 14, Color(0.55, 0.6, 0.66)])
	for i in tips.size():
		var tip := _ink(tips[i][0], tips[i][1], tips[i][2])
		if i == 0:
			tip.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		_score_list.add_child(tip)

	if not Online.joined():
		_score_side.add_child(_grow())
		_join_pitch()
		_score_side.add_child(_grow())
		return
	_score_side.add_child(_ink("YOUR RANK", 20, Color(0.45, 0.5, 0.56)))
	if b["me"] == null:
		_score_side.add_child(_ink("-", 50))
		_side_text("No score here yet. Finish a run in %s!" % ("any world" if _score_world == "any" else Catalog.WORLDS[_score_world]["name"]))
	else:
		_score_side.add_child(_ink("#%d" % int(b["me"]["rank"]), 50, Color(0.82, 0.58, 0.05)))
		_score_side.add_child(_ink("of %d" % int(b["total"]), 18, Color(0.45, 0.5, 0.56)))
		for row in [b["above"], b["me"], b["below"]]:
			if row != null:
				_board_row(_score_side, row, true)
		_side_text(chase_text(b))
		if b["me"].get("hidden", false):
			_side_text("Players reported your name, so it is hidden. Please pick a new one.", Color(0.75, 0.2, 0.15))
	if b.has("ends_in"):
		var h := int(b["ends_in"]) / 3600
		_score_side.add_child(_ink("Resets in %s" % ("%d days" % (h / 24) if h >= 48 else "%d hours" % maxi(h, 1)), 15, Color(0.45, 0.5, 0.56)))
	_score_side.add_child(_grow())
	_name_controls()


func _board_row(parent: VBoxContainer, row: Dictionary, small := false) -> void:
	var tap := Callable()
	if Online.joined() and not row["me"]:
		tap = _ask_report.bind(str(row["pid"]), str(row["name"]))
	_score_row(parent, int(row["rank"]), str(row["name"]), int(row["score"]), "" if small else "%d m" % int(row["meters"]), row["me"], tap, small)


## What it takes to climb one place, from a board answer.
func chase_text(b: Dictionary) -> String:
	if b["above"] == null:
		return "Nobody is ahead of you!"
	var need := int(b["above"]["score"]) - int(b["me"]["score"]) + 1
	return "%d point%s to pass %s" % [need, "" if need == 1 else "s", b["above"]["name"]]


func _grow() -> Control:
	var c := _spacer(0)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


func _side_text(text: String, color := Color(0.35, 0.4, 0.47)) -> void:
	var l := _ink(text, 17, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_score_side.add_child(l)


func _join_pitch() -> void:
	_side_text("Join the online leaderboard and see how you rank!")
	var join := _button("JOIN", "button_rectangle_depth_gloss.png", Vector2(240, 66))
	join.add_theme_font_size_override("font_size", 28)
	join.pressed.connect(_ask_name)
	_score_side.add_child(_center(join))


func _name_controls() -> void:
	_side_text("Playing as  " + Online.player_name, INK)
	var r := _row(8)
	var edit := _button("RENAME", "button_rectangle_blue.png", Vector2(160, 54))
	edit.pressed.connect(_ask_name)
	var leave := _button("LEAVE", "button_rectangle_grey.png", Vector2(150, 54))
	leave.pressed.connect(func() -> void:
		_ask("Leave the leaderboard?\nThis deletes your name and online scores.", "LEAVE", func() -> void:
			var res := await Online.leave()
			_say("Your online scores are deleted" if res["ok"] else "Can't reach the leaderboard")
			if _scores.visible:
				_load_scores()))
	for b in [edit, leave]:
		for st in ["normal", "hover", "pressed"]:
			var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
			sb.content_margin_left = 10
			sb.content_margin_right = 10
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_font_size_override("font_size", 19)
		r.add_child(b)
	_score_side.add_child(r)


# ---------- dialogs ----------

func _close_popup() -> void:
	if _popup != null:
		_popup.queue_free()
		_popup = null


## An empty dialog card. It sits near the top so a phone keyboard doesn't cover it.
func _open_popup() -> VBoxContainer:
	_close_popup()
	_popup = _screen()
	_dim(_popup, 0.6)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _flat(Color(1, 1, 1), 22, Color(0.7, 0.78, 0.86), 7, 24))
	card.custom_minimum_size = Vector2(720, 0)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_left = -360
	card.offset_right = 360
	card.offset_top = 24
	_popup.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	return v


func _ask(question: String, yes_text: String, on_yes: Callable) -> void:
	var v := _open_popup()
	var q := _ink(question, 24)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(q)
	var r := _row(16)
	var yes := _button(yes_text, "button_rectangle_red.png", Vector2(240, 66))
	yes.add_theme_font_size_override("font_size", 26)
	yes.pressed.connect(func() -> void:
		_close_popup()
		on_yes.call())
	r.add_child(yes)
	var no := _button("CANCEL", "button_rectangle_blue.png", Vector2(240, 66))
	no.add_theme_font_size_override("font_size", 26)
	no.pressed.connect(_close_popup)
	r.add_child(no)
	v.add_child(r)


# ---------- champion prizes ----------

const PRIZE_CHECK_S := 600.0

## Asks the leaderboard, now and then, whether the player was a champion.
func check_prizes() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if Online.joined() and now - _prizes_checked >= PRIZE_CHECK_S:
		_prizes_checked = now
		var won: Array = await Online.prizes()
		for p in won:
			if not _prizes.any(func(q: Dictionary) -> bool: return q["id"] == p["id"]):
				_prizes.append(p)
	if _menu.visible and _popup == null and not _prizes.is_empty():
		_show_prize(_prizes[0])


func _show_prize(p: Dictionary) -> void:
	var kind := str(p["kind"])
	var prize: Dictionary = Catalog.PRIZES[kind]
	var v := _open_popup()
	v.add_child(_ink("DAILY CHAMPION!" if kind == "day" else "WEEKLY CHAMPION!", 40, Color(0.72, 0.48, 0.02)))
	v.add_child(_ink("Your %d points were the best run %s" % [int(p["score"]),
		"on %s!" % _short_date(str(p["date"])) if kind == "day" else "in the week of %s!" % _short_date(str(p["date"]))], 21))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 170)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var puff: Node2D = Puff.new()
	puff.preview = true
	puff.scale = Vector2.ONE * 2.1
	holder.resized.connect(func() -> void: puff.position = Vector2(holder.size.x * 0.5, 92))
	holder.add_child(puff)
	puff.set_skin(prize["skin"])
	v.add_child(holder)
	var line := _row(10)
	line.add_child(_icon(UI + "coin_gold.png", 40))
	var skin_text := "" if Save.owns_skin(prize["skin"]) else "   and the %s skin" % Catalog.SKINS[prize["skin"]]["name"]
	line.add_child(_ink("+%d%s" % [prize["coins"], skin_text], 27))
	v.add_child(line)
	var take := _button("COLLECT", "button_rectangle_yellow.png", Vector2(300, 74))
	take.name = "Collect"
	take.pressed.connect(func() -> void:
		var id := str(p["id"])
		_prizes = _prizes.filter(func(q: Dictionary) -> bool: return q["id"] != id)
		Save.take_prize(id, kind)
		skin_changed.emit(Save.skin)
		Sfx.play("new_best", -2.0)
		_close_popup()
		Online.take_prizes([id])
		check_prizes())
	v.add_child(_center(take))


func _ask_report(pid: String, who: String) -> void:
	_ask("Report the name\n\"%s\"\nas rude or unkind?" % who, "REPORT", func() -> void:
		var r := await Online.report(pid)
		_say("Thanks for the report!" if r["ok"] else "Can't send the report right now"))


func _ask_name() -> void:
	var v := _open_popup()
	var joining := not Online.joined()
	v.add_child(_ink("PICK YOUR NAME", 30, Color(0.18, 0.4, 0.2)))
	var r := _row(12)
	var edit := LineEdit.new()
	edit.theme = _theme
	edit.text = Online.random_name() if joining else Online.player_name
	edit.max_length = Online.NAME_MAX
	edit.select_all_on_focus = true  # typing replaces the suggested name
	edit.custom_minimum_size = Vector2(430, 62)
	edit.add_theme_font_size_override("font_size", 26)
	edit.add_theme_color_override("font_color", INK)
	edit.add_theme_color_override("caret_color", INK)
	edit.add_theme_color_override("selection_color", Color(0.55, 0.8, 1.0))
	edit.add_theme_constant_override("caret_width", 3)
	edit.add_theme_stylebox_override("normal", _flat(Color(0.92, 0.95, 0.97), 12, Color(0.6, 0.7, 0.8), 3, 16))
	edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	r.add_child(edit)
	var dice := _button("RANDOM", "button_rectangle_blue.png", Vector2(200, 62))
	dice.add_theme_font_size_override("font_size", 21)
	dice.pressed.connect(func() -> void: edit.text = Online.random_name())
	r.add_child(dice)
	v.add_child(r)
	var error := _ink("", 19, Color(0.78, 0.2, 0.15))
	v.add_child(error)

	var buttons := _row(16)
	var ok := _button("JOIN" if joining else "SAVE", "button_rectangle_depth_gloss.png", Vector2(240, 66))
	ok.add_theme_font_size_override("font_size", 26)
	var cancel := _button("CANCEL", "button_rectangle_red.png", Vector2(240, 66))
	cancel.add_theme_font_size_override("font_size", 26)
	cancel.pressed.connect(_close_popup)
	buttons.add_child(ok)
	buttons.add_child(cancel)
	v.add_child(buttons)
	var info := _ink("Everyone can see this name, so don't use your real one. Joining sends your name, scores and a random player ID to the game's server. You can delete them any time with LEAVE.", 15, Color(0.45, 0.5, 0.56))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)

	var popup := _popup
	var submit := func() -> void:
		if ok.disabled:
			return
		ok.disabled = true
		error.text = "Checking..."
		var res := await Online.set_player_name(edit.text)
		if popup != _popup:
			return  # closed while waiting
		if not res["ok"]:
			ok.disabled = false
			error.text = Online.explain(res["error"])
			return
		_close_popup()
		Sfx.play("power", -3.0)
		_say("Welcome, %s!" % Online.player_name if joining else "You are now %s" % Online.player_name)
		if _scores.visible:
			_set_score_tab("day" if joining else _score_tab)
	ok.pressed.connect(submit)
	edit.text_submitted.connect(func(_text: String) -> void: submit.call())


## Called when a run ends: sends it when the player has joined, and shows the rank.
func send_run(world: String, level: String, meters: int, coins: int, bonus: int, seconds: int, score: int) -> void:
	_over_rank.text = ""
	if not Online.available() or score <= 0:
		return
	if not Tune.is_default():
		_over_rank.text = "F1 tuning is changed, so this run stays offline."
		return
	Online.keep_run(world, level, meters, coins, bonus, seconds, score)
	if not Online.joined():
		_over_rank.text = "Tap SCORES to join the online leaderboard!"
		return
	_over_rank.text = "Sending your score..."
	_ticket += 1
	var ticket := _ticket
	var r := await Online.send_run(world)
	if ticket != _ticket:
		return
	if r["ok"] and r["board"]["me"] != null:
		var today = r.get("today")
		if today != null and int(today) == 1:
			_over_rank.text = "You lead today!  Stay #1 to win %d coins" % Catalog.PRIZES["day"]["coins"]
		else:
			_over_rank.text = "You're #%d this week!   %s" % [int(r["board"]["me"]["rank"]), chase_text(r["board"])]
	elif r["ok"]:
		_over_rank.text = "Score sent!"
	else:
		_over_rank.text = "Score saved. It will be sent when you're back online."


# ---------- public API ----------

func show_menu() -> void:
	_menu.visible = true
	_hud.visible = false
	_pause.visible = false
	_over.visible = false
	_shop.visible = false
	_missions.visible = false
	_hide_scores()
	_garden.visible = false
	_coin_badge.visible = true
	_menu_best.text = "BEST  %d" % Save.best_score if Save.best_score > 0 else ""
	_world_idx = maxi(Catalog.WORLD_ORDER.find(Save.world), 0)
	_refresh_picker()
	Save.ensure_missions()
	var left := _missions_left()
	_missions_left_dot.text = str(left)
	_missions_left_dot.visible = left > 0
	_update_coins()
	check_prizes()


func show_hud() -> void:
	_menu.visible = false
	_hud.visible = true
	_pause.visible = false
	_over.visible = false
	_shop.visible = false
	_missions.visible = false
	_hide_scores()
	_garden.visible = false
	_coin_badge.visible = false
	_update_coins()
	set_hud(0, 0)
	set_power("")
	set_breeze("")


func show_hint(on: bool) -> void:
	_hint.visible = on


## The tutorial's instruction, and its SKIP button.
func set_tutorial(text: String, on: bool) -> void:
	_tut_box.visible = on
	_tut_label.text = text


func set_hud(meters: int, coins: int) -> void:
	_dist_label.text = "%d m" % meters
	_coin_label.text = str(coins)


func set_power(text: String) -> void:
	_power_label.text = text


func set_breeze(text: String) -> void:
	_breeze_label.text = text


func set_paused(p: bool) -> void:
	if not _hud.visible and p:
		return
	_pause.visible = p
	pause_toggled.emit(p)


## result: from Save.record_run (best, bonus, missions, world_best).
func show_game_over(title: String, score: int, meters: int, coins: int, result: Dictionary) -> void:
	_hud.visible = false
	_pause.visible = false
	_over.visible = true
	_over_title.text = title
	_over_score.text = str(score)
	_over_stats.text = "%d m   -   %d coins" % [meters, coins]
	var perfects := int(result.get("perfects", 0))
	if perfects > 0:
		_over_stats.text += "   -   %d perfect  +%d" % [perfects, int(result["perfect_points"])]
	if Catalog.LEVELS[Save.level]["note"] != "":
		_over_stats.text += "   -   %s: %s" % [Catalog.LEVELS[Save.level]["name"], Catalog.LEVELS[Save.level]["note"]]
	if result.get("best", false):
		_over_best.text = "NEW BEST!"
	elif int(result.get("place", 0)) > 1:
		_over_best.text = "Your #%d run ever!   Best  %d" % [int(result["place"]), Save.best_score]
	elif result.get("world_best", false):
		_over_best.text = "NEW BEST IN %s!" % str(Catalog.WORLDS[Save.world]["name"]).to_upper()
	else:
		_over_best.text = "Best  %d" % Save.best_score
	var lines: Array = []
	var flower := str(result.get("flower", ""))
	if flower != "":
		lines.append("%s grew in your garden!" % Catalog.FLOWERS[flower]["name"] if not result["new_flower"] else "NEW FLOWER!  %s joined your garden!" % Catalog.FLOWERS[flower]["name"])
	var bonus := int(result.get("bonus", 0))
	if bonus > 0:
		lines.append("+%d bonus coins from Coin Bonus" % bonus)
	var from_missions := int(result.get("mission_coins", 0))
	if from_missions > 0:
		lines.append("+%d coins from missions" % from_missions)
	_over_extra.text = "\n".join(lines)
	_fly_coins(coins + bonus + from_missions)


## The coins a run earned fly from the results into the total, which counts up.
func _fly_coins(earned: int) -> void:
	_update_coins()
	_coin_badge.visible = true
	if earned <= 0:
		return
	var total := Save.total_coins
	_coin_badge_label.text = str(total - earned)
	await get_tree().process_frame  # so the results have their places
	if not _over.visible or Save.total_coins != total:
		return
	var from := _over_stats.get_global_rect().get_center()
	var to := (_coin_badge.get_child(0).get_child(0) as Control).get_global_rect().get_center()
	var plus := _label("+%d" % earned, 34, Color(1, 0.92, 0.5), 10)
	plus.position = Vector2(_coin_badge.position.x + 18, 92)
	plus.modulate.a = 0.0
	add_child(plus)
	_flying = [plus]
	var n := mini(earned, 6 if Save.battery_saver else 16)
	_coin_tw = create_tween().set_parallel(true)
	_coin_tw.tween_property(plus, "modulate:a", 1.0, 0.2).set_delay(0.3)
	for i in n:
		var c := _icon(UI + "coin_gold.png", 40)
		c.size = Vector2(40, 40)
		c.modulate.a = 0.0
		c.z_index = 1
		add_child(c)
		_flying.append(c)
		var start := from + Vector2(randf_range(-150, 150), randf_range(-26, 26)) - c.size * 0.5
		var bend := start.lerp(to, 0.35) + Vector2(0, randf_range(40, 150))
		var end := to - c.size * 0.5
		var delay := 0.45 + i * 0.06
		c.position = start
		_coin_tw.tween_property(c, "modulate:a", 1.0, 0.12).set_delay(delay)
		_coin_tw.tween_method(func(t: float) -> void:
			c.position = start.lerp(bend, t).lerp(bend.lerp(end, t), t), 0.0, 1.0, 0.6) \
			.set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_coin_tw.tween_callback(func() -> void:
			c.visible = false
			_coin_badge_label.text = str(total - earned + earned * (i + 1) / n)
			Sfx.play("coin", -11.0, 0.95 + i * 0.04, 0.0)
			_bump(_coin_badge)).set_delay(delay + 0.6)
	_coin_tw.chain().tween_interval(0.9)
	_coin_tw.chain().tween_callback(_update_coins)


func _bump(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * 1.12
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.12)


## Tells the player about a completed mission, during a run or after it. The card never
## stops the game or catches a tap. Several wait their turn.
func mission_popup(m: Dictionary) -> void:
	_mission_queue.append(m)
	if _mission_card == null:
		_next_mission_card()


func _next_mission_card() -> void:
	if _mission_queue.is_empty():
		_mission_card = null
		return
	var m: Dictionary = _mission_queue.pop_front()
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var card := PanelContainer.new()
	card.name = "MissionCard"
	card.add_theme_stylebox_override("panel", _flat(Color(1, 1, 1, 0.97), 22, Color(1.0, 0.8, 0.2), 7, 18))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := _row(18)
	var tick := PanelContainer.new()
	tick.add_theme_stylebox_override("panel", _flat(Color(0.18, 0.75, 0.45), 28, Color.TRANSPARENT, 0, 10))
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.add_child(_icon(UI + "icon_check.png", 34))
	r.add_child(tick)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_ink("MISSION COMPLETE!", 27, Color(0.13, 0.5, 0.3)))
	v.add_child(_ink(str(m["text"]), 19))
	r.add_child(v)
	r.add_child(_icon(UI + "coin_gold.png", 38))
	r.add_child(_ink("+%d" % int(m["reward"]), 32, Color(0.72, 0.48, 0.02)))
	card.add_child(r)
	cc.add_child(card)
	add_child(cc)
	_mission_card = cc
	Sfx.play("new_best", -7.0, 1.15)
	cc.position.y = -130.0
	var tw := cc.create_tween()
	tw.tween_property(cc, "position:y", 12.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.4)
	tw.tween_property(cc, "position:y", -140.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		cc.queue_free()
		_next_mission_card())


func toast(text: String) -> void:
	_toast.text = text
	if _toast_tw != null:
		_toast_tw.kill()
	_toast.modulate.a = 1.0
	_toast.scale = Vector2.ONE
	_toast_tw = create_tween()
	_toast_tw.tween_interval(1.6)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.5)


## Shows the real total, and ends any coins still on their way to it.
func _update_coins() -> void:
	if _coin_tw != null:
		_coin_tw.kill()
		_coin_tw = null
	for c in _flying:
		c.queue_free()
	_flying.clear()
	if _coin_badge_label != null:
		_coin_badge_label.text = str(Save.total_coins)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if close_panels():
		get_viewport().set_input_as_handled()
	elif _hud.visible or _pause.visible:
		set_paused(not _pause.visible)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t += delta
	if _hint.visible:
		_hint.modulate.a = 0.65 + sin(_t * 4.0) * 0.35


func is_pause_open() -> bool:
	return _pause.visible


## Store-art mode: just the title and tagline on the left, no buttons.
func show_promo() -> void:
	_menu.visible = false
	_hud.visible = false
	_pause.visible = false
	_over.visible = false
	_coin_badge.visible = false
	var root := _screen()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	col.offset_left = 70
	col.offset_top = -170
	root.add_child(col)
	var title := _label("DANDY\nDRIFT", 150, Color(1.0, 0.97, 0.82), 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.42, 0.14))
	title.add_theme_constant_override("line_spacing", -18)
	col.add_child(title)
	var tag := _label("Draw vines. Bounce. Drift!", 40, Color.WHITE, 10)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(tag)
