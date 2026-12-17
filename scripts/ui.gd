extends CanvasLayer
## Menus and HUD, built with the Kenney UI pack and Kenney Future font.

signal play_pressed
signal retry_pressed
signal menu_pressed
signal pause_toggled(paused: bool)

const UI := "res://assets/ui/"

var _font: Font
var _theme: Theme
var _menu: Control
var _hud: Control
var _pause: Control
var _over: Control
var _hint: Label
var _dist_label: Label
var _coin_label: Label
var _power_label: Label
var _menu_best: Label
var _menu_coins: Label
var _mute_btn: Button
var _over_title: Label
var _over_score: Label
var _over_stats: Label
var _over_best: Label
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


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = _font
	th.default_font_size = 30
	th.set_stylebox("normal", "Button", _box("button_rectangle_depth_gloss.png"))
	th.set_stylebox("hover", "Button", _box("button_rectangle_depth_gloss.png", Color(1.12, 1.12, 1.12)))
	th.set_stylebox("pressed", "Button", _box("button_rectangle_depth_gloss.png", Color(0.82, 0.82, 0.82)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color.WHITE)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color(0.9, 0.95, 0.9))
	th.set_color("font_outline_color", "Button", Color(0.1, 0.3, 0.1))
	th.set_constant("outline_size", "Button", 8)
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


func _button(text: String, tex := "button_rectangle_depth_gloss.png", min_size := Vector2(320, 86)) -> Button:
	var b := Button.new()
	b.text = text
	b.theme = _theme
	b.custom_minimum_size = min_size
	if tex != "button_rectangle_depth_gloss.png":
		b.add_theme_stylebox_override("normal", _box(tex))
		b.add_theme_stylebox_override("hover", _box(tex, Color(1.12, 1.12, 1.12)))
		b.add_theme_stylebox_override("pressed", _box(tex, Color(0.82, 0.82, 0.82)))
	b.pressed.connect(func() -> void: Sfx.play("click"))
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


# ---------- screens ----------

func _build_menu() -> void:
	_menu = _screen()
	var col := _centered_column(_menu, 14)
	var title := _label("DANDY DRIFT", 104, Color(1.0, 0.97, 0.82), 18)
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.42, 0.14))
	col.add_child(title)
	col.add_child(_label("Draw vines. Bounce the puff. Drift forever!", 28, Color.WHITE, 8))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 150)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)
	var play := _button("PLAY", "button_rectangle_depth_gloss.png", Vector2(360, 96))
	play.add_theme_font_size_override("font_size", 44)
	play.pressed.connect(func() -> void: play_pressed.emit())
	var pc := CenterContainer.new()
	pc.add_child(play)
	col.add_child(pc)
	_menu_best = _label("", 28, Color(1, 0.95, 0.7), 8)
	col.add_child(_menu_best)
	_menu_coins = _label("", 24, Color.WHITE, 7)
	col.add_child(_menu_coins)

	_mute_btn = _button("", "button_round_depth_gloss.png", Vector2(84, 84))
	_mute_btn.add_theme_font_size_override("font_size", 22)
	_mute_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_mute_btn.position = Vector2(-110, 24)
	_mute_btn.pressed.connect(_toggle_mute)
	_menu.add_child(_mute_btn)
	_mute_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_mute_btn.offset_left = -112
	_mute_btn.offset_right = -24
	_mute_btn.offset_top = 24
	_mute_btn.offset_bottom = 112
	_update_mute_text()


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

	var pause_btn := _button("II", "button_square_depth_gloss.png", Vector2(76, 76))
	pause_btn.add_theme_font_size_override("font_size", 30)
	pause_btn.add_theme_stylebox_override("normal", _small_box("button_square_depth_gloss.png"))
	pause_btn.add_theme_stylebox_override("hover", _small_box("button_square_depth_gloss.png", Color(1.12, 1.12, 1.12)))
	pause_btn.add_theme_stylebox_override("pressed", _small_box("button_square_depth_gloss.png", Color(0.82, 0.82, 0.82)))
	_hud.add_child(pause_btn)
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -100
	pause_btn.offset_right = -24
	pause_btn.offset_top = 22
	pause_btn.offset_bottom = 98
	pause_btn.pressed.connect(func() -> void: set_paused(true))

	_hint = _label("Drag under the puff to draw a vine!", 34, Color.WHITE, 10)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_top = -150
	_hint.offset_bottom = -100
	_hint.offset_left = -500
	_hint.offset_right = 500
	_hud.add_child(_hint)


func _small_box(tex: String, modulate := Color.WHITE) -> StyleBoxTexture:
	var sb := _box(tex, modulate)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	return sb


func _build_pause() -> void:
	_pause = _screen()
	_dim(_pause)
	var col := _centered_column(_pause, 20)
	col.add_child(_label("PAUSED", 80, Color.WHITE, 14))
	var resume := _button("RESUME")
	resume.pressed.connect(func() -> void: set_paused(false))
	col.add_child(resume)
	var retry := _button("RETRY", "button_rectangle_yellow.png")
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	col.add_child(retry)
	var menu := _button("MENU", "button_rectangle_blue.png")
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	col.add_child(menu)


func _build_over() -> void:
	_over = _screen()
	_dim(_over, 0.35)
	var col := _centered_column(_over, 12)
	_over_title = _label("", 66, Color(1.0, 0.97, 0.82), 14)
	col.add_child(_over_title)
	_over_score = _label("", 92, Color(1, 0.92, 0.45), 16)
	col.add_child(_over_score)
	_over_stats = _label("", 30, Color.WHITE, 8)
	col.add_child(_over_stats)
	_over_best = _label("", 34, Color(1, 0.6, 0.35), 9)
	col.add_child(_over_best)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var retry := _button("RETRY")
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	row.add_child(retry)
	var menu := _button("MENU", "button_rectangle_blue.png")
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(menu)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	col.add_child(spacer)
	col.add_child(row)


# ---------- public API ----------

func show_menu() -> void:
	_menu.visible = true
	_hud.visible = false
	_pause.visible = false
	_over.visible = false
	_menu_best.text = "BEST  %d" % Save.best_score if Save.best_score > 0 else ""
	_menu_coins.text = "Coins banked: %d" % Save.total_coins if Save.total_coins > 0 else ""


func show_hud() -> void:
	_menu.visible = false
	_hud.visible = true
	_pause.visible = false
	_over.visible = false
	set_hud(0, 0)
	set_power("")


func show_hint(on: bool) -> void:
	_hint.visible = on


func set_hud(meters: int, coins: int) -> void:
	_dist_label.text = "%d m" % meters
	_coin_label.text = str(coins)


func set_power(text: String) -> void:
	_power_label.text = text


func set_paused(p: bool) -> void:
	if not _hud.visible and p:
		return
	_pause.visible = p
	pause_toggled.emit(p)


func show_game_over(title: String, score: int, meters: int, coins: int, new_best: bool) -> void:
	_hud.visible = false
	_pause.visible = false
	_over.visible = true
	_over_title.text = title
	_over_score.text = str(score)
	_over_stats.text = "%d m   ·   %d coins" % [meters, coins]
	_over_best.text = "NEW BEST!" if new_best else "Best  %d" % Save.best_score


func _toggle_mute() -> void:
	Sfx.set_muted(not Save.muted)
	_update_mute_text()


func _update_mute_text() -> void:
	_mute_btn.text = "OFF" if Save.muted else "ON"
	_mute_btn.tooltip_text = "Sound"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (_hud.visible or _pause.visible):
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
