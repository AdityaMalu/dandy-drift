extends Node2D
## Sky gradient, sun, drifting clouds and parallax hills, styled per world.

const BG := "res://assets/bg/"
const SEA := "res://assets/worlds/seaside/"

## Per-world look: sky top/bottom, hill tints (far, near), sun tint.
const LOOKS := {
	"meadow": {"sky": ["4aa8e6", "d4f1ff"], "far": Color(0.72, 0.9, 0.66), "near": Color(0.5, 0.79, 0.43), "sun": Color(1, 1, 1)},
	"seaside": {"sky": ["2fa6dd", "ffe9c9"], "far": Color(0.86, 0.78, 0.6), "near": Color(0.3, 0.72, 0.78), "sun": Color(1, 0.96, 0.9)},
	"snowy": {"sky": ["86b3d9", "eef6fb"], "far": Color(0.86, 0.93, 1.0), "near": Color(0.96, 0.98, 1.0), "sun": Color(1, 1, 1, 0.75)},
	"desert": {"sky": ["f0885a", "ffe9b8"], "far": Color(1.12, 0.64, 0.4), "near": Color(1.42, 0.86, 0.48), "sun": Color(1, 0.9, 0.8),
		"cloud": Color(1.0, 0.88, 0.8, 0.8)},
	"candy": {"sky": ["f59ccb", "fff3e6"], "far": Color(0.99, 0.79, 0.89), "near": Color(0.72, 0.92, 0.82), "sun": Color(1, 1, 1)},
	"moon": {"sky": ["0e1740", "56549c"], "far": Color(0.27, 0.28, 0.52), "near": Color(0.2, 0.21, 0.42), "sun": Color(1, 1, 1),
		"cloud": Color(0.5, 0.52, 0.82, 0.4), "night": true},
}

var world := "meadow"
var _sun: Node2D
var _sky_layer: CanvasLayer
var _sky: TextureRect
var _snow_layer: CanvasLayer
var _layers: Array = []
var _t := 0.0


## A friendly, softly glowing sun with slowly turning rays.
class Sun extends Node2D:
	var t := 0.0
	var night := false            # a moon instead, in a sky full of stars

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw_night() -> void:
		var w := get_viewport_rect().size.x
		for i in 90:
			var at := Vector2(fmod(i * 197.3, w), 12.0 + fmod(i * 83.7, 430.0)) - position
			var size := 1.0 + (i % 4) * 0.55
			draw_circle(at, size, Color(1.0, 0.98, 0.85, 0.55 + 0.4 * sin(t * (0.8 + (i % 5) * 0.35) + i)))
		draw_circle(Vector2.ZERO, 112.0, Color(0.9, 0.92, 1.0, 0.08))
		draw_circle(Vector2.ZERO, 84.0, Color(0.9, 0.92, 1.0, 0.12))
		draw_circle(Vector2.ZERO, 62.0, Color(0.93, 0.92, 0.8), true, -1.0, true)
		draw_circle(Vector2(-4, -4), 56.0, Color(1.0, 0.98, 0.88), true, -1.0, true)
		for c in [[-22, -14, 12], [16, 12, 15], [18, -26, 7], [-14, 26, 8]]:
			draw_circle(Vector2(c[0], c[1]), c[2], Color(0.88, 0.86, 0.74), true, -1.0, true)

	func _draw() -> void:
		if night:
			_draw_night()
			return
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
	_sky_layer = CanvasLayer.new()
	_sky_layer.layer = -10
	add_child(_sky_layer)
	_sky = TextureRect.new()
	_sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sky.stretch_mode = TextureRect.STRETCH_SCALE
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky_layer.add_child(_sky)
	_sun = Sun.new()
	_sky_layer.add_child(_sun)
	set_world(world)


