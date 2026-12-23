extends SceneTree
## Local visual QA for the seven signature ultimates.

const D = preload("res://src/data.gd")
var g
var out_dir := ""


func _initialize() -> void:
	call_deferred("run")


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func snap(name: String) -> void:
	await frames(2)
	g.queue_redraw()
	await frames(2)
	var img: Image = root.get_texture().get_image()
	img.save_png(out_dir.path_join(name))
	print("CAPTURE ", name)


func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	if out_dir == "":
		out_dir = OS.get_cache_dir().path_join("last_encore_ultimates")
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
	g.run_nights = [0, 1, 2]
	g._enter_floor(0)
	g.state = g.STATE_PLAY
	var moments: Array = [1.58, 2.34, 2.08, 2.12, 1.28, 2.32, 3.78]
	for ni in range(7):
		g._clear_transients()
		g.night_i = ni
		g.room_i = 0
		g.player.alive = true
		g.player.hp = 99999.0
		g.player.iframe = 999.0
		var c: Vector2 = g._room_center(0)
		g.player.pos = c + (Vector2(148.0, 222.0) if ni == 6 else Vector2(48.0, 168.0))
		g.player.facing = Vector2.UP
		g.diorama._rebuild_stage(ni)
		g.diorama._clear_enemy_fx()
		g._spawn_boss(false, c + Vector2(0.0, -128.0))
		var boss: Dictionary = g.enemies[0]
		boss.spawn_t = 0.0
		g.enemies = [boss]
		g.camera_center = c
		g._start_boss_ultimate(boss)
		var steps: int = int(float(moments[ni]) * 60.0)
		for f in range(steps):
			if not g.boss_ultimate.is_empty():
				g.player.iframe = 999.0
				g._update_boss_ultimate(1.0 / 60.0, boss)
		if ni == 6:
			g.diorama._sync_ultimate_lava()
		await snap("%02d_%s.png" % [ni + 1, g.BOSS_ULTIMATES[ni]])
	g._clear_transients()
	g.queue_free()
	await frames(2)
	quit(0)
