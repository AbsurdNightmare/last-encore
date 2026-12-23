extends SceneTree
## Local rendered stress probe: runs the real window, real 3D camera and real
## Canvas HUD with 42 live enemies plus rapid basic attacks / skills.

const D = preload("res://src/data.gd")
var g

func count_meshes(node: Node) -> int:
	var total := 0
	if node is MeshInstance3D and (node as MeshInstance3D).is_visible_in_tree():
		total += 1
	for ch in node.get_children():
		total += count_meshes(ch)
	return total


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var enemy_target := 42
	var frames := 360
	var no_msaa := false
	var render_scale := 1.0
	var lights_off := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--enemies="):
			enemy_target = int(arg.trim_prefix("--enemies="))
		elif arg.begins_with("--frames="):
			frames = int(arg.trim_prefix("--frames="))
		elif arg == "--no-msaa":
			no_msaa = true
		elif arg.begins_with("--scale="):
			render_scale = float(arg.trim_prefix("--scale="))
		elif arg == "--lights-off":
			lights_off = true
	g = load("res://src/game.gd").new()
	root.add_child(g)
	for i in range(3):
		await process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	g.bgm_player.stop()
	g.audio_players.clear()
	g._begin_run(0)
	g.run_nights = [6, 0, 1]
	g._enter_floor(0)
	g.state = g.STATE_PLAY
	if no_msaa:
		g.stage_view.msaa_3d = Viewport.MSAA_DISABLED
	if render_scale != 1.0:
		g.stage_view.scaling_3d_scale = render_scale
	if lights_off:
		for entry in g.diorama.follow_lights:
			(entry.node as Node3D).visible = false
	g._enter_room(1)
	g.map_open = false
	g.stats_open = false
	g.room_active = true
	g.player.pos = g._room_center(g.room_i) + Vector2(0.0, 118.0)
	g.player.facing = Vector2.UP
	g.player.hp = 999999.0
	g.player.max_hp = 999999.0
	g.player.iframe = 999.0
	g.enemies.clear()
	g.diorama._clear_enemy_fx()
	var roster: Array = D.FLOOR_ENEMY_ROSTER[6]
	for i in range(enemy_target):
		var ring: float = 128.0 + 27.0 * float(i / 14)
		var a: float = TAU * float(i % 14) / 14.0 + float(i / 14) * 0.3
		var pos: Vector2 = g._enemy_clamp(g.player.pos + Vector2(cos(a), sin(a)) * ring, 20.0)
		var e: Dictionary = g._spawn_enemy(String(roster[i % roster.size()]), pos)
		e.hp = 999999.0
		e.max_hp = 999999.0
		e.spawn_t = 0.0
		e.attack_t = 0.05 + float(i % 9) * 0.08
	# Let model construction and shader compilation finish before timing.
	for i in range(24):
		g.player.iframe = 999.0
		await RenderingServer.frame_post_draw
	print("MESH_COUNTS stage=", count_meshes(g.diorama.stage), " floor=", count_meshes(g.diorama.floor_root), " hazards=", count_meshes(g.diorama.hazard_root), " actors=", count_meshes(g.diorama.actors), " fx=", count_meshes(g.diorama.enemy_fx_root))
	var started: int = Time.get_ticks_usec()
	for frame in range(frames):
		g.player.iframe = 999.0
		g.player.hp = 999999.0
		if frame % 8 == 0:
			g.player.attack_cd = 0.0
			g._do_attack()
		if frame % 110 == 0:
			g.player.skill_cd = 0.0
			g._use_skill()
		await RenderingServer.frame_post_draw
	var elapsed_us: int = Time.get_ticks_usec() - started
	var ms: float = float(elapsed_us) / 1000.0
	var per_frame: float = ms / float(frames)
	var fps: float = 1000.0 / maxf(per_frame, 0.001)
	print("RENDER_PERF mode_scale=", render_scale, " lights=", not lights_off, " frames=", frames, " elapsed_ms=", "%.1f" % ms, " ms_per_frame=", "%.2f" % per_frame, " fps=", "%.1f" % fps, " draw_calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " primitives=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " enemies=", g.enemies.size())
	g.queue_free()
	for i in range(2):
		await process_frame
	quit(0)
