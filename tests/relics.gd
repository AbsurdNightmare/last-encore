extends SceneTree
## Regression for the slightly raised ordinary-room relic drop chance.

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

func ordinary_room() -> int:
	for i in range(1, g.floor_map.size()):
		if i != int(g.mini_boss_idx) and i != int(g.big_boss_idx) and String(g.room_loot.get(i, "none")) == "none":
			return i
	return -1

func run() -> void:
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)

	check(D.TRINKETS.size() == 13, "existing 13-relic catalog is kept")
	var old_shape := true
	for item in D.TRINKETS:
		if not item.has("id") or not item.has("name") or not item.has("tag") or not item.has("desc"):
			old_shape = false
	check(old_shape, "existing relic entry shape is kept")
	check(is_equal_approx(g.TRINKET_DROP_CHANCE, 0.22), "ordinary-room drop chance is raised to 22 percent")

	g._begin_run(0)
	await process_frame
	var room: int = ordinary_room()
	var dropped := 0
	var drop_seed := -1
	var quiet_seed := -1
	var threshold: int = int(round(g.TRINKET_DROP_CHANCE * 10000.0))
	for seed_value in range(1, 5001):
		g.run_seed = seed_value
		g.room_i = room
		if g._trinket_drop_roll() < threshold:
			dropped += 1
			if drop_seed < 0:
				drop_seed = seed_value
		elif quiet_seed < 0:
			quiet_seed = seed_value
	check(dropped >= 1000 and dropped <= 1200, "seeded drop rolls cluster around 22 percent")

	g.run_seed = drop_seed
	g.room_i = room
	g.room_loot[room] = "none"
	g.run_stats.coins = 0
	g.trial_running = false
	g.enemies.clear()
	g._on_room_cleared()
	check(String(g.room_loot[room]) == "trinket", "ordinary clear can drop a relic")
	check(int(g.run_stats.coins) == 1 and g.pending_clear_reward, "drop keeps the normal token and clear reward flow")
	g._open_room_reward()
	check(g.state == g.STATE_REWARD and String(g.reward.get("type", "")) == "trinket", "dropped relic opens the normal three-choice chooser")
	check(g.reward.options.size() == 3, "dropped relic offers three distinct choices")

	g._begin_run(0)
	await process_frame
	room = ordinary_room()
	g.run_seed = quiet_seed
	g.room_i = room
	g.room_loot[room] = "weapon"
	g.enemies.clear()
	g._on_room_cleared()
	check(String(g.room_loot[room]) == "weapon", "tuned rooms do not get an extra relic drop")

	print("RELICS DONE fails=", fails)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails == 0 else 1)
