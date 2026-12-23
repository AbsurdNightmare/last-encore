extends SceneTree
## Regression for the rebuilt split-chorus ultimate (two-voice pincer / four-voice choir laser).

const D = preload("res://src/data.gd")
var g
var boss: Dictionary
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if ok:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func setup(stage: int) -> Dictionary:
	g._clear_transients()
	g.night_i = 1
	g.room_i = 1
	g.room_active = true
	g.state = g.STATE_PLAY
	g.boss_lab_active = false
	g.player.alive = true
	g.player.hp = 2000.0
	g.player.iframe = 0.0
	g.player.pos = g._room_center(g.room_i) + Vector2(0.0, 235.0)
	var c: Vector2 = g._room_center(g.room_i)
	g._spawn_boss(false, c + Vector2(0.0, -80.0))
	var b: Dictionary = g.enemies[0]
	b.spawn_t = 0.0
	b.hp = float(b.max_hp) * (0.56 if stage == 2 else 0.30)
	g._start_boss_ultimate(b)
	return b


func step(count: int = 1) -> void:
	for _i in range(count):
		g.player.iframe = maxf(0.0, float(g.player.iframe) - 1.0 / 60.0)
		g._update_boss_ultimate(1.0 / 60.0, boss)


func step_until(predicate: Callable, limit: int = 600) -> bool:
	for _i in range(limit):
		if predicate.call():
			return true
		step(1)
	return bool(predicate.call())


