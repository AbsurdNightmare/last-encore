extends SceneTree
## Focused timing/readability checks for the rebuilt opening trio of ultimates.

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


func advance_frames(count: int) -> void:
	var boss: Dictionary = g.enemies[0]
	for _i in range(count):
		g.player.iframe = maxf(0.0, float(g.player.iframe) - 1.0 / 60.0)
		g._update_boss_ultimate(1.0 / 60.0, boss)


func setup(night_index: int) -> Dictionary:
	g._clear_transients()
	g.night_i = night_index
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
	g._start_boss_ultimate(boss)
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

	# --- Red curtain: the boss leaves the stage while the fixed velvet closes
	# from both sides around an all-or-nothing four-hook counter.
	var rb: Dictionary = setup(0)
	check(int(g.boss_ultimate.data.stage) == 1 and is_equal_approx(float(g.boss_ultimate.data.close_time), 5.0), "stage-two red curtain begins its normal closing phrase")
	var red_sides: Array = []
	for node in g.boss_ultimate.data.nodes:
		red_sides.append(String(node.side))
	check(g.boss_ultimate.data.nodes.size() == 4 and red_sides.count("left") == 2 and red_sides.count("right") == 2, "red curtain places exactly two hooks on each side")
	check(bool(rb.get("hidden", false)) and bool(rb.get("dormant", false)) and is_zero_approx(g._damage_enemy(rb, 100.0, D.GOLD, false, false)), "the vanished red-curtain boss cannot be damaged while away")

	# --- Active counters: one aimed hit breaks each stage mechanism, changes
	# the actual hit test, and earns a stronger break window.
	rb = setup(0)
	var rnode: Dictionary = g.boss_ultimate.data.nodes[0]
	var shot: Dictionary = {"pos": rnode.pos, "radius": 4.0, "interact_ids": {}}
	check(g._try_boss_ultimate_interaction(shot) and int(g.boss_ultimate.data.interactions) == 1 and not bool(g.boss_ultimate.data.secured), "breaking one red-curtain hook counts progress without stopping the curtain")
	g.boss_ultimate.elapsed = float(g.boss_ultimate.duration) - 1.0 / 120.0
	advance_frames(1)
	check(is_equal_approx(float(g.player.hp), 987.0) and g.boss_ultimate.is_empty() and float(rb.get("break_vuln", 1.0)) > 1.24 and float(rb.get("stun_t", 0.0)) > 1.9, "partial hook progress still closes on the player but upgrades the break window")
	rb.stun_t = 0.0
	rb.hp = float(rb.max_hp) * 0.30
	g._update_enemies(1.0 / 60.0)
	check(not g.boss_ultimate.is_empty() and String(g.boss_ultimate.kind) == "red_curtain" and int(g.boss_ultimate.data.stage) == 2, "entering the third phase replays red curtain exactly once")
	check(is_equal_approx(float(g.boss_ultimate.data.close_time), 3.6), "the third-phase curtain closes faster")
	for node in g.boss_ultimate.data.nodes:
		shot = {"pos": node.pos, "radius": 4.0, "interact_ids": {}}
		g._try_boss_ultimate_interaction(shot)
	check(bool(g.boss_ultimate.data.secured) and g._boss_ultimate_grade(g.boss_ultimate) == 2, "breaking both left hooks and both right hooks pins the faster curtain")
	g.player.hp = 1000.0
	g.player.iframe = 0.0
	g.boss_ultimate.elapsed = float(g.boss_ultimate.data.intro) + float(g.boss_ultimate.data.close_time) - 1.0 / 120.0
	advance_frames(1)
	check(bool(g.boss_ultimate.data.close_done) and is_equal_approx(float(g.player.hp), 1000.0), "all four broken hooks prevent the red-curtain closing damage")
	g.boss_ultimate.elapsed = float(g.boss_ultimate.duration) - 1.0 / 120.0
	advance_frames(1)
	check(g.boss_ultimate.is_empty() and float(rb.get("break_vuln", 1.0)) > 1.44, "all four hooks earn the encore-grade break")

	print("BOSS REDESIGNS DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
