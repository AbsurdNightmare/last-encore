extends SceneTree
## Regression for the drowned diva's phase-two triple wave and phase-three
## spiral / coral-anchor encounter, including actual 3D diorama nodes.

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


func advance_frames(count: int) -> void:
	for _i in range(count):
		if g.boss_ultimate.is_empty():
			return
		g.player.iframe = maxf(0.0, float(g.player.iframe) - 1.0 / 60.0)
		g._update_boss_ultimate(1.0 / 60.0, g.enemies[0])


func setup(mode: String) -> Dictionary:
	g._clear_transients()
	g.night_i = 3
	g.room_i = 1
	g.room_active = true
	g.state = g.STATE_PLAY
	g.player.alive = true
	g.player.hp = 1000.0
	g.player.iframe = 0.0
	var c: Vector2 = g._room_center(g.room_i)
	g.player.pos = c
	g._spawn_boss(false, c + Vector2(0.0, -130.0))
	var boss: Dictionary = g.enemies[0]
	boss.spawn_t = 0.0
	boss.drowned_next_mode = mode
	if mode == "vortex":
		boss.drowned_vortex_done = true
	g._start_boss_ultimate(boss)
	return boss


func break_node(index: int) -> void:
	var node: Dictionary = g.boss_ultimate.data.nodes[index]
	var shot: Dictionary = {"pos": node.pos, "radius": 6.0, "interact_ids": {}}
	check(g._try_boss_ultimate_interaction(shot), "projectile can break coral anchor %d" % index)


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

	# --- Phase two: three warned, direction-locking fan waves.
	var wb: Dictionary = setup("waves")
	var wd: Dictionary = g.boss_ultimate.data
	check(String(wd.mode) == "waves" and wd.waves.size() == 3, "phase-two diva prepares exactly three current waves")
	var origin: Vector2 = wd.waves[0].origin
	var initial_dir: Vector2 = Vector2.from_angle(float(wd.waves[0].angle))
	g.player.pos = origin + initial_dir * 300.0
	wd.waves[1].spawn_t = 99.0
	wd.waves[2].spawn_t = 99.0
	g.diorama._sync_diva_current_3d()
	check(is_instance_valid(g.diorama.diva_ultimate_root) and g.diorama.diva_ultimate_root.visible and g.diorama.diva_wave_views.size() == 3, "three real 3D wave formations are instantiated")
	var wave_seg = g.diorama.diva_wave_views[0].segments[0]
	check(wave_seg is Node3D and wave_seg.get_child(0) is MeshInstance3D and wave_seg.get_child(1) is MeshInstance3D, "each wave is built from 3D water and foam meshes")
	advance_frames(50)
	check(is_equal_approx(float(g.player.hp), 1000.0), "tracking warning ripple is harmless before launch")
	advance_frames(32)
	check(is_equal_approx(float(g.player.hp), 988.0), "the expanding wave band deals 12 once")
	advance_frames(24)
	check(is_equal_approx(float(g.player.hp), 988.0), "one wave cannot hit the same player twice")

	wb = setup("waves")
	wd = g.boss_ultimate.data
	origin = wd.waves[0].origin
	initial_dir = Vector2.from_angle(float(wd.waves[0].angle))
	g.player.pos = origin + initial_dir * 300.0
	wd.waves[1].spawn_t = 99.0
	wd.waves[2].spawn_t = 99.0
	advance_frames(49)
	g.player.pos = origin + Vector2(300.0, 0.0)
	advance_frames(70)
	check(is_equal_approx(float(g.player.hp), 1000.0), "moving sideways after the fan locks avoids the launched wave")
	g.boss_ultimate.elapsed = float(g.boss_ultimate.duration) - 1.0 / 120.0
	advance_frames(1)
	check(g.boss_ultimate.is_empty() and is_equal_approx(float(wb.get("drowned_wave_cd", 0.0)), 8.0), "wave phrase returns on its phase-two cooldown")

	# --- Phase three: real depth spiral, scaling pull and 3D coral anchors.
	var vb: Dictionary = setup("vortex")
	var vd: Dictionary = g.boss_ultimate.data
	var center: Vector2 = vd.center
	check(String(vd.mode) == "vortex" and vb.pos.is_equal_approx(center), "phase-three diva stands at arena centre")
	check(vd.nodes.size() == 3, "three coral anchor hit targets surround the vortex")
	g.diorama._sync_diva_current_3d()
	var vv: Dictionary = g.diorama.diva_vortex_view
	check(not vv.is_empty() and vv.rings.size() == 5 and vv.arms.size() == 6 and vv.anchors.size() == 3, "3D vortex constructs stacked rings, six spiral arms and three anchors")
	var arm_orb = vv.arms[0].nodes[0]
	var anchor_branch = vv.anchors[0].branches[0].node
	check(arm_orb is MeshInstance3D and anchor_branch is MeshInstance3D and vv.core is MeshInstance3D, "spiral water, coral branches and glowing core are real 3D meshes")
	g.player.iframe = 0.0
	g.player.pos = center + Vector2(400.0, 0.0)
	g.boss_ultimate.elapsed = 0.65 - 1.0 / 120.0
	var before_full: Vector2 = g.player.pos
	advance_frames(1)
	var full_step: float = before_full.distance_to(g.player.pos)
	check(full_step > 0.9 and full_step < 1.35, "intact vortex applies the base inward pull without taking control away")
	break_node(0)
	break_node(1)
	var before_partial: Vector2 = g.player.pos
	advance_frames(1)
	var partial_step: float = before_partial.distance_to(g.player.pos)
	check(float(vd.pull_factor) > 0.32 and float(vd.pull_factor) < 0.35 and partial_step < full_step * 0.50, "each broken coral proportionally weakens the pull")
	break_node(2)
	advance_frames(1)
	check(bool(vd.anchors_cleared) and g._boss_ultimate_grade(g.boss_ultimate) == 2, "breaking all three coral anchors grants the top safe grade")
	advance_frames(28)
	check(bool(vd.final_done) and is_equal_approx(float(g.player.hp), 1000.0), "the calmed vortex does no final explosion damage")

	# Missing anchors: staying in the core takes the final burst and knockback.
	var ub: Dictionary = setup("vortex")
	var ud: Dictionary = g.boss_ultimate.data
	g.player.pos = ub.pos
	g.player.iframe = 0.0
	advance_frames(300)
	check(bool(ud.final_done) and is_equal_approx(float(g.player.hp), 978.0), "an uncleared vortex blasts a player still in the 150px core for 22")
	g.diorama._sync_diva_current_3d()
	check(g.diorama.diva_vortex_view.burst_rings[0].node.visible, "the failed core check launches visible 3D shock rings")

	# Trial shortcuts let the tester inspect both phrases directly.
	g._start_boss_lab(3)
	check(String(g.boss_ultimate.data.mode) == "waves", "diva trial opens on the three-wave phrase")
	g._on_key(KEY_T)
	check(String(g.boss_ultimate.data.mode) == "vortex" and is_equal_approx(float(g.enemies[0].hp), float(g.enemies[0].max_hp) * 0.30), "T switches the diva trial to the phase-three vortex")
	advance_frames(12)
	g._on_key(KEY_R)
	check(not g.boss_ultimate.is_empty() and float(g.boss_ultimate.elapsed) < 0.02, "R replays the selected diva trial mode")

	print("DIVA CURRENT DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
