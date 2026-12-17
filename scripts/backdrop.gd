extends Node2D
## Sky gradient, sun, drifting clouds and parallax hills.

const BG := "res://assets/bg/"

var _sun: Node2D
var _t := 0.0


## A friendly, softly glowing sun with slowly turning rays.
class Sun extends Node2D:
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 120.0, Color(1.0, 0.95, 0.6, 0.12))
		draw_circle(Vector2.ZERO, 88.0, Color(1.0, 0.93, 0.55, 0.18))
		for i in 12:
			var a := TAU * i / 12.0 + t * 0.15
			var d := Vector2.from_angle(a)
			var s := d.orthogonal() * 9.0
			var r0 := 62.0
			var r1 := 84.0 + sin(t * 2.0 + i) * 4.0
			draw_colored_polygon(PackedVector2Array([d * r0 + s, d * r1, d * r0 - s]), Color(1.0, 0.8, 0.25))
		draw_circle(Vector2.ZERO, 58.0, Color(1.0, 0.78, 0.2))
		draw_circle(Vector2.ZERO, 52.0, Color(1.0, 0.88, 0.32))
		draw_circle(Vector2(-16, -18), 14.0, Color(1.0, 0.95, 0.6, 0.7))


func _ready() -> void:
	z_index = -20

	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -10
	add_child(sky_layer)
	var g := Gradient.new()
	g.set_color(0, Color("4aa8e6"))
	g.set_color(1, Color("d4f1ff"))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	var sky := TextureRect.new()
	sky.texture = gt
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky_layer.add_child(sky)

	_sun = Sun.new()
	sky_layer.add_child(_sun)

	# Far clouds band, distant hills, near hills (Kenney silhouettes, tinted).
	_add_layer(BG + "bg_layer2.png", Color(1, 1, 1, 0.75), Vector2(0.05, 0.25), 0.62, 300.0, 680.0)
	_add_layer(BG + "bg_layer3.png", Color(0.72, 0.9, 0.66), Vector2(0.14, 0.5), 0.62, 430.0, 1290.0)
	_add_layer(BG + "bg_layer4.png", Color(0.5, 0.79, 0.43), Vector2(0.28, 0.75), 0.58, 505.0, 1290.0)
	_add_clouds()


## Places a 2048px silhouette so that its crest (at crest_px in the texture) sits at screen y = crest_y.
func _add_layer(path: String, tint: Color, scroll: Vector2, s: float, crest_y: float, crest_px: float) -> void:
	var tex: Texture2D = load(path)
	var par := Parallax2D.new()
	par.scroll_scale = scroll
	par.repeat_size = Vector2(tex.get_width() * s, 0)
	par.repeat_times = 3
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.scale = Vector2.ONE * s
	spr.modulate = tint
	spr.position = Vector2(0, crest_y - crest_px * s)
	par.add_child(spr)
	add_child(par)


func _add_clouds() -> void:
	var par := Parallax2D.new()
	par.scroll_scale = Vector2(0.1, 0.3)
	par.repeat_size = Vector2(2600, 0)
	par.repeat_times = 2
	par.autoscroll = Vector2(-12, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 7:
		var c := Sprite2D.new()
		c.texture = load(BG + "cloud%d.png" % (i % 3 + 1))
		c.position = Vector2(i * 370.0 + rng.randf_range(0, 160), rng.randf_range(60, 250))
		c.scale = Vector2.ONE * rng.randf_range(0.8, 1.4)
		c.modulate = Color(1, 1, 1, 0.92)
		par.add_child(c)
	add_child(par)


func _process(delta: float) -> void:
	_t += delta
	var vw := get_viewport_rect().size.x
	_sun.position = Vector2(vw - 240.0, 120.0)
