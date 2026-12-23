extends SceneTree
## Regression for the four special room types and their reward branches.

const D = preload("res://src/data.gd")
var g
var fails := 0

func _initialize() -> void:
	call_deferred("run")

func check(cond: bool, name: String) -> void:
	if cond:
		print("ok   ", name)
	else:
		fails += 1
		print("FAIL ", name)

func room_with_kind(kind: String) -> int:
	for ri in g.room_loot:
		if String(g.room_loot[ri]) == kind:
			return int(ri)
	return -1

func clear_enemies() -> void:
	for e in g.enemies:
		e.dead = true
		e.hp = 0.0

func run() -> void:
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.profile.levels = [5, 5, 5, 5, 5, 5]

	# Every generated floor offers all four room types, including the two new ones.
	g._begin_run(0)
	await process_frame
	var all_seeds_ok := true
	for seed_i in range(12):
		g.run_seed = 101 + seed_i
		g._enter_floor(0)
		var kinds: Array = g.room_loot.values()
		for kind in ["trinket", "shop", "event", "trial"]:
			if not kinds.has(kind):
				all_seeds_ok = false
	check(all_seeds_ok, "12 seeds generate trinket, shop, event and trial rooms")
	# Map and doorway labels must not depend on room loot or named room titles.
	var ui_source: String = FileAccess.get_file_as_string("res://src/ui.gd")
	var map_source: String = ui_source.get_slice("func draw_minimap_graph", 1).get_slice("# ---------- character sheet", 0)
	check(not map_source.contains("room_loot") and not map_source.contains("f.rooms[") \
		and not map_source.contains("boss_idx"), "maps and doorways conceal room types and boss locations")

	# Dressing opens only after the fight and a nearby interaction.
	g.profile.levels = [1, 1, 1, 1, 1, 1]
	g._begin_run(0)
	await process_frame
	var event_idx := room_with_kind("event")
	g._enter_room(event_idx)
	g.queue_redraw()
	await process_frame
	check(event_idx >= 0 and g.state == g.STATE_PLAY and g.room_active and not g.enemies.is_empty(), "dressing entry starts combat without opening choices")
	g.player.pos = g._dressing_pos()
	g._on_key(g._key_of("interact"))
	check(g.state == g.STATE_PLAY and not g._can_use_dressing(), "cannot interact during combat")
	clear_enemies()
	g._update_play(1.0 / 60.0)
	g._update_play(1.1)
	check(g.state == g.STATE_PLAY and not g.room_active and g.reward.is_empty(), "clearing dressing room does not open choices")
	g.player.pos = g._dressing_pos() + Vector2(150.0, 0.0)
	g._on_key(g._key_of("interact"))
	check(g.state == g.STATE_PLAY, "interaction outside the mirror radius does nothing")
	g.player.pos = g._dressing_pos()
	g.run_stats.coins = 0
	g._on_key(g._key_of("interact"))
	check(g.state == g.STATE_REWARD and g.reward.options.size() == 3 \
		and String(g.reward.options[0].kind) == "event_path" and String(g.reward.options[1].kind) == "event_skill", "first-level player gets free path and skill choices with zero tokens")
	g._choose_reward(2)
	check(g.state == g.STATE_PLAY and g.reward.is_empty() and int(g.run_stats.coins) == 0, "leaving restores play without charging")
	check(g._can_use_dressing() and String(g.room_loot[event_idx]) == "event", "leaving without a purchase keeps the mirror available")
	g._enter_room(0)
	g._enter_room(event_idx)
	check(not g.room_active and g.enemies.is_empty(), "revisiting a cleared dressing room does not restart combat")
	g.player.pos = g._dressing_pos()
	for path in D.ACTOR_PATHS[0]:
		g.player.paths[String(path.id)] = 3
	g._on_key(g._key_of("interact"))
	check(g.reward.options.size() == 2 and String(g.reward.options[0].kind) == "event_skill" \
		and String(g.reward.options[1].kind) == "event_leave", "maxed paths still allow skill trials and leaving")
	g._choose_reward(1)
	g.player.paths.clear()

	# Free rehearsal advances a path without consuming the token balance.
	g.run_stats.coins = 25
	g._on_key(g._key_of("interact"))
	g._choose_reward(0)
	check(String(g.reward.get("type", "")) == "path" and int(g.run_stats.coins) == 25, "path rehearsal opens path choices without spending tokens")
	check(g.reward.options.size() == 3, "path rehearsal keeps the three-path offer")
	check(String(g.room_loot[event_idx]) == "event_used", "rehearsal cannot be claimed twice")
	g._choose_reward(0)
	check(g.state == g.STATE_PLAY and not g._can_use_dressing() and int(g.run_stats.paths_taken) == 1, "completed rehearsal applies one act and disables the mirror")

	# Locked skills can be tried for one night without changing permanent choices.
	g.profile.levels[0] = 1
	g.profile.skills[0] = 0
	g._begin_run(0)
	await process_frame
	check(int(g.player.skill_slot) == 0 and String(g._equipped_skill(0).id) == "forte", "run starts with wardrobe skill")
	event_idx = room_with_kind("event")
	g._enter_room(event_idx)
	clear_enemies()
	g._update_play(1.0 / 60.0)
	g._update_play(1.1)
	g.player.pos = g._dressing_pos()
	g.run_stats.coins = 0
	g._on_key(g._key_of("interact"))
	check(g.reward.options.size() == 3 and String(g.reward.options[1].kind) == "event_skill", "skill trial is available without tokens")
	g._choose_reward(1)
	check(String(g.reward.get("type", "")) == "event" and g.reward.options.size() == 3, "skill chooser lists two other skills and a back option")
	g._choose_reward(2)
	check(String(g.room_loot[event_idx]) == "event" and g.reward.options.size() == 3, "returning from skill chooser does not consume the mirror")
	g._choose_reward(1)
	var swap_index := -1
	for i in range(g.reward.options.size()):
		if String(g.reward.options[i].kind) == "skill_swap" and int(g.reward.options[i].slot) == 1:
			swap_index = i
	g._choose_reward(swap_index)
	check(int(g.player.skill_slot) == 1 and String(g._equipped_skill(0).id) == "sync", "locked skill can be tried in the current night")
	check(int(g.profile.skills[0]) == 0, "skill swap does not overwrite the saved wardrobe choice")
	check(is_equal_approx(float(g.player.skill_cd_max), 6.4), "skill swap refreshes cooldown from the new skill")
	check(g.state == g.STATE_PLAY and g.reward.is_empty(), "skill swap closes the nested chooser")
	check(not g._skill_swap_options().any(func(opt): return int(opt.slot) == 1), "skill options exclude the current run skill")
	check(String(g.room_loot[event_idx]) == "event_used", "skill selection consumes the mirror")
	g._save_run_snapshot()
	check(g._resume_saved_run() and int(g.player.skill_slot) == 1 and int(g.player.dressing_original_skill_slot) == 0, "saving and resuming preserves the temporary skill and original slot")
	g._enter_floor(1)
	check(int(g.player.skill_slot) == 0 and String(g._equipped_skill(0).id) == "forte" \
		and int(g.player.dressing_original_skill_slot) == -1, "next night restores the original skill")

	# Timed trial: entering starts a 20-second clear challenge.
	g._begin_run(0)
	await process_frame
	var trial_idx := room_with_kind("trial")
	g._enter_room(trial_idx)
	g.queue_redraw()
	await process_frame
	g.map_open = true
	g.queue_redraw()
	await process_frame
	g.map_open = false
	check(trial_idx >= 0 and g.room_active and g.trial_running, "trial room starts active challenge")
	check(is_equal_approx(float(g.trial_time_left), 20.0) and not g.enemies.is_empty(), "trial starts with 20 seconds and real enemies")
	var coins_before: int = int(g.run_stats.coins)
	g._update_play(0.5)
	check(absf(float(g.trial_time_left) - 19.5) < 0.05, "trial timer counts down during play")
	check(int(g.run_stats.coins) == coins_before, "trial only pays out after enemies are cleared")
	g._update_play(19.6)
	check(g.trial_failed and not g.trial_running and not g.room_active, "trial timeout ends the challenge")
	check(g.enemies.is_empty() and g.reward.is_empty(), "failed trial opens the doors without a reward")
	check(int(g.run_stats.coins) == coins_before and int(g.run_stats.get("trial_failures", 0)) == 1, "failed trial pays no coins and records the failure")

	# Clearing before zero succeeds and rolls a trinket reward under the trial heading.
	g._begin_run(0)
	await process_frame
	trial_idx = room_with_kind("trial")
	g._enter_room(trial_idx)
	coins_before = int(g.run_stats.coins)
	clear_enemies()
	g._update_play(1.0 / 60.0)
	check(g.pending_clear_reward and not g.trial_running, "clearing all trial enemies completes the challenge before timeout")
	g._update_play(1.1)
	check(g.state == g.STATE_REWARD and int(g.run_stats.coins) == coins_before + 1, "successful trial rolls the normal clear reward")
	check(String(g.reward.get("type", "")) == "trinket" and String(g.reward.get("eyebrow", "")) == "排练室", "successful trial offers a trinket reward from the practice room")
	check(g.reward.options.size() == 3, "trial trinket reward has three choices")

	print("SPECIAL ROOMS DONE fails=", fails)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails == 0 else 1)