func set_world(id: String) -> void:
	world = id if LOOKS.has(id) else "meadow"
	var look: Dictionary = LOOKS[world]
	for n in _layers:
		n.queue_free()
	_layers.clear()

	var g := Gradient.new()
	g.set_color(0, Color(look["sky"][0]))
	g.set_color(1, Color(look["sky"][1]))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	_sky.texture = gt
	_sun.modulate = look["sun"]
	_sun.night = look.get("night", false)
	var cloud: Color = look.get("cloud", Color(1, 1, 1, 0.92))

	# Far clouds band, distant hills, near hills (Kenney silhouettes, tinted).
	_add_layer(BG + "bg_layer2.png", Color(cloud, cloud.a * 0.8), Vector2(0.05, 0.25), 0.62, 300.0, 680.0)
	match world:
		"seaside":
			_add_layer(BG + "bg_layer3.png", look["far"], Vector2(0.14, 0.5), 0.62, 470.0, 1290.0)
			_add_sea()
		"snowy":
			_add_layer(BG + "bg_layer3.png", look["far"], Vector2(0.14, 0.5), 0.7, 400.0, 1290.0)
			_add_layer(BG + "bg_layer4.png", look["near"], Vector2(0.28, 0.75), 0.58, 505.0, 1290.0)
		_:
			_add_layer(BG + "bg_layer3.png", look["far"], Vector2(0.14, 0.5), 0.62, 430.0, 1290.0)
			_add_layer(BG + "bg_layer4.png", look["near"], Vector2(0.28, 0.75), 0.58, 505.0, 1290.0)
	_add_clouds(cloud)
	_set_snow(world == "snowy")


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
	_layers.append(par)


## A strip of sea between the far cliffs and the beach.
func _add_sea() -> void:
	var par := Parallax2D.new()
	par.scroll_scale = Vector2(0.45, 1.0)
	par.repeat_size = Vector2(1400, 0)
	par.repeat_times = 3
	par.autoscroll = Vector2(-18, 0)
	var top := Sprite2D.new()
	top.texture = load(SEA + "liquidWaterTop_mid.png")
	top.centered = false
	top.region_enabled = true
	top.region_rect = Rect2(0, 0, 1400, 70)
	top.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	top.position = Vector2(0, 500)
	top.modulate = Color(0.85, 0.95, 1.0)
	par.add_child(top)
	var deep := Sprite2D.new()
	deep.texture = load(SEA + "liquidWater.png")
	deep.centered = false
	deep.region_enabled = true
	deep.region_rect = Rect2(0, 0, 1400, 140)
	deep.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	deep.position = Vector2(0, 570)
	deep.modulate = Color(0.85, 0.95, 1.0)
	par.add_child(deep)
	add_child(par)
	_layers.append(par)


func _add_clouds(tint: Color) -> void:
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
		c.modulate = tint
		par.add_child(c)
	add_child(par)
	_layers.append(par)


## Gentle snowfall in screen space, above the world but below the HUD.
func _set_snow(on: bool) -> void:
	if _snow_layer != null:
		_snow_layer.queue_free()
		_snow_layer = null
	if not on:
		return
	_snow_layer = CanvasLayer.new()
	_snow_layer.layer = 1
	add_child(_snow_layer)
	var p := CPUParticles2D.new()
	p.texture = load("res://assets/fx/circle_05.png")
	p.amount = 90
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(1100, 10)
	p.position = Vector2(900, -20)
	p.direction = Vector2(-0.6, 1)
	p.spread = 20.0
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 110.0
	p.gravity = Vector2(-10, 12)
	p.scale_amount_min = 0.012
	p.scale_amount_max = 0.03
	p.color = Color(1, 1, 1, 0.85)
	_snow_layer.add_child(p)


func _process(delta: float) -> void:
	_t += delta
	var vw := get_viewport_rect().size.x
	_sun.position = Vector2(vw - 240.0, 120.0)
	if _snow_layer != null:
		var p: CPUParticles2D = _snow_layer.get_child(0)
		p.position.x = vw * 0.5 + 250.0
		p.emission_rect_extents.x = vw * 0.5 + 300.0
