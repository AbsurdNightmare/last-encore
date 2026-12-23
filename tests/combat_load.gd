extends SceneTree
## Regression for dense-combat visual budgets and the redesigned attack FX.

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
	g.state = g.STATE_PLAY
	g.room_i = 0
	g.room_pillars.clear()
	g.room_spikes.clear()
	g.room_lava.clear()
	g.room_loot.clear()
	var c: Vector2 = g._room_center(0)

	# Cone sweep: charge corridor, hot active crescent and afterimage all exist
	# as separate moving/opacity layers.
	g.enemy_fx.clear()
	g.enemy_fx_seq = 1
	var sweep: Dictionary = g._enemy_fx_add("sector", c, 0.60, 0.30, 0.20, 10.0, Color("#ff9c55"),
		{"ang": 0.0, "half": 0.50, "r0": 30.0, "r1": 240.0, "sweep": 1.15, "look": "sweep_test"})
	g.diorama._sync_enemy_fx()
	var sv: Node3D = g.diorama.enemy_fx_views.get(int(sweep.id))
	check(sv != null and sv.has_node("SectorFill") and sv.has_node("SectorBlade") and sv.has_node("SectorTrail") and sv.has_node("SectorScanArc") and not sv.has_node("FocusTick0") and sv.get_child_count() == 4, "sweep is one clean fan with a lead crescent and afterimage only")
	sweep.age = 0.30
	g.diorama._sync_enemy_fx()
	var wind_blade: StandardMaterial3D = sv.get_meta("fx_sec_blade")
	check((sv.get_node("SectorScanArc") as Node3D).visible and not (sv.get_node("SectorFill") as Node3D).visible and wind_blade.albedo_color.a < 0.01, "sweep wind-up shows one continuous corridor while strike layers stay hidden")
	sweep.age = 0.68
	g.diorama._sync_enemy_fx()
	check((sv.get_node("SectorBlade") as Node3D).visible and (sv.get_node("SectorFill") as Node3D).visible and wind_blade.albedo_color.a > 0.55 and not (sv.get_node("SectorScanArc") as Node3D).visible, "sweep active frame is a smooth fill plus one bright crescent")
	var trail_node: Node3D = sv.get_node("SectorTrail")
	check(absf(trail_node.rotation.y) > 0.1 and absf(trail_node.rotation.y) < 0.5, "sweep afterimage lags behind motion direction")

	# Pool reuse: an expired view returns to its geometry bucket and the next
	# identical attack reuses the same nodes rather than allocating/freeing meshes.
	var old_key := String(sv.get_meta("fx_pool_key", ""))
	g.enemy_fx.clear()
	g.diorama._sync_enemy_fx()
	var bucket: Array = g.diorama.enemy_fx_pool.get(old_key, [])
	check(bucket.size() == 1 and not sv.visible, "expired sweep is returned to the FX pool")
	var sweep2: Dictionary = g._enemy_fx_add("sector", c + Vector2(40.0, 0.0), 0.60, 0.30, 0.20, 10.0, Color("#ff9c55"),
		{"ang": 0.0, "half": 0.50, "r0": 30.0, "r1": 240.0, "sweep": 1.15, "look": "sweep_test"})
	g.diorama._sync_enemy_fx()
	var reused: Node3D = g.diorama.enemy_fx_views.get(int(sweep2.id))
	check(is_same(reused, sv) and (g.diorama.enemy_fx_pool.get(old_key, []) as Array).is_empty(), "identical follow-up sweep reuses pooled nodes")

	# Cross/line: pointed arms, chevrons, moving pulses and a real hub.
	g.enemy_fx.clear()
	g._enemy_fx_add("cross", c, 0.72, 0.24, 0.20, 10.0, Color("#ffd37a"),
		{"ang": 0.2, "arms": 4, "length": 240.0, "halfwidth": 22.0, "look": "cross_test"})
	g.diorama._sync_enemy_fx()
	var cv: Node3D = g.diorama.enemy_fx_views.values()[0]
	var arms: Array = cv.get_meta("fx_lance_arms", [])
	var arm_ok: bool = arms.size() == 4
	for rec in arms:
		arm_ok = arm_ok and (rec.reveal as Node3D).get_child_count() == 1 and (rec.pulses as Array).size() == 1
	check(arm_ok and cv.get_child_count() == 5, "four-arm cross bakes each ornate arm into one draw call plus a travelling pulse")
	var core: StandardMaterial3D = cv.get_meta("fx_lance_core")
	core.albedo_color.a = 0.0
	g.enemy_fx[0].age = 0.80
	g.diorama._sync_enemy_fx()
	check(core.albedo_color.a > 0.55 and (arms[0].reveal as Node3D).scale.x > 0.95, "cross active frame locks to full length and hot core")

	# Attached melee threats travel with the caster after knockback and are
	# cancelled if the caster is interrupted or removed.
	g.enemy_fx.clear()
	g.enemies.clear()
	g.player.pos = c + Vector2(0.0, 420.0)
	var caster: Dictionary = g._spawn_enemy("rivet_sentry", c + Vector2(-180.0, -120.0))
	g.enemies = [caster]
	var attached: Dictionary = g._enemy_fx_add("sector", caster.pos, 0.6, 0.2, 0.1, 0.0, Color("#ffb34e"),
		{"ang": 0.0, "half": 0.5, "r0": 20.0, "r1": 180.0, "follow_uid": int(caster.uid)})
	var pushed_pos: Vector2 = caster.pos + Vector2(74.0, -31.0)
	caster.pos = pushed_pos
	g._update_enemy_fx(0.01)
	check((attached.pos as Vector2).distance_to(pushed_pos) < 0.01, "knockback carries an attached melee fan with its caster")
	caster.stun_t = 0.2
	g._update_enemy_fx(0.01)
	check(g.enemy_fx.is_empty(), "stun or removal cancels an attached melee fan instead of leaving a ghost")
	g.enemies.clear()

	# Visual budgets are hard ceilings under adversarial spam.
	g.enemy_fx.clear()
	g.particles.clear()
	g.rings.clear()
	g.slashes.clear()
	g.floaters.clear()
	g.flairs.clear()
	for i in range(180):
		g._burst(c, Color("#ffb34e"), 28, 200.0, 0.4, 2.2)
		g._add_ring(c, 4.0, 60.0, Color("#ffb34e"))
		g._add_slash(c, 0.0, 80.0, 1.2, Color("#ffb34e"))
		g._add_float(c, "压测", Color.WHITE)
		g._flair("drum", c, 0.0, Color.WHITE)
		g._enemy_fx_add("sector", c, 0.4, 0.2, 0.1, 0.0, Color.WHITE, {"half": 0.4, "r0": 20.0, "r1": 120.0})
	check(g.particles.size() <= g.MAX_PARTICLES and g.rings.size() <= g.MAX_RINGS and g.slashes.size() <= g.MAX_SLASHES and g.floaters.size() <= g.MAX_FLOATERS and g.flairs.size() <= g.MAX_FLAIRS and g.enemy_fx.size() <= g.MAX_ENEMY_FX, "adversarial FX spam stays inside all visual ceilings")

	# Dense combat: real enemy brains, basic attacks, class skills, bullets,
	# zones and the 3D sync path all run together for ten simulated seconds.
	g.enemy_fx.clear()
	g._clear_transients()
	g._begin_run(0)
	g.run_nights = [0, 1, 2]
	g._enter_floor(0)
	g.state = g.STATE_PLAY
	g.room_i = 1
	g.room_active = true
	g.room_pillars.clear()
	g.room_spikes.clear()
	g.room_lava.clear()
	g.player.pos = g._room_center(g.room_i) + Vector2(0.0, 120.0)
	g.player.facing = Vector2.UP
	g.player.hp = 999999.0
	g.player.max_hp = 999999.0
	g.player.iframe = 999.0
	var roster: Array = D.FLOOR_ENEMY_ROSTER[0]
	for i in range(42):
		var ring: float = 130.0 + 27.0 * float(i / 14)
		var a: float = TAU * float(i % 14) / 14.0 + float(i / 14) * 0.3
		var pos: Vector2 = g._enemy_clamp(g.player.pos + Vector2(cos(a), sin(a)) * ring, 20.0)
		var e: Dictionary = g._spawn_enemy(String(roster[i % roster.size()]), pos)
		e.hp = 999999.0
		e.max_hp = 999999.0
		e.spawn_t = 0.0
		e.attack_t = 0.05 + float(i % 9) * 0.08
	# Warm one frame so model construction is outside the steady-state timer.
	g.diorama._sync_enemies()
	g.diorama._sync_bullets()
	g.diorama._sync_enemy_fx()
	g.diorama._sync_zones()
	var started: int = Time.get_ticks_usec()
	for frame in range(600):
		g.player.iframe = 999.0
		if frame % 10 == 0:
			g.player.attack_cd = 0.0
			g._do_attack()
		if frame % 125 == 0:
			g.player.skill_cd = 0.0
			g._use_skill()
		g._update_play(1.0 / 60.0)
		g.diorama._sync_enemies()
		g.diorama._sync_bullets()
		g.diorama._sync_enemy_fx()
		g.diorama._sync_zones()
	var elapsed_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	print("PERF dense_combat_600f_ms=", "%.1f" % elapsed_ms, " enemies=", g.enemies.size(), " particles=", g.particles.size(), " threat_fx=", g.enemy_fx.size())
	check(elapsed_ms < 5000.0, "dense ten-second combat loop stays under 5 seconds of headless CPU work (%.1f ms)" % elapsed_ms)
	check(g.particles.size() <= g.MAX_PARTICLES and g.enemy_fx.size() <= g.MAX_ENEMY_FX and g.e_bullets.size() <= 520 and g.p_bullets.size() <= 520, "dense combat retains bounded transient counts")
	# Shadow shedding is one-way during a swarm: it must not flip its pipeline
	# back on during every brief combo lull and create a second kind of hitch.
	g.enemies.resize(42)
	g.render_shadow_heavy = false
	g.diorama.key_light.shadow_enabled = true
	g._sync_render_budget()
	check(g.render_shadow_heavy and not g.diorama.key_light.shadow_enabled, "dense swarm sheds the key-light shadow pass once")
	g.enemy_fx.clear()
	g.e_bullets.clear()
	g.p_bullets.clear()
	g.particles.clear()
	g.enemies.resize(10)
	g._sync_render_budget()
	check(g.render_shadow_heavy and not g.diorama.key_light.shadow_enabled, "shadow pass stays off while the heavy enemy group remains")
	g.enemies.resize(1)
	g._sync_render_budget()
	check(not g.render_shadow_heavy and g.diorama.key_light.shadow_enabled, "shadow pass restores only after the room is genuinely calm")
	print("COMBAT LOAD DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
