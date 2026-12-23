extends SceneTree
## Paper Moon Queen: layered damage cocoon and phase-three blink-spin.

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


func setup(stage: int) -> Dictionary:
	g._clear_transients()
	g.night_i = 5
	g.room_i = 1
	g.room_active = true
	g.state = g.STATE_PLAY
	g.player.alive = true
	g.player.hp = 2000.0
	g.player.iframe = 0.0
	var c: Vector2 = g._room_center(g.room_i)
	g.player.pos = c + Vector2(0.0, 220.0)
	g._spawn_boss(false, c + Vector2(0.0, -80.0))
	var boss: Dictionary = g.enemies[0]
	boss.spawn_t = 0.0
	boss.hp = float(boss.max_hp) * (0.56 if stage == 2 else 0.30)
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

	# --- Phase two: cumulative damage wraps the queen layer by layer.
	var boss: Dictionary = setup(2)
	var threshold: float = maxf(140.0, float(boss.max_hp) * 0.10)
	var accumulated: float = 0.0
	var hits := 0
	while accumulated < threshold and hits < 20:
		var before_hp: float = float(boss.hp)
		g._damage_enemy(boss, 16.0, D.CREAM, false, false)
		accumulated += maxf(0.0, before_hp - float(boss.hp))
		hits += 1
	check(bool(boss.paper_cocoon_active) and int(boss.paper_cocoon_count) == 1, "cumulative phase-two damage triggers the paper cocoon")
	check(is_equal_approx(float(boss.paper_cocoon_damage), 0.0), "triggering the cocoon resets its damage accumulator")
	var hp_before: float = float(boss.hp)
	g._damage_enemy(boss, 100.0, D.CREAM, false, false)
	check(is_equal_approx(hp_before - float(boss.hp), 20.0), "paper cocoon reduces incoming damage by exactly 80 percent")
	check(int(boss.paper_cocoon_count) == 1, "damage absorbed inside the cocoon cannot recursively retrigger it")

	g.diorama._sync_moon_paper_3d()
	check(g.diorama.moon_cocoon_views.size() == 6, "paper cocoon owns six real nested 3D wrapper layers")
	var first_layer: Dictionary = g.diorama.moon_cocoon_views[0]
	check(first_layer.node is Node3D and first_layer.strips.size() == 10 and first_layer.strips[0] is MeshInstance3D and first_layer.band is MeshInstance3D, "each cocoon layer is built from solid paper-slip meshes and a wrapping band")
	check(g.diorama.moon_cocoon_views[0].node.visible and not g.diorama.moon_cocoon_views[5].node.visible, "the cocoon appears as an outer layer first")
	boss.paper_cocoon_t = 1.15
	g.diorama._sync_moon_paper_3d()
	var visible_layers := 0
	for view in g.diorama.moon_cocoon_views:
		if view.node.visible:
			visible_layers += 1
	check(visible_layers >= 4 and visible_layers < 6, "additional paper layers wrap inward as time passes")
	boss.paper_cocoon_t = 0.18
	g.diorama._sync_moon_paper_3d()
	visible_layers = 0
	for view in g.diorama.moon_cocoon_views:
		if view.node.visible:
			visible_layers += 1
	check(visible_layers == 6, "all six nested layers remain visible before the cocoon breaks")

	# It ends on its own and the next damage threshold can trigger it again.
	g._update_paper_moon_encounter(boss, 0.30, float(boss.speed), 1)
	check(not bool(boss.paper_cocoon_active) and is_equal_approx(float(boss.contact_dmg), float(boss.paper_base_contact)), "cocoon expires naturally and restores contact damage")
	boss.hp = float(boss.max_hp) * 0.56
	accumulated = 0.0
	hits = 0
	while not bool(boss.paper_cocoon_active) and hits < 20:
		var before_hp2: float = float(boss.hp)
		g._damage_enemy(boss, 16.0, D.CREAM, false, false)
		accumulated += maxf(0.0, before_hp2 - float(boss.hp))
		hits += 1
	check(bool(boss.paper_cocoon_active) and int(boss.paper_cocoon_count) == 2, "the cocoon can trigger repeatedly on later damage thresholds")

	# --- Phase three: warned teleport beside the player, then Katarina-like spin.
	boss = setup(3)
	var center: Vector2 = g._room_center(1)
	g.player.pos = center + Vector2(310.0, 0.0)
	boss.pos = center + Vector2(-310.0, 0.0)
	boss.paper_blink_cd = 0.05
	var old_pos: Vector2 = boss.pos
	g._update_paper_moon_encounter(boss, 0.10, float(boss.speed), 2)
	check(float(boss.paper_blink_warn_t) > 0.30 and boss.pos.is_equal_approx(old_pos), "phase-three blink telegraphs at the destination instead of moving immediately")
	var target_pos: Vector2 = boss.paper_blink_target
	check(target_pos.distance_to(g.player.pos) > 110.0 and target_pos.distance_to(g.player.pos) < 155.0, "blink destination is beside the player at a readable distance")
	g.diorama._sync_moon_paper_3d()
	check(g.diorama.moon_blink_views[0].group.visible and g.diorama.moon_blink_views[0].nodes.size() >= 10, "blink warning is a real 3D paper sigil at the landing location")
	g._update_paper_moon_encounter(boss, 0.50, float(boss.speed), 2)
	check(boss.pos.is_equal_approx(g._arena_clamp(target_pos, float(boss.radius) + 4.0)) and bool(boss.paper_spinning), "queen teleports to the marked point and starts spinning")
	g.diorama._sync_moon_paper_3d()
	check(g.diorama.moon_spin_views[0].group.visible and g.diorama.moon_spin_views[0].rings.size() == 3, "spinning attack surrounds the boss with three real 3D paper-slip orbits")
	var total_slips := 0
	for ring in g.diorama.moon_spin_views[0].rings:
		total_slips += ring.slips.size()
	check(total_slips >= 36, "spin orbits contain a dense readable ring of three-dimensional paper blades")
	g.e_bullets.clear()
	for _i in range(4):
		g._update_paper_moon_encounter(boss, 0.16, float(boss.speed), 2)
	check(g.e_bullets.size() >= 12, "the spin periodically launches radial waves of paper slips")
	var unique_dirs: Dictionary = {}
	var low_damage := true
	for shot in g.e_bullets:
		unique_dirs[int(round((shot.vel as Vector2).angle() * 4.0))] = true
		if float(shot.damage) > float(boss.bullet_dmg) * 0.56:
			low_damage = false
	check(unique_dirs.size() >= 8, "successive spin bursts rotate around the whole circle")
	check(low_damage, "spun paper-slip bullets use reduced per-hit damage")
	g._update_paper_moon_encounter(boss, 3.0, float(boss.speed), 2)
	check(not bool(boss.paper_spinning) and float(boss.paper_spin_cd) > 2.0 and float(boss.paper_blink_cd) > 0.0, "spin ends into cooldowns instead of firing forever")

	print("MOON COCOON DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
