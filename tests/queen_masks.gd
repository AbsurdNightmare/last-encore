extends SceneTree
## Regression for the Thousand-Face Queen phase masks, giant masks and familiars.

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


func setup_queen(hp_ratio: float) -> Dictionary:
	g._clear_transients()
	g.night_i = 4
	g.room_i = 1
	g.room_active = true
	g.state = g.STATE_PLAY
	g.player.alive = true
	g.player.hp = 1000.0
	g.player.iframe = 0.0
	g.player.pos = g._room_center(1) + Vector2(0.0, 190.0)
	g._spawn_boss(false, g._room_center(1) + Vector2(0.0, -80.0))
	var boss: Dictionary = g.enemies[0]
	boss.spawn_t = 0.0
	boss.hp = float(boss.max_hp) * hp_ratio
	g._update_enemies(1.0 / 60.0)
	return boss


func count_meshes(node: Node) -> int:
	var total := 0
	if node is MeshInstance3D:
		total += 1
	for child in node.get_children():
		total += count_meshes(child)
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

	# --- Phase two: four real moving masks, one real health bar.
	var boss: Dictionary = setup_queen(0.56)
	var state: Dictionary = g.queen_stage_state
	check(String(state.get("mode", "")) == "masks" and state.get("masks", []).size() == 4, "phase two becomes four masks")
	check(bool(boss.get("hidden", false)) and bool(boss.get("dormant", false)) and int(state.get("true_i", -1)) >= 0, "the Queen hides and exactly one mask is marked true")
	var true_count := 0
	var true_mask: Dictionary = {}
	for mask in state.masks:
		if bool(mask.is_true):
			true_count += 1
			true_mask = mask
	check(true_count == 1 and float(true_mask.hp) > 100.0, "the true mask carries independent health while fakes have one hit point")
	var false_hp_ok := true
	for mask in state.masks:
		if not bool(mask.is_true) and not is_equal_approx(float(mask.hp), 1.0):
			false_hp_ok = false
	check(false_hp_ok, "all three false masks are one-hit illusions")
	g.diorama._sync_queen_stage_3d()
	check(g.diorama.queen_stage_root.visible and g.diorama.queen_mask_views.size() == 4 and count_meshes(g.diorama.queen_mask_views[0]) >= 10, "the four masks are full 3D sculpted nodes")
	g.diorama._sync_enemies()
	check(not g.diorama.enemy_views[int(boss.uid)].root.visible, "the original Queen 3D model is hidden during the mask phase")
	var before_positions: Array = []
	for mask in state.masks:
		before_positions.append(mask.pos)
	g._update_queen_masks(boss, 0.35)
	var moved_count := 0
	for i in range(4):
		if (g.queen_stage_state.masks[i].pos as Vector2).distance_to(before_positions[i]) > 2.0:
			moved_count += 1
	check(moved_count == 4, "all four masks move around the player")
	g.e_bullets.clear()
	g.queen_stage_state.shot_t = 0.0
	g._update_queen_masks(boss, 1.0 / 60.0)
	check(g.e_bullets.size() == 12, "four masks periodically fire scatter bullets from four directions")
	var split_damage_low := true
	for shot in g.e_bullets:
		if float(shot.damage) >= float(boss.queen_bullet):
			split_damage_low = false
	check(split_damage_low, "mask bullets deal reduced split damage")

	var parent_hp: float = float(boss.hp)
	var fake_i := 0
	for i in range(4):
		if not bool(g.queen_stage_state.masks[i].is_true):
			fake_i = i
			break
	var fake_pos: Vector2 = g.queen_stage_state.masks[fake_i].pos
	g.p_bullets.append({"kind": "drumwave", "vis": "note", "pos": fake_pos, "vel": Vector2.ZERO, "damage": 16.0, "radius": 24.0, "knock": 0.0, "hit_ids": {}, "hits_left": 9999, "life": 0.8, "age": 0.0, "rot": 0.0, "spin": 0.0, "color": D.GOLD})
	g._update_player_bullets(1.0 / 60.0)
	check(not bool(g.queen_stage_state.masks[fake_i].alive) and is_equal_approx(float(boss.hp), parent_hp), "one hit removes a false mask without hurting the Queen")
	var true_i: int = int(g.queen_stage_state.true_i)
	var true_before: float = float(g.queen_stage_state.masks[true_i].hp)
	g._damage_queen_mask(boss, true_i, 50.0)
	check(float(g.queen_stage_state.masks[true_i].hp) < true_before and float(boss.hp) < parent_hp, "hitting the true mask reduces its health and the Queen's health")
	var remaining_true: float = float(g.queen_stage_state.masks[true_i].hp)
	g._damage_queen_mask(boss, true_i, remaining_true + 10.0)
	check(String(g.queen_stage_state.get("mode", "")) == "queen_wait" and not bool(boss.hidden) and not bool(boss.dormant), "destroying the true mask restores the visible Queen form")
	g.diorama._sync_queen_stage_3d()
	check(not g.diorama.queen_stage_root.visible, "the 3D mask stage clears when the Queen returns")

	# --- Phase three: visible Queen, giant mask attack and fast healing familiars.
	boss = setup_queen(0.30)
	state = g.queen_stage_state
	check(String(state.get("mode", "")) == "stage3" and not bool(boss.hidden), "phase three keeps the Queen visible with her final-act repertoire")
	var heal_cap: float = float(state.get("heal_cap", 0.0))
	check(is_equal_approx(heal_cap, float(boss.max_hp) * 0.30), "phase-three heal cap is fixed at the health when the phase begins")
	g.player.pos = boss.pos + Vector2(200.0, 0.0)
	g.queen_stage_state.giant_cd = 0.0
	g.player.iframe = 0.0
	var player_before: float = float(g.player.hp)
	g._update_queen_stage3(boss, 1.0 / 60.0, float(boss.speed))
	var expected_facing: Vector2 = (g.player.pos - boss.pos).normalized()
	check((boss.dir as Vector2).dot(expected_facing) > 0.99, "phase-three Queen keeps facing the player while strafing")
	g.diorama._sync_enemies()
	var queen_view: Dictionary = g.diorama.enemy_views.get(int(boss.uid), {})
	var queen_expected_yaw: float = PI * 0.5 - (boss.dir as Vector2).angle()
	check(not queen_view.is_empty() and absf(angle_difference((queen_view.root as Node3D).rotation.y, queen_expected_yaw)) < 0.02, "phase-three 3D Queen rig turns toward the player")
	check(g.queen_stage_state.giant_masks.size() == 1, "phase-three Queen launches a giant mask projectile")
	g.diorama._sync_queen_stage_3d()
	check(g.diorama.queen_giant_views.size() >= 1 and g.diorama.queen_giant_views[0].visible and count_meshes(g.diorama.queen_giant_views[0]) >= 10, "the giant mask is a real enlarged 3D mask model")
	var giant: Dictionary = g.queen_stage_state.giant_masks[0]
	g.player.pos = (giant.pos as Vector2) + (giant.vel as Vector2).normalized() * 12.0
	var giant_hp_before: float = float(g.player.hp)
	g._update_queen_stage3(boss, 0.05, float(boss.speed))
	check(float(g.player.hp) < giant_hp_before, "a flying giant mask damages the player on contact")
	g.queen_stage_state.summon_cd = 0.0
	g._update_queen_stage3(boss, 1.0 / 60.0, float(boss.speed))
	var familiars: Array = []
	for other in g.enemies:
		if bool(other.get("queen_familiar", false)):
			familiars.append(other)
	check(familiars.size() == 3, "phase-three Queen summons a first wave of three mask familiars")
	var fast_low := true
	for fam in familiars:
		if float(fam.speed) <= float(boss.speed) or float(fam.contact_dmg) >= float(boss.contact_dmg):
			fast_low = false
	check(fast_low, "mask familiars are faster but deal low contact damage")
	g.diorama._sync_enemies()
	var familiar_view: Dictionary = g.diorama.enemy_views.get(int(familiars[0].uid), {})
	check(not familiar_view.is_empty() and familiar_view.root is Node3D and count_meshes(familiar_view.root) >= 7, "mask familiars use their own 3D mask model")
	boss.hp = heal_cap - 40.0
	var heal_before: float = float(boss.hp)
	var fam0: Dictionary = familiars[0]
	g.player.pos = g._room_center(1) + Vector2(0.0, 320.0)
	fam0.pos = g.player.pos
	fam0.spawn_t = 0.0
	fam0.touch_cd = 0.0
	g.player.iframe = 0.0
	g.player.hp = 1000.0
	var php: float = float(g.player.hp)
	g._update_enemies(1.0 / 60.0)
	var actual: float = php - float(g.player.hp)
	check(actual > 0.0 and float(boss.hp) - heal_before > actual * 0.74 - 0.01 and float(boss.hp) - heal_before < actual * 0.76 + 0.01, "75 percent of actual familiar damage heals the Queen")
	# Healing stops exactly at the phase-entry snapshot instead of returning to
	# the 34% boundary and retriggering the phase change.
	boss.hp = heal_cap - 1.0
	fam0.pos = g.player.pos
	fam0.spawn_t = 0.0
	fam0.touch_cd = 0.0
	g.player.iframe = 0.0
	g.player.hp = 1000.0
	g._update_enemies(1.0 / 60.0)
	check(is_equal_approx(float(boss.hp), heal_cap), "familiar healing is capped at the phase-three entry health")
	check(float(boss.hp) / float(boss.max_hp) < 0.34 and String(g.queen_stage_state.get("mode", "")) == "stage3", "healing cannot cross back over the phase threshold or replay phase three")

	print("QUEEN MASKS DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
