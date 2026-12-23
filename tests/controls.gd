extends SceneTree
## Headless regression for full keyboard operation, settings, fonts and combat.

var g
var fails := 0
var taps := 0

func _initialize() -> void:
	call_deferred("run")

func check(cond: bool, label: String) -> void:
	if cond:
		print("ok   ", label)
	else:
		fails += 1
		print("FAIL ", label)

func key_tap(code: int) -> void:
	await key_down(code)
	await key_up(code)

func key_down(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame

func key_up(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = false
	Input.parse_input_event(ev)
	await process_frame

func run() -> void:
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	check(g.state == g.STATE_MENU and g.menu_focus == 1, "fresh title focuses first usable item")

	# From the title, arrows and Enter reach every settings tab without a mouse.
	await key_tap(KEY_DOWN)
	check(g.menu_focus == 2, "title Down selects Settings")
	await key_tap(KEY_ENTER)
	check(g.state == g.STATE_SETTINGS and g.settings_tab == 0, "title Enter opens first settings tab")
	await key_tap(KEY_DOWN)
	await key_tap(KEY_DOWN)
	check(g.settings_focus == 2, "settings Down reaches Combat Controls")
	await key_tap(KEY_ENTER)
	check(g._keyboard_only(), "Enter enables keyboard-only mode")
	check(String(g._load_profile().settings.get("control_mode", "")) == g.CONTROL_KEYBOARD, "keyboard-only choice is saved")

	await key_tap(KEY_E)
	check(g.settings_tab == 1, "E switches to Display and Language tab")
	await key_tap(KEY_DOWN)
	await key_tap(KEY_DOWN)
	await key_tap(KEY_DOWN)
	check(g.settings_focus == 3, "arrows reach language row")
	await key_tap(KEY_ENTER)
	check(g.I18N.lang() == "en" and g.f_sans.font_names[0] == "Segoe UI" and g.f_display.font_names[0] == "Cambria", "language changes fonts to English stacks")
	await key_tap(KEY_ENTER)
	check(g.I18N.lang() == "zh" and g.f_display.font_names[0] == "KaiTi", "language restores Chinese fonts")

	# Key rebinding can be entered, changed, reset and exited by keyboard alone.
	await key_tap(KEY_E)
	check(g.settings_tab == 2 and g.settings_focus == 0, "E reaches Key Bindings tab")
	await key_tap(KEY_DOWN)
	await key_tap(KEY_ENTER)
	check(g.key_capture_action == "move_down", "Enter starts key capture")
	await key_tap(KEY_X)
	check(g._key_of("move_down") == KEY_X, "captured key replaces binding")
	for i in range(5):
		await key_tap(KEY_DOWN)
	check(g.settings_focus == 12, "keybind navigation reaches Restore Defaults")
	await key_tap(KEY_ENTER)
	check(g._key_of("move_down") == KEY_S, "Restore Defaults works from keyboard")
	await key_tap(KEY_DOWN)
	await key_tap(KEY_ENTER)
	check(g.state == g.STATE_MENU, "keybind Back returns to title")

	# Enter the lobby and all of its panels using only keys.
	await key_tap(KEY_UP)
	await key_tap(KEY_ENTER)
	check(g.state == g.STATE_LOBBY and g.lobby_selecting, "Enter starts New Game")
	await key_tap(KEY_D)
	check(g.selected_char == 1, "A/D selects actor")
	await key_tap(KEY_A)
	await key_tap(KEY_ENTER)
	check(g.state == g.STATE_LOBBY and not g.lobby_selecting, "Enter confirms actor")
	g.profile.levels[0] = 5
	g.profile.shards = 999
	g.lobby_near = "wardrobe"
	await key_tap(KEY_E)
	check(g.lobby_panel == "wardrobe", "E opens wardrobe")
	await key_tap(KEY_RIGHT)
	await key_tap(KEY_ENTER)
	check(int(g.profile.skills[0]) == 1, "Right and Enter equip second skill")
	await key_tap(KEY_ESCAPE)
	check(g.lobby_panel == "", "Esc closes wardrobe")
	g.lobby_near = "mirror"
	await key_tap(KEY_E)
	g.profile.levels[0] = 3
	var level_before: int = int(g.profile.levels[0])
	await key_tap(KEY_E)
	check(int(g.profile.levels[0]) == level_before + 1, "E upgrades at mirror")
	await key_tap(KEY_ESCAPE)
	await key_tap(KEY_C)
	check(g.stats_open, "C opens actor stats")
	await key_tap(KEY_C)
	check(not g.stats_open, "C closes actor stats")

	# Esc pauses a live run; Down + Enter opens settings from the run and returns.
	g._begin_run(0)
	g.input_grace = 0.0
	g.enemies.clear()
	g.e_bullets.clear()
	g.p_bullets.clear()
	g.zones.clear()
	await key_tap(KEY_ESCAPE)
	check(g.state == g.STATE_PAUSE and g.pause_focus == 0, "Esc pauses a run")
	await key_tap(KEY_DOWN)
	await key_tap(KEY_ENTER)
	check(g.state == g.STATE_SETTINGS and g.settings_from == g.STATE_PAUSE, "pause Settings opens in-run settings")
	await key_tap(KEY_ESCAPE)
	check(g.state == g.STATE_PAUSE, "Esc returns from settings to pause")
	await key_tap(KEY_ESCAPE)
	check(g.state == g.STATE_PLAY, "Esc resumes from pause")
	g.input_grace = 0.0

	# Combat: movement sets facing, J attacks, K casts immediately after turning.
	var start: Vector2 = g.player.pos
	await key_down(KEY_D)
	g._update_player(0.04)
	check(g.player.pos.x > start.x and g.player.facing.is_equal_approx(Vector2.RIGHT), "D moves and aims right")
	await key_up(KEY_D)
	var aim_delta: Vector2 = g._aim_world() - g.player.pos
	check(aim_delta.x > 9000.0 and absf(aim_delta.y) < 0.1, "keyboard aim ray follows facing")
	var attacks_before: int = int(g.run_stats.attacks)
	await key_down(KEY_J)
	g._update_player(0.016)
	await key_up(KEY_J)
	check(int(g.run_stats.attacks) == attacks_before + 1, "J attacks in keyboard-only mode")
	g.player.skill_cd = 0.0
	await key_down(KEY_S)
	await key_tap(KEY_K)
	check(g.player.facing.is_equal_approx(Vector2.DOWN) and float(g.player.skill_cd) > 0.0, "K reads new movement direction and casts")
	await key_up(KEY_S)

	# Reward cards use Left/Right and Enter, including the shop's nested choice.
	g.run_stats.coins = 8
	g._make_reward("shop", 0)
	check(g.state == g.STATE_REWARD and g.reward_focus == 0, "shop reward opens with first card focused")
	await key_tap(KEY_RIGHT)
	check(g.reward_focus == 1, "Right selects second reward card")
	await key_tap(KEY_ENTER)
	check(String(g.reward.get("type", "")) == "trinket" and int(g.run_stats.coins) == 2, "Enter buys shop trinket choice")
	await key_tap(KEY_RIGHT)
	var owned_before: int = (g.player.get("trinkets", []) as Array).size()
	await key_tap(KEY_ENTER)
	check((g.player.get("trinkets", []) as Array).size() == owned_before + 1 and g.state == g.STATE_PLAY, "Enter chooses trinket and returns to play")

	print("CONTROLS DONE fails=", fails)
	g.queue_free()
	await process_frame
	quit(0 if fails == 0 else 1)
