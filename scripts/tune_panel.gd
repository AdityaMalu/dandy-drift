extends CanvasLayer
## F1 tuning panel: sliders for every feel value. The game pauses while it is open.

signal toggled(open: bool)

## Available in debug builds (running from Godot) or when launched with `-- --tune`.
## Hidden in release exports such as the Play Store build.
var _enabled := false

var _panel: PanelContainer
var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _status: Label
var _font: Font


func _ready() -> void:
	_enabled = OS.is_debug_build() or OS.get_cmdline_user_args().has("--tune")
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://assets/font/KenneyFutureNarrow.ttf")
	_build()
	_panel.visible = false


func _build() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.12, 0.2, 0.9)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2(20, 20)
	add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	col.add_child(_text("TUNING  (F1 to close)", 24, Color(1, 0.9, 0.5)))

	for p in Tune.PARAMS:
		var key: String = p[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_l := _text(p[1], 17, Color.WHITE)
		name_l.custom_minimum_size = Vector2(300, 0)
		row.add_child(name_l)
		var s := HSlider.new()
		s.min_value = p[2]
		s.max_value = p[3]
		s.step = p[4]
		s.custom_minimum_size = Vector2(260, 24)
		s.value = Tune.v(key)
		s.value_changed.connect(_on_slider.bind(key))
		row.add_child(s)
		var val_l := _text("", 17, Color(0.7, 1, 0.7))
		val_l.custom_minimum_size = Vector2(70, 0)
		row.add_child(val_l)
		col.add_child(row)
		_sliders[key] = s
		_value_labels[key] = val_l
		_update_label(key)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.add_child(_btn("Reset defaults", _on_reset))
	buttons.add_child(_btn("Copy values", _on_copy))
	buttons.add_child(_btn("Close", set_open.bind(false)))
	col.add_child(buttons)
	_status = _text("Changes apply instantly and are saved.", 15, Color(0.8, 0.85, 0.9))
	col.add_child(_status)


func _text(t: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(cb)
	return b


func _on_reset() -> void:
	Tune.reset_defaults()
	_sync()
	_status.text = "Defaults restored."


func _on_copy() -> void:
	DisplayServer.clipboard_set(Tune.as_text())
	_status.text = "Copied! Paste them to Claude."


func _on_slider(value: float, key: String) -> void:
	Tune.set_value(key, value)
	_update_label(key)


func _update_label(key: String) -> void:
	var val: float = Tune.v(key)
	_value_labels[key].text = str(snappedf(val, 0.01))


func _sync() -> void:
	for key in _sliders:
		_sliders[key].set_value_no_signal(Tune.v(key))
		_update_label(key)


func is_open() -> bool:
	return _panel.visible


func set_open(open: bool) -> void:
	_panel.visible = open
	if open:
		_sync()
	toggled.emit(open)


func _input(event: InputEvent) -> void:
	if not _enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		set_open(not _panel.visible)
		get_viewport().set_input_as_handled()
