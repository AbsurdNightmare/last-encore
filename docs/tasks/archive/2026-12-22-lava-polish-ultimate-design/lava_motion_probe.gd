extends SceneTree
## Local visual check: captures the same lava tile at two real times and
## compares its projected pixels to prove the shader is actually animating.

const D = preload("res://src/data.gd")
var g


func _initialize() -> void:
	call_deferred("run")


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func run() -> void:
	var out_dir := OS.get_cache_dir().path_join("last_encore_lava_motion")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await frames(3)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.size = Vector2i(1280, 720)
	g.set_process(false)
	g.bgm_player.stop()
	g.audio_players.clear()
	g._begin_run(0)
	g.run_nights = [6, 0, 1]
	g._enter_floor(0)
	g.state = g.STATE_PLAY
	var lava_room := -1
	for ri in range(g.floor_map.size()):
		if not g.room_lava.get(ri, []).is_empty():
			lava_room = ri
			break
	g._enter_room(lava_room)
	g.enemies.clear()
	g.room_active = false
	g.diorama._clear_enemy_fx()
	g.player.pos = g._room_center(lava_room) + Vector2(0.0, 320.0)
	g.player.hp = float(g.player.max_hp)
	g.player.lava_burn_t = 0.0
	g.camera_center = g._room_center(lava_room)
	await frames(4)
	var center_screen := Vector2.ZERO
	for field_i in g.room_lava[lava_room]:
		for tile_i in field_i.tiles:
			var probe: Vector2 = g.diorama.screen_of((tile_i as Rect2).get_center(), 0.01)
			# Avoid the minimap in the upper-right and the HUD strips.
			if probe.x > 480.0 and probe.x < 900.0 and probe.y > 180.0 and probe.y < 620.0:
				center_screen = probe
				break
		if center_screen != Vector2.ZERO:
			break
	if center_screen == Vector2.ZERO:
		center_screen = g.diorama.screen_of(g.room_lava[lava_room][0].tiles[0].get_center(), 0.01)
	var crop := Rect2i(int(center_screen.x) - 36, int(center_screen.y) - 26, 72, 52)
	crop.position.x = clampi(crop.position.x, 0, 1208)
	crop.position.y = clampi(crop.position.y, 0, 668)
	g.queue_redraw()
	await frames(2)
	var a: Image = root.get_texture().get_image().get_region(crop)
	a.save_png(out_dir.path_join("lava_t0.png"))
	var until: int = Time.get_ticks_msec() + 900
	while Time.get_ticks_msec() < until:
		await RenderingServer.frame_post_draw
	var b: Image = root.get_texture().get_image().get_region(crop)
	b.save_png(out_dir.path_join("lava_t1.png"))
	var changed := 0
	var total: int = a.get_width() * a.get_height()
	for y in range(a.get_height()):
		for x in range(a.get_width()):
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.10:
				changed += 1
	print("LAVA_MOTION changed_ratio=", "%.3f" % (float(changed) / float(total)), " crop=", crop, " center=", center_screen)
	g.queue_free()
	await frames(2)
	quit(0)
