extends SceneTree
## Only direct basic attacks build the shared hit chain.

var g
var fails := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok:
		print("ok   ", label)
	else:
		fails += 1
		print("FAIL ", label)

func target() -> Dictionary:
	var e: Dictionary = g._spawn_enemy("puppet", g.player.pos + Vector2(100.0, 0.0))
	e.hp = 100000.0
	e.max_hp = 100000.0
	return e

func run() -> void:
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.profile.levels[0] = 5
	g.profile.skills[0] = 0
	g._begin_run(0)
	await process_frame
	g.enemies.clear()
	g.player.facing = Vector2.RIGHT
	var e := target()
	var hp: float = e.hp
	g.hit_chain = 11
	g.hit_chain_t = 0.5
	g._use_skill()
	check(float(e.hp) < hp, "direct skill damages the target")
	check(g.hit_chain == 11 and is_equal_approx(g.hit_chain_t, 0.5), "direct skill does not build or refresh the chain")
	var cd: float = g.player.skill_cd
	check(cd > 0.0, "skill has a cooldown")
	e.pos = g.player.pos + Vector2(100.0, 0.0)
	g.p_bullets.clear()
	g.player.attack_cd = 0.0
	g._do_attack()
	g._update_player_bullets(0.12)
	check(g.hit_chain == 12 and is_equal_approx(g.hit_chain_t, 2.2), "basic projectile builds and refreshes the chain")
	check(is_equal_approx(float(g.player.skill_cd), cd - 0.75), "only the basic hit triggers the 12-hit cooldown reward")

	# The alternate skill is a projectile using the same collision handler.
	g.p_bullets.clear()
	e.pos = g.player.pos + Vector2(100.0, 0.0)
	g.player.skill_slot = 1
	g.player.skill_cd = 0.0
	g.hit_chain_t = 0.4
	hp = e.hp
	g._use_skill()
	g._update_player_bullets(0.08)
	check(float(e.hp) < hp, "skill projectile hits the target")
	check(g.hit_chain == 12 and is_equal_approx(g.hit_chain_t, 0.4), "skill projectile does not build or refresh the chain")

	# Damage marked as weapon-like for other effects must not imply a combo.
	hp = e.hp
	g._damage_enemy(e, 10.0, Color.WHITE, true, false)
	check(float(e.hp) < hp and g.hit_chain == 12, "secondary weapon-like damage does not build the chain")

	# Ati's separate rhythm stacks also come only from basic hits and afterbeats.
	g.player.paths["ati_tempo"] = 1
	g.player.paths["ati_refrain"] = 3
	g.player.skill_slot = 0
	g.player.skill_cd = 0.0
	g.player.rhythm_stack = 1
	g.player.rhythm_t = 0.8
	e.pos = g.player.pos + Vector2(80.0, 0.0)
	g._use_skill()
	check(g.player.rhythm_stack == 1 and is_equal_approx(float(g.player.rhythm_t), 0.8), "skill and its afterbeat do not stack or refresh rhythm")
	g._do_afterbeat()
	check(g.player.rhythm_stack == 2 and is_equal_approx(float(g.player.rhythm_t), 2.5), "basic attack afterbeat still stacks rhythm")
	g.p_bullets.clear()
	e.pos = g.player.pos + Vector2(100.0, 0.0)
	g.player.attack_cd = 0.0
	g._do_attack()
	g._update_player_bullets(0.12)
	check(g.player.rhythm_stack == 3, "basic drumwave still stacks rhythm")

	# A melee basic attack also builds the chain.
	g._begin_run(5)
	await process_frame
	g.enemies.clear()
	g.player.facing = Vector2.RIGHT
	e = target()
	g._do_attack()
	check(g.hit_chain == 1, "melee basic attack builds the chain")

	# The wand resolves its basic hit immediately instead of using a projectile.
	g._begin_run(3)
	await process_frame
	g.enemies.clear()
	g.player.facing = Vector2.RIGHT
	e = target()
	g._do_attack()
	check(g.hit_chain == 1, "instant wand basic attack builds the chain")
	print("COMBO DONE fails=", fails)
	g.queue_free()
	await process_frame
	await create_timer(0.5).timeout
	quit(0 if fails == 0 else 1)