func mesh_count(node: Node) -> int:
	var total: int = 1 if node is MeshInstance3D else 0
	for child in node.get_children():
		total += mesh_count(child)
	return total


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

	# --- Stage two: two smaller voices, one direct chaser and one opposite flank.
	boss = setup(2)
	var d2: Dictionary = g.boss_ultimate.data
	check(int(d2.stage) == 2 and d2.forms.size() == 2, "stage-two chorus splits into two voices")
	g.diorama._sync_split_choir_3d()
	check(g.diorama.split_choir_views.size() == 2 and g.diorama.split_choir_views[0].root is Node3D, "both stage-two voices are independent real 3D scene nodes")
	check(mesh_count(g.diorama.split_choir_views[0].root) >= 12 and mesh_count(g.diorama.split_choir_views[1].root) >= 12, "each split voice is a full sculpted 3D choir figure, not a flat disc")
	var stage2_3d_scale: float = float(g.diorama.split_choir_views[0].base_scale)
	check(float(d2.forms[0].radius) < float(boss.radius) and float(d2.forms[1].radius) < float(boss.radius), "both split voices are smaller than the original boss")
	var lead_pos: Vector2 = d2.forms[0].pos
	var flank_pos: Vector2 = d2.forms[1].pos
	var lead_rel: Vector2 = (lead_pos - g.player.pos).normalized()
	var flank_rel: Vector2 = (flank_pos - g.player.pos).normalized()
	check(lead_rel.dot(flank_rel) < -0.10, "lead and flanking voice start on different sides of the player")
	var s2_damage: float = float(d2.bullet_damage)
	check(s2_damage < float(boss.bullet_dmg), "stage-two split bullets deal less than normal boss bullets")
	check(bool(boss.get("hidden", false)) and is_zero_approx(g._damage_enemy(boss, 50.0, D.GOLD, false, false)), "the hidden chorus parent is invulnerable during division")
	var lead_before: float = lead_pos.distance_to(g.player.pos)
	step(60)
	d2 = g.boss_ultimate.data
	var lead_after: float = (d2.forms[0].pos as Vector2).distance_to(g.player.pos)
	var rel_l2: Vector2 = ((d2.forms[0].pos as Vector2) - g.player.pos).normalized()
	var rel_f2: Vector2 = ((d2.forms[1].pos as Vector2) - g.player.pos).normalized()
	check(lead_after < lead_before and rel_l2.dot(rel_f2) < -0.10, "lead chases head-on while the flank holds the opposite side")
	check(step_until(func() -> bool: return (g.boss_ultimate.data.fired as Dictionary).has("lead_0")), "stage-two lead reaches its first attack beat")
	check(g.e_bullets.size() == 5, "lead fires a five-shot scatter fan")
	var all_low: bool = true
	for shot in g.e_bullets:
		if not is_equal_approx(float(shot.damage), s2_damage):
			all_low = false
	check(all_low, "every stage-two fan pellet uses the reduced split damage")
	check(step_until(func() -> bool: return (g.boss_ultimate.data.fired as Dictionary).has("flank_0")), "the flanking voice answers on a delayed beat")
	check(g.e_bullets.size() == 10, "both stage-two voices fire their own scatter fans")
	var visible_stage2_bullets: int = g.e_bullets.size()
	check(visible_stage2_bullets == 10 and float(g.boss_ultimate.data.flank_fire_times[0]) > float(g.boss_ultimate.data.lead_fire_times[0]), "the delayed flank fan creates the pincer rhythm")

	# --- Stage three: four smaller voices, each fires, then all converge.
	boss = setup(3)
	var d3: Dictionary = g.boss_ultimate.data
	check(int(d3.stage) == 3 and d3.forms.size() == 4, "third-phase chorus splits into four voices")
	g.diorama._sync_split_choir_3d()
	check(g.diorama.split_choir_views.size() == 4 and float(g.diorama.split_choir_views[0].base_scale) < stage2_3d_scale, "all four stage-three voices are smaller 3D forms")
	var all_smaller: bool = true
	for form in d3.forms:
		if not float(form.radius) < float(d2.forms[0].radius):
			all_smaller = false
	check(all_smaller, "the four third-phase voices are smaller than the two-voice forms")
	var s3_damage: float = float(d3.bullet_damage)
	check(s3_damage < s2_damage and s3_damage < float(boss.bullet_dmg), "stage-three scatter pellets are the lowest-damage split shots")
	g.e_bullets.clear()
	check(step_until(func() -> bool: return (g.boss_ultimate.data.fired as Dictionary).size() >= 8), "four voices complete two scatter rounds")
	check(g.e_bullets.size() == 32, "each of four voices fires two four-shot scatter fans")
	var eight_equal: bool = true
	for shot in g.e_bullets:
		if not is_equal_approx(float(shot.damage), s3_damage):
			eight_equal = false
	check(eight_equal, "all four-voice scatter pellets use the reduced damage")
	var c: Vector2 = g._room_center(1)
	var before_radius_sum: float = 0.0
	for form in g.boss_ultimate.data.forms:
		before_radius_sum += (form.pos as Vector2).distance_to(c)
	check(step_until(func() -> bool: return float(g.boss_ultimate.elapsed) >= float(g.boss_ultimate.data.converge_start) + 0.02), "the four voices begin converging after their scatter rounds")
	step(24)
	var mid_radius_sum: float = 0.0
	for form in g.boss_ultimate.data.forms:
		mid_radius_sum += (form.pos as Vector2).distance_to(c)
	check(mid_radius_sum < before_radius_sum, "convergence visibly pulls all four voices toward the centre")
	check(step_until(func() -> bool: return float(g.boss_ultimate.elapsed) >= float(g.boss_ultimate.data.converge_end) + 0.02), "the four voices finish converging")
	g.diorama._sync_split_choir_3d()
	check(not g.diorama.split_choir_laser.is_empty() and g.diorama.split_choir_laser.beam_core.mesh is CylinderMesh and g.diorama.split_choir_laser.core.mesh is SphereMesh, "harmonic charge and beam are built from real 3D mesh nodes")
	var compact: bool = true
	for form in g.boss_ultimate.data.forms:
		if (form.pos as Vector2).distance_to(c) > 36.0:
			compact = false
	check(compact, "the converged voices form a tight diamond around the joined sound core")

	# --- Joined laser: locked telegraph, limited turn speed, one hit per cast.
	boss = setup(3)
	d3 = g.boss_ultimate.data
	g.player.pos = c + Vector2(0.0, 200.0)
	g.player.iframe = 0.0
	g.player.hp = 2000.0
	check(step_until(func() -> bool: return bool(g.boss_ultimate.data.get("aim_locked", false))), "convergence locks a visible aim telegraph")
	var locked_aim: float = float(d3.aim_angle)
	g.player.pos = c + Vector2(-220.0, 120.0)
	check(step_until(func() -> bool: return bool(g.boss_ultimate.data.get("laser_started", false))), "the joined laser starts after its charge")
	check(is_equal_approx(float(g.boss_ultimate.data.laser_angle), locked_aim) and is_equal_approx(float(g.player.hp), 2000.0), "moving off the locked telegraph avoids the laser release")
	var turn_before: float = float(g.boss_ultimate.data.laser_angle)
	step(1)
	var turn_delta: float = absf(angle_difference(turn_before, float(g.boss_ultimate.data.laser_angle)))
	check(turn_delta > 0.001 and turn_delta <= float(g.boss_ultimate.data.laser_turn_speed) / 60.0 + 0.0001, "the live beam turns toward the player at its limited tracking speed")
	var beam_dir: Vector2 = Vector2.from_angle(float(g.boss_ultimate.data.laser_angle))
	g.player.pos = c + beam_dir * 170.0
	g.player.iframe = 0.0
	step(1)
	check(bool(g.boss_ultimate.data.laser_hit) and is_equal_approx(float(g.player.hp), 1984.0), "the joined laser deals 16 and knocks back once")
	for _i in range(48):
		if g.boss_ultimate.is_empty():
			break
		var live_dir: Vector2 = Vector2.from_angle(float(g.boss_ultimate.data.laser_angle))
		g.player.pos = c + live_dir * 170.0
		step(1)
	check(is_equal_approx(float(g.player.hp), 1984.0), "the same joined laser cannot hit the player a second time")

	# Finishing restores the real boss and its later cooldown remains intact.
	boss = setup(2)
	g.boss_ultimate.elapsed = float(g.boss_ultimate.duration) - 1.0 / 120.0
	step(1)
	check(g.boss_ultimate.is_empty() and not bool(g.enemies[0].get("hidden", true)) and not bool(g.enemies[0].get("dormant", false)), "the boss reforms after the divided choir finishes")
	check(float(g.enemies[0].get("ultimate_cd", 0.0)) >= 10.0, "split chorus keeps its normal repeat cooldown")

	print("CHOIR SPLIT DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
