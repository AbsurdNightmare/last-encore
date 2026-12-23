extends SceneTree
## Exercise every actor, skill, night and boss through real update methods. Not part of the repo.

const D = preload("res://src/data.gd")

var g
var fails := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.profile.levels = [5, 5, 5, 5, 5, 5]
	g.profile.settings.control_mode = g.CONTROL_KEYBOARD
	for ci in range(6):
		for slot in range(3):
			g.profile.skills[ci] = slot
			var ok: bool = simulate_room(ci, -1, 90)
			if not ok:
				fails += 1
			print("path ", ci, " skill ", slot, " ok=", ok, " state=", g.state, " enemies=", g.enemies.size())
	for ni in range(D.FLOORS.size()):
		var ok: bool = simulate_room(ni % D.CHARS.size(), -2, 150, ni)
		if not ok:
			fails += 1
		print("boss night ", ni, " ok=", ok, " state=", g.state, " enemies=", g.enemies.size())
	print("DEEP DONE fails=", fails)
	g.queue_free()
	await process_frame
	quit(0 if fails == 0 else 1)

func simulate_room(ci: int, which: int, frames: int, night: int = -1) -> bool:
	# -1 = adjacent normal room, -2 = big boss, -3 = miniboss.
	g._begin_run(ci)
	if night >= 0:
		g.run_nights = [night, (night + 1) % D.FLOORS.size(), (night + 2) % D.FLOORS.size()]
		g._enter_floor(0)
		if int(g.night_i) != night:
			return false
	var target: int
	var delta := Vector2i.ZERO
	if which == -1:
		target = int(g.room_graph[0][0])
		var d: Vector2i = g.floor_map[target] - g.floor_map[0]
		delta = Vector2i(signi(d.x), signi(d.y))
	elif which == -2:
		target = g.big_boss_idx
	else:
		target = g.mini_boss_idx
	g._enter_room(target, delta, false)
	if g.enemies.is_empty() or (which == -2 and not bool(g.enemies[0].is_boss)):
		return false
	g.player.max_hp = 1000000.0
	g.player.hp = 1000000.0
	g.input_grace = 0.0
	for f in range(frames):
		if int(g.state) != int(g.STATE_PLAY):
			return true
		if not g.enemies.is_empty():
			var nearest: Dictionary = g.enemies[0]
			var best: float = g.player.pos.distance_squared_to(nearest.pos)
			for e in g.enemies:
				var dd: float = g.player.pos.distance_squared_to(e.pos)
				if dd < best:
					best = dd
					nearest = e
			g.player.facing = (nearest.pos - g.player.pos).normalized()
		if f % 12 == 0 and g.player.attack_cd <= 0.0:
			g._do_attack()
		if f % 75 == 30 and g.player.skill_cd <= 0.0:
			g._use_skill()
		if f % 140 == 80:
			g._try_dash()
		g._update_play(1.0 / 60.0)
	return true
