extends SceneTree
## Entry, invincibility and red-curtain timing checks for the compact boss lab.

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
	g._go_title()
	g._on_click(g.ui.TITLE_BOSS_LAB.get_center())
	check(g.state == g.STATE_MENU and g.boss_lab_open, "title button opens the boss selector")

	g._start_boss_lab(0)
	check(g.boss_lab_active and g.state == g.STATE_PLAY, "starting a trial enters play immediately")
	check(int(g.player.char) == 0 and g.night_i == 0, "trials use Ati and the chosen boss night")
	check(not g.boss_ultimate.is_empty() and String(g.boss_ultimate.kind) == "red_curtain", "red curtain trial begins with its ultimate")

	g.player.hp = 50.0
	g.player.iframe = 0.0
	var hurt: bool = g._damage_player(13.0, g.player.pos + Vector2(40.0, 0.0), 10.0)
	check(hurt and is_equal_approx(float(g.player.hp), 50.0), "trial hits give feedback without losing health")
	check(is_equal_approx(float(g.player.iframe), 0.62), "invincible trial hits still use a short hit cooldown")
	g._apply_lava_burn_tick()
	check(is_equal_approx(float(g.player.hp), 50.0), "lab immunity also covers lava burn ticks")

	g._update_boss_ultimate(0.4, g.enemies[0])
	check(float(g.boss_ultimate.elapsed) > 0.39, "ultimate advances before replay")
	g._on_key(KEY_R)
	check(g.boss_lab_active and not g.boss_ultimate.is_empty() and float(g.boss_ultimate.elapsed) < 0.02, "R rebuilds the trial and restarts its ultimate")
	check(is_equal_approx(float(g.enemies[0].hp), float(g.enemies[0].max_hp) * 0.56), "replay resets the boss to its ultimate health")

	g._start_boss_lab(2)
	check(g.night_i == 2 and String(g.boss_ultimate.kind) == "zero_bell" and int(g.player.char) == 0, "any listed boss can be selected with the fixed actor")
	g._on_key(KEY_ESCAPE)
	check(g.state == g.STATE_MENU and g.boss_lab_open and not g.boss_lab_active, "Esc returns to the selector")

	# The rebuilt red curtain is now an all-or-nothing hook check: leaving the
	# four hooks intact closes the velvet on the player; breaking all four pins
	# it open before the deadline.
	g._start_boss_lab(0)
	g.boss_lab_active = false
	var boss: Dictionary = g.enemies[0]
	g.player.hp = 1000.0
	g.player.iframe = 0.0
	var dt: float = 1.0 / 60.0
	for _i in range(400):
		if g.boss_ultimate.is_empty() or bool(g.boss_ultimate.data.close_done):
			break
		g.player.iframe = maxf(0.0, float(g.player.iframe) - dt)
		g._update_boss_ultimate(dt, boss)
	check(bool(g.boss_ultimate.data.close_done) and is_equal_approx(float(g.player.hp), 987.0), "an untouched red curtain closes for 13 damage")

	g._start_boss_lab(0)
	g.boss_lab_active = false
	boss = g.enemies[0]
	g.player.hp = 1000.0
	g.player.iframe = 0.0
	check(g.boss_ultimate.data.nodes.size() == 4, "stage-two red curtain exposes two hooks on each side")
	for node in g.boss_ultimate.data.nodes:
		var shot: Dictionary = {"pos": node.pos, "radius": 5.0, "interact_ids": {}}
		g._try_boss_ultimate_interaction(shot)
	check(bool(g.boss_ultimate.data.secured) and int(g.boss_ultimate.data.interactions) == 4, "breaking all four hooks pins the curtain")
	for _i in range(400):
		if g.boss_ultimate.is_empty() or bool(g.boss_ultimate.data.close_done):
			break
		g.player.iframe = maxf(0.0, float(g.player.iframe) - dt)
		g._update_boss_ultimate(dt, boss)
	check(bool(g.boss_ultimate.data.close_done) and is_equal_approx(float(g.player.hp), 1000.0), "a pinned red curtain deals no closing damage")

	print("BOSS LAB DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
