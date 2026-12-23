extends SceneTree
## Renders the app icon (Dandy on a sky tile).
## Usage: godot --path . --script res://tools/make_icon.gd -- <out_dir> [square]
## "square" renders full-bleed tiles for the app stores, which round them themselves:
## app-icon-512.png (Play Store) and icon_ios_1024.png (iPhone, no transparency).

const Puff := preload("res://scripts/puff.gd")


class Tile extends Node2D:
	var square := false

	func _draw() -> void:
		var s := 512.0
		var m := 0.0 if square else 16.0
		var r := 0 if square else 110
		var rect := Rect2(m, m, s - 2 * m, s - 2 * m)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("5cb6ec")
		sb.set_corner_radius_all(r)
		draw_style_box(sb, rect)
		# Hill at the bottom.
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = Color("7cc95e")
		sb2.corner_radius_bottom_left = r
		sb2.corner_radius_bottom_right = r
		sb2.corner_radius_top_left = 60
		sb2.corner_radius_top_right = 60
		draw_style_box(sb2, Rect2(m, 360, s - 2 * m, s - 360 - m))
		# A little vine.
		draw_line(Vector2(120, 405), Vector2(392, 435), Color(0.16, 0.34, 0.1), 26, true)
		draw_line(Vector2(120, 405), Vector2(392, 435), Color(0.36, 0.7, 0.22), 16, true)


func _initialize() -> void:
	var out_dir := "."
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	var square := args.size() > 1 and args[1] == "square"
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024) if square else Vector2i(512, 512)
	if square:
		vp.canvas_transform = Transform2D().scaled(Vector2(2, 2))
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var tile := Tile.new()
	tile.square = square
	vp.add_child(tile)
	var puff = Puff.new()
	puff.position = Vector2(256, 230)
	puff.scale = Vector2.ONE * 4.6
	vp.add_child(puff)
	await process_frame
	puff.get_child(0).emitting = false
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if square:
		var ios := img.duplicate()
		ios.convert(Image.FORMAT_RGB8)
		ios.save_png(out_dir.path_join("icon_ios_1024.png"))
		img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(out_dir.path_join("app-icon-512.png"))
		print("store icon written to ", out_dir)
		quit()
		return
	img.save_png(out_dir.path_join("icon_512.png"))
	var small := img.duplicate()
	small.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	small.save_png(out_dir.path_join("icon.png"))
	for sz in [16, 24, 32, 48, 64, 128]:
		var im := img.duplicate()
		im.resize(sz, sz, Image.INTERPOLATE_LANCZOS)
		im.save_png(out_dir.path_join("ico_%d.png" % sz))
	print("icon written to ", out_dir)
	quit()
