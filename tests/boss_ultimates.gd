extends SceneTree
## Regression for the seven big-boss signature ultimates.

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
	g.player.max_hp = 99999.0
	var expected: Array = g.BOSS_ULTIMATES
	for ni in range(7):
		g._clear_transients()
		g.night_i = ni
		g.room_i = 1
		g.room_active = true
		g.state = g.STATE_PLAY
		g.player.alive = true
		g.player.hp = 99999.0
		g.player.iframe = 0.0
		g.player.lava_burn_t = 0.0
		g.player.lava_burn_tick = 0.0
		var c: Vector2 = g._room_center(g.room_i)
		g.player.pos = c + Vector2(0.0, 118.0)
		g._spawn_boss(false, c + Vector2(0.0, -130.0))
		var boss: Dictionary = g.enemies[0]
		boss.spawn_t = 0.0
		boss.hp = float(boss.max_hp) * 0.56
		boss.attack_t = 0.0
		g._update_enemies(1.0 / 60.0)
		check(not g.boss_ultimate.is_empty() and String(g.boss_ultimate.get("kind", "")) == String(expected[ni]), "night %d starts its unique ultimate" % (ni + 1))
		check(g.boss_ultimate.get("name", "") == g.BOSS_ULTIMATE_NAMES[ni], "night %d ultimate name matches HUD contract" % (ni + 1))
		var lava_checked := false
		var frames := 0
		while not g.boss_ultimate.is_empty() and frames < 520:
			g.player.iframe = maxf(0.0, float(g.player.iframe) - 1.0 / 60.0)
			g.player.hp = 99999.0
			if String(g.boss_ultimate.get("kind", "")) == "four_masks" and not bool(g.boss_ultimate.data.found) and frames == 40:
				var true_pos: Vector2 = g.boss_ultimate.data.positions[int(g.boss_ultimate.data.true_i)]
				g.player.pos = true_pos + Vector2(0.0, 18.0)
				g.player.facing = Vector2.UP
				g.player.attack_seq += 1
			g._update_boss_ultimate(1.0 / 60.0, boss)
			if String(expected[ni]) == "molten_pour" and not g.boss_ultimate.is_empty():
				var tiles: Array = g.boss_ultimate.data.lava_tiles
				if not tiles.is_empty() and not lava_checked:
					lava_checked = true
					check(tiles.size() <= 16, "molten pour never exceeds its 16-tile safety budget")
					var lanes_clear := true
					for rec in tiles:
						var tile: Rect2 = rec.tile
						var col: int = int(floor((tile.get_center().x - c.x + 606.0) / (1212.0 / 7.0)))
						var row: int = int(floor((tile.get_center().y - c.y + 606.0) / (1212.0 / 7.0)))
						if col == 3 or row == 3:
							lanes_clear = false
					check(lanes_clear, "molten pour leaves the centre safe belt open")
					g.player.pos = tiles[0].tile.get_center()
					g.player.lava_burn_t = 0.0
					for k in range(6):
						g._update_lava_burn(1.0 / 60.0)
					check(float(g.player.lava_burn_t) > 0.0, "temporary poured tiles use the normal lava burn")
			frames += 1
		check(g.boss_ultimate.is_empty() and bool(boss.get("ultimate_used", false)), "night %d ultimate ends and marks itself used" % (ni + 1))
		check(not bool(boss.dormant) and float(boss.air_h) >= -0.01, "night %d boss returns to a punishable grounded state" % (ni + 1))
		g.boss_ultimate.clear()
		boss.hp = float(boss.max_hp) * 0.40
		boss.spawn_t = 0.0
		boss.stun_t = 0.0
		g._update_enemies(1.0 / 60.0)
		check(not String(g.boss_ultimate.get("kind", "")) == String(expected[ni]), "night %d ultimate cannot retrigger" % (ni + 1))
		if ni == 1:
			boss.ultimate_cd = 0.0
			boss.stun_t = 0.0
			boss.hp = float(boss.max_hp) * 0.40
			g._update_enemies(0.1)
			check(not g.boss_ultimate.is_empty() and String(g.boss_ultimate.get("kind", "")) == String(expected[ni]), "reworked headliner %d repeats its signature after cooldown" % (ni + 1))
	g._clear_transients()
	g.night_i = 0
	g.room_i = 1
	g.player.pos = g._room_center(g.room_i) + Vector2(0.0, 100.0)
	g._spawn_boss(false, g._room_center(g.room_i) + Vector2(0.0, -120.0))
	var stun_boss: Dictionary = g.enemies[0]
	stun_boss.spawn_t = 0.0
	g._start_boss_ultimate(stun_boss)
	stun_boss.stun_t = 1.2
	g._update_enemies(1.0 / 30.0)
	check(not g.boss_ultimate.is_empty() and float(g.boss_ultimate.elapsed) > 0.02, "stun cannot freeze a boss ultimate timeline")
	# Ignoring the redesigned rules must have a visible consequence.
	g._clear_transients(); g.night_i = 0; g.room_i = 1; g.state = g.STATE_PLAY
	g.player.pos = g._room_center(g.room_i); g.player.hp = 99999.0; g.player.iframe = 0.0
	g._spawn_boss(false, g.player.pos + Vector2(0.0, -140.0)); var rb: Dictionary = g.enemies[0]; rb.spawn_t = 0.0
	g._start_boss_ultimate(rb)
	for i in range(390):
		g._update_boss_ultimate(1.0 / 60.0, rb)
		if bool(g.boss_ultimate.get("data", {}).get("close_done", false)):
			break
	check(float(g.player.hp) < 99999.0, "ignoring red curtain closing beats is punished")
	g._clear_transients(); g.night_i = 3
	g.player.pos = g._room_center(g.room_i) + Vector2(300.0, 0.0); g.player.hp = 99999.0; g.player.iframe = 0.0
	g._spawn_boss(false, g.player.pos + Vector2(0.0, -180.0)); var db: Dictionary = g.enemies[0]; db.spawn_t = 0.0
	db.drowned_next_mode = "vortex"; db.drowned_vortex_done = true
	g._start_boss_ultimate(db)
	for i in range(75): g._update_boss_ultimate(1.0 / 60.0, db)
	check(g.player.pos.distance_to(g._room_center(g.room_i)) < 270.0, "standing in the open coral vortex drags the player toward the core")
	g._clear_transients(); g.night_i = 4
	g.player.pos = g._room_center(g.room_i) + Vector2(0.0, 360.0); g.player.iframe = 999.0
	g._spawn_boss(false, g._room_center(g.room_i)); var mb: Dictionary = g.enemies[0]; mb.spawn_t = 0.0
	g._start_boss_ultimate(mb)
	for i in range(170): g._update_boss_ultimate(1.0 / 60.0, mb)
	check(int(g.boss_ultimate.get("data", {}).get("fired", {}).size()) == 4, "ignoring four masks releases all four six-bullet rings")
	g._clear_transients(); g.night_i = 5
	g.player.pos = g._room_center(g.room_i); g.player.hp = 99999.0; g.player.iframe = 0.0
	g._spawn_boss(false, g._room_center(g.room_i) + Vector2(0.0, -120.0)); var pb: Dictionary = g.enemies[0]; pb.spawn_t = 0.0
	g._start_boss_ultimate(pb)
	for i in range(246):
		g._update_boss_ultimate(1.0 / 60.0, pb)
		g.player.iframe = maxf(0.0, float(g.player.iframe) - 1.0 / 60.0)
	check(float(g.player.hp) < 99999.0, "standing off the moon-white final petal is blasted")
	print("BOSS ULTIMATES DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
