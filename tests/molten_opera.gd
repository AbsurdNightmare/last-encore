extends SceneTree
## Checks the new night, its cast, telegraphs and boss phases.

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


func visual_height(model: Node3D) -> float:
	var pts: Array = []
	g.diorama._visual_bounds_parts(model, Transform3D.IDENTITY, pts)
	var lo := INF
	var hi := -INF
	for p in pts:
		lo = minf(lo, (p as Vector3).y)
		hi = maxf(hi, (p as Vector3).y)
	return (hi - lo) * float(model.get_meta("visual_scale", 1.0))


func advance_boss(boss: Dictionary, seconds: float) -> void:
	for i in range(int(ceil(seconds * 60.0))):
		g._update_boss(boss, 1.0 / 60.0, float(boss.speed))


func has_fx(shape: String, look: String) -> bool:
	for f in g.enemy_fx:
		if String(f.get("shape", "")) == shape and String(f.get("look", "")) == look:
			return true
	return false


func run() -> void:
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.bgm_player.stop()
	g.audio_players.clear()
	check(D.FLOORS.size() == 7, "seven themes are available")
	check(D.FLOOR_ENEMY_ROSTER.size() == D.FLOORS.size() and D.BOSSES.size() == D.FLOORS.size()
		and D.BOSS_SUPPORT.size() == D.FLOORS.size() and D.BOSS_REINFORCE.size() == D.FLOORS.size()
		and D.BULLET_SHAPES.size() == D.FLOORS.size(), "night tables stay aligned")
	var drawn := false
	for i in range(80):
		if g._roll_run_nights().has(6):
			drawn = true
	check(drawn, "new night participates in random selection")
	g._begin_run(0)
	g.run_nights = [6, 0, 1]
	g._enter_floor(0)
	check(int(g.night_i) == 6 and not g.floor_map.is_empty(), "new night generates a playable floor")
	var layouts_seen: Array = []
	var connected := true
	for seed_i in range(16):
		g.rng.seed = 1000 + seed_i
		g.floor_map = g._generate_floor_map()
		if not layouts_seen.has(g.map_name):
			layouts_seen.append(g.map_name)
		if g._bfs_rooms(0).size() != g.floor_map.size():
			connected = false
		if g.floor_map.size() > D.FLOORS[6].rooms.size():
			connected = false
	check(connected and layouts_seen.size() == D.FOUNDRY_LAYOUTS.size(), "both foundry layouts are connected and named")
	g._enter_floor(0)
	g.diorama._rebuild_stage(6)
	g.diorama._sync_night_dressing()
	check(is_instance_valid(g.diorama.night_vista) and g.diorama.night_vista.get_child_count() > 0,
		"foundry stage and furnace vista build")
	var roster: Array = D.FLOOR_ENEMY_ROSTER[6]
	var mob_heights: Array = []
	check(roster.size() == 5, "foundry has five cast members")
	for id in roster:
		g.enemies.clear()
		g.enemy_fx.clear()
		g.e_bullets.clear()
		var e: Dictionary = g._spawn_enemy(String(id), g._room_center(0) + Vector2(0, -150))
		e.attack_t = 0.0
		g._ai_themed_actor(e, 0.01, float(e.speed))
		check(String(e.ai) == "forge_wind" and not g.enemy_fx.is_empty(), String(id) + " telegraphs")
		g._ai_themed_actor(e, 0.80, float(e.speed))
		if String(id) == "rivet_sentry":
			check(g.e_bullets.size() == 3, "rivet sentry fires its aimed fan")
		g._ai_themed_actor(e, 0.50, float(e.speed))
		check(String(e.ai) == "chase", String(id) + " recovers")
		var model: Node3D = g.diorama._build_enemy(e)
		check(model.get_child_count() > 0, String(id) + " has a 3D model")
		var vh := visual_height(model)
		var expected_min: float = {"slag_runner": 1.10, "rivet_sentry": 1.24, "crucible_crab": 0.68, "bellows_warden": 1.32, "anvil_duelist": 1.42}[String(id)]
		check(vh >= expected_min and vh <= expected_min + 0.16, String(id) + " keeps its relative readable size (%.2f)" % vh)
		mob_heights.append(vh)
		model.free()
	var mob_lo := INF
	var mob_hi := -INF
	for mh in mob_heights:
		mob_lo = minf(mob_lo, float(mh))
		mob_hi = maxf(mob_hi, float(mh))
	check(mob_hi - mob_lo >= 0.55 and float(mob_heights[2]) < 0.95, "mobs retain clear relative sizes and the furnace crab stays low to the ground")
	for mini in [true, false]:
		g.enemies.clear()
		g.enemy_fx.clear()
		g._spawn_boss(mini, g._room_center(0))
		var boss: Dictionary = g.enemies[0]
		boss.attack_t = 0.0
		g._update_boss(boss, 0.01, float(boss.speed))
		check(not g.enemy_fx.is_empty(), ("mini" if mini else "big") + " boss schedules a telegraphed attack")
		var model: Node3D = g.diorama._build_enemy(boss)
		check(model.get_child_count() > 0, ("mini" if mini else "big") + " boss has a 3D model")
		var bh := visual_height(model)
		check(bh >= (2.30 if mini else 2.95), ("mini" if mini else "big") + " boss towers over normal cast (%.2f)" % bh)
		model.free()
		if not mini:
			g.enemy_fx.clear()
			boss.hp = float(boss.max_hp) * 0.50
			boss.attack_t = 0.0
			g._update_boss(boss, 0.01, float(boss.speed))
			check(int(boss.phase_i) == 2, "sovereign enters second phase")
			boss.mode = 0
			boss.mode_t = 0.0
			boss.air_h = 0.0
			boss.hp = float(boss.max_hp) * 0.25
			boss.attack_t = 0.0
			g._update_boss(boss, 0.01, float(boss.speed))
			check(int(boss.phase_i) == 3, "sovereign enters final phase")
	# The foreman cycles sweep -> anvil leap/cross -> line lunge. Each has a
	# distinct silhouette, lock direction and movement consequence.
	g.enemies.clear()
	g.enemy_fx.clear()
	g._spawn_boss(true, g._room_center(0))
	var foreman: Dictionary = g.enemies[0]
	g.player.pos = foreman.pos + Vector2(0.0, 150.0)
	g.player.hp = 999.0
	foreman.pattern_i = 0
	foreman.attack_t = 0.0
	var f_start: Vector2 = foreman.pos
	g._update_boss(foreman, 0.01, float(foreman.speed))
	check(has_fx("sector", "foreman_sweep") or String(g.enemy_fx.back().look) == "foreman_sweep", "foreman opens with sweeping hammer")
	advance_boss(foreman, 1.15)
	check(foreman.pos.distance_to(f_start) > 45.0, "foreman sweep commits into a lunge")
	foreman.attack_t = 0.0
	foreman.dormant = false
	foreman.mode = 0
	g.enemy_fx.clear()
	g._update_boss(foreman, 0.01, float(foreman.speed))
	check(String(g.enemy_fx.back().look) == "forge_mini", "foreman anvil slam marks a circle")
	advance_boss(foreman, 1.08)
	check(has_fx("cross", "forge_hammer"), "anvil slam erupts into crossed cracks")
	foreman.mode = 0
	foreman.attack_t = 0.0
	foreman.dormant = false
	g.enemy_fx.clear()
	var thrust_from: Vector2 = foreman.pos
	g._update_boss(foreman, 0.01, float(foreman.speed))
	var thrust_fx: Dictionary = g.enemy_fx.back()
	check(String(thrust_fx.shape) == "sector" and absf(float(thrust_fx.get("sweep", 1.0))) < 0.001, "foreman third pattern is a straight hammer thrust")
	advance_boss(foreman, 1.05)
	check(foreman.pos.distance_to(thrust_from) > 90.0, "hammer thrust covers real ground")
	# Act owner: wide cleave, leaping furnace slam with ring counter, and
	# furnace vents / gap ring. At least two are committed melee actions.
	g.enemies.clear()
	g.enemy_fx.clear()
	g._spawn_boss(false, g._room_center(0))
	var sovereign: Dictionary = g.enemies[0]
	g.player.pos = sovereign.pos + Vector2(0.0, 190.0)
	g.player.hp = 999.0
	sovereign.phase_i = 1
	sovereign.pattern_i = 0
	sovereign.attack_t = 0.0
	var s_start: Vector2 = sovereign.pos
	g._update_boss(sovereign, 0.01, float(sovereign.speed))
	check(String(g.enemy_fx.back().look) == "molten_cleave" and g.enemy_fx.back().has("sweep"), "sovereign opens with molten cleave")
	advance_boss(sovereign, 1.38)
	check(sovereign.pos.distance_to(s_start) > 60.0, "molten cleave advances the sovereign")
	sovereign.mode = 0
	sovereign.attack_t = 0.0
	sovereign.dormant = false
	g.enemy_fx.clear()
	g._update_boss(sovereign, 0.01, float(sovereign.speed))
	check(String(g.enemy_fx.back().look) == "forge_vent", "furnace leap marks a vent circle")
	advance_boss(sovereign, 1.34)
	check(has_fx("ring_gap", "furnace_ring"), "furnace slam leaves a gapped shockwave")
	sovereign.mode = 0
	sovereign.attack_t = 0.0
	sovereign.dormant = false
	g.enemy_fx.clear()
	g._update_boss(sovereign, 0.01, float(sovereign.speed))
	check(has_fx("ring_gap", "furnace_ring"), "phase-one cycle closes with furnace exhaust")
	# Molten floor generation, persistent burn after leaving, and cleanup.
	g.night_i = 6
	g._build_room_hazards()
	var lava_total := 0
	var lava_tile_total := 0
	var lava_room := -1
	var lanes_clear := true
	for ri in range(g.floor_map.size()):
		var fields: Array = g.room_lava.get(ri, [])
		lava_total += fields.size()
		var room_r: Rect2 = g._room_rect(ri)
		for field in fields:
			lava_tile_total += field.get("tiles", []).size()
			for tile in field.get("tiles", []):
				var tc: Vector2 = (tile as Rect2).get_center()
				var col_i: int = int(floor((tc.x - room_r.position.x) / (room_r.size.x / 7.0)))
				var row_i: int = int(floor((tc.y - room_r.position.y) / (room_r.size.y / 7.0)))
				if col_i == 3 or row_i == 3:
					lanes_clear = false
		if lava_room < 0 and not fields.is_empty():
			lava_room = ri
	check(lava_room >= 0 and lava_total >= 1 and lava_tile_total >= 2, "molten opera converts several original floor tiles into lava")
	var lava_rect: Rect2 = g._room_rect(lava_room)
	var first_tile: Rect2 = g.room_lava[lava_room][0].tiles[0]
	check(absf(first_tile.size.x - lava_rect.size.x / 7.0) < 0.01 and absf(first_tile.size.y - lava_rect.size.y / 7.0) < 0.01, "lava regions reuse the 7x7 floor tile footprint")
	check(lanes_clear, "lava never occupies the central corridor cross or any doorway approach tile")
	check(not g.room_lava.has(0) and not g.room_lava.has(g.mini_boss_idx) and not g.room_lava.has(g.big_boss_idx), "safe, miniboss and act-owner rooms stay lava-free")
	g.night_i = 0
	g._build_room_hazards()
	check(g.room_lava.is_empty(), "other nights do not inherit molten floors")
	g.night_i = 6
	g._build_room_hazards()
	g.room_i = lava_room
	g.state = g.STATE_PLAY
	g.player.pos = g.room_lava[lava_room][0].tiles[0].get_center()
	g.player.hp = float(g.player.max_hp)
	g.player.alive = true
	g.player.lava_burn_t = 0.0
	g.player.lava_burn_tick = 0.0
	var burn_start_hp: float = float(g.player.hp)
	for i in range(42):
		g._update_lava_burn(1.0 / 60.0)
	var first_burn_damage: float = burn_start_hp - float(g.player.hp)
	check(float(g.player.lava_burn_t) > 1.5 and absf(first_burn_damage - 6.0) < 0.2, "two lava ticks deal the tuned 3 damage each")
	g.player.pos = lava_rect.position + Vector2(90.0, 90.0)
	for i in range(30):
		g._update_lava_burn(1.0 / 60.0)
	check(float(g.player.lava_burn_t) > 0.0, "burn persists briefly after leaving lava")
	for i in range(190):
		g._update_lava_burn(1.0 / 60.0)
	var cooled_hp: float = float(g.player.hp)
	for i in range(90):
		g._update_lava_burn(1.0 / 60.0)
	check(float(g.player.lava_burn_t) <= 0.0 and absf(float(g.player.hp) - cooled_hp) < 0.001, "burn ends cleanly after its timer")
	g.diorama._build_stage_hazards()
	var lava_view: Dictionary = g.diorama.hazard_lava[0]
	var lava_mat := lava_view.material as ShaderMaterial
	check(g.diorama.hazard_lava.size() == g.room_lava[lava_room].size() and lava_view.root.get_child_count() == g.room_lava[lava_room][0].tiles.size() * 2, "each original tile becomes one shader slab inside one cooled bevel rim")
	check(lava_mat != null and lava_mat.shader != null and lava_mat.shader.code.contains("TIME") and lava_mat.shader.code.contains("fbm") and lava_mat.shader.code.contains("crust"), "lava tile uses time-driven FBM flow, crust and bubble shader")
	print("MOLTEN OPERA DONE fails=", failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
