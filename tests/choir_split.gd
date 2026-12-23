extends SceneTree
## Regression for permanent 2/4-body split chorus with independent ghost goals.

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
	g.player.alive = true
	g.player.hp = 2000.0
	g.player.iframe = 0.0
	g.player.pos = g._room_center(g.room_i) + Vector2(0.0, 235.0)
	var c: Vector2 = g._room_center(g.room_i)
	g._spawn_boss(false, c + Vector2(0.0, -80.0))
	var b: Dictionary = g.enemies[0]
	b.spawn_t = 0.0
	b.hp = float(b.max_hp) * (0.56 if stage == 2 else 0.30)
	# Old bullets are cleared by the split entrance and cannot hurt immediately.
	g._enemy_bullet(g.player.pos, Vector2.ZERO, 9.0, 8.0, D.ROSE, false)
	g._start_boss_ultimate(b)
	return b


func step(count: int = 1) -> void:
	for _i in range(count):
		if g.boss_ultimate.is_empty():
			return
		g.player.iframe = maxf(0.0, float(g.player.iframe) - 1.0 / 60.0)
		g._update_boss_ultimate(1.0 / 60.0, boss)


func step_until(predicate: Callable, limit: int = 700) -> bool:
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

	# --- Stage two: two fast, independent chaser/cutter ghosts.
	boss = setup(2)
	var d2: Dictionary = g.boss_ultimate.data
	check(int(d2.stage) == 2 and d2.forms.size() == 2, "stage-two chorus splits into two voices")
	check(g.e_bullets.is_empty(), "entering the split clears old bullets instead of hurting the player immediately")
	g.diorama._sync_split_choir_3d()
	check(g.diorama.split_choir_views.size() == 2 and g.diorama.split_choir_views[0].root is Node3D, "both stage-two voices are independent real 3D scene nodes")
	check(mesh_count(g.diorama.split_choir_views[0].root) >= 12 and mesh_count(g.diorama.split_choir_views[1].root) >= 12, "each split voice is a full sculpted 3D choir figure")
	var stage2_3d_scale: float = float(g.diorama.split_choir_views[0].base_scale)
	check(float(d2.forms[0].speed) >= 160.0 and float(d2.forms[1].speed) >= 175.0, "stage-two ghosts move substantially faster than the old 100/112 px/s")
	check(String(d2.forms[0].role) == "chaser" and String(d2.forms[1].role) == "cutter", "the two permanent ghosts use different Pac-Man-style hunting roles")
	check(not bool(d2.get("show_guide_lines", true)) and not d2.has("laser_start"), "stage-two split bullets have no guide rays and no laser")
	step(36)
	check(is_equal_approx(float(g.player.hp), 2000.0) and g.e_bullets.is_empty(), "the split intro is a safe grace beat with no immediate damage")
	check(step_until(func() -> bool: return float(g.boss_ultimate.elapsed) >= float(g.boss_ultimate.intro) + 0.20), "ghosts begin moving after the safe intro")
	d2 = g.boss_ultimate.data
	check((d2.forms[0].pos as Vector2).distance_to(d2.forms[0].target) >= 0.0 and not (d2.forms[0].target as Vector2).is_equal_approx(d2.forms[1].target), "chaser and cutter pursue separate moving targets")
	var rel_chaser: Vector2 = ((d2.forms[0].pos as Vector2) - g.player.pos).normalized()
	var rel_cutter: Vector2 = ((d2.forms[1].pos as Vector2) - g.player.pos).normalized()
	check(rel_chaser.dot(rel_cutter) < 0.2, "the second ghost steers to a different side instead of stacking on the first")
	var s2_damage: float = float(d2.bullet_damage)
	check(s2_damage < float(boss.bullet_dmg), "stage-two split bullets deal reduced damage")
	var split_hp_before: float = float(boss.hp)
	var form_hit_pos: Variant = g._persistent_choir_hit_pos(boss, d2.forms[0].pos, 8.0)
	check(form_hit_pos != null, "both split bodies are valid damage targets from the moment they appear")
	boss.pos = Vector2(form_hit_pos)
	var split_dealt: float = g._damage_enemy(boss, 50.0, D.GOLD, false, false)
	check(split_dealt > 0.0 and float(boss.hp) < split_hp_before, "attacking either split body immediately damages the shared boss health")
	check(step_until(func() -> bool: return (g.boss_ultimate.data.fired as Dictionary).has("lead_0")), "the chaser reaches its first attack beat")
	check(g.e_bullets.size() == 5, "chaser fires a five-shot scatter")
	var s2_equal: bool = true
	for shot in g.e_bullets:
		if not is_equal_approx(float(shot.damage), s2_damage):
			s2_equal = false
	check(s2_equal, "all two-voice pellets use reduced damage")
	check(step_until(func() -> bool: return (g.boss_ultimate.data.fired as Dictionary).has("flank_0")), "the cutter answers from its own position")
	check(g.e_bullets.size() == 10 and float(g.boss_ultimate.data.flank_fire_times[0]) > float(g.boss_ultimate.data.lead_fire_times[0]), "two independently aimed fans create a readable pincer rhythm")

	# --- Stage three: four smaller ghosts, each with a distinct target.
	boss = setup(3)
	var d3: Dictionary = g.boss_ultimate.data
	check(int(d3.stage) == 3 and d3.forms.size() == 4, "third phase permanently divides into four voices")
	g.diorama._sync_split_choir_3d()
	check(g.diorama.split_choir_views.size() == 4 and float(g.diorama.split_choir_views[0].base_scale) < stage2_3d_scale, "all four third-phase voices are smaller real 3D forms")
	var roles: Dictionary = {}
	var speeds_ok: bool = true
	for form in d3.forms:
		roles[String(form.role)] = true
		if float(form.speed) < 150.0:
			speeds_ok = false
	check(roles.size() == 4 and roles.has("chaser") and roles.has("ambusher") and roles.has("flanker") and roles.has("warden"), "four ghosts use four different pursuit roles")
	check(speeds_ok, "all four ghosts have faster hunting speeds")
	check(d3.has("converge_start") and d3.has("laser_start") and is_equal_approx(float(d3.get("laser_turn_speed", 1.0)), 0.38), "four ghosts reunite for the restored slow-turning shared laser")
	check(step_until(func() -> bool: return float(g.boss_ultimate.elapsed) >= float(g.boss_ultimate.intro) + 0.24), "four-voice pursuit begins after the grace beat")
	var targets: Array = []
	for form in g.boss_ultimate.data.forms:
		targets.append(form.target)
	var unique_targets := true
	for i in range(targets.size()):
		for j in range(i + 1, targets.size()):
			if (targets[i] as Vector2).distance_to(targets[j]) < 24.0:
				unique_targets = false
	check(unique_targets, "chaser, ambusher, flanker and warden each compute a distinct goal")
	var s3_damage: float = float(d3.bullet_damage)
	check(s3_damage < s2_damage and s3_damage < float(boss.bullet_dmg), "four-voice pellets are the lowest-damage split shots")
	g.e_bullets.clear()
	check(step_until(func() -> bool: return (g.boss_ultimate.data.fired as Dictionary).size() >= 8), "four independent voices complete two scatter rounds")
	check(g.e_bullets.size() == 32, "each of four voices fires two four-shot fans")
	var s3_equal: bool = true
	for shot in g.e_bullets:
		if not is_equal_approx(float(shot.damage), s3_damage):
			s3_equal = false
	check(s3_equal, "all four-voice pellets use the lowest split damage")
	g.diorama._sync_split_choir_3d()
	check(g.diorama.split_choir_laser.is_empty() or not bool(g.diorama.split_choir_laser.beam_core.visible), "the four 3D bodies never converge into a shared beam")
	var still_spread: bool = true
	for i in range(g.boss_ultimate.data.forms.size()):
		var pi: Vector2 = g.boss_ultimate.data.forms[i].pos
		for j in range(i + 1, g.boss_ultimate.data.forms.size()):
			if pi.distance_to(g.boss_ultimate.data.forms[j].pos) < 78.0:
				still_spread = false
	check(still_spread, "four smaller voices remain spread around the arena instead of clustering at centre")
	var c3: Vector2 = g._room_center(1)
	check(step_until(func() -> bool: return float(g.boss_ultimate.elapsed) >= float(g.boss_ultimate.data.converge_end) + 0.02), "after their independent hunts the four voices return to the shared centre")
	var converged_ok := true
	for form in g.boss_ultimate.data.forms:
		if (form.pos as Vector2).distance_to(c3) > 36.0:
			converged_ok = false
	check(converged_ok, "the restored shared beam gathers all four real 3D bodies into a tight diamond")
	g.player.pos = c3 + Vector2(0.0, 240.0)
	g.player.iframe = 0.0
	check(step_until(func() -> bool: return bool(g.boss_ultimate.data.get("aim_locked", false))), "the reunited choir locks a readable aim line before firing")
	g.player.pos = c3 + Vector2(-260.0, 90.0)
	var hp_before_beam: float = float(g.player.hp)
	check(step_until(func() -> bool: return bool(g.boss_ultimate.data.get("laser_started", false))), "the restored 3D beam starts after its charge")
	check(is_equal_approx(float(g.player.hp), hp_before_beam), "moving away from the locked aim avoids the beam release")
	g.diorama._sync_split_choir_3d()
	check(not g.diorama.split_choir_laser.is_empty() and bool(g.diorama.split_choir_laser.beam_core.visible) and g.diorama.split_choir_laser.beam_core.mesh is CylinderMesh, "the tracking laser is a visible real 3D cylinder again")
	var beam_dir: Vector2 = Vector2.from_angle(float(g.boss_ultimate.data.laser_angle))
	g.player.pos = c3 + beam_dir * 170.0
	g.player.iframe = 0.0
	step(1)
	check(is_equal_approx(float(g.player.hp), hp_before_beam - 16.0), "the restored shared beam hits at most once for 16 damage")

	# --- Finishing keeps the split permanently; between phrases the ghosts keep hunting.
	boss = setup(2)
	g.boss_ultimate.elapsed = float(g.boss_ultimate.duration) - 1.0 / 120.0
	step(1)
	check(g.boss_ultimate.is_empty() and bool(g.enemies[0].get("hidden", false)) and int(g.enemies[0].get("choir_stage", 0)) == 2, "two-voice split is permanent after the opening phrase")
	check(not g.choir_persistent.is_empty() and g.choir_persistent.forms.size() == 2 and float(g.enemies[0].get("choir_attack_cd", 0.0)) > 0.0, "permanent voices stay on stage and schedule the next bullets")
	check(is_zero_approx(float(g.enemies[0].get("contact_dmg", 1.0))), "permanent split forms have no invisible parent contact damage")
	g.diorama._sync_split_choir_3d()
	check(g.diorama.split_choir_root.visible and g.diorama.split_choir_views.size() == 2, "permanent two-voice forms stay visible as real 3D actors between phrases")
	var before_positions: Array = []
	for form in g.choir_persistent.forms:
		before_positions.append(form.pos)
	g._update_persistent_choir(g.enemies[0], 0.25)
	var moved_count: int = 0
	for fi in range(g.choir_persistent.forms.size()):
		if (g.choir_persistent.forms[fi].pos as Vector2).distance_to(before_positions[fi]) > 8.0:
			moved_count += 1
	check(moved_count == 2, "both permanent ghosts keep actively moving between attack phrases")
	var persistent_form: Dictionary = g.choir_persistent.forms[1]
	check(g._persistent_choir_hit_pos(g.enemies[0], persistent_form.pos, 8.0) != null, "projectiles can hit any persistent split voice")

	print("CHOIR SPLIT DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
