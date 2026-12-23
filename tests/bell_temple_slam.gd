extends SceneTree
## Regression for the rebuilt Final Bell: temple slam, stun and persistent cracks.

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


func setup_bell(stage: int) -> Dictionary:
	g._clear_transients()
	g.night_i = 2
	g.room_i = 1
	g.room_active = true
	g.state = g.STATE_PLAY
	g.player.alive = true
	g.player.hp = 1000.0
	g.player.iframe = 0.0
	g.player.bell_stun_t = 0.0
	var c: Vector2 = g._room_center(g.room_i)
	g.player.pos = c + Vector2(0.0, 92.0)
	g._spawn_boss(false, c + Vector2(0.0, -130.0))
	var boss: Dictionary = g.enemies[0]
	boss.spawn_t = 0.0
	boss.bell_slam_stage = stage - 1
	boss.hp = float(boss.max_hp) * (0.52 if stage == 1 else 0.28)
	g._start_boss_ultimate(boss)
	return boss


func advance_ult(seconds: float) -> void:
	var boss: Dictionary = g.enemies[0]
	var frames: int = int(ceil(seconds * 60.0))
	for _i in range(frames):
		if g.boss_ultimate.is_empty():
			break
		g.player.iframe = maxf(0.0, float(g.player.iframe) - 1.0 / 60.0)
		g.player.bell_stun_t = maxf(0.0, float(g.player.get("bell_stun_t", 0.0)) - 1.0 / 60.0)
		g._update_boss_ultimate(1.0 / 60.0, boss)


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

	# --- Phase transition triggers: the final bell gets one temple slam in
	# phase two and a five-stroke peal in phase three, with no timer repeats.
	g._clear_transients()
	g.night_i = 2
	g.room_i = 1
	g.room_active = true
	g.state = g.STATE_PLAY
	g._spawn_boss(false, g._room_center(1) + Vector2(0.0, -130.0))
	var trig_boss: Dictionary = g.enemies[0]
	trig_boss.spawn_t = 0.0
	trig_boss.hp = float(trig_boss.max_hp) * 0.56
	g._update_enemies(1.0 / 60.0)
	check(not g.boss_ultimate.is_empty() and String(g.boss_ultimate.kind) == "zero_bell" and int(g.boss_ultimate.data.stage) == 1, "crossing into phase two automatically casts the single temple bell")
	var fb: Dictionary = setup_bell(1)
	check(not fb.get("ultimate_repeat", true) and int(fb.get("bell_slam_stage", 0)) == 1, "phase-two final bell removes its timer repeat and records stage one")
	check(int(g.boss_ultimate.data.stage) == 1 and g.boss_ultimate.data.bells.size() == 1 and is_equal_approx(float(g.boss_ultimate.duration), 3.35), "phase two summons one temple bell")
	check(String(g.boss_ultimate.name) == "古寺鸣钟" and not bool(fb.get("hidden", true)), "phase-two caster stays visible for the single bell")

	# Tracking is deliberately slower than Ati, then locks without following.
	var bt0: float = float(g.boss_ultimate.data.bells[0].pos.x)
	g.player.pos.x = bt0 + 150.0
	advance_ult(0.50)
	var moved: float = float(g.boss_ultimate.data.bells[0].pos.x) - bt0
	check(moved > 62.0 and moved < 86.0, "temple bell shadow tracks the player at about 150px per second")
	advance_ult(0.41)
	var locked_x: float = float(g.boss_ultimate.data.bells[0].pos.x)
	g.player.pos.x += 230.0
	advance_ult(0.15)
	check(is_equal_approx(float(g.boss_ultimate.data.bells[0].pos.x), locked_x), "the landing target stops following once locked")

	# Impact: 18 damage, real-hit stun, persistent floor cracks and stone chips.
	fb = setup_bell(1)
	g.player.pos = Vector2(g.boss_ultimate.data.bells[0].pos)
	g.boss_ultimate.elapsed = float(g.boss_ultimate.data.bells[0].impact_t) - 1.0 / 120.0
	g._update_boss_ultimate(1.0 / 60.0, fb)
	check(bool(g.boss_ultimate.data.bells[0].impacted) and int(g.boss_ultimate.data.impact_count) == 1, "the phase-two bell lands exactly once")
	check(is_equal_approx(float(g.player.hp), 982.0) and float(g.player.bell_stun_t) > 0.74, "a phase-two bell hit deals 18 damage and stuns for 0.75 seconds")
	check(g.ground_cracks.size() == 1 and g.ground_debris.size() >= 12, "landing creates a floor fracture and thrown stone debris")
	check(g.ground_cracks[0].lines.size() >= 9 and g.ground_cracks[0].pit.size() >= 10, "the fracture has radial cracks, branches and a central pit")

	fb = setup_bell(1)
	g.boss_ultimate.data.bells[0].pos = g._room_center(1)
	g.player.pos = g._room_center(1) + Vector2(180.0, 0.0)
	g.boss_ultimate.elapsed = float(g.boss_ultimate.data.bells[0].impact_t) - 1.0 / 120.0
	g._update_boss_ultimate(1.0 / 60.0, fb)
	check(is_equal_approx(float(g.player.hp), 1000.0) and is_zero_approx(float(g.player.bell_stun_t)), "outside the landing circle deals no damage and causes no stun")

	# Finish phase two, then drop HP into stage three: the boss vanishes and
	# immediately schedules the five-stroke peal.
	g.boss_ultimate.elapsed = float(g.boss_ultimate.duration) - 1.0 / 120.0
	advance_ult(1.0 / 60.0)
	check(g.boss_ultimate.is_empty() and float(fb.stun_t) > 1.3, "phase-two slam resolves into a break window")
	fb.stun_t = 0.0
	fb.hp = float(fb.max_hp) * 0.30
	g._update_enemies(1.0 / 60.0)
	check(not g.boss_ultimate.is_empty() and int(g.boss_ultimate.data.stage) == 2 and g.boss_ultimate.data.bells.size() == 5, "entering phase three starts the five-bell peal")
	check(bool(fb.get("hidden", false)) and is_zero_approx(g._damage_enemy(fb, 100.0, D.GOLD, false, false)), "the phase-three final bell vanishes and cannot be damaged")
	var expected_impacts: Array = [1.37, 2.19, 3.01, 3.83, 4.65]
	var impact_times_ok := true
	for i in range(5):
		if not is_equal_approx(float(g.boss_ultimate.data.bells[i].impact_t), float(expected_impacts[i])):
			impact_times_ok = false
	check(impact_times_ok, "five temple bells land at 0.82-second intervals with enough escape time")
	# Each bell is summoned onto the player's current position and tracks on its
	# own schedule, so moving between bells leaves distinct chase points.
	fb = setup_bell(2)
	g.player.pos = g._room_center(1)
	advance_ult(0.82)
	g.player.pos = g._room_center(1) + Vector2(190.0, 0.0)
	advance_ult(0.62)
	check(bool(g.boss_ultimate.data.bells[0].initialized) and bool(g.boss_ultimate.data.bells[1].initialized), "successive phase-three bells each start chasing the player on their own spawn beat")
	check((g.boss_ultimate.data.bells[0].pos as Vector2).distance_to(g.boss_ultimate.data.bells[1].pos) > 120.0, "five bells no longer stack onto one stale landing point")

	# Standing still lets each independently tracked bell land. Iframe gaps of
	# 0.82s between bells lets all five real hits resolve; cracks remain.
	fb = setup_bell(2)
	check(bool(fb.get("hidden", false)), "phase-three peal hides the caster from the opening")
	g.player.pos = g._room_center(1)
	# Keep the player fixed: every bell starts/tracks onto the same point.
	for i in range(5):
		g.boss_ultimate.data.bells[i].pos = g.player.pos
	advance_ult(4.70)
	check(int(g.boss_ultimate.data.impact_count) == 5, "all five temple bells land in one peal")
	check(is_equal_approx(float(g.player.hp), 925.0), "five phase-three bell hits deal five times 15 damage")
	check(g.ground_cracks.size() == 5 and g.ground_debris.size() >= 60, "each of the five impacts leaves its own fracture and debris burst")
	check(not g.boss_ultimate.is_empty() and bool(fb.get("hidden", false)), "the caster stays hidden through the final impact")
	advance_ult(1.00)
	check(g.boss_ultimate.is_empty() and not bool(fb.get("hidden", true)) and not bool(fb.get("dormant", true)), "after the peal the final bell reforms and enters its break")
	check(g.ground_cracks.size() == 5, "floor fractures persist after the boss returns")
	g._update_effects(3.3)
	check(g.ground_cracks.is_empty() and g.ground_debris.is_empty(), "fractures and stone chips fade out after their independent lifetime")

	# Stun cancels committed skills and blocks dash / active skill starts.
	g._clear_transients()
	g.state = g.STATE_PLAY
	g.player = g._make_player(0)
	g.player.charge_t = 0.4
	g.player.spark_t = 0.2
	g.player.fusillade_t = 0.3
	g.player.dash_t = 0.1
	g.player.dash_cd = 0.0
	g.player.skill_cd = 0.0
	g._apply_bell_stun(0.75)
	check(float(g.player.bell_stun_t) >= 0.75 and is_zero_approx(float(g.player.charge_t)) and is_zero_approx(float(g.player.spark_t)) and is_zero_approx(float(g.player.fusillade_t)) and is_zero_approx(float(g.player.dash_t)), "bell stun interrupts committed movement channels")
	g._try_dash()
	check(is_zero_approx(float(g.player.dash_t)), "bell stun blocks dashing")
	var used: bool = g._use_skill_impl()
	check(not used and is_zero_approx(float(g.player.skill_cd)), "bell stun blocks starting an active skill")
	g.player.bell_stun_t = 0.0

	# Presentation contract: the bells, sigils, shockwaves, stone chips and floor
	# fractures are real 3D meshes instead of the former Canvas drawing.
	setup_bell(2)
	await process_frame
	await process_frame
	check(g.diorama.temple_bell_views.size() >= 1, "Final Bell allocates real 3D bell views")
	var preview_bell: Dictionary = g.diorama.temple_bell_views[0]
	var bell_meshes: int = (preview_bell.body as Node3D).find_children("*", "MeshInstance3D", true, false).size()
	check(bell_meshes >= 80, "the bronze temple bell is built from layered 3D meshes and relief studs")
	check(preview_bell.target is MeshInstance3D and preview_bell.lock is MeshInstance3D and preview_bell.tongue is Node3D, "the target sigils, shrinking lock ring and tongue are live 3D objects")
	g.player.pos = g._room_center(1)
	g.boss_ultimate.data.bells[0].pos = g.player.pos
	g.boss_ultimate.elapsed = float(g.boss_ultimate.data.bells[0].impact_t) - 1.0 / 120.0
	g._update_boss_ultimate(1.0 / 60.0, g.enemies[0])
	await process_frame
	await process_frame
	check(g.diorama.temple_crack_views.size() >= 1, "floor fractures are spawned as real 3D crack meshes")
	check(g.diorama.temple_debris.size() >= 12 and g.diorama.temple_dust.size() >= 8, "impacts throw 3D stone chips and sphere-mesh dust")

	print("BELL TEMPLE SLAM DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
