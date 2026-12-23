extends SceneTree
## Furnace Sovereign: phase-two ember tile laser and phase-three molten-ball rite.

const D = preload("res://src/data.gd")
var g
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if ok:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func step_ult(dt: float = 1.0 / 60.0) -> void:
	if g.boss_ultimate.is_empty():
		return
	g._update_boss_ultimate(dt, g.enemies[0])


func advance_to(seconds: float) -> void:
	while not g.boss_ultimate.is_empty() and float(g.boss_ultimate.elapsed) < seconds:
		step_ult()


func setup(ratio: float) -> Dictionary:
	g._clear_transients()
	g.night_i = 6
	g.room_i = 1
	g.room_active = true
	g.state = g.STATE_PLAY
	g.player.alive = true
	g.player.hp = 1000.0
	g.player.iframe = 0.0
	g.room_pillars.clear()
	var c: Vector2 = g._room_center(g.room_i)
	g.player.pos = c + Vector2(260.0, 40.0)
	g._spawn_boss(false, c + Vector2(0.0, -130.0))
	var boss: Dictionary = g.enemies[0]
	boss.spawn_t = 0.0
	boss.hp = float(boss.max_hp) * ratio
	g._update_enemies(1.0 / 60.0)
	return boss


func run() -> void:
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.bgm_player.stop()
	g.audio_players.clear()
	g._begin_run(0)
	g.run_nights = [0, 1, 2]
	g._enter_floor(0)

	# --- Phase two: the laser cursor tracks at exactly 80% of the old 255px/s
	# flow speed and sears the currently marked original floor tile.
	var boss: Dictionary = setup(0.50)
	check(not g.boss_ultimate.is_empty() and String(g.boss_ultimate.kind) == "molten_pour" and String(g.boss_ultimate.data.mode) == "ember_laser", "phase two activates the ember laser instead of the old pour")
	var data: Dictionary = g.boss_ultimate.data
	check(is_equal_approx(float(data.track_speed), 204.0), "ember-laser cursor tracks at 80 percent of the old 255px/s speed")
	check(not bool(boss.get("forge_guard_active", true)), "phase-two ember laser has no final-phase damage guard")
	var room_rect: Rect2 = g._room_rect(1)
	data.target = room_rect.get_center() - Vector2(260.0, 0.0)
	g.player.pos = data.target + Vector2(420.0, 0.0)
	g.boss_ultimate.elapsed = 0.75
	var start_target: Vector2 = data.target
	for _i in range(60):
		step_ult()
	var moved: float = start_target.distance_to(data.target)
	check(moved > 195.0 and moved < 210.0, "one second of cursor movement advances about 204px along the tracking path")
	g.diorama._sync_forge_ember_3d()
	check(not g.diorama.forge_ember_laser.is_empty() and g.diorama.forge_ember_laser.core is MeshInstance3D and g.diorama.forge_ember_laser.core.mesh is CylinderMesh, "ember laser and marked tile are real 3D meshes")

	# Convert one cell and verify it is exactly the original grid rectangle.
	boss = setup(0.50)
	data = g.boss_ultimate.data
	var rect: Rect2 = g._room_rect(1)
	var cell_w: float = rect.size.x / 7.0
	var cell_h: float = rect.size.y / 7.0
	var legal_cells: Array = []
	for row in range(7):
		for col in range(7):
			if col != 3 and row != 3:
				legal_cells.append(Vector2i(col, row))
	var first_cell: Vector2i = legal_cells[0]
	var first_center: Vector2 = Vector2(rect.position.x + (float(first_cell.x) + 0.5) * cell_w, rect.position.y + (float(first_cell.y) + 0.5) * cell_h)
	data.target = first_center
	g.player.pos = first_center
	g.boss_ultimate.elapsed = 0.80
	data.next_zap = float(g.boss_ultimate.elapsed)
	step_ult()
	check(data.lava_tiles.size() == 1 and bool(data.target_valid), "the marked tile is seared into one temporary lava tile")
	if data.lava_tiles.size() == 1:
		var tile: Rect2 = data.lava_tiles[0].tile
		check(tile.position.is_equal_approx(Vector2(rect.position.x + float(first_cell.x) * cell_w, rect.position.y + float(first_cell.y) * cell_h)) and is_equal_approx(tile.size.x, cell_w), "new lava occupies the original floor grid cell without drifting")
	g.diorama._sync_ultimate_lava()
	check(g.diorama.ultimate_lava_pool.size() == 1, "a real 3D lava overlay appears on the lasered cell")

	# Keep zapping distinct legal cells: the total budget is 16 and the central
	# corridor cross is never converted.
	while data.lava_tiles.size() < 16:
		var next_cell: Vector2i = legal_cells[int(data.visited.size())]
		var next_center: Vector2 = Vector2(rect.position.x + (float(next_cell.x) + 0.5) * cell_w, rect.position.y + (float(next_cell.y) + 0.5) * cell_h)
		data.target = next_center
		g.player.pos = next_center
		data.next_zap = float(g.boss_ultimate.elapsed)
		step_ult()
	var over_cell: Vector2i = legal_cells[20]
	data.target = Vector2(rect.position.x + (float(over_cell.x) + 0.5) * cell_w, rect.position.y + (float(over_cell.y) + 0.5) * cell_h)
	g.player.pos = data.target
	data.next_zap = float(g.boss_ultimate.elapsed)
	step_ult()
	var safe_cross: bool = true
	for rec2 in data.lava_tiles:
		var tr2: Rect2 = rec2.tile
		var ccol: int = int(floor((tr2.get_center().x - rect.position.x) / cell_w))
		var crow: int = int(floor((tr2.get_center().y - rect.position.y) / cell_h))
		if ccol == 3 or crow == 3:
			safe_cross = false
	check(data.lava_tiles.size() == 16 and safe_cross, "ember laser respects the 16-tile budget and permanent safe cross")

	# --- Phase three: enter the centre, guard for 30% reduction, and launch
	# five warned parabolic molten balls one second apart.
	boss = setup(0.25)
	data = g.boss_ultimate.data
	check(not g.boss_ultimate.is_empty() and String(data.mode) == "lava_rain" and bool(boss.get("forge_guard_active", false)), "phase three activates the guarded molten-ball rite")
	var center: Vector2 = data.center
	var expected_radius: float = g._room_rect(1).size.x / 7.0 * 0.5
	check(is_equal_approx(float(data.ball_radius), expected_radius), "molten-ball radius equals half the original floor cell side")
	advance_to(1.12)
	check(boss.pos.distance_to(center) < 2.0, "the Furnace Sovereign settles at the arena centre before firing")
	var hp_before: float = float(boss.hp)
	var guard_dealt: float = g._damage_enemy(boss, 100.0, D.GOLD, false, false)
	check(is_equal_approx(guard_dealt, 70.0) and is_equal_approx(hp_before - float(boss.hp), 70.0), "the central rite reduces incoming boss damage by 30 percent")
	advance_to(7.30)
	check(data.balls.size() == 5, "the rite launches exactly five molten balls")
	var spacing_ok: bool = data.balls.size() == 5
	if spacing_ok:
		for i in range(1, 5):
			if not is_equal_approx(float(data.balls[i].launch_t) - float(data.balls[i - 1].launch_t), 1.0):
				spacing_ok = false
	check(spacing_ok, "molten balls launch one second apart")
	check(g.boss_ultimate.is_empty() and not bool(boss.get("forge_guard_active", true)), "guard ends with the rite and cannot reduce later damage")
	var after_hp: float = float(boss.hp)
	g._damage_enemy(boss, 100.0, D.GOLD, false, false)
	check(is_equal_approx(after_hp - float(boss.hp), 100.0), "normal boss damage returns to 100 percent after the rite")

	# Inspect a live warned ball halfway through its 3D parabola.
	boss = setup(0.25)
	data = g.boss_ultimate.data
	advance_to(2.05)
	g.diorama._sync_forge_ember_3d()
	check(g.diorama.forge_ember_balls.size() == 1 and g.diorama.forge_ember_balls[0].warning is MeshInstance3D and g.diorama.forge_ember_balls[0].root is Node3D, "warned landing ring and molten sphere exist as real 3D nodes")
	var ball_view: Dictionary = g.diorama.forge_ember_balls[0]
	check(bool((ball_view.warning as MeshInstance3D).visible) and bool((ball_view.root as Node3D).visible) and (ball_view.root as Node3D).position.y > 0.45, "the live molten sphere climbs along a visible 3D parabolic arc while its landing ring warns")
	check((ball_view.root as Node3D).get_child_count() >= 7 and (ball_view.root.get_child(1) as MeshInstance3D).mesh is SphereMesh, "each molten ball is a layered emissive 3D sphere with orbiting embers")

	# A stationary target is struck by the first correctly placed impact.
	boss = setup(0.25)
	g.player.pos = g._room_center(1)
	g.player.iframe = 0.0
	advance_to(1.60)
	g.player.pos = g.boss_ultimate.data.balls[0].to
	advance_to(2.64)
	check(is_equal_approx(float(g.player.hp), 984.0), "a molten-ball landing overlaps its warned radius and deals 16 damage")

	print("FORGE EMBERS DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
