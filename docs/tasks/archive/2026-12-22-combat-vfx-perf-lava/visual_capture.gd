extends SceneTree
## Local-only visual QA harness. It stages deterministic combat moments and
## saves viewport PNGs; it is not part of the normal headless test suite.

const D = preload("res://src/data.gd")
var g
var out_dir := ""


func _initialize() -> void:
	call_deferred("run")


func frames(n: int = 3) -> void:
	for i in range(n):
		await process_frame


func snap(name: String) -> void:
	# Let diorama move the camera first; the canvas projection then needs one
	# redraw after that camera update because game.process is intentionally off.
	await frames(3)
	g.queue_redraw()
	await frames(2)
	var img: Image = root.get_texture().get_image()
	img.save_png(out_dir.path_join(name))
	print("CAPTURE ", name, " ", img.get_size())


func advance_boss_and_fx(boss: Dictionary, seconds: float) -> void:
	for i in range(int(ceil(seconds * 60.0))):
		g._update_boss(boss, 1.0 / 60.0, float(boss.speed))
		g._update_enemy_fx(1.0 / 60.0)


func setup_run() -> void:
	g._begin_run(0)
	g.run_nights = [6, 0, 1]
	g._enter_floor(0)
	g.state = g.STATE_PLAY


func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	if out_dir == "":
		out_dir = OS.get_cache_dir().path_join("last_encore_visual_probe")
	DirAccess.make_dir_recursive_absolute(out_dir)
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await frames(3)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.size = Vector2i(1280, 720)
	g.set_process(false)
	g.bgm_player.stop()
	g.audio_players.clear()
	setup_run()
	await frames(3)

	# 1. Foreman's sweeping hammer at the active frame, with the world crown tag.
	g._enter_room(g.mini_boss_idx)
	g.enemies.clear()
	g.diorama._clear_enemy_fx()
	var c: Vector2 = g._room_center(g.room_i)
	g._spawn_boss(true, c + Vector2(0.0, -88.0))
	var foreman: Dictionary = g.enemies[0]
	g.enemies = [foreman]
	foreman.spawn_t = 0.0
	g.player.pos = c + Vector2(0.0, 174.0)
	g.player.facing = Vector2.UP
	g.player.hp = float(g.player.max_hp)
	g.player.iframe = 99.0
	g.camera_center = c
	foreman.attack_t = 0.0
	foreman.pattern_i = 0
	g._update_boss(foreman, 0.01, float(foreman.speed))
	advance_boss_and_fx(foreman, 0.34)
	await snap("01_foreman_sweep_windup.png")
	advance_boss_and_fx(foreman, 0.39)
	await snap("01_foreman_sweep.png")

	# 2. The anvil slam's crossed cracks after the leap lands.
	g._clear_transients()
	foreman.mode = 0
	foreman.mode_t = 0.0
	foreman.air_h = 0.0
	foreman.dormant = false
	foreman.pos = c + Vector2(0.0, -108.0)
	foreman.attack_t = 0.0
	foreman.pattern_i = 1
	foreman.mode = 0
	foreman.spawn_t = 0.0
	g.player.pos = c + Vector2(0.0, 132.0)
	g._update_boss(foreman, 0.01, float(foreman.speed))
	advance_boss_and_fx(foreman, 1.09)
	await snap("02_foreman_cross_slam.png")

	# 3. The sovereign's molten cleave in phase two, clearly larger and tagged.
	g._clear_transients()
	g._enter_room(g.big_boss_idx)
	g.enemies.clear()
	g.diorama._clear_enemy_fx()
	c = g._room_center(g.room_i)
	g._spawn_boss(false, c + Vector2(0.0, -102.0))
	var sovereign: Dictionary = g.enemies[0]
	g.enemies = [sovereign]
	sovereign.spawn_t = 0.0
	sovereign.phase_i = 2
	sovereign.hp = float(sovereign.max_hp) * 0.5
	sovereign.pattern_i = 0
	sovereign.attack_t = 0.0
	sovereign.mode = 0
	g.player.pos = c + Vector2(0.0, 188.0)
	g.player.facing = Vector2.UP
	g.player.hp = float(g.player.max_hp)
	g.player.iframe = 99.0
	g.camera_center = c
	g._update_boss(sovereign, 0.01, float(sovereign.speed))
	advance_boss_and_fx(sovereign, 0.94)
	await snap("03_sovereign_cleave.png")

	# 4. A lava room while the player is actively burning, showing true 3D pool,
	# heat tongues, embers and the body burn halo.
	g._clear_transients()
	var lava_room := -1
	for ri in range(g.floor_map.size()):
		if not g.room_lava.get(ri, []).is_empty():
			lava_room = ri
			break
	if lava_room >= 0:
		g._enter_room(lava_room)
		g.enemies.clear()
		g.diorama._clear_enemy_fx()
		var room_mid: Vector2 = g._room_center(lava_room)
		var best_tile := Rect2()
		var best_d := INF
		for field_i in g.room_lava[lava_room]:
			for tile_i in field_i.tiles:
				var tr: Rect2 = tile_i
				var td: float = tr.get_center().distance_squared_to(room_mid)
				if td < best_d:
					best_d = td
					best_tile = tr
		g.player.pos = best_tile.get_center()
		g.player.hp = float(g.player.max_hp)
		g.player.alive = true
		g.player.iframe = 0.0
		g.camera_center = g._room_center(lava_room)
		g.room_active = false
		for i in range(24):
			g.sim_time += 1.0 / 60.0
			g._update_lava_burn(1.0 / 60.0)
		await snap("04_lava_burn.png")
	# 5. Scale line-up of the foundry cast beside the player for visual QA.
	g._clear_transients()
	g._enter_room(0)
	g.enemies.clear()
	g.diorama._clear_enemy_fx()
	c = g._room_center(0)
	var roster: Array = D.FLOOR_ENEMY_ROSTER[6]
	var offsets: Array = [Vector2(-226.0, -44.0), Vector2(-112.0, -92.0), Vector2(18.0, -38.0), Vector2(136.0, -96.0), Vector2(238.0, -22.0)]
	for i in range(roster.size()):
		var mob: Dictionary = g._spawn_enemy(String(roster[i]), c + offsets[i])
		mob.spawn_t = 0.0
		mob.attack_t = 999.0
		mob.ai = "chase"
	g.player.pos = c + Vector2(0.0, 132.0)
	g.player.facing = Vector2.UP
	g.player.hp = float(g.player.max_hp)
	g.player.lava_burn_t = 0.0
	g.player.iframe = 99.0
	g.camera_center = c
	await snap("05_foundry_cast_scale.png")
	# 6. A different night's boss uses the exact same encounter bar and world
	# crown marker, proving the restyle is shared rather than forge-only.
	g._clear_transients()
	g.enemies.clear()
	g.diorama._clear_enemy_fx()
	g.night_i = 5
	g.room_i = 0
	g.diorama._rebuild_stage(5)
	g._spawn_boss(true, c + Vector2(0.0, -86.0))
	var other_boss: Dictionary = g.enemies[0]
	other_boss.spawn_t = 0.0
	g.enemies = [other_boss]
	g.player.pos = c + Vector2(0.0, 144.0)
	g.player.facing = Vector2.UP
	g.player.hp = float(g.player.max_hp)
	g.player.iframe = 99.0
	g.camera_center = c
	await snap("06_moonlit_boss_unified_bar.png")
	g.queue_free()
	await frames(2)
	quit(0)
