extends Node2D
## 终场铃 · LAST ENCORE
## A compact top-down roguelike variety show. Everything you see is drawn procedurally
## with Godot's CanvasItem API — no imported models, textures or fonts are required.
## Controls: mouse+keyboard or keyboard-only combat; both are rebindable.
## Everything is clickable. Esc pauses; menus and cards are chosen with the mouse.

const D = preload("res://src/data.gd")
const I18N = preload("res://src/i18n.gd")
const ARENA = D.ARENA
const STATE_MENU = 0
const STATE_PLAY = 1
const STATE_REWARD = 2
const STATE_CURTAIN = 3
const STATE_PAUSE = 4
const STATE_DEAD = 5
const STATE_VICTORY = 6
const STATE_SETTINGS = 7
const STATE_LOBBY = 8
const SAVE_PATH := "user://last_encore_profile.json"
const LEVEL_COSTS := [4, 7, 10, 13]
## Rebindable keyboard actions. The mouse stays on the mouse: LMB attacks,
## RMB casts the equipped skill. Arrow keys keep working as extra movement.
const DEFAULT_KEYBINDS := {
	"move_up": KEY_W, "move_down": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
	"attack": KEY_J, "skill": KEY_K, "dash": KEY_SPACE, "interact": KEY_E,
	"map": KEY_TAB, "stats": KEY_C, "pause": KEY_ESCAPE, "confirm": KEY_ENTER,
}
const CONTROL_MOUSE := "mouse"
const CONTROL_KEYBOARD := "keyboard"
const WEAPON_GLYPH = {
	"drumsticks": "槌", "scissors": "剪", "stool": "凳", "horn": "号",
	"hat": "杖", "program": "单", "umbrella": "伞", "ladle": "勺",
	"salute": "枪",
}
const ROOM_GAP_X := 336.0
const ROOM_GAP_Y := 392.0
const CELL_W := 1212.0 + ROOM_GAP_X
const CELL_H := 1212.0 + ROOM_GAP_Y
const CORRIDOR_HALF := 90.0
const WINDOW_RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1440, 810), Vector2i(1600, 900), Vector2i(1920, 1080)]
const REWIND_SIZE := 1.8

# ---------- runtime state ----------
var state = STATE_MENU
var anim_time = 0.0
var sim_time = 0.0
var menu_sel = 0
var selected_char = 0
var floor_i = 0
var room_i = 0
var floor_map: Array = []
var room_visited: Dictionary = {}
var room_graph: Dictionary = {}
var room_depth: Dictionary = {}
var room_optional: Dictionary = {}
var room_loot: Dictionary = {}
var room_pillars: Dictionary = {}
var room_spikes: Dictionary = {}
var room_lava: Dictionary = {}
var floor_corridors: Array = []
var mini_boss_idx := 0
var big_boss_idx := 0
var map_name = ""
var map_open = false
var stats_open = false
var camp_msg := ""
var lobby_selecting := true
var lobby_panel := ""
var door_armed = false
var run_seed = 1
var player: Dictionary = {}
var puppet_turn_uid: int = -1
var puppet_gap_t: float = 0.0
var stats: Dictionary = {"edge": 0, "guile": 0, "poise": 0}
var run_stats: Dictionary = {}
var enemies: Array = []
var p_bullets: Array = []
var e_bullets: Array = []
var enemy_fx: Array = []
var enemy_fx_seq: int = 0
var boss_ultimate: Dictionary = {}
var choir_persistent: Dictionary = {}
var queen_stage_state: Dictionary = {}
var zones: Array = []
var waves: Array = []
var rings: Array = []
var slashes: Array = []
var particles: Array = []
var floaters: Array = []
var flairs: Array = []
var ground_cracks: Array = []
var ground_debris: Array = []
var reward: Dictionary = {}
var room_active = false
var input_grace = 0.0
var screen_flash = 0.0
var flash_color = Color("#ffffff")
var render_shadow_heavy := false
var hit_stop := 0.0
var camera_shake := 0.0
var hit_chain := 0
var best_hit_chain := 0
var hit_chain_t := 0.0
var hit_chain_flash := 0.0
var uid_counter = 0
var rng = RandomNumberGenerator.new()
var fx_rng = RandomNumberGenerator.new()
var sfx_rng = RandomNumberGenerator.new()

# ---------- presentation resources ----------
var f_sans: SystemFont
var f_display: SystemFont
var f_mono: SystemFont
var ui_style: StyleBoxFlat
var camera_center := Vector2(640.0, 690.0)
var dust: Array = []
var audio_players: Array = []
var sfx_last_variant: Dictionary = {}
var sfx: Dictionary = {}
var sfx_cursor = 0
var bgm_tracks: Dictionary = {}
var bgm_player: AudioStreamPlayer
var bgm_key := ""
var diorama
var stage_view: SubViewport
var ui
var profile: Dictionary = {}
var settings_from := STATE_MENU
var lobby_msg := ""
var title_confirm_new := false
var run_shard_gain := 0
var run_reward_claimed := false
var setting_drag := -1
var settings_tab := 0
var settings_focus := 0
var key_capture_action := ""
var menu_focus := 0
var reward_focus := 0
var pause_focus := 0
var lobby_focus := 0
var stats_tab := 0
var stats_focus := 0
var run_loading := 0.0
var loading_next_floor := false
var night_i := 0
var run_nights: Array = [0, 1, 2]
var loading_total := 1.15
var loading_overlay
var victory_cinematic
var victory_cinematic_done := false
var clear_wait := 0.0
var pending_clear_reward := false
var trial_time_left := 0.0
var trial_running := false
var trial_failed := false
var portal_active := false
var portal_done := false
var portal_pos := Vector2.ZERO

const LOBBY_BOUNDS := Rect2(250.0, 258.0, 780.0, 322.0)
const LOBBY_MIRROR := Vector2(304.0, 326.0)
const LOBBY_WARDROBE := Vector2(968.0, 326.0)
const LOBBY_EXIT := Vector2(640.0, 238.0)
const LOBBY_SPOTS := [Vector2(268.0, 438.0), Vector2(414.0, 468.0), Vector2(560.0, 466.0), Vector2(706.0, 466.0), Vector2(852.0, 468.0), Vector2(1004.0, 434.0)]
const LOBBY_ACTOR_RADIUS := 23.0
const LOBBY_FURNITURE := [Rect2(211.0, 259.0, 186.0, 62.0), Rect2(892.0, 262.0, 152.0, 56.0)]
var lobby_actors: Array = []
var lobby_near := ""

# Every night uses the same enemy pacing and durability baseline. Which three
# nights were drawn may change the show, never the damage numbers.
const ENEMY_HP_REF := 1.92
const ENEMY_DMG_REF := 1.35
const ENEMY_SPEED_REF := 1.10
# Visual-only pools have hard ceilings so a dense swarm plus rapid attacks
# cannot turn a moment of spectacle into seconds of unbounded draw work.
const MAX_ENEMY_FX := 160
const MAX_RINGS := 96
const MAX_SLASHES := 72
const MAX_PARTICLES := 520
const MAX_FLOATERS := 72
const MAX_FLAIRS := 80
const MAX_PLAYER_BULLETS := 520
const MAX_ENEMY_BULLETS := 520
const BOSS_ULTIMATES := ["red_curtain", "four_choirs", "zero_bell", "drowned_cyclone", "four_masks", "paper_moon_bloom", "molten_pour"]
const BOSS_ULTIMATE_NAMES := ["终幕·满堂红", "分裂合唱", "古寺鸣钟", "洋流回旋", "千面假面舞", "折月成花", "赤烬·熔炉守势"]
const BOSS_ULTIMATE_HINTS := [
	"红绒从两侧合拢前，打碎左右各两个幕钩；四钩尽断，大幕才会停住",
	"二阶段两个声部轮流散射包夹；三阶段四声部散射后合拢，追踪合体激光",
	"二阶段看准大钟落点；三阶段终场铃退场后会连续砸落五口大钟",
	"二阶段看准三连洋流扇面；三阶段打碎三处珊瑚锚，别被螺旋吸进涡心爆发",
	"二阶段击破移动假面中的真身；三阶段躲巨面、清眷属，别让伤害回流给舞后",
	"只站月白花瓣；最后纸鹤所在的白瓣是唯一安全区",
	"二阶段赤烬激光追踪地砖；三阶段守住中央五连熔岩球，仪式期间减伤30%",
]
const THEMED_AI_SPECIES := [
	"heckler", "inverted_heckler", "bronze_heckler", "drowned_horn",
	"falling_anchor", "coral_lantern", "mask_jester", "ribbon_dancer",
	"mirror_waiter", "champagne_muse", "briar_ravager",
	"bellflower_watcher", "wisteria_maid",
	"slag_runner", "rivet_sentry", "crucible_crab", "bellows_warden", "anvil_duelist",
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fx_rng.seed = 481516
	sfx_rng.seed = 271828
	rng.seed = int(Time.get_ticks_usec()) & 0x7fffffff
	_make_fonts()
	ui_style = StyleBoxFlat.new()
	ui_style.anti_aliasing = true
	for i in range(52):
		dust.append({
			"x": fx_rng.randf_range(20.0, 1260.0),
			"y": fx_rng.randf_range(80.0, 690.0),
			"r": fx_rng.randf_range(0.8, 2.2),
			"sp": fx_rng.randf_range(4.0, 14.0),
			"ph": fx_rng.randf_range(0.0, TAU),
			"amp": fx_rng.randf_range(4.0, 16.0),
		})
	_build_sfx()
	_build_bgm()
	_setup_3d_stage()
	ui = preload("res://src/ui.gd").new(self)
	profile = _load_profile()
	I18N.set_lang(String(profile.settings.get("lang", "zh")))
	# Font families follow the active language. Rebuild after loading the save:
	# the first set above was only a fallback before the profile was available.
	_make_fonts()
	selected_char = int(profile.selected)
	menu_sel = selected_char
	menu_focus = 0 if FileAccess.file_exists(SAVE_PATH) else 1
	_apply_settings()
	_apply_window_settings()
	state = STATE_MENU
	queue_redraw()


func _default_profile() -> Dictionary:
	return {
		"version": 4, "shards": 0, "levels": [1, 1, 1, 1, 1, 1], "skills": [0, 0, 0, 0, 0, 0],
		"selected": 0, "settings": {"master": 0.8, "sfx": 0.8, "fullscreen": true, "damage_numbers": true,
			"screen_shake": true, "resolution": 0, "keys": DEFAULT_KEYBINDS.duplicate(), "lang": "zh",
			"control_mode": CONTROL_MOUSE},
		"run": "", "runs": 0, "wins": 0,
	}


func _load_profile() -> Dictionary:
	var p := _default_profile()
	if not FileAccess.file_exists(SAVE_PATH):
		return p
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not parsed is Dictionary:
		return p
	var saved_version: int = int(parsed.get("version", 0))
	for key in p.keys():
		if not parsed.has(key):
			continue
		if typeof(p[key]) == TYPE_INT and typeof(parsed[key]) in [TYPE_INT, TYPE_FLOAT]:
			# JSON reads whole numbers back as floats. Keep shards, wins and the
			# selected actor as integers so their typed fields survive a reload.
			p[key] = int(parsed[key])
		elif typeof(parsed[key]) == typeof(p[key]):
			p[key] = parsed[key]
	# Older saves had fewer actors. Grow them in place; each newly added
	# performer starts at level one without losing existing progression.
	var saved_levels = parsed.get("levels", [])
	var saved_skills = parsed.get("skills", [])
	p.levels.clear()
	p.skills.clear()
	for i in range(D.CHARS.size()):
		var lev: int = clampi(int(saved_levels[i]) if i < saved_levels.size() else 1, 1, D.MAX_CHAR_LEVEL)
		var sk: int = clampi(int(saved_skills[i]) if i < saved_skills.size() else 0, 0, 2)
		p.levels.append(lev)
		p.skills.append(sk if int(D.SKILL_SETS[D.CHARS[i].id][sk].unlock) <= lev else 0)
	var default_settings: Dictionary = _default_profile().settings
	for setting_key in default_settings.keys():
		if not p.settings.has(setting_key):
			p.settings[setting_key] = default_settings[setting_key]
	# Key bindings upgrade in place: unknown actions are dropped and any
	# missing (or malformed) action falls back to its default key.
	if not p.settings.keys is Dictionary:
		p.settings.keys = DEFAULT_KEYBINDS.duplicate()
	for action in DEFAULT_KEYBINDS.keys():
		var bound = p.settings.keys.get(action, null)
		if typeof(bound) in [TYPE_INT, TYPE_FLOAT] and int(bound) > 0:
			p.settings.keys[action] = int(bound)
		else:
			p.settings.keys[action] = int(DEFAULT_KEYBINDS[action])
	for action in p.settings.keys.keys():
		if not DEFAULT_KEYBINDS.has(action):
			p.settings.keys.erase(action)
	if not String(p.settings.get("lang", "zh")) in ["zh", "en"]:
		p.settings.lang = "zh"
	if not String(p.settings.get("control_mode", CONTROL_MOUSE)) in [CONTROL_MOUSE, CONTROL_KEYBOARD]:
		p.settings.control_mode = CONTROL_MOUSE
	if saved_version < 4:
		p.settings.fullscreen = true
	p.version = 4
	p.selected = clampi(int(p.selected), 0, D.CHARS.size() - 1)
	p.shards = maxi(0, int(p.shards))
	for key in ["master", "sfx"]:
		p.settings[key] = clampf(float(p.settings[key]), 0.0, 1.0)
	p.settings.fullscreen = bool(p.settings.fullscreen)
	p.settings.damage_numbers = bool(p.settings.damage_numbers)
	p.settings.screen_shake = bool(p.settings.screen_shake)
	p.settings.resolution = clampi(int(p.settings.resolution), 0, WINDOW_RESOLUTIONS.size() - 1)
	if not p.run is String:
		p.run = ""
	return p


func _save_profile() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(profile))
	file.close()
	return true


func _apply_settings() -> void:
	var idx := AudioServer.get_bus_index("SFX")
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	for p in audio_players:
		p.bus = "SFX"
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(profile.settings.master))))
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, float(profile.settings.sfx))))


func _apply_window_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if bool(profile.settings.fullscreen):
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var res: Vector2i = WINDOW_RESOLUTIONS[clampi(int(profile.settings.resolution), 0, WINDOW_RESOLUTIONS.size() - 1)]
	DisplayServer.window_set_size(res)
	var screen: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	if usable.size.x > 0 and usable.size.y > 0:
		DisplayServer.window_set_position(usable.position + Vector2i(maxi(0, (usable.size.x - res.x) / 2),
			maxi(0, (usable.size.y - res.y) / 2)))


func _set_setting_drag(x: float) -> void:
	if setting_drag < 0 or setting_drag > 1:
		return
	var track: Rect2 = ui.setting_slider_rect(setting_drag)
	var key: String = "master" if setting_drag == 0 else "sfx"
	profile.settings[key] = clampf((x - track.position.x) / track.size.x, 0.0, 1.0)
	_apply_settings()


func _new_game() -> void:
	var kept_settings: Dictionary = profile.get("settings", {}).duplicate(true)
	profile = _default_profile()
	if not kept_settings.is_empty():
		profile.settings = kept_settings
	selected_char = 0
	menu_sel = 0
	title_confirm_new = false
	lobby_msg = ""
	_apply_settings()
	_apply_window_settings()
	_go_lobby()
	_save_profile()


func _has_progress() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	if int(profile.shards) > 0 or int(profile.runs) > 0 or not String(profile.run).is_empty():
		return true
	for lev in profile.levels:
		if int(lev) > 1:
			return true
	return false


func _request_new_game() -> void:
	# A second click confirms overwriting an existing record.
	if _has_progress() and not title_confirm_new:
		title_confirm_new = true
		_play_sfx("click", 1.05, -5.0)
		return
	_new_game()


func _read_save_from_title() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		lobby_msg = "还没有存档。先开一局新游戏吧。"
		_play_sfx("hurt", 1.4, -12.0)
		return
	profile = _load_profile()
	_apply_settings()
	_apply_window_settings()
	selected_char = int(profile.selected)
	menu_sel = selected_char
	title_confirm_new = false
	if not String(profile.run).is_empty() and _resume_saved_run():
		lobby_msg = "已读取存档，回到离开时的那间戏台。"
		_play_sfx("down", 1.0, -5.0)
		return
	_go_lobby()
	lobby_msg = "存档已读取。"
	_play_sfx("down", 1.0, -5.0)


func _lobby_pick_char(ci: int) -> void:
	selected_char = ci
	menu_sel = ci
	profile.selected = ci
	lobby_msg = ""
	_save_profile()
	_play_sfx("click", 0.94 + ci * 0.05, -4.0)


func _go_title() -> void:
	# Leaving through the pause menu stores the whole run as var_to_str text.
	state = STATE_MENU
	map_open = false
	stats_open = false
	title_confirm_new = false
	menu_focus = 0
	if not FileAccess.file_exists(SAVE_PATH):
		menu_focus = 1
	_clear_transients()
	_play_sfx("click", 0.8, -4.0)


func _go_lobby() -> void:
	state = STATE_LOBBY
	map_open = false
	stats_open = false
	lobby_panel = ""
	lobby_focus = clampi(int(profile.skills[int(selected_char)]), 0, 2)
	lobby_selecting = true
	lobby_actors.clear()
	for i in range(D.CHARS.size()):
		lobby_actors.append({
			"pos": LOBBY_SPOTS[i], "facing": Vector2(0.0, 1.0),
			"walk_t": 0.0, "moving": false,
		})
	lobby_near = ""
	camera_center = Vector2(640.0, 390.0)
	_clear_transients()
	_play_sfx("click", 0.92, -4.0)


func _lobby_step(dir: int) -> void:
	var ci: int = posmod(int(selected_char) + dir, D.CHARS.size())
	selected_char = ci
	menu_sel = ci
	profile.selected = ci
	lobby_msg = ""
	_save_profile()


func _confirm_lobby_actor() -> void:
	if not lobby_selecting:
		return
	lobby_selecting = false
	lobby_panel = ""
	var active: Dictionary = lobby_actors[int(selected_char)]
	active.pos = LOBBY_SPOTS[int(selected_char)]
	active.facing = Vector2(0.0, 1.0)
	active.moving = false
	active.walk_t = 0.0
	lobby_msg = "%s 已上场。" % D.CHARS[int(selected_char)].name
	_save_profile()
	_play_sfx("down", 1.15, -5.0)


func _lobby_interact() -> void:
	if lobby_near == "":
		return
	_lobby_open_station(lobby_near)


func _lobby_open_station(station: String) -> void:
	lobby_msg = ""
	if station == "mirror":
		lobby_panel = "mirror"
		_play_sfx("click", 1.0, -4.0)
	elif station == "wardrobe":
		lobby_panel = "wardrobe"
		lobby_focus = clampi(int(profile.skills[int(selected_char)]), 0, 2)
		_play_sfx("click", 1.0, -4.0)
	elif station == "exit":
		_start_run(selected_char)


func _level_cost(level: int) -> int:
	return int(LEVEL_COSTS[clampi(level - 1, 0, LEVEL_COSTS.size() - 1)])


func _char_level(ci: int) -> int:
	return int(profile.levels[ci])


func _equipped_skill(ci: int) -> Dictionary:
	var sets: Array = D.SKILL_SETS[D.CHARS[ci].id]
	var slot: int = int(profile.skills[ci])
	if state in [STATE_PLAY, STATE_PAUSE, STATE_REWARD, STATE_CURTAIN, STATE_DEAD] and not player.is_empty() and int(player.get("char", -1)) == ci:
		slot = int(player.get("skill_slot", slot))
	return sets[clampi(slot, 0, 2)]


func _upgrade_selected() -> void:
	var ci: int = int(selected_char)
	var lev := _char_level(ci)
	if lev >= D.MAX_CHAR_LEVEL:
		lobby_msg = "已满级"
		return
	var cost := _level_cost(lev)
	if int(profile.shards) < cost:
		lobby_msg = "碎片不足，还差 %d 枚" % (cost - int(profile.shards))
		_play_sfx("hurt", 1.4, -12.0)
		return
	profile.shards = int(profile.shards) - cost
	profile.levels[ci] = lev + 1
	var unlocked: Array = []
	for s in D.SKILL_SETS[D.CHARS[ci].id]:
		if int(s.unlock) == lev + 1:
			unlocked.append(String(s.name))
	lobby_msg = "%s 升到了 Lv.%d" % [D.CHARS[ci].name, lev + 1]
	if not unlocked.is_empty():
		lobby_msg = "%s 升到了 Lv.%d，解锁新技能「%s」！" % [D.CHARS[ci].name, lev + 1, unlocked[0]]
	_save_profile()
	_play_sfx("down", 1.2, -6.0)


func _dev_unlock_all() -> void:
	# Development shortcut: open all five actors' three skills and stock enough
	# shards for anything else the player wants to try immediately.
	for i in range(D.CHARS.size()):
		profile.levels[i] = D.MAX_CHAR_LEVEL
	profile.shards = maxi(int(profile.shards), 999)
	title_confirm_new = false
	if state == STATE_MENU:
		_go_lobby()
	lobby_msg = "已全解锁"
	_save_profile()
	_play_sfx("down", 1.25, -5.0)


func _select_skill(ci: int, slot: int) -> void:
	var def: Dictionary = D.SKILL_SETS[D.CHARS[ci].id][slot]
	if int(def.unlock) > _char_level(ci):
		lobby_msg = "「%s」要到 Lv.%d 才解锁。" % [def.name, int(def.unlock)]
		_play_sfx("hurt", 1.4, -12.0)
		return
	profile.skills[ci] = slot
	lobby_msg = "已为 %s 装备「%s」。" % [D.CHARS[ci].name, def.name]
	_save_profile()
	_play_sfx("click", 1.1, -5.0)


func _save_run_snapshot() -> void:
	if player.is_empty():
		return
	var snap := {
		"selected": selected_char, "floor_i": floor_i, "room_i": room_i,
		"night_i": night_i, "run_nights": run_nights,
		"floor_map": floor_map, "room_visited": room_visited, "room_graph": room_graph,
		"room_depth": room_depth, "room_optional": room_optional, "room_loot": room_loot,
		"mini_boss_idx": mini_boss_idx, "big_boss_idx": big_boss_idx, "map_name": map_name,
		"run_seed": run_seed, "uid_counter": uid_counter, "sim_time": sim_time,
		"player": player, "stats": stats, "run_stats": run_stats,
		"room_active": room_active, "run_shard_gain": run_shard_gain,
		"run_reward_claimed": run_reward_claimed,
		"trial_time_left": trial_time_left, "trial_running": trial_running, "trial_failed": trial_failed,
	}
	profile.run = var_to_str(snap)
	_save_profile()


func _resume_saved_run() -> bool:
	if not profile.run is String or String(profile.run).is_empty():
		return false
	var snap = str_to_var(String(profile.run))
	if not snap is Dictionary or not snap.has("player"):
		return false
	selected_char = int(snap.selected)
	floor_i = int(snap.floor_i)
	run_nights = _sanitize_run_nights(snap.get("run_nights", [0, 1, 2]))
	night_i = _night_index_at(floor_i)
	room_i = int(snap.room_i)
	floor_map = snap.floor_map
	room_visited = snap.room_visited
	room_graph = snap.room_graph
	room_depth = snap.room_depth
	room_optional = snap.room_optional
	room_loot = snap.room_loot
	mini_boss_idx = int(snap.mini_boss_idx)
	big_boss_idx = int(snap.big_boss_idx)
	map_name = String(snap.map_name)
	run_seed = int(snap.run_seed)
	uid_counter = int(snap.uid_counter)
	sim_time = float(snap.sim_time)
	player = snap.player
	if not player.has("dressing_original_skill_slot"):
		player["dressing_original_skill_slot"] = -1
	for key in ["paths", "rhythm_stack", "rhythm_t", "echo_t", "guard_cd", "guard_ready", "guard_break_seq", "dash_mark_hit", "tempest_amp", "tempest_finale", "fusillade_duration", "spark_ended",
			"jz_cap_cd", "twin_volley_seq", "twin_hit_uids", "twin_b0", "twin_b1", "twin_bloom_done", "twin_link_left", "twin_reserved", "twin_chain_len",
			"twin_expected_main", "twin_main_hits", "twin_boost_volley", "twin_bloom_enabled", "cloth_seq", "cloth_expire", "cloth_layers", "cloth_cd", "streak", "streak_last_seq"]:
		if not player.has(key):
			player[key] = {} if key == "paths" or key == "dash_mark_hit" else (2.0 if key == "fusillade_duration" else false if key in ["tempest_finale", "spark_ended", "guard_ready"] else 0.0)
	for key in ["hk_combo", "hk_combo_t", "hk_echo_t", "hk_boost", "hk_haste_t", "hk_step_t", "hk_skill_haste_t", "hk_shield", "hk_shield_t", "hk_still_guard", "hk_still_t", "hk_guard_cd", "hk_borrow", "hk_field_t", "hk_swing_t", "hk_swing_arc", "hk_swing_full", "hk_echo_power", "hk_echo_done"]:
		if not player.has(key):
			player[key] = false if key in ["hk_boost", "hk_borrow", "hk_swing_full"] else 0
	if not player.has("hk_echo_dir"):
		player["hk_echo_dir"] = Vector2.UP
	if not player.has("hk_swing_dir"):
		player["hk_swing_dir"] = Vector2.UP
	if not player.has("hk_swing_reach"):
		player["hk_swing_reach"] = float(D.WEAPONS.staff.range)
	if not player.has("hk_echo_pos"):
		player["hk_echo_pos"] = Vector2.ZERO
	stats = snap.stats
	run_stats = snap.run_stats
	if not run_stats.has("coins"):
		run_stats["coins"] = 8
	if not run_stats.has("camp_heals"):
		run_stats["camp_heals"] = 0
	run_shard_gain = int(snap.run_shard_gain)
	run_reward_claimed = bool(snap.run_reward_claimed)
	trial_time_left = float(snap.get("trial_time_left", 0.0))
	trial_running = bool(snap.get("trial_running", false))
	trial_failed = bool(snap.get("trial_failed", false))
	_build_floor_corridors()
	_build_room_hazards()
	_clear_transients()
	room_active = bool(snap.room_active)
	if room_active:
		rng.seed = run_seed + floor_i * 997 + room_i * 37 + 11
		_spawn_room()
	camera_center = _room_center(room_i)
	state = STATE_PLAY
	camp_msg = ""
	input_grace = 0.3
	lobby_msg = ""
	return true


func _settle_run(win: bool) -> void:
	if run_reward_claimed:
		return
	run_reward_claimed = true
	var gained: int = int(rng.randi_range(3, 7)) + floor_i * 2 + (2 if win else 0) + mini(2, int(int(run_stats.rooms_cleared) / 4))
	run_shard_gain = gained
	profile.shards = int(profile.shards) + gained
	profile.runs = int(profile.runs) + 1
	if win:
		profile.wins = int(profile.wins) + 1
	profile.run = ""
	lobby_msg = "本次演出结算：获得 %d 枚升级碎片。" % run_shard_gain
	_save_profile()


func _sanitize_run_nights(value) -> Array:
	if value is Array and value.size() == D.RUN_ACTS:
		var picked: Array = []
		var valid := true
		for v in value:
			var n := int(v)
			if n < 0 or n >= D.FLOORS.size() or picked.has(n):
				valid = false
				break
			picked.append(n)
		if valid:
			return picked
	return [0, 1, 2]


func _roll_run_nights() -> Array:
	var local_rng := RandomNumberGenerator.new()
	local_rng.randomize()
	var pool: Array = []
	for i in range(D.FLOORS.size()):
		pool.append(i)
	for i in range(pool.size() - 1, 0, -1):
		var j := local_rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	return pool.slice(0, D.RUN_ACTS)


func _night_index_at(act: int) -> int:
	if run_nights.size() != D.RUN_ACTS:
		run_nights = [0, 1, 2]
	return int(run_nights[clampi(act, 0, D.RUN_ACTS - 1)])


func _loading_target_act() -> int:
	return clampi(floor_i + 1, 0, D.RUN_ACTS - 1) if loading_next_floor else 0


func _ensure_loading_overlay() -> void:
	if is_instance_valid(loading_overlay):
		return
	var script = load("res://src/loading_screen.gd")
	if script == null:
		return
	loading_overlay = script.new()
	loading_overlay.name = "LoadingScene"
	loading_overlay.game = self
	loading_overlay.z_index = 120
	add_child(loading_overlay)


func _begin_loading_transition() -> void:
	loading_total = 4.35 if loading_next_floor else 4.9
	run_loading = 0.001
	_ensure_loading_overlay()
	if is_instance_valid(loading_overlay):
		loading_overlay.open(_loading_target_act(), loading_total)


func _abandon_to_lobby() -> void:
	if state == STATE_PAUSE and not profile.get("run", "").is_empty():
		pass
	var had_run: bool = not player.is_empty() and not run_reward_claimed and int(run_stats.get("rooms_cleared", 0)) > 0
	if had_run:
		_settle_run(false)
	elif not run_reward_claimed:
		run_shard_gain = 0
		profile.run = ""
		_save_profile()
	lobby_msg = "本次登场获得 %d 枚升级碎片。" % run_shard_gain
	player = {}
	enemies.clear()
	_go_lobby()


func _setup_3d_stage() -> void:
	var layer := CanvasLayer.new()
	layer.name = "StageLayer"
	layer.layer = -1
	add_child(layer)
	var container := SubViewportContainer.new()
	container.name = "Stage3D"
	container.stretch = true
	container.position = Vector2.ZERO
	container.size = Vector2(1280, 720)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(container)
	stage_view = SubViewport.new()
	stage_view.name = "StageView"
	stage_view.own_world_3d = true
	stage_view.transparent_bg = false
	stage_view.msaa_3d = Viewport.MSAA_2X
	stage_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage_view.size = Vector2i(1280, 720)
	container.add_child(stage_view)
	diorama = preload("res://src/diorama.gd").new()
	diorama.name = "Diorama"
	diorama.game = self
	stage_view.add_child(diorama)


func _make_fonts() -> void:
	var use_english: bool = I18N.lang() == I18N.LANG_EN
	f_sans = SystemFont.new()
	if use_english:
		# Latin fonts lead in English so the language switch changes the actual
		# letterforms. CJK faces stay at the end for bilingual labels and names.
		f_sans.font_names = PackedStringArray([
			"Segoe UI", "Arial", "Noto Sans", "Microsoft YaHei UI", "Microsoft YaHei", "sans-serif",
		])
	else:
		f_sans.font_names = PackedStringArray([
			"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC",
			"Source Han Sans SC", "SimHei", "sans-serif",
		])
	f_sans.font_weight = 500
	f_sans.allow_system_fallback = true
	f_display = SystemFont.new()
	if use_english:
		f_display.font_names = PackedStringArray([
			"Cambria", "Georgia", "Palatino Linotype", "Times New Roman", "Noto Serif",
			"Microsoft YaHei UI", "serif",
		])
	else:
		f_display.font_names = PackedStringArray([
			"KaiTi", "STKaiti", "Kaiti SC", "SimSun", "Songti SC", "Noto Serif CJK SC",
			"Microsoft YaHei", "serif",
		])
	f_display.font_weight = 700
	f_display.allow_system_fallback = true
	f_mono = SystemFont.new()
	f_mono.font_names = PackedStringArray([
		"Cascadia Mono", "Consolas", "JetBrains Mono", "Segoe UI", "Microsoft YaHei UI", "monospace",
	])
	f_mono.font_weight = 600
	f_mono.allow_system_fallback = true


# ---------- real CC0 sound bank (Kenney packs, see assets/sfx/CREDITS.md) ----------
const SFX_ROOT := "res://assets/sfx/kenney/"


func _build_sfx() -> void:
	for i in range(18):
		var p = AudioStreamPlayer.new()
		add_child(p)
		audio_players.append(p)
	var bank := {
		"click": ["sfx_click_1.wav", "sfx_click_2.wav", "sfx_click_3.wav", "sfx_click_4.wav"],
		"tick": ["sfx_tick_1.wav", "sfx_tick_2.wav", "sfx_tick_3.wav", "sfx_tick_4.wav"],
		"down": ["sfx_drop_1.wav", "sfx_drop_2.wav", "sfx_drop_3.wav", "sfx_drop_4.wav"],
		"clear": ["sfx_confirm_1.wav", "sfx_confirm_2.wav", "sfx_confirm_3.wav"],
		"firework": ["sfx_glass_1.wav", "sfx_glass_2.wav", "sfx_glass_3.wav"],
		"deflect": ["sfx_glass_4.wav", "sfx_glass_5.wav"],
		"bell": ["sfx_bell_1.ogg", "sfx_bell_2.ogg", "sfx_bell_3.ogg", "sfx_bell_4.ogg", "sfx_bell_5.ogg"],
		"hit": ["sfx_punch_1.ogg", "sfx_punch_2.ogg", "sfx_punch_3.ogg", "sfx_punch_4.ogg", "sfx_punch_5.ogg"],
		"hurt": ["sfx_heavy_1.ogg", "sfx_heavy_2.ogg", "sfx_heavy_3.ogg"],
		"beat": ["sfx_soft_1.ogg", "sfx_soft_2.ogg", "sfx_soft_3.ogg", "sfx_soft_4.ogg", "sfx_soft_5.ogg"],
		"swing": ["sfx_swing_1.ogg", "sfx_swing_2.ogg", "sfx_swing_3.ogg", "sfx_swing_4.ogg", "sfx_swing_5.ogg"],
		"thread": ["sfx_thread_1.ogg", "sfx_thread_2.ogg"],
		"cloth": ["sfx_cloth_1.ogg", "sfx_cloth_2.ogg", "sfx_cloth_3.ogg", "sfx_cloth_4.ogg"],
		"curtain": ["sfx_cloth_1.ogg", "sfx_cloth_2.ogg", "sfx_cloth_3.ogg", "sfx_cloth_4.ogg"],
		"skill": ["sfx_power_1.ogg", "sfx_power_2.ogg", "sfx_power_3.ogg", "sfx_power_4.ogg"],
		"dash": ["sfx_jump_1.ogg", "sfx_jump_2.ogg", "sfx_jump_3.ogg"],
		"warn": ["sfx_error_1.wav", "sfx_error_2.wav", "sfx_low_tone.ogg"],
		"boss": ["sfx_boss_1.ogg", "sfx_boss_2.ogg", "sfx_bong.wav"],
	}
	for key in bank:
		var variants: Array = []
		for file_name in bank[key]:
			var resource = load(SFX_ROOT + String(file_name))
			if resource is AudioStream:
				variants.append(resource)
			else:
				push_warning("Missing sound asset: %s" % file_name)
		if not variants.is_empty():
			sfx[key] = variants
	# 惊蛰 v1.14: the wand is a rising electric laser, and its hit is a dry
	# crack. Both are synthesized here so no flying-hat recording remains.
	if not sfx.has("wand_fire"):
		sfx["wand_fire"] = [
			_make_wave(1180.0, 3100.0, 0.095, 0.16, 0.38),
			_make_wave(1440.0, 2850.0, 0.105, 0.20, 0.36),
		]
	if not sfx.has("wand_zap"):
		sfx["wand_zap"] = [
			_make_wave(2100.0, 420.0, 0.11, 0.55, 0.30),
			_make_wave(1700.0, 380.0, 0.12, 0.50, 0.28),
		]
	# Sky bolts use a softer, lower sweep with only a trace of noise. The short
	# decay keeps three quick hits light instead of turning them into one drone.
	if not sfx.has("jz_strike"):
		sfx["jz_strike"] = [
			_make_wave(560.0, 190.0, 0.085, 0.08, 0.16),
			_make_wave(500.0, 165.0, 0.095, 0.08, 0.15),
		]


# ---------- original looping score (synthesized for LAST ENCORE) ----------
func _build_bgm() -> void:
	var file_for := {"menu": "menu_nocturne.wav", "run": "run_caper.wav", "boss": "boss_last_encore.wav"}
	for key in ["menu", "run", "boss"]:
		var loaded = load("res://assets/music/%s" % String(file_for[key]))
		if loaded is AudioStreamWAV:
			var track: AudioStreamWAV = loaded.duplicate()
			track.loop_mode = AudioStreamWAV.LOOP_FORWARD
			track.loop_begin = 0
			track.loop_end = int(round(track.get_length() * float(track.mix_rate)))
			bgm_tracks[key] = track
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "OriginalScore"
	bgm_player.bus = "SFX"
	bgm_player.volume_db = -4.0
	add_child(bgm_player)


func _bgm_wanted() -> String:
	match state:
		STATE_MENU, STATE_SETTINGS, STATE_LOBBY, STATE_VICTORY:
			return "menu"
		STATE_PLAY, STATE_PAUSE, STATE_REWARD, STATE_CURTAIN, STATE_DEAD:
			for enemy in enemies:
				if bool(enemy.get("is_boss", false)):
					return "boss"
			return "run"
	return ""


func _sync_bgm() -> void:
	var wanted := _bgm_wanted()
	if wanted == bgm_key or not bgm_tracks.has(wanted):
		return
	bgm_key = wanted
	bgm_player.stream = bgm_tracks[wanted]
	bgm_player.play()


func _make_wave(f0: float, f1: float, dur: float, noise: float, vol: float) -> AudioStreamWAV:
	var rate = 22050
	var n = int(rate * dur)
	var data = PackedByteArray()
	data.resize(n * 2)
	var phase = 0.0
	for i in range(n):
		var k = float(i) / float(n)
		var f = lerp(f0, f1, k)
		phase += TAU * f / float(rate)
		var env = pow(1.0 - k, 1.55) * min(1.0, k * 24.0)
		var v = sin(phase) * (1.0 - noise) + sfx_rng.randf_range(-1.0, 1.0) * noise
		data.encode_s16(i * 2, int(clamp(v * env * vol, -1.0, 1.0) * 32767.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream


func _play_sfx(sound: String, pitch: float = 1.0, db: float = 0.0) -> void:
	if not sfx.has(sound) or audio_players.is_empty():
		return
	var variants: Array = sfx[sound]
	if variants.is_empty():
		return
	var pick: int = sfx_rng.randi_range(0, variants.size() - 1)
	if variants.size() > 1 and pick == int(sfx_last_variant.get(sound, -1)):
		pick = (pick + 1) % variants.size()
	sfx_last_variant[sound] = pick
	var p = audio_players[sfx_cursor % audio_players.size()]
	sfx_cursor += 1
	p.stream = variants[pick]
	# Real recordings already carry their own pitch. Keep intended call-site
	# differences, but add only a tiny variation so repeated hits breathe.
	var jitter: float = 0.0
	if sound != "click" and sound != "tick":
		jitter = sfx_rng.randf_range(-0.025, 0.025)
	p.pitch_scale = clampf(pitch + jitter, 0.55, 1.8)
	p.volume_db = db
	p.play()


# ---------- input ----------
func _unhandled_input(event: InputEvent) -> void:
	if run_loading > 0.0:
		return
	if is_instance_valid(victory_cinematic) and victory_cinematic.has_method("is_running") and victory_cinematic.is_running():
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			victory_cinematic.skip_victory()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event.keycode)
	elif event is InputEventMouseMotion and state == STATE_SETTINGS and setting_drag >= 0:
		_set_setting_drag(event.position.x)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_click(event.position)
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and setting_drag >= 0:
		setting_drag = -1
		_save_profile()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if state == STATE_PLAY and not map_open and not stats_open and not _keyboard_only():
			_use_skill()


func _keyboard_only() -> bool:
	return String(profile.get("settings", {}).get("control_mode", CONTROL_MOUSE)) == CONTROL_KEYBOARD


func _key_of(action: String) -> int:
	return int(profile.get("settings", {}).get("keys", {}).get(action, DEFAULT_KEYBINDS.get(action, 0)))


func _key_action(key: int) -> String:
	for action in DEFAULT_KEYBINDS.keys():
		if _key_of(String(action)) == key:
			return String(action)
	# Keypad Enter confirms too, unless some action was bound to it explicitly.
	if key == KEY_KP_ENTER:
		return "confirm"
	return ""


func _key_name(action: String) -> String:
	return OS.get_keycode_string(_key_of(action))


func _assign_key(action: String, key: int) -> void:
	# Binding a key another action already owns swaps the two, so no action is
	# ever left without a key.
	var keys: Dictionary = profile.settings.keys
	var old: int = int(keys.get(action, DEFAULT_KEYBINDS.get(action, 0)))
	for other in DEFAULT_KEYBINDS.keys():
		if String(other) != action and int(keys.get(other, -1)) == key:
			keys[other] = old
	keys[action] = key
	_save_profile()


func _reset_keybinds() -> void:
	profile.settings.keys = DEFAULT_KEYBINDS.duplicate()
	_save_profile()


func _open_settings(from_state: int) -> void:
	settings_from = from_state
	settings_tab = 0
	settings_focus = 0
	key_capture_action = ""
	setting_drag = -1
	title_confirm_new = false
	state = STATE_SETTINGS


func _close_settings() -> void:
	setting_drag = -1
	key_capture_action = ""
	_save_profile()
	state = settings_from
	_play_sfx("click", 0.95, -5.0)


func _settings_item_count(tab: int) -> int:
	if tab == 0:
		return 4
	if tab == 1:
		return 6
	return ui.KEYBIND_ACTIONS.size() + 2


func _setting_adjust(delta: int) -> void:
	if delta == 0:
		return
	if settings_tab == 0:
		if settings_focus <= 1:
			var key: String = "master" if settings_focus == 0 else "sfx"
			profile.settings[key] = clampf(float(profile.settings[key]) + float(delta) * 0.05, 0.0, 1.0)
			_apply_settings()
			_save_profile()
			_play_sfx("click", 1.04, -8.0)
		elif settings_focus == 2:
			profile.settings.control_mode = CONTROL_MOUSE if _keyboard_only() else CONTROL_KEYBOARD
			_save_profile()
			_play_sfx("click", 1.04, -5.0)
		return
	if settings_focus == 0:
		profile.settings.damage_numbers = not bool(profile.settings.damage_numbers)
	elif settings_focus == 1:
		profile.settings.screen_shake = not bool(profile.settings.screen_shake)
	elif settings_focus == 2:
		profile.settings.fullscreen = not bool(profile.settings.fullscreen)
		_apply_window_settings()
	elif settings_focus == 3:
		var next_lang: String = "en" if String(profile.settings.get("lang", "zh")) == "zh" else "zh"
		profile.settings.lang = next_lang
		I18N.set_lang(next_lang)
		_make_fonts()
	elif settings_focus == 4:
		var count: int = WINDOW_RESOLUTIONS.size()
		profile.settings.resolution = posmod(int(profile.settings.resolution) + delta, count)
		_apply_window_settings()
	else:
		return
	_save_profile()
	_play_sfx("click", 1.04, -5.0)


func _on_settings_key(key: int) -> void:
	if not key_capture_action.is_empty():
		# Escape cancels capture; every other key becomes the new binding.
		if key != KEY_ESCAPE:
			_assign_key(key_capture_action, key)
			_play_sfx("down", 1.05, -5.0)
		key_capture_action = ""
		return
	if key in [KEY_Q, KEY_PAGEUP]:
		settings_tab = posmod(settings_tab - 1, 3)
		settings_focus = 0
		_play_sfx("click", 1.06, -8.0)
		return
	if key in [KEY_E, KEY_PAGEDOWN, KEY_TAB]:
		settings_tab = posmod(settings_tab + 1, 3)
		settings_focus = 0
		_play_sfx("click", 1.06, -8.0)
		return
	if key == KEY_ESCAPE:
		_close_settings()
		return
	var count: int = _settings_item_count(settings_tab)
	if settings_tab == 2 and settings_focus < ui.KEYBIND_ACTIONS.size() and key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		var col: int = settings_focus / 6
		var row: int = settings_focus % 6
		if key == KEY_UP:
			if row == 0:
				settings_focus = 12 if col == 0 else 13
			else:
				settings_focus = col * 6 + row - 1
		elif key == KEY_DOWN:
			if row == 5:
				settings_focus = 12 if col == 0 else 13
			else:
				settings_focus = col * 6 + row + 1
		elif key == KEY_LEFT or key == KEY_RIGHT:
			col = 1 - col
			settings_focus = col * 6 + row
		_play_sfx("tick", 1.05, -16.0)
		return
	if key == KEY_UP:
		settings_focus = posmod(settings_focus - 1, count)
		_play_sfx("tick", 1.05, -16.0)
		return
	if key == KEY_DOWN:
		settings_focus = posmod(settings_focus + 1, count)
		_play_sfx("tick", 1.05, -16.0)
		return
	if key == KEY_LEFT or key == KEY_RIGHT:
		if settings_tab == 2:
			settings_focus = 12 if key == KEY_LEFT else 13
			_play_sfx("tick", 1.05, -16.0)
			return
		_setting_adjust(-1 if key == KEY_LEFT else 1)
		return
	if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if settings_tab == 0 and settings_focus == 3:
			_close_settings()
		elif settings_tab == 1 and settings_focus == 5:
			_close_settings()
		elif settings_tab == 2:
			if settings_focus < ui.KEYBIND_ACTIONS.size():
				key_capture_action = String(ui.KEYBIND_ACTIONS[settings_focus])
				_play_sfx("click", 1.08, -6.0)
			elif settings_focus == ui.KEYBIND_ACTIONS.size():
				_reset_keybinds()
				_play_sfx("click", 1.04, -5.0)
			else:
				_close_settings()
		else:
			_setting_adjust(1)


func _stats_count() -> int:
	if player.is_empty():
		return 0
	if stats_tab == 1:
		return (player.get("trinkets", []) as Array).size()
	return (D.ACTOR_PATHS.get(int(player.char), []) as Array).size()


func _stats_set_tab(tab: int) -> void:
	stats_tab = clampi(tab, 0, 1)
	stats_focus = 0


func _stats_step(step: int) -> void:
	var count: int = _stats_count()
	stats_focus = posmod(stats_focus + step, count) if count > 0 else 0


func _stats_page_step(step: int) -> void:
	var count: int = _stats_count()
	if count <= 0:
		return
	var page: int = int(stats_focus / ui.STATS_PAGE_SIZE)
	var last_page: int = int((count - 1) / ui.STATS_PAGE_SIZE)
	stats_focus = clampi(page + step, 0, last_page) * ui.STATS_PAGE_SIZE


func _on_key(key: int) -> void:
	if state == STATE_SETTINGS:
		_on_settings_key(key)
		return
	if key == KEY_F11:
		profile.settings.fullscreen = DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
		_apply_window_settings()
		_save_profile()
		return
	if key == KEY_F8 and (state == STATE_MENU or state == STATE_LOBBY):
		_dev_unlock_all()
		return
	var act: String = _key_action(key)
	match state:
		STATE_MENU:
			if key == KEY_UP:
				_step_menu_focus(-1)
				title_confirm_new = false
				_play_sfx("tick", 1.05, -16.0)
			elif key == KEY_DOWN:
				_step_menu_focus(1)
				title_confirm_new = false
				_play_sfx("tick", 1.05, -16.0)
			elif act == "confirm" or key == KEY_ENTER or key == KEY_KP_ENTER:
				_activate_title_item(menu_focus)
			elif key == KEY_N:
				_request_new_game()
			elif key == KEY_O:
				_open_settings(STATE_MENU)
		STATE_LOBBY:
			if lobby_selecting:
				if act == "move_left" or key == KEY_LEFT:
					_lobby_step(-1)
				elif act == "move_right" or key == KEY_RIGHT:
					_lobby_step(1)
				elif act == "confirm" or act == "dash":
					_confirm_lobby_actor()
				elif act == "pause":
					_save_profile()
					_go_title()
			elif lobby_panel == "mirror":
				if act == "pause" or act == "stats":
					lobby_panel = ""
					lobby_msg = ""
				elif act == "interact":
					_upgrade_selected()
					_play_sfx("click", 1.0, -5.0)
			elif lobby_panel == "wardrobe":
				if act == "pause" or act == "stats":
					lobby_panel = ""
					lobby_msg = ""
				elif key == KEY_LEFT or act == "move_left":
					lobby_focus = posmod(lobby_focus - 1, 3)
					_play_sfx("tick", 1.05, -16.0)
				elif key == KEY_RIGHT or act == "move_right":
					lobby_focus = posmod(lobby_focus + 1, 3)
					_play_sfx("tick", 1.05, -16.0)
				elif act == "confirm" or act == "interact" or act == "dash" or key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
					_select_skill(selected_char, lobby_focus)
			elif stats_open:
				if act == "stats" or act == "pause":
					stats_open = false
					_play_sfx("click", 1.08, -6.0)
			elif act == "stats":
				stats_open = true
				_play_sfx("click", 1.08, -6.0)
			elif act == "interact":
				_lobby_interact()
			elif act == "pause":
				_save_profile()
				_go_title()
		STATE_PLAY:
			if stats_open and act not in ["stats", "pause", "map"] and (key in [KEY_LEFT, KEY_RIGHT] or act in ["move_left", "move_right"]):
				_stats_set_tab(1 - stats_tab)
			elif stats_open and act not in ["stats", "pause", "map"] and (key == KEY_UP or act == "move_up"):
				_stats_step(-1)
			elif stats_open and act not in ["stats", "pause", "map"] and (key == KEY_DOWN or act == "move_down"):
				_stats_step(1)
			elif act == "pause":
				if map_open:
					map_open = false
					input_grace = 0.12
				elif stats_open:
					stats_open = false
					input_grace = 0.12
				else:
					state = STATE_PAUSE
					pause_focus = 0
				_play_sfx("click", 0.8, -4.0)
			elif act == "map":
				map_open = not map_open
				stats_open = false
				if not map_open:
					input_grace = 0.12
				_play_sfx("click", 1.06, -6.0)
			elif act == "stats":
				stats_open = not stats_open
				if stats_open:
					_stats_set_tab(0)
				map_open = false
				input_grace = 0.12
				_play_sfx("click", 1.08, -6.0)
			elif stats_open or map_open:
				return
			elif act == "dash":
				_try_dash()
			elif act == "interact" and not map_open and not stats_open and room_i == 0 and not room_active:
				_try_rest()
			elif act == "interact" and _can_use_dressing():
				_open_event_reward()
			elif act == "interact" and portal_active:
				_use_portal()
			elif act == "skill" and not map_open and not stats_open:
				_use_skill()
		STATE_CURTAIN:
			if act == "confirm" or act == "dash":
				_advance_floor()
		STATE_PAUSE:
			if act == "pause":
				_activate_pause_item(0)
			elif key == KEY_UP:
				pause_focus = posmod(pause_focus - 1, 4)
				_play_sfx("tick", 1.05, -16.0)
			elif key == KEY_DOWN:
				pause_focus = posmod(pause_focus + 1, 4)
				_play_sfx("tick", 1.05, -16.0)
			elif act == "confirm" or key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_activate_pause_item(pause_focus)
			elif key == KEY_O:
				_open_settings(STATE_PAUSE)
			elif key == KEY_M:
				_save_run_snapshot()
				_go_title()
			elif key == KEY_L:
				_abandon_to_lobby()
		STATE_DEAD:
			if act == "confirm" or act == "dash":
				_go_lobby()
			elif act == "pause":
				_go_title()
		STATE_VICTORY:
			if act == "confirm" or act == "pause" or act == "dash":
				_go_lobby()
		STATE_REWARD:
			var option_count: int = reward.get("options", []).size()
			if option_count <= 0:
				return
			if key == KEY_LEFT or key == KEY_UP:
				reward_focus = posmod(reward_focus - 1, option_count)
				_play_sfx("tick", 1.05, -16.0)
			elif key == KEY_RIGHT or key == KEY_DOWN:
				reward_focus = posmod(reward_focus + 1, option_count)
				_play_sfx("tick", 1.05, -16.0)
			elif act == "confirm" or key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_choose_reward(reward_focus)


func _activate_title_item(item: int) -> void:
	match item:
		0:
			_read_save_from_title()
		1:
			_request_new_game()
		2:
			_open_settings(STATE_MENU)
		3:
			_save_profile()
			get_tree().quit()
		4:
			_dev_unlock_all()


func _step_menu_focus(direction: int) -> void:
	for _attempt in range(5):
		menu_focus = posmod(menu_focus + direction, 5)
		if menu_focus != 0 or FileAccess.file_exists(SAVE_PATH):
			return


func _activate_pause_item(item: int) -> void:
	match item:
		0:
			state = STATE_PLAY
			input_grace = 0.12
			_play_sfx("click", 1.0, -4.0)
		1:
			_open_settings(STATE_PAUSE)
		2:
			_save_run_snapshot()
			_go_title()
		3:
			_abandon_to_lobby()


func _on_click(pos: Vector2) -> void:
	match state:
		STATE_MENU:
			if ui.TITLE_CONTINUE.has_point(pos):
				menu_focus = 0
				_read_save_from_title()
			elif ui.TITLE_DEV.has_point(pos):
				menu_focus = 4
				_dev_unlock_all()
			elif ui.TITLE_NEW.has_point(pos):
				menu_focus = 1
				_request_new_game()
			elif ui.TITLE_SETTINGS.has_point(pos):
				menu_focus = 2
				_open_settings(STATE_MENU)
				_play_sfx("click", 1.0, -4.0)
			elif ui.TITLE_QUIT.has_point(pos):
				_save_profile()
				get_tree().quit()
			else:
				title_confirm_new = false
		STATE_LOBBY:
			if lobby_selecting:
				if ui.LOBBY_SELECT_OK.has_point(pos):
					_confirm_lobby_actor()
				else:
					for i in range(D.CHARS.size()):
						if ui.roster_rect(i).has_point(pos):
							_lobby_pick_char(i)
							break
				return
			if lobby_panel == "mirror":
				if ui.LOBBY_BACK.has_point(pos):
					lobby_panel = ""
					lobby_msg = ""
					return
				if ui.MIRROR_UPGRADE_RECT.has_point(pos) and int(profile.levels[selected_char]) < D.MAX_CHAR_LEVEL:
					_upgrade_selected()
				return
			if lobby_panel == "wardrobe":
				if ui.LOBBY_BACK.has_point(pos):
					lobby_panel = ""
					lobby_msg = ""
					return
				for i in range(D.SKILL_SETS[D.CHARS[selected_char].id].size()):
					if ui.WARDROBE_OPTION_RECTS[i].has_point(pos):
						lobby_focus = i
						_select_skill(selected_char, i)
						return
				return
			if stats_open:
				stats_open = false
				return
			for station in ui.lobby_click_rects.keys():
				if (ui.lobby_click_rects[station] as Rect2).has_point(pos):
					_lobby_open_station(String(station))
					return
			if ui.LOBBY_DEV_RECT.has_point(pos):
				_dev_unlock_all()
				return
			if ui.LOBBY_STATS_RECT.has_point(pos):
				stats_open = true
				_play_sfx("click", 1.08, -6.0)
				return
		STATE_SETTINGS:
			if key_capture_action.is_empty():
				for tab in range(ui.SETTING_TABS.size()):
					if (ui.SETTING_TABS[tab] as Rect2).has_point(pos):
						settings_tab = tab
						settings_focus = 0
						_play_sfx("click", 1.06, -8.0)
						return
			if settings_tab == 2:
				if ui.SETTING_BACK.has_point(pos):
					_close_settings()
				elif ui.KEYBIND_RESET.has_point(pos):
					settings_focus = ui.KEYBIND_ACTIONS.size()
					_reset_keybinds()
					_play_sfx("click", 1.04, -5.0)
				else:
					for i in range(ui.KEYBIND_ACTIONS.size()):
						if ui.keybind_row_rect(i).has_point(pos):
							settings_focus = i
							key_capture_action = String(ui.KEYBIND_ACTIONS[i])
							_play_sfx("click", 1.08, -6.0)
							break
				return
			if settings_tab == 0:
				for i in range(2):
					var track: Rect2 = ui.setting_slider_rect(i)
					if track.grow(14.0).has_point(pos):
						settings_focus = i
						setting_drag = i
						_set_setting_drag(pos.x)
						return
				if ui.SETTING_CONTROL.has_point(pos):
					settings_focus = 2
					_setting_adjust(1)
					return
			if settings_tab == 1:
				var buttons: Array = [ui.SETTING_DMGNUM, ui.SETTING_SHAKE, ui.SETTING_FULLSCREEN, ui.SETTING_LANG, ui.SETTING_RESOLUTION]
				for i in range(buttons.size()):
					if (buttons[i] as Rect2).has_point(pos):
						settings_focus = i
						_setting_adjust(1)
						return
			if ui.SETTING_BACK.has_point(pos):
				settings_focus = _settings_item_count(settings_tab) - 1
				_close_settings()
		STATE_REWARD:
			var options = reward.get("options", [])
			for i in range(options.size()):
				if _reward_rect(i).has_point(pos):
					reward_focus = i
					_choose_reward(i)
					return
		STATE_PLAY:
			if stats_open:
				var hit: Dictionary = ui.stats_hit(pos)
				if hit.has("tab"):
					_stats_set_tab(int(hit.tab))
				elif hit.has("focus"):
					stats_focus = int(hit.focus)
				elif hit.has("step"):
					_stats_page_step(int(hit.step))
				return
			if room_i == 0 and not room_active and not map_open and not stats_open and ui.REST_BUTTON_RECT.has_point(pos):
				_try_rest()
				return
		STATE_CURTAIN:
			if ui.CURTAIN_BUTTON.has_point(pos):
				_advance_floor()
		STATE_PAUSE:
			var pause_buttons: Array = [ui.PAUSE_RESUME, ui.PAUSE_SETTINGS, ui.PAUSE_QUIT, ui.PAUSE_ABANDON]
			for i in range(pause_buttons.size()):
				if (pause_buttons[i] as Rect2).has_point(pos):
					pause_focus = i
					_activate_pause_item(i)
					return
		STATE_DEAD:
			if ui.DEAD_BUTTON.has_point(pos):
				_go_lobby()
		STATE_VICTORY:
			if ui.VICTORY_BUTTON.has_point(pos):
				_go_lobby()


func _move_input() -> Vector2:
	var mv = Vector2.ZERO
	if Input.is_key_pressed(_key_of("move_left")) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(_key_of("move_right")) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if Input.is_key_pressed(_key_of("move_up")) or Input.is_key_pressed(KEY_UP):
		mv.y -= 1.0
	if Input.is_key_pressed(_key_of("move_down")) or Input.is_key_pressed(KEY_DOWN):
		mv.y += 1.0
	return mv.normalized() if mv.length_squared() > 0.0 else Vector2.ZERO


func _mouse() -> Vector2:
	return get_local_mouse_position()


func _aim_world() -> Vector2:
	if _keyboard_only() and not player.is_empty():
		# Pure keyboard play has no pointer target. Directional skills travel along
		# the facing set by movement; _clamped_cursor still applies each range cap.
		var facing: Vector2 = player.get("facing", Vector2.UP)
		if facing.length_squared() < 0.01:
			facing = Vector2.UP
		return player.pos + facing.normalized() * 10000.0
	# The board is now much larger than the camera. Convert the desktop mouse
	# from screen space to board space through the real 3D camera.
	if is_instance_valid(diorama) and diorama.has_method("world_from_screen"):
		return diorama.world_from_screen(get_viewport().get_mouse_position())
	return camera_center + (get_viewport().get_mouse_position() - Vector2(640.0, 360.0))


func _sync_keyboard_facing() -> void:
	if not _keyboard_only() or player.is_empty():
		return
	# Pure keyboard: the direction held for movement is also the aim. Releasing
	# every direction keeps the last facing, so J/K still work while standing.
	var mv: Vector2 = _move_input()
	if mv.length_squared() > 0.005 and float(player.get("charge_t", 0.0)) <= 0.0 and float(player.get("spark_t", 0.0)) <= 0.0:
		player.facing = mv.normalized()


func _reward_rect(i: int) -> Rect2:
	# Maxed paths retire from the offer, so two (or one) remaining cards are
	# re-centred instead of hugging the left edge of a three-card layout.
	var count: int = clampi(int(reward.get("options", []).size()), 1, 3)
	var total = float(count) * D.REWARD_CARD_W + float(count - 1) * D.REWARD_CARD_GAP
	var left = (1280.0 - total) * 0.5
	return Rect2(left + i * (D.REWARD_CARD_W + D.REWARD_CARD_GAP), D.REWARD_CARD_Y, D.REWARD_CARD_W, D.REWARD_CARD_H)


# ---------- run & room lifecycle ----------
func _clear_transients() -> void:
	enemies.clear()
	p_bullets.clear()
	e_bullets.clear()
	enemy_fx.clear()
	boss_ultimate.clear()
	choir_persistent.clear()
	queen_stage_state.clear()
	zones.clear()
	waves.clear()
	rings.clear()
	slashes.clear()
	particles.clear()
	floaters.clear()
	flairs.clear()
	ground_cracks.clear()
	ground_debris.clear()
	reward = {}
	screen_flash = 0.0


func _start_run(ci: int) -> void:
	if run_loading > 0.0 or state == STATE_PLAY:
		return
	selected_char = ci
	run_nights = _roll_run_nights()
	loading_next_floor = false
	# 新一局从 00:00 起读：过场在 _begin_run 之前播放，上一局的用时不能串进来。
	run_stats["time"] = 0.0
	_begin_loading_transition()
	_play_sfx("click", 0.9, -5.0)


func _begin_run(ci: int) -> void:
	selected_char = ci
	profile.selected = ci
	profile.run = ""
	run_reward_claimed = false
	run_shard_gain = 0
	stats = {"edge": 0, "guile": 0, "poise": 0}
	run_stats = {
		"kills": 0, "attacks": 0, "damage_dealt": 0.0, "time": 0.0,
		"rooms_cleared": 0, "scrolls": 0, "paths_taken": 0, "hits_taken": 0, "boss_kills": 0, "coins": 8, "camp_heals": 0,
	}
	camp_msg = ""
	hit_stop = 0.0
	camera_shake = 0.0
	hit_chain = 0
	best_hit_chain = 0
	hit_chain_t = 0.0
	hit_chain_flash = 0.0
	sim_time = 0.0
	uid_counter = 0
	run_seed = int(Time.get_ticks_usec()) % 999983 + 17
	_clear_transients()
	player = {}
	player = _make_player(ci)
	floor_i = 0
	room_i = 0
	_enter_floor(0)
	_go_lobby_silent_for_run()


func _go_lobby_silent_for_run() -> void:
	# Keeps the lobby exit sound out of the first frame of a run.
	_save_profile()


func _make_player(ci: int) -> Dictionary:
	var c = D.CHARS[ci]
	var lv := _char_level(ci)
	return {
		"char": ci, "pos": Vector2(640.0, 570.0), "radius": 15.0,
		"facing": Vector2(0.0, -1.0), "weapon": c.weapon,
		"max_hp": _max_hp_for_stats(), "hp": _max_hp_for_stats(), "attack_cd": 0.0, "skill_cd": 0.0,
		"skill_cd_max": _skill_cd(c), "dash_cd": 0.0, "dash_t": 0.0,
		"dash_dir": Vector2(0.0, -1.0), "iframe": 0.0, "walk_t": 0.0, "moving": false,
		"attack_seq": 0, "flash": 0.0, "second_wind": false, "alive": true,
		"skill_id": _equipped_skill(ci).id, "skill_slot": int(profile.skills[ci]), "meta_level": lv,
		"dressing_original_skill_slot": -1,
		"encore_t": 0.0, "encore_tick": 0.0, "encore_cycle": 0,
		"charge_t": 0.0, "charge_dir": Vector2.UP, "charge_hit": {},
		"spark_t": 0.0, "spark_dir": Vector2.UP, "spark_hit": {}, "spark_dmg": 0.0, "spark_fx_t": 0.0,
		"tempest_t": 0.0, "tempest_tick": 0.0, "tempest_rate": 0.62,
		"curtain_seq": -1, "curtain_last_uid": -1,
		"fusillade_t": 0.0, "fusillade_tick": 0.0, "fusillade_aim": Vector2.UP, "fusillade_no": 0, "fusillade_duration": 2.0,
		"tune_dmg": 1.0, "tune_rate": 1.0, "tune_knock": 1.0,
		"paths": {}, "trinkets": [], "rhythm_stack": 0, "rhythm_t": 0.0, "echo_t": 0.0,
		"guard_cd": 0.0, "dash_mark_hit": {}, "tempest_amp": 0, "tempest_finale": false,
		"spark_ended": false,
		"guard_ready": false, "guard_break_seq": 0,
		"bell_stun_t": 0.0,
		"silk_slow_t": 0.0,
		"lava_burn_t": 0.0, "lava_burn_tick": 0.0, "lava_fx_t": 0.0,
		"jz_cap_cd": 0.0,
		"twin_volley_seq": -1, "twin_hit_uids": {}, "twin_b0": -1, "twin_b1": -1,
		"twin_bloom_done": false, "twin_link_left": 0, "twin_reserved": {}, "twin_chain_len": 0,
		"twin_expected_main": 0, "twin_main_hits": 0, "twin_boost_volley": false, "twin_bloom_enabled": false,
		"cloth_seq": -1, "cloth_expire": 0.0, "cloth_layers": 0, "cloth_cd": 0.0,
		"streak": 0, "streak_last_seq": -1,
		"hk_combo": 0, "hk_combo_t": 0.0, "hk_echo_t": 0.0, "hk_echo_dir": Vector2.UP,
		"hk_boost": false, "hk_haste_t": 0.0, "hk_step_t": 0.0,
		"hk_shield": 0.0, "hk_shield_t": 0.0, "hk_guard_cd": 0.0, "hk_borrow": false,
		"hk_still_guard": false, "hk_still_t": 0.0,
		"hk_field_t": 0.0, "hk_swing_t": 0.0, "hk_swing_arc": 0.0, "hk_swing_reach": 148.0, "hk_swing_full": false,
		"hk_swing_dir": Vector2.UP,
		"hk_echo_power": 0.0, "hk_echo_pos": Vector2.ZERO, "hk_skill_haste_t": 0.0, "hk_echo_done": true,
	}


func _enter_floor(fi: int) -> void:
	# A borrowed skill lasts until the next night, including after saving and resuming.
	var original_slot: int = int(player.get("dressing_original_skill_slot", -1))
	if fi > floor_i and original_slot >= 0:
		var ci: int = int(player.char)
		player.skill_slot = original_slot
		player.skill_id = String(D.SKILL_SETS[D.CHARS[ci].id][original_slot].id)
		player.dressing_original_skill_slot = -1
		player.skill_cd = 0.0
		player.skill_cd_max = _skill_cd(D.CHARS[ci])
	floor_i = fi
	night_i = _night_index_at(floor_i)
	hit_stop = 0.0
	camera_shake = 0.0
	hit_chain = 0
	hit_chain_t = 0.0
	hit_chain_flash = 0.0
	portal_active = false
	room_i = 0
	run_stats["camp_heals"] = 0
	camp_msg = ""
	map_open = false
	stats_open = false
	rng.seed = run_seed + fi * 7013 + 5
	floor_map = _generate_floor_map()
	# 必须在 floor_map 正式赋值之后再摆机关：旧顺序在生成途中就调用，读到的
	# 还是上一层的房间表，导致普通房几乎刷不出柱子/地刺。
	_build_room_hazards()
	_build_floor_corridors()
	room_visited.clear()
	player.second_wind = _is_actor("xiang")
	player.pos = _room_center(0) + Vector2(0.0, 152.0)
	player.facing = Vector2(0.0, -1.0)
	player.dash_t = 0.0
	player.dash_cd = 0.0
	player.iframe = 0.0
	player.bell_stun_t = 0.0
	player.spark_t = 0.0
	player.tempest_t = 0.0
	player.tempest_tick = 0.0
	player.fusillade_t = 0.0
	player.fusillade_tick = 0.0
	player.curtain_seq = -1
	player.jz_cap_cd = 0.0
	player.twin_volley_seq = -1
	player.twin_hit_uids = {}
	player.twin_b0 = -1
	player.twin_b1 = -1
	player.twin_bloom_done = false
	player.twin_link_left = 0
	player.twin_reserved = {}
	player.twin_chain_len = 0
	player.twin_expected_main = 0
	player.twin_main_hits = 0
	player.twin_boost_volley = false
	player.twin_bloom_enabled = false
	player.cloth_seq = -1
	player.cloth_expire = 0.0
	player.cloth_layers = 0
	player.cloth_cd = 0.0
	player.streak = 0
	player.streak_last_seq = -1
	for key in ["hk_combo", "hk_combo_t", "hk_echo_t", "hk_haste_t", "hk_step_t", "hk_skill_haste_t", "hk_shield", "hk_shield_t", "hk_guard_cd", "hk_field_t", "hk_swing_t", "hk_echo_power"]:
		player[key] = 0.0
	player.hk_still_guard = false
	player.hk_still_t = 0.0
	player.hk_boost = false
	player.hk_borrow = false
	player.hk_swing_full = false
	player.hk_echo_done = true
	player.hk_guard_cd = 8.0
	camera_center = _room_center(0)
	_enter_room(0, Vector2i.ZERO, true)


func _generate_floor_map() -> Array:
	var layouts: Array = D.FOUNDRY_LAYOUTS if night_i == 6 else D.FLOOR_LAYOUTS
	var layout: Dictionary = layouts[rng.randi_range(0, layouts.size() - 1)]
	map_name = String(layout.name)
	var rows: Array = layout.rows
	var start_cell := Vector2i.ZERO
	var cells: Array = []
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			if row[x] == "S":
				start_cell = Vector2i(x, y)
	for y in range(rows.size()):
		var row2: String = rows[y]
		for x in range(row2.length()):
			if row2[x] == "#":
				cells.append(Vector2i(x, y))
	cells.push_front(start_cell)
	var lookup: Dictionary = {}
	for i in range(cells.size()):
		lookup[cells[i]] = i
	room_graph.clear()
	for i in range(cells.size()):
		room_graph[i] = []
	for i in range(cells.size()):
		for off in [Vector2i(1, 0), Vector2i(0, 1)]:
			var j: int = int(lookup.get(cells[i] + off, -1))
			if j >= 0:
				room_graph[i].append(j)
				room_graph[j].append(i)
	room_depth = _bfs_rooms(0)
	big_boss_idx = 0
	var far: int = -1
	for i in range(cells.size()):
		if int(room_depth.get(i, 0)) > far:
			far = int(room_depth.get(i, 0))
			big_boss_idx = i
	var from_end = _bfs_rooms(big_boss_idx)
	mini_boss_idx = 0
	var center_score: int = -1
	for i in range(1, cells.size()):
		if i == big_boss_idx:
			continue
		var score: int = mini(int(room_depth.get(i, 0)), int(from_end.get(i, 0)))
		if score > center_score:
			center_score = score
			mini_boss_idx = i
	room_optional.clear()
	for i in range(cells.size()):
		room_optional[i] = i != 0 and i != big_boss_idx and i != mini_boss_idx and _rooms_connected_without(i)
	room_loot.clear()
	for i in range(cells.size()):
		if i == mini_boss_idx or i == big_boss_idx:
			# 戏路只由头目战给出：一夜两次选择，三夜共六次，凑不满九幕。
			room_loot[i] = "path"
		else:
			room_loot[i] = "none"
	# 每夜四间特殊房：道具间、茶寮、化妆间与排练室。优先放进可选支路，
	# 让绕远路有回报；支路不够时依次补进普通房。
	var branches: Array = []
	var flats: Array = []
	for i in range(cells.size()):
		if i == 0 or i == mini_boss_idx or i == big_boss_idx:
			continue
		if bool(room_optional.get(i, false)):
			branches.append(i)
		else:
			flats.append(i)
	for kind in ["trinket", "shop", "event", "trial"]:
		var special_pool: Array = branches if not branches.is_empty() else flats
		if special_pool.is_empty():
			break
		var pick: int = int(special_pool[rng.randi_range(0, special_pool.size() - 1)])
		special_pool.erase(pick)
		room_loot[pick] = String(kind)
	for i in range(cells.size()):
		if String(room_loot[i]) != "none":
			continue
		# 只有三分之一的普通房间有调音奖励；其余房间清场后直接开门。
		if i != 0 and int(room_depth.get(i, 0)) % 3 == 0:
			room_loot[i] = "weapon"
	return cells


func _build_room_hazards() -> void:
	# Each room rolls its own layout: the number of columns / spike plates and
	# their positions both change, while a side RNG still keeps a saved run
	# stable when it is reopened. Nothing is placed in the outer margin, so a
	# prop always has meaningful walk-around space instead of hugging a wall.
	room_pillars.clear()
	room_spikes.clear()
	room_lava.clear()
	var hr = RandomNumberGenerator.new()
	hr.seed = run_seed + floor_i * 7919 + 313
	for ri in range(floor_map.size()):
		var rr: Rect2 = _room_rect(ri)
		var c: Vector2 = rr.get_center()
		if ri == big_boss_idx:
			# 每一夜的场主房保证四根柱子；前后两排的间距与高低随本夜种子
			# 变化，仍然避开边缘和中心走位区，每场都能借柱拆招。
			var wide_top: bool = hr.randf() < 0.5
			var wide_x: float = rr.size.x * hr.randf_range(0.285, 0.33)
			var tight_x: float = rr.size.x * hr.randf_range(0.19, 0.235)
			var top_x: float = wide_x if wide_top else tight_x
			var bottom_x: float = tight_x if wide_top else wide_x
			var top_y: float = rr.size.y * hr.randf_range(-0.205, -0.165)
			var bottom_y: float = rr.size.y * hr.randf_range(0.135, 0.185)
			var flip: float = -1.0 if hr.randf() < 0.5 else 1.0
			room_pillars[ri] = [
				{"pos": c + Vector2(-top_x * flip, top_y), "radius": 44.0},
				{"pos": c + Vector2(top_x * flip, top_y), "radius": 44.0},
				{"pos": c + Vector2(-bottom_x * flip, bottom_y), "radius": 44.0},
				{"pos": c + Vector2(bottom_x * flip, bottom_y), "radius": 44.0},
			]
			continue
		if ri == 0 or ri == mini_boss_idx:
			continue
		var roll: float = hr.randf()
		var pcount := 0
		var scount := 0
		if roll < 0.34:
			pcount = hr.randi_range(1, 3)
		elif roll < 0.70:
			scount = hr.randi_range(1, 3)
		else:
			pcount = hr.randi_range(1, 2)
			scount = hr.randi_range(1, 2)
		var placed: Array = []
		if pcount > 0:
			var pillars: Array = []
			for j in range(pcount):
				var pr: float = hr.randf_range(42.0, 48.0)
				var pp := _room_hazard_pos(rr, pr, placed, hr)
				var item := {"pos": pp, "radius": pr}
				pillars.append(item)
				placed.append(item)
			room_pillars[ri] = pillars
		if scount > 0:
			var plates: Array = []
			for j in range(scount):
				var sr: float = hr.randf_range(46.0, 52.0)
				var sp := _room_hazard_pos(rr, sr, placed, hr)
				var spike := {"pos": sp, "radius": sr, "phase": hr.randf() * 3.4, "hit_stamp": -1}
				plates.append(spike)
				placed.append(spike)
			room_spikes[ri] = plates
	# 熔金歌剧院独有的熔岩地砖：直接改写原 7×7 地板网格里的 2–3 连格，
	# 不是另摆一个圆形机关。只出现在普通战斗房，避开入口、头目房、后台
	# 与事件房，也不会生成在柱子或地刺脚下。
	if night_i == 6:
		for ri in range(floor_map.size()):
			if ri == 0 or ri == mini_boss_idx or ri == big_boss_idx:
				continue
			if String(room_loot.get(ri, "none")) in ["event", "event_used"]:
				continue
			var lr: Rect2 = _room_rect(ri)
			var lroll: float = hr.randf()
			var lava_count: int = 1 if lroll < 0.48 else (2 if lroll < 0.80 else 0)
			if lava_count <= 0:
				continue
			var blocked: Array = room_pillars.get(ri, []) + room_spikes.get(ri, [])
			var used: Dictionary = {}
			var fields: Array = []
			for j in range(lava_count):
				var cells: Array = []
				var start_cell := Vector2i(-1, -1)
				for attempt in range(90):
					var cc: int = hr.randi_range(1, 5)
					var cr: int = hr.randi_range(1, 5)
					var key: int = cr * 7 + cc
					# The middle column and row are the direct lanes from every
					# possible corridor mouth to the room centre. Lava never enters
					# this cross, so tiles cannot seal a door or split the room.
					if used.has(key) or cc == 3 or cr == 3:
						continue
					var tr := Rect2(lr.position.x + float(cc) * lr.size.x / 7.0, lr.position.y + float(cr) * lr.size.y / 7.0, lr.size.x / 7.0, lr.size.y / 7.0)
					if not _lava_tile_blocked(tr, blocked):
						start_cell = Vector2i(cc, cr)
						break
				if start_cell.x < 0:
					continue
				cells.append(start_cell)
				used[start_cell.y * 7 + start_cell.x] = true
				var target_len: int = hr.randi_range(2, 3)
				var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
				var grow_dir: Vector2i = dirs[hr.randi_range(0, dirs.size() - 1)]
				for grow_i in range(1, target_len):
					var cur_cell: Vector2i = cells[cells.size() - 1]
					var next_cell: Vector2i = cur_cell + grow_dir
					if next_cell.x < 0 or next_cell.x >= 7 or next_cell.y < 0 or next_cell.y >= 7 or used.has(next_cell.y * 7 + next_cell.x):
						break
					if next_cell.x == 3 or next_cell.y == 3:
						break
					var nr := Rect2(lr.position.x + float(next_cell.x) * lr.size.x / 7.0, lr.position.y + float(next_cell.y) * lr.size.y / 7.0, lr.size.x / 7.0, lr.size.y / 7.0)
					if _lava_tile_blocked(nr, blocked):
						break
					cells.append(next_cell)
					used[next_cell.y * 7 + next_cell.x] = true
				var tile_rects: Array = []
				for cell in cells:
					tile_rects.append(Rect2(lr.position.x + float(cell.x) * lr.size.x / 7.0, lr.position.y + float(cell.y) * lr.size.y / 7.0, lr.size.x / 7.0, lr.size.y / 7.0))
				fields.append({"tiles": tile_rects, "phase": hr.randf() * TAU, "seed": hr.randi_range(1, 999999)})
			room_lava[ri] = fields
	# Keep the dressing mirror and its interaction area clear of stage hazards.
	for ri in range(floor_map.size()):
		if String(room_loot.get(ri, "none")) not in ["event", "event_used"]:
			continue
		var center: Vector2 = _room_center(ri)
		for key in ["room_pillars", "room_spikes"]:
			var hazards: Array = room_pillars.get(ri, []) if key == "room_pillars" else room_spikes.get(ri, [])
			for item in hazards.duplicate():
				if center.distance_to(Vector2(item.pos)) < float(item.radius) + DRESSING_RANGE:
					hazards.erase(item)


func _room_hazard_pos(rr: Rect2, radius: float, placed: Array, hr: RandomNumberGenerator) -> Vector2:
	# Rejection sampling in a generously inset field. The props themselves must
	# keep at least ~100 px of free floor between their collider and the wall.
	var c: Vector2 = rr.get_center()
	var x0: float = rr.position.x + radius + 112.0
	var x1: float = rr.end.x - radius - 112.0
	var y0: float = rr.position.y + radius + 104.0
	var y1: float = rr.end.y - radius - 104.0
	for attempt in range(160):
		var p := Vector2(hr.randf_range(x0, x1), hr.randf_range(y0, y1))
		# Keep the shared entrance lane friendly: no prop sitting on the
		# default arrival point, and keep a clear path around the room centre.
		if p.distance_to(c + Vector2(0.0, 152.0)) < radius + 72.0:
			continue
		var clear := true
		for item in placed:
			if p.distance_to(item.pos) < radius + float(item.radius) + 70.0:
				clear = false
				break
		if clear:
			return p
	# Practically unreachable, but keeps the generator total and deterministic.
	var fallbacks: Array = [
		c + Vector2(-rr.size.x * 0.29, -rr.size.y * 0.16),
		c + Vector2(rr.size.x * 0.30, rr.size.y * 0.13),
		c + Vector2(rr.size.x * 0.30, -rr.size.y * 0.19),
		c + Vector2(-rr.size.x * 0.24, rr.size.y * 0.20),
	]
	for fp in fallbacks:
		var ok := true
		for item in placed:
			if fp.distance_to(item.pos) < radius + float(item.radius) + 40.0:
				ok = false
				break
		if ok:
			return fp
	return c


func _lava_tile_blocked(tile: Rect2, blockers: Array) -> bool:
	for item in blockers:
		var bp: Vector2 = item.pos
		var nearest := Vector2(clampf(bp.x, tile.position.x, tile.end.x), clampf(bp.y, tile.position.y, tile.end.y))
		if nearest.distance_to(bp) <= float(item.radius) + 26.0:
			return true
	return false


func _bfs_rooms(source: int, blocked: int = -1) -> Dictionary:
	var dist: Dictionary = {source: 0}
	var queue: Array = [source]
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in room_graph.get(cur, []):
			if int(nb) == blocked or dist.has(nb):
				continue
			dist[int(nb)] = int(dist[cur]) + 1
			queue.append(int(nb))
	return dist


func _rooms_connected_without(blocked: int) -> bool:
	var seen: Dictionary = {0: true}
	var queue: Array = [0]
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in room_graph.get(cur, []):
			if int(nb) == blocked or seen.has(nb):
				continue
			seen[int(nb)] = true
			queue.append(int(nb))
	return seen.has(big_boss_idx)


func _room_rect(ri: int) -> Rect2:
	if ri < 0 or ri >= floor_map.size():
		return Rect2()
	var cell: Vector2i = floor_map[ri]
	return Rect2(ARENA.position + Vector2(cell.x * CELL_W, cell.y * CELL_H), ARENA.size)


func _room_center(ri: int) -> Vector2:
	return _room_rect(ri).get_center()


func _build_floor_corridors() -> void:
	floor_corridors.clear()
	for i in range(floor_map.size()):
		for j in room_graph.get(i, []):
			if int(j) <= i:
				continue
			var a: Rect2 = _room_rect(i)
			var b: Rect2 = _room_rect(int(j))
			var delta: Vector2i = floor_map[int(j)] - floor_map[i]
			var rect := Rect2()
			if delta.x == 1:
				rect = Rect2(a.end.x - 12.0, a.get_center().y - CORRIDOR_HALF, b.position.x - a.end.x + 24.0, CORRIDOR_HALF * 2.0)
			elif delta.y == 1:
				rect = Rect2(a.get_center().x - CORRIDOR_HALF, a.end.y - 12.0, CORRIDOR_HALF * 2.0, b.position.y - a.end.y + 24.0)
			if rect.size.x > 0.0:
				floor_corridors.append({"a": i, "b": int(j), "dir": delta, "rect": rect})


func _walkable(p: Vector2, radius: float = 0.0) -> bool:
	# A cleared room plus the real connecting passages are one continuous floor.
	for rect in _walk_rects(radius):
		if Rect2(rect).has_point(p):
			return true
	return false


func _walk_rects(radius: float) -> Array:
	# While a fight is live the room is sealed. Once it is cleared, every
	# adjoining passage up to the next room's inner threshold can be walked.
	var rects: Array = [_room_rect(room_i).grow(-radius)]
	if room_active or pending_clear_reward or not reward.is_empty():
		return rects
	var here: Rect2 = _room_rect(room_i)
	var half: float = CORRIDOR_HALF - radius
	for co in floor_corridors:
		var other: int = -1
		if int(co.a) == room_i:
			other = int(co.b)
		elif int(co.b) == room_i:
			other = int(co.a)
		else:
			continue
		var there: Rect2 = _room_rect(other)
		var delta: Vector2 = there.get_center() - here.get_center()
		if absf(delta.x) > absf(delta.y):
			var x0: float = (here.end.x if delta.x > 0.0 else there.end.x) - radius - 6.0
			var x1: float = (there.position.x if delta.x > 0.0 else here.position.x) + radius + 6.0
			rects.append(Rect2(x0, here.get_center().y - half, x1 - x0, half * 2.0))
		else:
			var y0: float = (here.end.y if delta.y > 0.0 else there.end.y) - radius - 6.0
			var y1: float = (there.position.y if delta.y > 0.0 else here.position.y) + radius + 6.0
			rects.append(Rect2(here.get_center().x - half, y0, half * 2.0, y1 - y0))
	return rects


func _project_to_walk_rects(p: Vector2, rects: Array) -> Vector2:
	# Project onto the nearest point of the union. It lets movement slide along
	# passage walls and around door jambs without ever stepping into the void.
	var best: Vector2 = p
	var best_d: float = INF
	for item in rects:
		var rect: Rect2 = item
		var q := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
		var d: float = p.distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = q
	return best


func _constrain_player(candidate: Vector2) -> Vector2:
	var r: float = float(player.radius)
	if floor_map.is_empty():
		return candidate
	var rects: Array = _walk_rects(r)
	var out: Vector2 = _project_to_walk_rects(candidate, rects)
	for pass_i in range(3):
		out = _push_out_pillars(out, r)
		if not _walkable(out, r):
			out = _project_to_walk_rects(out, rects)
	return out


func _push_out_pillars(pp: Vector2, pr: float) -> Vector2:
	var out := pp
	for ri in range(floor_map.size()):
		for pillar in room_pillars.get(ri, []):
			var delta: Vector2 = out - pillar.pos
			var min_d: float = float(pillar.radius) + pr
			if delta.length_squared() < min_d * min_d:
				if delta.length_squared() < 0.01:
					delta = Vector2.DOWN
				out = pillar.pos + delta.normalized() * min_d
	return out


func _pillar_segment_hit(a: Vector2, b: Vector2, extra_radius: float) -> Dictionary:
	# Swept circle-vs-pillar test for the frame's travel segment. Checking only
	# the end point lets a fast shot tunnel through a column between frames.
	var d: Vector2 = b - a
	var aa: float = d.dot(d)
	for pillar in room_pillars.get(room_i, []):
		var rr: float = float(pillar.radius) + extra_radius
		var f: Vector2 = a - pillar.pos
		var cc: float = f.dot(f) - rr * rr
		if cc <= 0.0:
			return {"pos": a}
		if aa < 0.0001:
			continue
		var half_b: float = f.dot(d)
		var disc: float = half_b * half_b - aa * cc
		if disc < 0.0:
			continue
		var t: float = (-half_b - sqrt(disc)) / aa
		if t >= 0.0 and t <= 1.0:
			return {"pos": a + d * t}
	return {}


func _enemy_clamp(p: Vector2, r: float) -> Vector2:
	var out: Vector2 = _arena_clamp(p, r)
	for pass_i in range(2):
		out = _push_out_pillars(out, r)
		out = _arena_clamp(out, r)
	return out


## All physical doorways of the current room.  Doors stay shut while enemies live.
func _room_links() -> Array:
	var links: Array = []
	if floor_map.is_empty():
		return links
	for n in room_graph.get(room_i, []):
		var delta: Vector2i = floor_map[n] - floor_map[room_i]
		links.append({"idx": n, "dir": Vector2i(signi(delta.x), signi(delta.y)), "locked": room_active})
	return links


func _door_arrival(travel_dir: Vector2i) -> Vector2:
	# 相对房间左上角的落点；_enter_room 会再加上本房间的 rect.position。
	var half: Vector2 = ARENA.size * 0.5
	if travel_dir == Vector2i(0, -1):
		return Vector2(half.x, ARENA.size.y - 82.0)
	if travel_dir == Vector2i(0, 1):
		return Vector2(half.x, 104.0)
	if travel_dir == Vector2i(1, 0):
		return Vector2(86.0, half.y)
	return Vector2(ARENA.size.x - 86.0, half.y)


func _walked_into_room() -> Dictionary:
	# Crossing is a real walk: only once the player's feet enter the next
	# room's interior does that room become current. The passage itself keeps
	# the same position, camera and physics — no teleport across the doorway.
	if room_active or pending_clear_reward or not reward.is_empty():
		return {}
	var r: float = float(player.radius)
	for i in range(floor_map.size()):
		if i == room_i or not _room_rect(i).grow(-r).has_point(player.pos):
			continue
		var delta: Vector2i = floor_map[i] - floor_map[room_i]
		return {"idx": i, "dir": Vector2i(signi(delta.x), signi(delta.y))}
	return {}


func _enter_room(ri: int, travel_dir: Vector2i = Vector2i.ZERO, keep_position: bool = false) -> void:
	var first_visit: bool = not room_visited.has(ri)
	room_i = ri
	room_visited[ri] = true
	state = STATE_PLAY
	map_open = false
	stats_open = false
	door_armed = false
	camp_msg = ""
	var room_kind: String = String(room_loot.get(ri, "none"))
	room_active = first_visit and ri != 0
	pending_clear_reward = false
	clear_wait = 0.0
	trial_running = false
	trial_time_left = 0.0
	trial_failed = false
	input_grace = 0.24
	_clear_transients()
	if not keep_position:
		if travel_dir != Vector2i.ZERO:
			player.pos = _room_rect(ri).position + _door_arrival(travel_dir)
			player.facing = Vector2(travel_dir)
		else:
			player.pos = _room_center(ri) + Vector2(0.0, 152.0)
			player.facing = Vector2(0.0, -1.0)
		camera_center = _room_center(ri)
	player.attack_cd = 0.0
	player.skill_cd = 0.0
	player.skill_cd_max = _skill_cd(D.CHARS[player.char])
	player.dash_cd = 0.0
	player.dash_t = 0.0
	player.iframe = 0.35
	player.flash = 0.0
	rng.seed = run_seed + floor_i * 997 + room_i * 37 + 11
	if first_visit and room_active:
		_spawn_room()
		if room_kind == "trial":
			trial_running = true
			trial_time_left = TRIAL_TIME_LIMIT
		_add_ring(player.pos, 18.0, 88.0, D.FLOORS[night_i].accent, 0.38, 2.5)
		# 每间新戏台只生效一次的杂物。
		player.playbill_ready = true
		player.mask_ready = true
		if _has_trinket("candy"):
			_heal(8.0)
			_add_ring(player.pos, 8.0, 52.0, D.POISE_COLOR, 0.28, 2.2)
	_play_sfx("click", 0.82, -8.0)
const REST_BASE_COST := 8
const REST_COST_STEP := 7
const REST_HEAL_RATIO := 0.35
const TRIAL_TIME_LIMIT := 20.0
const DRESSING_RANGE := 76.0
const ROOM_CLEAR_COINS := 1
const MINI_CLEAR_COINS := 3
const BIG_CLEAR_COINS := 5
const TRINKET_DROP_CHANCE := 0.22
# Enemy attack recovery. Dash and silk already cost commitment; the other
# openers end sooner, especially after a sandbag has landed or a mirror dropped.
const SANDBAG_LEAP_TIME := 0.34
const SANDBAG_IMPACT_TIME := 0.14
const SANDBAG_RECOVER_TIME := 0.45
const MIRROR_RECOVER_TIME := 0.72
const DANCER_RECOVER_TIME := 0.80
const SILK_HOOK_REST_TIME := 1.15
const SILK_MISS_REST_TIME := 0.85
const SPIKE_PUSH_TIME := 0.34
const SPIKE_PUSH_SPEED := 320.0
const LAVA_BURN_DURATION := 2.4
const LAVA_TICK_INTERVAL := 0.55
const LAVA_TICK_DAMAGE := 3.0
const LAVA_FX_INTERVAL := 0.11


func _rest_pos() -> Vector2:
	# Inside room zero, away from the player's entrance and the four exits.
	return _room_center(0) + Vector2(-205.0, 2.0)


func _dressing_pos() -> Vector2:
	return _room_center(room_i)


func _can_use_dressing() -> bool:
	return state == STATE_PLAY and not map_open and not stats_open and not player.is_empty() \
		and not room_active and not pending_clear_reward and not floor_map.is_empty() \
		and String(room_loot.get(room_i, "none")) == "event" \
		and Vector2(player.pos).distance_to(_dressing_pos()) <= DRESSING_RANGE


func _rest_cost() -> int:
	if _has_trinket("teapot") and int(run_stats.get("camp_heals", 0)) == 0:
		return 0
	return REST_BASE_COST + REST_COST_STEP * int(run_stats.get("camp_heals", 0))


func _try_rest() -> bool:
	# Room zero is safe and remains walkable. Rest is optional: step up to the
	# tea urn and press E (or click the prompt); costs rise for that night.
	if state != STATE_PLAY or room_i != 0 or room_active or map_open or stats_open or player.is_empty():
		return false
	if float(player.hp) >= float(player.max_hp) - 0.5:
		camp_msg = "生命已满，不必修整"
		_play_sfx("tick", 0.9, -8.0)
		return false
	var cost: int = _rest_cost()
	var coins: int = int(run_stats.get("coins", 0))
	if coins < cost:
		camp_msg = "彩筹不足，还差 %d" % (cost - coins)
		_play_sfx("tick", 0.9, -8.0)
		return false
	var before_hp: float = float(player.hp)
	run_stats.coins = coins - cost
	run_stats["camp_heals"] = int(run_stats.get("camp_heals", 0)) + 1
	# 茶案只把已经丢掉的体力慢慢补回来，按损失量回复，不在满血时凭空加最大生命。
	_heal((float(player.max_hp) - before_hp) * REST_HEAL_RATIO)
	var restored: int = int(round(float(player.hp) - before_hp))
	camp_msg = "热茶修整：生命 +%d  ·  下一次 %d 彩筹" % [restored, _rest_cost()]
	_add_ring(player.pos, 18.0, 92.0, D.POISE_COLOR, 0.5, 2.4)
	_burst(player.pos + Vector2(0, -24), D.GOLD, 10, 120.0, 0.55, 2.6)
	_play_sfx("down", 1.0, -4.0)
	queue_redraw()
	return true


func _advance_floor() -> void:
	if state != STATE_CURTAIN:
		return
	if floor_i < D.RUN_ACTS - 1:
		_play_sfx("click", 1.1, -4.0)
		loading_next_floor = true
		_begin_loading_transition()
	else:
		state = STATE_VICTORY
		_begin_victory_sequence()


func _ensure_victory_cinematic() -> void:
	if is_instance_valid(victory_cinematic):
		return
	var script = load("res://src/victory_cinematic.gd")
	if script == null:
		return
	victory_cinematic = script.new()
	victory_cinematic.name = "VictoryCinematic"
	victory_cinematic.game = self
	victory_cinematic.z_index = 140
	add_child(victory_cinematic)


func _begin_victory_sequence() -> void:
	_settle_run(true)
	input_grace = 0.0
	screen_flash = 1.0
	flash_color = D.GOLD
	victory_cinematic_done = false
	_ensure_victory_cinematic()
	if is_instance_valid(victory_cinematic) and victory_cinematic.has_method("play_victory"):
		victory_cinematic.play_victory()
	else:
		victory_cinematic_done = true


func _use_portal() -> void:
	if not portal_active or player.pos.distance_to(portal_pos) > 76.0:
		return
	if portal_done:
		portal_active = false
		state = STATE_VICTORY
		_begin_victory_sequence()
		_play_sfx("clear", 0.85, 0.0)
	else:
		_burst(portal_pos, D.GOLD, 40, 420.0, 0.8, 3.4)
		_play_sfx("down", 1.2, -3.0)
		portal_active = false
		loading_next_floor = true
		_begin_loading_transition()


# ---------- reward generation ----------
func _make_reward(kind: String, cleared_room: int) -> void:
	reward_focus = 0
	if kind == "trinket":
		_open_trinket_reward("play")
		return
	if kind == "shop":
		_open_shop_reward()
		return
	if kind == "event":
		_open_event_reward()
		return
	if kind == "trial":
		_open_trinket_reward("play", "排练室", "排练通过，挑一件后台杂物")
		return
	var f = D.FLOORS[night_i]
	var path_options: Array = []
	if kind != "weapon":
		for p in D.ACTOR_PATHS.get(int(player.char), []):
			var rank: int = _path_rank(String(p.id))
			if rank >= 3:
				continue
			var tier: Dictionary = p.levels[rank]
			path_options.append({
				"kind": "path", "path_id": String(p.id), "next": rank + 1,
				"glyph": String(p.glyph), "title": String(p.name), "tier": String(tier.name),
				"desc": String(tier.desc), "color": p.color, "tag": "第 %d 幕  ·  %s" % [rank + 1, String(tier.name)],
			})
	if kind != "weapon" and not path_options.is_empty():
		var eyebrow = "专属戏路"
		var title = "下一幕，往哪儿演？"
		var subtitle = "%s  ·  三条戏路，选一条继续" % String(D.CHARS[player.char].name)
		var after = "play"
		if cleared_room == mini_boss_idx:
			eyebrow = "暖场小胜"
			subtitle = "%s  ·  已回复 20%% 生命" % String(D.CHARS[player.char].name)
		elif cleared_room == big_boss_idx:
			eyebrow = "大幕暂落"
			subtitle = "%s  ·  已回复 30%% 生命" % String(D.CHARS[player.char].name)
			if floor_i < D.RUN_ACTS - 1:
				after = "curtain"
			else:
				after = "victory"
				eyebrow = "终场谢幕"
		reward = {"type": "path", "eyebrow": eyebrow, "title": title, "subtitle": subtitle, "options": path_options, "after": after}
		state = STATE_REWARD
		_play_sfx("clear", 1.0, -4.0)
		return
	if kind == "weapon" or path_options.is_empty():
		# Every actor has one signature instrument. Reward rooms tune that
		# instrument instead of replacing it with somebody else's gimmick.
		var wk = D.WEAPONS[player.weapon]
		reward = {
			"type": "weapon",
			"eyebrow": "专属武器调音",
			"title": "给武器调个音",
			"subtitle": "%s  ·  三选一" % String(wk.name),
			"options": [
				{"kind": "tune", "glyph": "重", "title": "加一层重响", "tag": "调音 · 伤害",
					"desc": "把武器的共鸣调厚。\n今夜所有普攻都更有分量。", "stats": "所有专属武器伤害 +15%", "color": D.GOLD, "add_dmg": 0.15},
				{"kind": "tune", "glyph": "疾", "title": "再催紧半拍", "tag": "调音 · 攻速",
					"desc": "把拍子催得更紧。\n每一次出手都更早到来。", "stats": "所有专属武器攻击间隔 -12%", "color": D.GUILE_COLOR, "rate_mult": 0.88},
				{"kind": "tune", "glyph": "退", "title": "让退场更响", "tag": "调音 · 击退",
					"desc": "让余响把观众推出危险区。\n顺便坐下喘口气。", "stats": "所有普攻击退 +25%  ·  恢复 16 生命",
					"color": D.POISE_COLOR, "add_knock": 0.25, "heal": 16.0},
			],
			"after": "play",
		}
		if kind != "weapon":
			reward.subtitle = "%s  ·  三条戏路已满" % String(wk.name)
	state = STATE_REWARD
	_play_sfx("clear", 1.0, -4.0)


func _trinket_offers(count: int) -> Array:
	# 只抽还没有的杂物，抽满三件为止；三件以内直接给全部剩余。
	var owned: Array = player.get("trinkets", [])
	var pool: Array = []
	for t in D.TRINKETS:
		if not owned.has(String(t.id)):
			pool.append(t)
	var offers: Array = []
	while offers.size() < count and not pool.is_empty():
		var idx: int = rng.randi_range(0, pool.size() - 1)
		offers.append(pool[idx])
		pool.remove_at(idx)
	return offers


func _open_trinket_reward(after: String, source: String = "道具间", heading: String = "挑一件后台杂物") -> void:
	reward_focus = 0
	var options: Array = []
	for t in _trinket_offers(3):
		options.append({
			"kind": "trinket", "trinket_id": String(t.id), "glyph": String(t.glyph),
			"title": String(t.name), "tag": String(t.tag), "desc": String(t.desc),
			"stats": "获得后立刻生效  ·  只在本轮演出有效", "color": t.color,
		})
	if options.is_empty():
		# 杂物已经拿全：改成一次武器调音，奖励不会空转。
		_make_reward("weapon", 0)
		return
	reward = {
		"type": "trinket", "eyebrow": source, "title": heading,
		"subtitle": "%s  ·  三选一  ·  只在本轮生效" % String(D.CHARS[player.char].name),
		"options": options, "after": after,
	}
	state = STATE_REWARD
	_play_sfx("clear", 1.0, -4.0)


func _open_shop_reward() -> void:
	reward_focus = 0
	reward = {
		"type": "shop", "eyebrow": "茶寮", "title": "落座，喝碗茶",
		"subtitle": "花彩筹换点东西  ·  只能挑一样",
		"options": [
			{"kind": "shop_heal", "glyph": "茶", "title": "一壶浓茶", "tag": "茶寮 · 回复",
				"desc": "坐下把气喘匀。\n回复已损失生命的 40%。", "stats": "花费 3 彩筹",
				"cost": 3, "heal_ratio": 0.40, "color": D.POISE_COLOR},
			{"kind": "shop_trinket", "glyph": "杂", "title": "挑一件杂物", "tag": "茶寮 · 杂物",
				"desc": "掌柜从柜底翻出三件旧物，\n任你挑一件带走。", "stats": "花费 6 彩筹",
				"cost": 6, "color": D.GOLD},
			{"kind": "leave", "glyph": "走", "title": "不买了，赶场", "tag": "茶寮 · 离开",
				"desc": "把彩筹留给下一壶茶。\n什么都不买，直接离开。", "stats": "不花费彩筹",
				"color": D.MUTED},
		],
		"after": "play",
	}
	state = STATE_REWARD
	_play_sfx("clear", 1.0, -4.0)


func _open_event_reward() -> void:
	reward_focus = 0
	var options: Array = []
	var can_path: bool = _has_event_path_offer()
	var can_swap: bool = not _skill_swap_options().is_empty()
	if can_path:
		options.append({"kind": "event_path", "glyph": "戏", "title": "排演一幕戏路", "tag": "化妆间 · 捷径",
				"desc": "免费排演一幕专属戏路。\n从尚未演满的戏路中选择。", "stats": "免费  ·  戏路推进一幕",
				"color": D.GOLD})
	if can_swap:
		options.append({"kind": "event_skill", "glyph": "换", "title": "换一套技能", "tag": "化妆间 · 换装",
				"desc": "提前试用另一套主动技能。\n下一夜恢复换装前的技能。", "stats": "不花费彩筹  ·  本夜有效",
				"color": D.GUILE_COLOR})
	options.append({"kind": "event_leave", "glyph": "走", "title": "离开化妆间", "tag": "化妆间 · 离开",
		"desc": "收好戏服，继续赶场。", "stats": "不花费彩筹", "color": D.MUTED})
	var subtitle := "只挑一条小路带走  ·  也可以空手离场"
	if not can_path and not can_swap:
		subtitle = "目前没有可用的选项，可以直接离开"
	reward = {
		"type": "event", "eyebrow": "化妆间", "title": "镜前，做个小决定",
		"subtitle": subtitle, "options": options,
		"after": "play",
	}
	state = STATE_REWARD
	_play_sfx("clear", 1.0, -4.0)


func _has_event_path_offer() -> bool:
	for p in D.ACTOR_PATHS.get(int(player.char), []):
		if _path_rank(String(p.id)) < 3:
			return true
	return false


func _skill_swap_options() -> Array:
	var ci: int = int(player.char)
	var sets: Array = D.SKILL_SETS[D.CHARS[ci].id]
	var current: int = clampi(int(player.get("skill_slot", profile.skills[ci])), 0, sets.size() - 1)
	var options: Array = []
	for slot in range(sets.size()):
		if slot == current:
			continue
		var def: Dictionary = sets[slot]
		var unlock_label: String = "永久已解锁" if int(def.unlock) <= _char_level(ci) else "Lv.%d 永久解锁" % int(def.unlock)
		options.append({
			"kind": "skill_swap", "slot": slot, "glyph": "换", "title": String(def.name),
			"tag": "本夜试用  ·  %s" % unlock_label, "desc": String(def.line),
			"stats": "替换当前主动技能  ·  冷却 %.1f 秒" % float(def.cd), "color": D.CHARS[ci].accent,
		})
	return options

func _open_skill_swap_reward(after: String = "play") -> bool:
	reward_focus = 0
	var ci: int = int(player.char)
	var sets: Array = D.SKILL_SETS[D.CHARS[ci].id]
	var current: int = clampi(int(player.get("skill_slot", profile.skills[ci])), 0, sets.size() - 1)
	var options: Array = _skill_swap_options()
	if options.is_empty():
		return false
	options.append({"kind": "event_back", "glyph": "走", "title": "返回化妆间", "tag": "化妆间 · 离开",
		"desc": "收好戏服，重新选择。", "stats": "不花费彩筹", "color": D.MUTED})
	reward = {
		"type": "event", "eyebrow": "化妆间", "title": "挑一套新架势",
		"subtitle": "本夜试用，下一夜恢复  ·  当前：%s" % String(sets[current].name),
		"options": options, "after": after,
	}
	state = STATE_REWARD
	_play_sfx("cloth", 1.15, -8.0)
	return true


func _take_trinket(id: String) -> void:
	var def: Dictionary = D.trinket(id)
	if def.is_empty():
		return
	var owned: Array = player.get("trinkets", [])
	if not owned.has(id):
		owned.append(id)
	player["trinkets"] = owned
	var col: Color = def.color
	_add_float(player.pos + Vector2(0.0, -52.0), "获得杂物  ·  " + String(def.name), col, 19, 1.1)
	_add_ring(player.pos, 16.0, 120.0, col, 0.5, 3.6)
	_burst(player.pos, col.lightened(0.2), 22, 300.0, 0.66, 3.0)
	screen_flash = maxf(screen_flash, 0.5)
	flash_color = col
	_play_sfx("skill", 1.05, -5.0)


func _trinket_spotlight() -> void:
	# 失灵的追光：闪步落地的聚光一炸，灼伤并短暂眩晕身边的敌人。
	var at: Vector2 = player.pos
	var radius: float = 118.0
	_add_ring(at, 14.0, radius, D.GUILE_COLOR.lightened(0.22), 0.34, 3.6)
	_add_ring(at, 4.0, radius * 0.62, D.CREAM, 0.26, 2.0)
	_burst(at, D.GUILE_COLOR.lightened(0.25), 14, 260.0, 0.36, 2.6)
	screen_flash = maxf(screen_flash, 0.22)
	flash_color = D.GUILE_COLOR
	var dmg: float = 16.0 + _weapon_damage(_weapon()) * 0.35
	for e in enemies.duplicate():
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(at) <= radius + e.radius:
			if _damage_enemy(e, dmg, D.GUILE_COLOR.lightened(0.2), false, false) > 0.0:
				_apply_stun(e, 0.3)
	_play_sfx("tick", 1.2, -8.0)


func _choose_reward(index: int) -> void:
	if state != STATE_REWARD:
		return
	var options = reward.get("options", [])
	if index < 0 or index >= options.size():
		return
	var opt = options[index]
	var after = reward.get("after", "play")
	match opt.kind:
		"weapon":
			player.weapon = opt.id
			var w = D.WEAPONS[player.weapon]
			_add_float(player.pos + Vector2(0, -42), w.name, w.color, 20, 1.15)
			_play_sfx("down", 1.05, -4.0)
		"heal":
			_heal(opt.amount)
			_play_sfx("down", 0.8, -5.0)
		"tune":
			player.tune_dmg = float(player.get("tune_dmg", 1.0)) + float(opt.get("add_dmg", 0.0))
			player.tune_rate = float(player.get("tune_rate", 1.0)) * float(opt.get("rate_mult", 1.0))
			player.tune_knock = float(player.get("tune_knock", 1.0)) + float(opt.get("add_knock", 0.0))
			if float(opt.get("heal", 0.0)) > 0.0:
				_heal(float(opt.heal))
			_add_float(player.pos + Vector2(0.0, -44.0), "调音生效  ·  " + String(opt.title), D.GOLD, 18, 1.05)
			_play_sfx("beat", 1.15, -5.0)
		"path":
			_apply_path(opt)
		"scroll":
			_apply_scroll(opt.stat)
		"trinket":
			_take_trinket(String(opt.trinket_id))
		"shop_heal":
			var heal_cost: int = int(opt.get("cost", 0))
			if int(run_stats.get("coins", 0)) < heal_cost:
				_add_float(player.pos + Vector2(0.0, -50.0), "彩筹不足，还差 %d" % (heal_cost - int(run_stats.get("coins", 0))), D.ROSE, 16, 0.9)
				_play_sfx("tick", 0.9, -8.0)
				return
			run_stats.coins = int(run_stats.get("coins", 0)) - heal_cost
			_heal((float(player.max_hp) - float(player.hp)) * float(opt.get("heal_ratio", 0.4)))
			_add_float(player.pos + Vector2(0.0, -50.0), "一壶浓茶", D.POISE_COLOR.lightened(0.15), 17, 0.75)
			_add_ring(player.pos, 12.0, 76.0, D.POISE_COLOR, 0.36, 2.6)
			_play_sfx("down", 0.95, -4.0)
		"shop_trinket":
			var tr_cost: int = int(opt.get("cost", 0))
			if int(run_stats.get("coins", 0)) < tr_cost:
				_add_float(player.pos + Vector2(0.0, -50.0), "彩筹不足，还差 %d" % (tr_cost - int(run_stats.get("coins", 0))), D.ROSE, 16, 0.9)
				_play_sfx("tick", 0.9, -8.0)
				return
			run_stats.coins = int(run_stats.get("coins", 0)) - tr_cost
			_play_sfx("click", 1.08, -5.0)
			_open_trinket_reward(after)
			return
		"event_path":
			if not _has_event_path_offer():
				reward.subtitle = "三条戏路都已演满  ·  改换一套技能吧"
				_play_sfx("tick", 0.9, -8.0)
				return
			room_loot[room_i] = "event_used"
			_play_sfx("click", 1.08, -5.0)
			_make_reward("scroll", room_i)
			return
		"event_skill":
			if not _open_skill_swap_reward(after):
				_play_sfx("tick", 0.9, -8.0)
			return
		"event_back":
			_open_event_reward()
			return
		"skill_swap":
			var ci: int = int(player.char)
			if int(player.get("dressing_original_skill_slot", -1)) < 0:
				player.dressing_original_skill_slot = int(player.skill_slot)
			player.skill_slot = clampi(int(opt.slot), 0, 2)
			var new_skill: Dictionary = _equipped_skill(ci)
			player.skill_id = String(new_skill.id)
			player.skill_cd = 0.0
			player.skill_cd_max = _skill_cd(D.CHARS[ci])
			room_loot[room_i] = "event_used"
			_add_float(player.pos + Vector2(0.0, -46.0), "换装  ·  " + String(new_skill.name), D.CHARS[ci].accent, 18, 1.0)
			_add_ring(player.pos, 12.0, 82.0, D.CHARS[ci].accent, 0.34, 2.6)
			_play_sfx("cloth", 1.15, -7.0)
		"event_leave":
			_play_sfx("click", 0.95, -5.0)
		"leave":
			_play_sfx("click", 0.95, -5.0)
	reward = {}
	if after == "curtain" or after == "victory":
		# Boss defeated, act not necessarily over: a portal appears at the
		# room's centre. Optional rooms remain reachable for backtracking.
		portal_active = true
		portal_done = after == "victory"
		portal_pos = _room_center(room_i)
		player.pos = portal_pos + Vector2(0.0, 116.0)
		player.facing = Vector2.UP
		state = STATE_PLAY
		input_grace = 0.22
		screen_flash = 0.9
		flash_color = D.GOLD
		_add_ring(portal_pos, 12.0, 190.0, D.GOLD, 0.7, 5.0)
		_burst(portal_pos, D.GOLD, 32, 320.0, 0.9, 3.4)
		_play_sfx("clear", 0.85, -1.0)
	else:
		# Stay in the room you just cleared.  Doors are open now: walk through
		# the lit doorway to enter the next room (or backtrack freely).
		state = STATE_PLAY
		input_grace = 0.22
		door_armed = false
		_add_float(player.pos + Vector2(0, -48), "门禁已解除", D.GOLD, 18, 1.05)
		_play_sfx("click", 1.08, -8.0)


func _apply_scroll(stat: String) -> void:
	stats[stat] += 1
	run_stats.scrolls += 1
	var old_max = player.max_hp
	var new_max = _max_hp_for_stats()
	player.max_hp = new_max
	var gain = max(0.0, new_max - old_max)
	player.hp = min(new_max, player.hp + gain)
	var sc = D.SCROLLS[stat]
	_add_float(player.pos + Vector2(0, -44), "%s · %s +1" % [sc.name, sc.title], sc.color, 20, 1.15)
	_add_ring(player.pos, 20.0, 120.0, sc.color, 0.4, 3.0)
	_burst(player.pos, sc.color, 18, 260.0, 0.65, 3.0)
	_play_sfx("down", 1.0, -4.0)


## Cast-table lookup by actor id for shared data such as accent colours.
func _actor_def(id: String) -> Dictionary:
	for c in D.CHARS:
		if String(c.id) == id:
			return c
	return D.CHARS[0]


## Stable identity check for the actor in play. Actor-specific code keys off
## D.CHARS[i].id instead of a numeric index so the cast table can be reordered
## or extended without touching combat code.
func _is_actor(id: String) -> bool:
	return not player.is_empty() and String(D.CHARS[int(player.char)].id) == id


## True while the current run owns this backstage trinket (see D.TRINKETS).
func _has_trinket(id: String) -> bool:
	return not player.is_empty() and (player.get("trinkets", []) as Array).has(id)


func _path_rank(id: String) -> int:
	if player.is_empty():
		return 0
	return int(player.get("paths", {}).get(id, 0))


func _apply_path(opt: Dictionary) -> void:
	var id: String = String(opt.path_id)
	var rank: int = _path_rank(id)
	if rank >= 3:
		return
	if not player.has("paths"):
		player.paths = {}
	player.paths[id] = rank + 1
	run_stats.paths_taken = int(run_stats.get("paths_taken", 0)) + 1
	var col: Color = opt.color
	_add_float(player.pos + Vector2(0.0, -46.0), "第%d幕 · %s" % [rank + 1, String(opt.tier)], col, 21, 1.2)
	_add_ring(player.pos, 20.0, 136.0, col, 0.48, 3.6)
	_burst(player.pos, col.lightened(0.12), 24, 310.0, 0.7, 3.2)
	player.skill_cd = maxf(0.0, player.skill_cd - 1.2)
	_play_sfx("down", 1.05, -4.0)


func _add_rhythm(layers: int = 1) -> void:
	player.rhythm_stack = mini(6, int(player.get("rhythm_stack", 0)) + layers)
	player.rhythm_t = 2.5


# ---------- 回刻：三刻回响、时刃余拍、石台与护拍 ----------
func _huike_mark(e: Dictionary) -> void:
	if player.is_empty() or not _is_actor("huike") or e.dead or e.hp <= 0.0:
		return
	e["hk_marks"] = mini(3, int(e.get("hk_marks", 0)) + 1)
	e["hk_mark_t"] = 5.0
	if int(e.hk_marks) < 3:
		return
	e["hk_marks"] = 0
	e["hk_mark_t"] = 0.0
	var accent: Color = _actor_def("huike").accent
	var at: Vector2 = e.pos
	_add_ring(at, 10.0, float(e.radius) + 64.0, D.GUILE_COLOR.lightened(0.16), 0.28, 3.0)
	_add_ring(at, 4.0, float(e.radius) + 38.0, accent, 0.24, 2.4)
	_burst(at, D.GUILE_COLOR.lightened(0.24), 14, 260.0, 0.38, 2.7)
	_flair("clock", at, player.facing.angle() + anim_time * 2.2, D.GUILE_COLOR.lightened(0.2), 56.0, 0.34)
	_add_float(player.pos + Vector2(0.0, -44.0), "三刻回响！", accent, 17, 0.65)
	_play_sfx("tick", 1.52, -8.0)
	_play_sfx("bell", 1.34, -17.0)
	player.hk_haste_t = maxf(float(player.get("hk_haste_t", 0.0)), 2.0)
	var e_uid: int = int(e.uid)
	var bonus: float = 24.0 + _weapon_damage(_weapon()) * 0.55
	if not e.dead and e.hp > 0.0:
		_damage_enemy(e, bonus, accent, false, false)
	_add_ring(player.pos, 12.0, 48.0, accent, 0.2, 2.5)


func _huike_afterimage() -> void:
	if player.is_empty() or not _is_actor("huike"):
		return
	var at: Vector2 = player.get("hk_echo_pos", player.pos)
	var aim: Vector2 = player.get("hk_echo_dir", Vector2.UP)
	if aim.length_squared() < 0.01:
		aim = Vector2.UP
	aim = aim.normalized()
	var reach: float = 172.0 * 1.10
	var arc: float = 1.58 * 0.96
	var col: Color = D.GUILE_COLOR.lightened(0.18)
	_add_slash(at, aim.angle(), reach, arc, col, 0.24)
	_add_ring(at + aim * 48.0, 16.0, 92.0, col, 0.2, 2.4)
	var hit_any := false
	for e in enemies.duplicate():
		if e.dead or e.hp <= 0.0:
			continue
		if not _in_cone(e.pos, e.radius, at, aim, reach, arc):
			continue
		hit_any = true
		var before: float = e.hp
		_damage_enemy(e, float(player.get("hk_echo_power", 0.0)), col, true, false)
		if e.dead or e.hp <= 0.0:
			continue
		_knock(e, (e.pos - at).normalized(), 120.0)
		_huike_mark(e)
		if _path_rank("hk_tempo") >= 3:
			player.skill_cd = maxf(0.0, float(player.skill_cd) - 0.45)
			if not e.dead and e.hp > 0.0:
				_huike_mark(e)
		_burst(e.pos, col, 5, 170.0, 0.22, 2.2)
	if hit_any:
		_play_sfx("swing", 1.3, -15.0)


func _huike_cast_rewind(aim: Vector2, wd: float, sp: float) -> void:
	var dir: Vector2 = aim.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	p_bullets.append({
		"kind": "chrono", "vis": "chrono", "pos": player.pos + dir * 26.0,
		"vel": dir * 684.0, "damage": (20.0 + wd * 0.85) * sp, "radius": 16.0 * REWIND_SIZE,
		"knock": 110.0, "color": D.GOLD.lightened(0.13), "base_color": D.GOLD.lightened(0.13),
		"hit_ids": {}, "hits_left": 99, "life": 2.6, "age": 0.0,
		"returning": false, "dwelling": false, "dwell_t": 0.0, "dwell_duration": 0.36,
		"hit_counts": {}, "rot": dir.angle(), "spin": 8.0,
		"range_left": 360.0, "return_speed": 765.0, "return_mult": 1.4,
		"return_slow": 1.25, "turn_pulse": 0.0,
	})
	_add_ring(player.pos, 12.0 * REWIND_SIZE, 52.0 * REWIND_SIZE, D.GUILE_COLOR.lightened(0.15), 0.22, 2.8)
	_burst(player.pos + dir * 24.0, D.GUILE_COLOR.lightened(0.22), 7, 180.0, 0.24, 2.3)
	_play_sfx("swing", 1.18, -13.0)


func _huike_cast_field(aim: Vector2, wd: float, sp: float) -> void:
	var target: Vector2 = _clamped_cursor(250.0, 70.0)
	# “停格石台”不造成任何伤害：只负责延迟定身、自护盾与给时刃附着余韵。
	zones.append({
		"kind": "hk_field", "pos": target, "radius": 112.0, "life": 1.66, "max_life": 1.66,
		"delay": 1.30, "age": 0.0, "spin": 0.0, "triggered": false,
		"color": D.GUILE_COLOR.lightened(0.12), "tick": 0.0, "tick_rate": 1.0,
	})
	_add_ring(target, 20.0, 128.0, D.GUILE_COLOR.lightened(0.1), 0.38, 3.2)
	_burst(target, D.GUILE_COLOR.lightened(0.22), 12, 180.0, 0.42, 2.4)
	_add_float(target + Vector2(0.0, -34.0), "停格", D.CREAM, 16, 0.72)
	_play_sfx("tick", 0.82, -12.0)


func _huike_cast_step() -> void:
	var from_pos: Vector2 = player.pos
	var target: Vector2 = _clamped_cursor(260.0, 30.0)
	if target.distance_to(from_pos) < 36.0:
		target = _constrain_player(from_pos + player.facing.normalized() * 230.0)
	var travel: Vector2 = target - from_pos
	var col: Color = _actor_def("huike").accent
	player.pos = target
	player.iframe = maxf(player.iframe, 0.30)
	player.dash_t = 0.0
	player.hk_boost = true
	player.hk_skill_haste_t = 1.5
	if _path_rank("hk_flow") >= 2:
		player.hk_step_t = 2.0
	for k in range(1, 5):
		var at: Vector2 = from_pos.lerp(target, float(k) / 4.0)
		_flair("clock", at, travel.angle(), D.GUILE_COLOR.lightened(0.24 - 0.03 * float(k)), 34.0 - 3.0 * float(k), 0.30)
		_add_ring(at, 6.0, 36.0, col, 0.18, 2.2)
	_add_slash(from_pos, travel.angle(), 98.0, 1.55, col.lightened(0.1), 0.26)
	_add_slash(target, travel.angle() + PI, 150.0, 2.35, D.GUILE_COLOR.lightened(0.18), 0.24)
	_burst(from_pos, col, 9, 190.0, 0.26, 2.4)
	_burst(target, D.GUILE_COLOR.lightened(0.2), 14, 250.0, 0.34, 2.6)
	_add_float(player.pos + Vector2(0.0, -44.0), "抢拍！", col.lightened(0.12), 16, 0.48)
	_play_sfx("dash", 1.34, -9.0)


func _update_hk_field(z: Dictionary, dt: float) -> void:
	z.life -= dt
	z.age = float(z.get("age", 0.0)) + dt
	z.spin += dt * 1.8
	if not bool(z.get("triggered", false)) and z.age >= float(z.get("delay", 1.30)):
		z.triggered = true
		z.life = 0.36
		z.max_life = 0.36
		var col: Color = z.color
		_add_ring(z.pos, 30.0, float(z.radius) + 24.0, col, 0.36, 4.6)
		_add_ring(z.pos, 12.0, float(z.radius) * 0.72, D.GOLD.lightened(0.12), 0.28, 3.0)
		_burst(z.pos, col, 20, 290.0, 0.46, 3.0)
		_flair("finale", z.pos, z.spin, col, float(z.radius) + 14.0, 0.46)
		screen_flash = maxf(screen_flash, 0.24)
		flash_color = col
		_play_sfx("bell", 0.74, -9.0)
		var frozen: int = 0
		for e in enemies.duplicate():
			if e.dead or e.hp <= 0.0:
				continue
			if e.pos.distance_to(z.pos) <= float(z.radius) + float(e.radius):
				_apply_stun(e, 0.95)
				_huike_mark(e)
				_burst(e.pos, col.lightened(0.15), 6, 160.0, 0.3, 2.2)
				frozen += 1
		# 石台只立一面“挡一次”的护盾，与护拍戏路那面耐久盾分开记账。
		# 它不依赖命中数，空放也稳定获得；若没挨打，2.5 秒后自行消散。
		player.hk_still_guard = true
		player.hk_still_t = 2.5
		player.hk_field_t = maxf(float(player.get("hk_field_t", 0.0)), 4.0)
		_add_ring(player.pos, 8.0, 54.0, D.GUILE_COLOR.lightened(0.15), 0.28, 3.0)
		_add_float(player.pos + Vector2(0.0, -46.0), "石台护盾 · 一击即碎", col.lightened(0.12), 15, 0.7)
	if z.life <= 0.0:
		_burst(z.pos, z.color, 8, 150.0, 0.26, 2.1)


func _huike_break_shield() -> void:
	var at: Vector2 = player.pos
	var rank: int = _path_rank("hk_guard")
	var col: Color = D.GUILE_COLOR.lightened(0.16)
	_add_ring(at, 12.0, 62.0 if rank < 3 else 146.0, col, 0.26, 3.2)
	_burst(at, col, 9 if rank < 3 else 15, 220.0, 0.32, 2.4)
	_play_sfx("tick", 0.85, -9.0)
	if rank >= 3:
		var wd: float = _weapon_damage(_weapon())
		for e in enemies.duplicate():
			if e.dead or e.hp <= 0.0:
				continue
			if e.pos.distance_to(at) <= 142.0 + float(e.radius):
				_damage_enemy(e, wd * 0.6, col, false, false)
				if e.dead or e.hp <= 0.0:
					continue
				_knock(e, (e.pos - at).normalized(), 280.0)
				e.slow_t = maxf(e.slow_t, 0.8)
				_burst(e.pos, col, 5, 170.0, 0.25, 2.2)


func _nearest_unhit(b: Dictionary, from_e: Dictionary, max_range: float = 430.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_range * max_range
	for e in enemies:
		if e.dead or e.hp <= 0.0 or e.uid == from_e.uid or b.hit_ids.has(e.uid):
			continue
		var d: float = e.pos.distance_squared_to(from_e.pos)
		if d < best_d:
			best_d = d
			best = e
	return best


func _inside_rain(who) -> bool:
	# 敌人传字典，玩家传 Vector2；两种调用都按同一个 110 半径的彩屑区结算。
	var at: Vector2 = who.pos if who is Dictionary else who
	var body: float = float(who.get("radius", 0.0)) if who is Dictionary else 0.0
	for z in zones:
		if (z.kind == "confetti" and not bool(z.get("hostile", false)) or z.kind == "petal_screen") and at.distance_to(z.pos) <= float(z.radius) + body:
			return true
	return false


func _in_knot(e: Dictionary) -> bool:
	for z in zones:
		if z.kind == "knot" and e.pos.distance_to(z.pos) <= float(z.radius) + e.radius:
			return true
	return false


func _spawn_knot(at: Vector2, power: float) -> void:
	zones.append({
		"kind": "knot", "pos": at, "radius": 78.0, "life": 2.0, "max_life": 2.0,
		"tick": 0.0, "tick_rate": 1.0, "spin": 0.0, "triggered": false,
		"color": D.POISE_COLOR, "power": power * 0.55,
	})
	_add_ring(at, 8.0, 82.0, D.POISE_COLOR, 0.26, 2.6)
	_burst(at, D.POISE_COLOR, 10, 170.0, 0.36, 2.2)


func _heavy_echo(e: Dictionary, hit_dmg: float, dir: Vector2) -> void:
	var accent: int = _path_rank("ati_accent")
	if accent >= 2:
		for other in enemies.duplicate():
			if other.dead or other.hp <= 0.0 or other.uid == e.uid:
				continue
			if other.pos.distance_to(e.pos) <= 110.0 + other.radius:
				var d: Vector2 = (other.pos - e.pos).normalized()
				if d.length_squared() < 0.01:
					d = dir
				_damage_enemy(other, hit_dmg * 0.4, D.GOLD, false, false)
				_knock(other, d, 170.0)
		_add_ring(e.pos, 16.0, 122.0, D.GOLD, 0.26, 3.4)
		_burst(e.pos, D.GOLD, 12, 250.0, 0.34, 2.6)
	if accent >= 3:
		for side in [-1.0, 1.0]:
			_spawn_player_bullet(_weapon(), dir.angle() + side * 0.95, _weapon_damage(_weapon()) * 0.55)
			var wb = p_bullets[p_bullets.size() - 1]
			wb.pos = e.pos + Vector2.from_angle(float(wb.rot)) * 16.0
			wb.color = D.GOLD.lightened(0.1)


func _spark_end_ring() -> void:
	var at: Vector2 = player.pos
	var c: Dictionary = _actor_def("jingzhe")
	var dmg: float = (28.0 + _weapon_damage(_weapon()) * 0.9) * 0.7
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(at) <= 132.0 + e.radius:
			_damage_enemy(e, dmg, c.accent, false, false)
			_apply_stun(e, 0.25)
			_knock(e, (e.pos - at).normalized(), 170.0)
	_add_ring(at, 18.0, 138.0, c.accent, 0.28, 3.4)
	_flair("thunder_ring", at, 0.0, D.GUILE_COLOR.lightened(0.2), 138.0, 0.3)
	_burst(at, D.GUILE_COLOR.lightened(0.2), 18, 300.0, 0.4, 2.8)


func _max_hp_for_stats() -> float:
	var ci := int(player.get("char", selected_char))
	var c = D.CHARS[ci]
	return roundf(c.hp * (1.0 + 0.06 * float(_char_level(ci) - 1)))


func _heal(amount: float) -> void:
	if player.is_empty():
		return
	var before = player.hp
	player.hp = min(player.max_hp, player.hp + amount)
	var gained = player.hp - before
	if gained > 0.5:
		_add_float(player.pos + Vector2(8, -34), "+%d" % int(round(gained)), D.POISE_COLOR, 18, 0.95)


func _weapon() -> Dictionary:
	return D.WEAPONS[player.weapon]


func _weapon_damage(w: Dictionary) -> float:
	var meta := 1.0 + 0.03 * float(_char_level(int(player.get("char", selected_char))) - 1)
	var dmg: float = float(w.damage) * meta * float(player.get("tune_dmg", 1.0))
	if _has_trinket("ledger"):
		dmg *= 1.0 + 0.04 * float(mini(5, int(float(run_stats.get("coins", 0)) / 8.0)))
	return dmg


func _weapon_cd(w: Dictionary) -> float:
	var factor: float = float(player.get("tune_rate", 1.0))
	if _path_rank("ati_tempo") >= 1 and w.kind == "drumwave":
		factor *= 1.0 - 0.04 * float(player.get("rhythm_stack", 0))
	if float(player.get("echo_t", 0.0)) > 0.0:
		factor *= 0.82
	if _path_rank("hk_tempo") >= 1 and w.kind == "staff":
		factor *= 1.0 - 0.07 * float(player.get("hk_combo", 0))
	return float(w.cooldown) * factor


func _weapon_knock(w: Dictionary) -> float:
	var knock: float = float(w.knock) * float(player.get("tune_knock", 1.0))
	if _has_trinket("rope"):
		knock *= 1.25
	return knock


func _weapon_speed(w: Dictionary) -> float:
	return float(w.speed)


func _skill_power() -> float:
	return 1.0


func _skill_cd(c: Dictionary) -> float:
	var ci := int(player.get("char", selected_char))
	var def: Dictionary = _equipped_skill(ci)
	return float(def.cd) * (0.88 if _has_trinket("stopwatch") else 1.0)


func _skill_damage_preview(ci: int, sid: String, lev: int) -> Dictionary:
	# A read-only preview for the backstage wardrobe. It mirrors the numbers
	# in _use_skill, without any in-run scroll bonus: 1 point of 机变 raises
	# every skill by 20%, so the wardrobe shows the clean level baseline.
	var w: Dictionary = D.WEAPONS[String(D.CHARS[ci].weapon)]
	var wd: float = float(w.damage) * (1.0 + 0.03 * float(lev - 1))
	var value: float = 0.0
	var caption: String = ""
	var notes: Array = []
	match sid:
		"forte":
			value = 34.0 + wd * 1.05
			caption = "单次命中"
			notes = ["范围内每名敌人结算 1 次"]
		"sync":
			value = 28.0 + wd
			var small: float = value * 0.42
			caption = "直击伤害"
			notes = ["撞墙裂成 3 枚：每枚 %.1f 伤害" % small, "首轮合计：%.1f（直击 + 三枚分裂；小音符可再反弹 2 次）" % (value + small * 3.0)]
		"encore":
			value = 16.0 + wd * 0.42
			caption = "每拍伤害"
			notes = ["四拍逐拍扩张 · 四拍全中合计 %.1f" % (value * 4.65), "尾拍重击 %.1f（×1.65）" % (value * 1.65)]
		"snare":
			value = 9.5
			caption = "每跳伤害"
			notes = ["每 0.36 秒 1 跳 · 持续 3.2 秒共 9 跳", "九跳全中合计 85.5 · 每秒 26.7 伤害"]
		"needles":
			value = 10.0 + wd * 0.28
			caption = "单针伤害"
			notes = ["九针全中合计：%.1f（单目标）" % (value * 9.0), "每根针可穿透 3 名敌人"]
		"curtaincall":
			value = 72.0 + wd * 1.55
			caption = "贯穿命中"
			notes = ["对生命 ≤35%% 的目标：%.1f（×1.6）" % (value * 1.6)]
		"trapdoor":
			value = 30.0 + wd * 0.5
			caption = "单次触发"
			notes = ["每名敌人结算 1 次 · 延迟 0.62 秒"]
		"ram":
			value = 22.0 + wd * 0.55
			caption = "每次冲撞命中"
			notes = ["沿途每名敌人结算 1 次 · 冲撞中免伤"]
		"curtaindrop":
			value = 34.0 + wd * 0.8
			caption = "每次闸线命中"
			notes = ["可命中多名敌人 · 每名敌人只结算 1 次"]
		"shuriken":
			value = 19.0 + wd * 0.55
			caption = "单次命中"
			notes = ["带雷签目标：%.1f（×1.25）" % (value * 1.25), "至多穿透 3 名敌人"]
		"thunderstep":
			value = 28.0 + wd * 0.9
			caption = "每次命中"
			notes = ["带雷签目标：%.1f（×1.25）" % (value * 1.25), "沿途每名敌人只结算 1 次"]
		"tempest":
			value = 13.0 + wd * 0.32
			caption = "每次雷击"
			notes = ["带雷签目标：%.1f（×1.25）" % (value * 1.25), "4.2 秒共 7 次雷击 · 每次命中范围内所有敌人并叠 1 枚雷签"]
		"duet":
			value = 22.0 + wd * 0.82
			caption = "第一响伤害"
			notes = ["第二响伤害：%.1f（×1.55）" % (value * 1.55), "两响全中合计：%.1f" % (value * 2.55)]
		"rain":
			value = 8.0
			caption = "每跳伤害"
			notes = ["每 0.32 秒 1 跳 · 持续 2.6 秒共 9 跳", "九跳全中合计 72.0 · 每秒 27.7 伤害"]
		"fusillade":
			value = 4.0 + wd * 0.16
			caption = "单发礼花伤害"
			notes = ["2 秒共 53 发 + 5 发收束齐射（齐射单发 ×2.6）", "全中合计：%.0f（越近，命中数量越多）" % (value * 66.0)]
		"rewind":
			value = 20.0 + wd * 0.85
			caption = "去程单次命中"
			notes = ["回程伤害 %.1f（×1.4），并再减速 1.25 秒" % (value * 1.4), "去回各命中一次 · 每段都能叠刻印"]
		"stillfield":
			value = 0.0
			caption = "伤害"
			notes = ["延迟 1.3 秒 · 场内眩晕约 0.95 秒", "自身得 32 点护身盾 · 4 秒时刃余韵"]
		"stealstep":
			value = wd * 0.5
			caption = "下一次横扫增伤"
			notes = ["下一击 +50% · 移速 +35% 持续 1.5 秒", "抢前半拍位移 · 途中短暂无敌"]
	return {"value": "%.1f" % value, "caption": caption, "notes": notes}


func _taken_multiplier() -> float:
	return 1.0


func _fmt_time(t: float) -> String:
	return "%02d:%02d" % [int(t) / 60, int(t) % 60]


# ---------- simulation: top-level ----------
func _process(delta: float) -> void:
	# Menus and inspection panels are a held breath: the diorama and every
	# idle / pulse / floating number behind them stays on the same frame.
	_sync_bgm()
	_sync_render_budget()
	var presentation_held: bool = state in [STATE_PAUSE, STATE_SETTINGS, STATE_REWARD, STATE_CURTAIN, STATE_DEAD, STATE_VICTORY]
	if state == STATE_LOBBY and (stats_open or lobby_panel != ""):
		presentation_held = true
	elif state == STATE_PLAY and (stats_open or map_open):
		presentation_held = true
	if not presentation_held:
		anim_time += delta
	if run_loading > 0.0:
		run_loading += delta
		if is_instance_valid(loading_overlay) and loading_overlay.has_method("advance"):
			loading_overlay.advance(run_loading, loading_total)
		if run_loading >= loading_total + 0.32:
			run_loading = 0.0
			if is_instance_valid(loading_overlay) and loading_overlay.has_method("close"):
				loading_overlay.close()
			if loading_next_floor:
				loading_next_floor = false
				_enter_floor(mini(floor_i + 1, D.RUN_ACTS - 1))
			else:
				_begin_run(selected_char)
		queue_redraw()
		return
	if state == STATE_PLAY and not map_open and not stats_open:
		_update_play(minf(delta, 0.04))
	elif state == STATE_LOBBY:
		_update_lobby(minf(delta, 0.04))
	if state != STATE_LOBBY and not player.is_empty() and not floor_map.is_empty():
		var goal: Vector2 = player.pos
		if state == STATE_PLAY and not map_open and not stats_open:
			goal += player.facing * 16.0
		camera_center = camera_center.lerp(goal, 1.0 - exp(-delta * 7.5))
	queue_redraw()


func _sync_render_budget() -> void:
	# Keep key-light shadows in normal fights. Dense swarms and heavy effect
	# bursts temporarily skip only their shadow passes. Restore them only after
	# the room has genuinely calmed down: flipping the directional-shadow
	# pipeline every time a combo briefly crosses a threshold caused its own
	# full-screen hitch, so the release gate is deliberately lopsided.
	if not is_instance_valid(diorama) or not is_instance_valid(diorama.key_light):
		return
	var pressure: float = 0.0
	if state == STATE_PLAY:
		pressure = float(enemies.size()) * 2.0 + float(e_bullets.size()) / 6.0 + float(p_bullets.size()) / 12.0 + float(particles.size()) / 24.0 + float(rings.size() + flairs.size() + slashes.size()) / 8.0
	var next_heavy: bool = render_shadow_heavy
	if not render_shadow_heavy and pressure >= 24.0:
		next_heavy = true
	elif render_shadow_heavy and enemies.size() <= 3 and e_bullets.size() < 24 and p_bullets.size() < 30 and particles.size() < 80 and enemy_fx.size() < 6:
		next_heavy = false
	if next_heavy == render_shadow_heavy:
		return
	render_shadow_heavy = next_heavy
	diorama.key_light.shadow_enabled = not render_shadow_heavy


func _update_lobby(dt: float) -> void:
	if lobby_actors.size() != D.CHARS.size():
		return
	var active: Dictionary = lobby_actors[int(selected_char)]
	if lobby_selecting:
		active.pos = LOBBY_SPOTS[int(selected_char)]
		active.facing = Vector2(0.0, 1.0)
		active.moving = false
		active.walk_t = 0.0
		lobby_near = ""
		return
	var movement_locked: bool = stats_open or lobby_panel != ""
	var mv: Vector2 = _move_input() if not movement_locked else Vector2.ZERO
	if mv.length_squared() > 0.005:
		active.pos = _constrain_lobby(active.pos + mv * 228.0 * dt)
		active.facing = mv
		active.walk_t += dt * 11.0
		active.moving = true
	else:
		# Idle actors stay perfectly still; the walk clock is reset so the
		# next step starts from a clean stride.
		active.moving = false
		active.walk_t = 0.0
	if movement_locked:
		active.moving = false
		active.walk_t = 0.0
		return
	lobby_near = ""
	var near_d: float = 92.0
	for item in [["mirror", LOBBY_MIRROR], ["wardrobe", LOBBY_WARDROBE], ["exit", LOBBY_EXIT]]:
		var d: float = active.pos.distance_to(item[1])
		if d < near_d:
			near_d = d
			lobby_near = String(item[0])


func _constrain_lobby(pos: Vector2) -> Vector2:
	# The rehearsal room is a physical place: performers cannot walk through
	# each other or through the solid dressing table and costume rack.
	var out: Vector2 = pos
	var own_r: float = LOBBY_ACTOR_RADIUS
	for pass_i in range(3):
		for i in range(lobby_actors.size()):
			if i == int(selected_char) or lobby_selecting:
				continue
			var other: Vector2 = lobby_actors[i].pos
			var delta: Vector2 = out - other
			var min_d: float = own_r + LOBBY_ACTOR_RADIUS
			if delta.length_squared() < min_d * min_d:
				if delta.length_squared() < 0.01:
					delta = Vector2.DOWN
				out = other + delta.normalized() * min_d
		for item in LOBBY_FURNITURE:
			var solid: Rect2 = item
			var q := Vector2(clampf(out.x, solid.position.x, solid.end.x), clampf(out.y, solid.position.y, solid.end.y))
			var away: Vector2 = out - q
			if solid.has_point(out):
				out.y = solid.end.y + own_r
			elif away.length_squared() < own_r * own_r:
				if away.length_squared() < 0.01:
					away = Vector2.DOWN
				out = q + away.normalized() * own_r
		out.x = clampf(out.x, LOBBY_BOUNDS.position.x, LOBBY_BOUNDS.end.x)
		out.y = clampf(out.y, LOBBY_BOUNDS.position.y, LOBBY_BOUNDS.end.y)
	return out


func _update_play(dt: float) -> void:
	# Combat never freezes the simulation on impact. Hit feedback lives in the
	# sprite flash, particles and brief camera give, so held movement stays smooth.
	hit_stop = 0.0
	sim_time += dt
	run_stats.time += dt
	if hit_chain > 0:
		hit_chain_t = maxf(0.0, hit_chain_t - dt)
		if hit_chain_t <= 0.0:
			hit_chain = 0
	hit_chain_flash = maxf(0.0, hit_chain_flash - dt * 7.0)
	camera_shake = maxf(0.0, camera_shake - dt * 14.0)
	if pending_clear_reward:
		clear_wait -= dt
		if clear_wait <= 0.0:
			clear_wait = 0.0
			pending_clear_reward = false
			_open_room_reward()
			if state != STATE_PLAY:
				return
	if trial_running and room_active:
		trial_time_left = maxf(0.0, trial_time_left - dt)
		if trial_time_left <= 0.0:
			_fail_trial()
	_update_player(dt)
	if state != STATE_PLAY:
		return
	if not room_active:
		# Walk the real passage first. Only reaching the next room's inner
		# floor engages its fight; the old rim-to-rim teleport is gone.
		var arrived: Dictionary = _walked_into_room()
		if not arrived.is_empty():
			player.facing = Vector2(arrived.dir)
			_enter_room(int(arrived.idx), Vector2i(arrived.dir), true)
			return
	_update_room_hazards(dt)
	if state != STATE_PLAY:
		return
	_update_enemies(dt)
	if state != STATE_PLAY:
		return
	_update_player_bullets(dt)
	if state != STATE_PLAY:
		return
	_update_enemy_bullets(dt)
	if state != STATE_PLAY:
		return
	_update_enemy_fx(dt)
	if state != STATE_PLAY:
		return
	_update_zones(dt)
	_update_waves(dt)
	_update_effects(dt)
	screen_flash = max(0.0, screen_flash - dt * 3.8)
	_cleanup_dead()
	if state == STATE_PLAY and room_active and enemies.is_empty():
		_on_room_cleared()


func _update_room_hazards(dt: float = 0.0) -> void:
	# Hazards stay live after the room is cleared: the floor is still part of
	# the theatre and a careless step on a spike still hurts.
	if player.is_empty() or not player.alive:
		return
	for spike in room_spikes.get(room_i, []):
		var cycle_t: float = fposmod(sim_time + float(spike.phase), 3.4)
		if cycle_t < 0.68:
			var stamp: int = int(floor((sim_time + float(spike.phase)) / 3.4))
			if int(spike.get("hit_stamp", -1)) != stamp:
				if player.pos.distance_to(spike.pos) <= float(spike.radius) + float(player.radius) * 0.42:
					spike.hit_stamp = stamp
					if _damage_player(15.0, spike.pos, 0.0):
						# A short controlled shove out of the hazard, never a
						# one-frame teleport. It keeps moving for 0.34 seconds.
						var away: Vector2 = player.pos - spike.pos
						if away.length_squared() < 1.0:
							away = Vector2.DOWN
						# If that would only pin the player against the nearest
						# wall, shove toward the open room instead.
						if _constrain_player(player.pos + away.normalized() * 100.0).distance_to(player.pos) < 60.0:
							away = _room_center(room_i) - spike.pos
						player.spike_push = away.normalized()
						player.spike_push_t = SPIKE_PUSH_TIME
	if dt > 0.0:
		_update_lava_burn(dt)


func _update_lava_burn(dt: float) -> void:
	if player.is_empty() or not player.alive:
		return
	var inside := false
	var pr: float = float(player.radius) * 0.18
	for field in room_lava.get(room_i, []):
		for tile in field.get("tiles", []):
			var tr: Rect2 = tile
			var near := Vector2(clampf(player.pos.x, tr.position.x, tr.end.x), clampf(player.pos.y, tr.position.y, tr.end.y))
			if near.distance_squared_to(player.pos) <= pr * pr:
				inside = true
				break
		if inside:
			break
	if not inside and not boss_ultimate.is_empty() and String(boss_ultimate.get("kind", "")) == "molten_pour":
		for rec in boss_ultimate.get("data", {}).get("lava_tiles", []):
			var tr2: Rect2 = rec.tile
			var near2 := Vector2(clampf(player.pos.x, tr2.position.x, tr2.end.x), clampf(player.pos.y, tr2.position.y, tr2.end.y))
			if near2.distance_squared_to(player.pos) <= pr * pr:
				inside = true
				break
	var burn: float = float(player.get("lava_burn_t", 0.0))
	var tick: float = float(player.get("lava_burn_tick", 0.0))
	var fx_gap: float = float(player.get("lava_fx_t", 0.0))
	if inside:
		if burn <= 0.0:
			# First tick arrives almost immediately; leaving refreshes nothing and
			# lets the finite burn finish naturally.
			tick = 0.08
			_add_float(player.pos + Vector2(0.0, -44.0), "踏入岩浆 · 灼烧", Color("#ffb15a"), 15, 0.68, 28.0)
		burn = LAVA_BURN_DURATION
	if burn > 0.0:
		burn = maxf(0.0, burn - dt)
		tick -= dt
		fx_gap -= dt
		if tick <= 0.0:
			tick += LAVA_TICK_INTERVAL
			_apply_lava_burn_tick()
		if fx_gap <= 0.0 and player.alive:
			fx_gap = LAVA_FX_INTERVAL
			if particles.size() < MAX_PARTICLES:
				var ea: float = fx_rng.randf_range(-2.7, -0.45)
				particles.append({
					"pos": player.pos + Vector2(fx_rng.randf_range(-13.0, 13.0), fx_rng.randf_range(-7.0, 8.0)),
					"vel": Vector2.from_angle(ea) * fx_rng.randf_range(34.0, 86.0),
					"life": fx_rng.randf_range(0.28, 0.48), "max_life": 0.48,
					"color": Color("#ffb044") if fx_rng.randf() < 0.65 else Color("#ffe18a"),
					"size": fx_rng.randf_range(1.8, 3.3), "gravity": -55.0, "drag": 1.35,
				})
	else:
		tick = 0.0
	player.lava_burn_t = burn
	player.lava_burn_tick = tick
	player.lava_fx_t = fx_gap


func _apply_lava_burn_tick() -> void:
	if state != STATE_PLAY or player.is_empty() or not player.alive:
		return
	var dmg: float = LAVA_TICK_DAMAGE * _taken_multiplier()
	player.hp = maxf(0.0, float(player.hp) - dmg)
	player.flash = maxf(float(player.get("flash", 0.0)), 0.16)
	camera_shake = maxf(camera_shake, 0.018)
	screen_flash = maxf(screen_flash, 0.20)
	flash_color = Color("#ff8c42")
	_add_float(player.pos + Vector2(0.0, -34.0 - 10.0 * sin(sim_time * 22.0)), "灼烧 -%d" % int(round(dmg)), Color("#ffb15a"), 15, 0.55, 32.0)
	_play_sfx("hurt", 1.18, -13.0)
	if float(player.hp) > 0.0:
		return
	if bool(player.get("second_wind", false)):
		player.hp = 1.0
		player.second_wind = false
		player.iframe = 1.2
		screen_flash = 1.0
		flash_color = D.GOLD
		_play_sfx("beat", 0.72, 0.0)
		_add_float(player.pos + Vector2(0.0, -50.0), "压箱底！", D.GOLD, 24, 1.25)
		_add_ring(player.pos, 20.0, 185.0, D.GOLD, 0.48, 5.5)
		_burst(player.pos, D.GOLD, 32, 420.0, 0.7, 3.6)
		for e in enemies:
			if e.dead or e.hp <= 0.0:
				continue
			if e.pos.distance_to(player.pos) <= 185.0 + e.radius:
				var away: Vector2 = (e.pos - player.pos).normalized()
				if away.length_squared() < 0.01:
					away = Vector2.UP
				_damage_enemy(e, 36.0, D.GOLD, false, false)
				_knock(e, away, 560.0)
				_apply_stun(e, 0.65)
	else:
		player.hp = 0.0
		_player_die()


func _cleanup_dead() -> void:
	var alive: Array = []
	for e in enemies:
		if not e.dead and e.hp > 0.0:
			alive.append(e)
	enemies = alive


func _on_room_cleared() -> void:
	room_active = false
	boss_ultimate.clear()
	trial_running = false
	run_stats.rooms_cleared += 1
	# 彩筹只按“清场”结算：普通房 1、小头目 3、场主 5。以前每只小怪都会
	# 掉一枚，一晚刷几十枚，修整几乎无限。现在每夜总收入约 17–19 枚，
	# 加上跨夜余款也只够在最缺血的几个节点坐下喝两三回。
	var coin_gain: int = ROOM_CLEAR_COINS
	if room_i == mini_boss_idx:
		coin_gain = MINI_CLEAR_COINS
	elif room_i == big_boss_idx:
		coin_gain = BIG_CLEAR_COINS
	if _has_trinket("stub"):
		coin_gain += 1
	run_stats["coins"] = int(run_stats.get("coins", 0)) + coin_gain
	_add_float(player.pos + Vector2(0.0, -58.0), "+%d 彩筹" % coin_gain, D.GOLD.lightened(0.15), 17, 0.95, 30.0)
	# 普通房清场后有 22% 概率掉一件后台杂物；用固定局种子与房号掷点，
	# 不消耗战斗随机数，因此战斗随机序列不会被遗物掉落改变。
	if room_i != 0 and room_i != mini_boss_idx and room_i != big_boss_idx and String(room_loot.get(room_i, "none")) == "none" and _trinket_drop_roll() < int(round(TRINKET_DROP_CHANCE * 10000.0)):
		room_loot[room_i] = "trinket"
		_add_float(player.pos + Vector2(0.0, -82.0), "后台掉出一件杂物！", D.GOLD.lightened(0.18), 17, 0.9, 30.0)
	var f = D.FLOORS[night_i]
	# The frozen bullets dissolve into harmless confetti once the last enemy falls.
	for b in e_bullets:
		if fx_rng.randf() < 0.35:
			_burst(b.pos, b.color, 2, 120.0, 0.4, 2.2)
	enemies.clear()
	p_bullets.clear()
	e_bullets.clear()
	enemy_fx.clear()
	zones.clear()
	waves.clear()
	slashes.clear()
	_add_ring(player.pos, 28.0, 190.0, f.accent2, 0.55, 4.5)
	_burst(player.pos, f.accent2, 22, 340.0, 0.75, 3.4)
	screen_flash = 0.85
	flash_color = f.accent2
	pending_clear_reward = true
	clear_wait = 1.05


func _fail_trial() -> void:
	if not trial_running or not room_active:
		return
	trial_running = false
	trial_time_left = 0.0
	trial_failed = true
	room_active = false
	pending_clear_reward = false
	clear_wait = 0.0
	run_stats["trial_failures"] = int(run_stats.get("trial_failures", 0)) + 1
	_clear_transients()
	_add_float(player.pos + Vector2(0.0, -58.0), "排练超时  ·  没有杂物", D.ROSE, 19, 1.15)
	screen_flash = 0.35
	flash_color = D.ROSE
	_play_sfx("down", 0.72, -6.0)
	queue_redraw()


func _open_room_reward() -> void:
	if room_i == mini_boss_idx:
		_heal(player.max_hp * 0.20)
		_make_reward("boss", room_i)
	elif room_i == big_boss_idx:
		_heal(player.max_hp * 0.30)
		_make_reward("boss", room_i)
	else:
		var loot: String = String(room_loot.get(room_i, "none"))
		if loot != "none" and loot != "event" and loot != "event_used":
			_make_reward(loot, room_i)


func _trinket_drop_roll() -> int:
	return posmod(hash("%d|%d|%d|trinket_drop" % [run_seed, floor_i, room_i]), 10000)


# ---------- spawning ----------
func _room_composition() -> Array:
	# 每夜五位常驻演员，按房号轮换；编制只随本场第几幕变化，
	# 与房间深度和抽到的是哪一夜无关。
	var count: int = _room_enemy_count()
	var comp: Array = []
	var roster: Array = D.FLOOR_ENEMY_ROSTER[night_i]
	var cursor: int = (room_i * 2 + floor_i) % roster.size()
	while comp.size() < count:
		var species: String = String(roster[cursor % roster.size()])
		cursor += 1
		comp.append(species)
	# 红线、拉拽、地刺同时读条会变成不合理的瞬杀：有丝线的戏台就不长地刺。
	if comp.any(func(other): return _species_behavior(String(other)) == "silkpull"):
		room_spikes.erase(room_i)
	return comp


func _room_enemy_count() -> int:
	var bounds: Array = D.ROOM_ENEMY_COUNTS[clampi(floor_i, 0, D.ROOM_ENEMY_COUNTS.size() - 1)]
	return rng.randi_range(int(bounds[0]), int(bounds[1]))


func _species_behavior(species: String) -> String:
	if D.ENEMY_BASE.has(species):
		return String(D.ENEMY_BASE[species].get("kind", species))
	return species


func _spawn_room() -> void:
	puppet_turn_uid = -1
	puppet_gap_t = 0.0
	if room_i == mini_boss_idx or room_i == big_boss_idx:
		_spawn_boss(room_i == mini_boss_idx, _room_center(room_i) + Vector2(0.0, -102.0))
		# 首领房的助演也计入“所有房间的小怪”，按本幕 4–6 / 6–8 / 6–10 随机。
		var support: Array = D.BOSS_SUPPORT[night_i].duplicate()
		var roster: Array = D.FLOOR_ENEMY_ROSTER[night_i]
		var count: int = _room_enemy_count()
		for pick in roster:
			if support.size() >= count:
				break
			if not support.has(pick):
				support.append(String(pick))
		var fill_i: int = 0
		while support.size() < count:
			support.append(String(roster[fill_i % roster.size()]))
			fill_i += 1
		for k in range(count):
			var add = _spawn_enemy(String(support[k]), _pick_spawn_point())
			add.spawn_t = 0.6 + k * 0.14
		return
	var comp = _room_composition()
	for i in range(comp.size()):
		var pos = _pick_spawn_point()
		var e = _spawn_enemy(comp[i], pos)
		e.spawn_t = 0.32 + i * 0.1
		_add_ring(pos, 6.0, 38.0, D.FLOORS[night_i].accent, 0.32, 2.2)


func _pick_spawn_point() -> Vector2:
	var rect: Rect2 = _room_rect(room_i)
	var x0 = rect.position.x + 72.0
	var x1 = rect.end.x - 72.0
	var y0 = rect.position.y + 92.0
	var y1 = rect.end.y - 110.0
	for attempt in range(70):
		var p = Vector2(rng.randf_range(x0, x1), rng.randf_range(y0, y1))
		if p.distance_to(player.pos) < 238.0:
			continue
		var ok = true
		for e in enemies:
			if e.pos.distance_to(p) < 64.0:
				ok = false
				break
		if ok:
			for hazard in room_pillars.get(room_i, []) + room_spikes.get(room_i, []):
				if p.distance_to(hazard.pos) < float(hazard.radius) + 30.0:
					ok = false
					break
			if ok:
				for field in room_lava.get(room_i, []):
					for tile in field.get("tiles", []):
						if (tile as Rect2).grow(20.0).has_point(p):
							ok = false
							break
					if not ok:
						break
		if ok:
			return p
	return Vector2(rect.position.x + 206.0 + (enemies.size() % 4) * 250.0, rect.position.y + 190.0)


func _base_enemy_fields(kind: String, pos: Vector2, floor_idx: int) -> Dictionary:
	var f = D.FLOORS[floor_idx]
	return {
		"uid": 0, "kind": kind, "name": "", "species": "", "pos": pos, "radius": 16.0,
		"hp": 1.0, "max_hp": 1.0, "speed": 80.0, "contact_dmg": 0.0,
		"dash_dmg": 0.0, "bullet_dmg": 0.0, "attack_t": 1.5, "touch_cd": 0.0,
		"ai": "chase", "ai_t": 0.0, "dir": Vector2(0.0, 1.0), "flash": 0.0,
		"stun_t": 0.0, "slow_t": 0.0, "knock": Vector2.ZERO, "phase": 0.0,
		"stitch": 0, "stitch_t": 0.0, "floor": floor_idx, "is_boss": false,
		"ai_tier": 0,
		"storm_marks": 0, "storm_t": 0.0,
		"boss_mini": false, "pattern": "", "title": "", "dead": false, "spawn_t": 0.35,
		"dormant": false, "paper_shield": 0.0, "paper_shield_from": -1, "shield_cd": 0.0, "whirl_hit": false,
		"whiffed": false, "dash_left": 0, "dash_hit": false, "dash_speed": 0.0,
		"air_h": 0.0, "color": f.accent,
		# Boss-only fields are always present so the AI never touches a missing key.
		"mode": 0, "mode_t": 0.0, "charge_cd": 99.0, "bursts_left": 0,
		"burst_t": 0.0, "spin": 0.0, "spiral_left": 0.0, "spiral_cd": 99.0,
		"spiral_fire_t": 0.0, "phase_i": 1, "pattern_i": 0,
	}


func _spawn_enemy(kind: String, pos: Vector2) -> Dictionary:
	var base = D.ENEMY_BASE[kind]
	# e.kind 是驱动招式与判定的九种行为模板；kind / e.species / e.model
	# 才是本夜独有的演员身份。这样新面孔能完整复用验证过的招式。
	var behavior: String = String(base.get("kind", kind))
	var e = _base_enemy_fields(behavior, pos, night_i)
	uid_counter += 1
	e.uid = uid_counter
	e.name = String(base.name)
	e.species = kind
	e.model = kind
	e.radius = base.radius * 1.18
	e.ai_tier = 0
	e.hp = base.hp * ENEMY_HP_REF
	e.max_hp = e.hp
	e.speed = base.speed * ENEMY_SPEED_REF
	e.contact_dmg = base.contact * ENEMY_DMG_REF
	e.dash_dmg = base.dash * ENEMY_DMG_REF
	e.bullet_dmg = base.bullet * ENEMY_DMG_REF
	e.phase = fx_rng.randf_range(0.0, TAU)
	e.attack_t = rng.randf_range(0.9, 1.8)
	if behavior == "puppet":
		e.marked = false
		e.mark_pos = pos
		e.stalled_t = 0.0
		e.ai = "wait"
		e.attack_t = rng.randf_range(0.6, 1.3)
	elif behavior == "sandbag":
		e.ai = "track"
		e.attack_t = 1.15 + e.phase * 0.14
	elif behavior == "prompter":
		e.ai = "chase"
		e.shield_cd = 0.9 + e.phase * 0.12
		e.shield_uid = -1
	elif behavior == "dancer":
		e.ai = "glide"
		e.attack_t = 1.25 + e.phase * 0.16
		e.dormant = false
	elif behavior == "alarm":
		e.ai = "chase"
		e.attack_t = 1.9 + e.phase * 0.14
		e.dormant = false
	elif behavior == "mirrorservant":
		e.ai = "open"
		e.ai_t = 0.85 + e.phase * 0.12
		e.guard_dir = Vector2.DOWN
		e.guard_ping = 0.0
	elif behavior == "silkpull":
		e.ai = "seek"
		e.attack_t = 0.9 + e.phase * 0.1
		e.hook_dir = Vector2.ZERO
		e.hook_len = 0.0
		e.hook_max = 410.0
		e.hook_hit = false
	else:
		e.ai = "chase"
	if kind in THEMED_AI_SPECIES:
		e.ai = "chase"
		e.ai_t = 0.0
		e.attack_t = 0.68 + e.phase * 0.18
		e.dormant = false
	enemies.append(e)
	return e


func _spawn_boss(mini: bool, pos: Vector2) -> void:
	var cfg = D.BOSSES[night_i]["mini" if mini else "big"]
	var f = D.FLOORS[night_i]
	var e = _base_enemy_fields("boss", pos, night_i)
	uid_counter += 1
	e.uid = uid_counter
	e.name = cfg.name
	e.title = cfg.title
	e.is_boss = true
	e.boss_mini = mini
	e.pattern = cfg.pattern
	e.model = String(cfg.get("model", cfg.pattern))
	e.radius = cfg.radius * 1.12
	var hp: float = float(D.BOSS_HP_BY_ACT[clampi(floor_i, 0, D.BOSS_HP_BY_ACT.size() - 1)]["mini" if mini else "big"])
	e.hp = hp
	e.max_hp = hp
	e.speed = cfg.speed
	e.contact_dmg = cfg.contact
	e.dash_dmg = cfg.dash
	e.bullet_dmg = cfg.bullet
	e.color = f.accent
	e.phase = fx_rng.randf_range(0.0, TAU)
	e.spawn_t = 1.25
	e.attack_t = 1.55
	e.ultimate_used = false
	e.ultimate_cd = 0.0
	e.ultimate_repeat = not mini and night_i == 1
	e.red_curtain_stage = 0
	e.choir_stage = 0
	e.choir_attack_cd = 0.0
	e.queen_contact = cfg.contact
	e.queen_bullet = cfg.bullet
	e.bell_slam_stage = 0
	e.drowned_wave_cd = 0.0
	e.drowned_vortex_done = false
	e.drowned_next_mode = "waves"
	e.paper_cocoon_damage = 0.0
	e.paper_cocoon_active = false
	e.paper_cocoon_t = 0.0
	e.paper_cocoon_duration = 3.2
	e.paper_cocoon_count = 0
	e.paper_base_contact = cfg.contact
	e.paper_blink_cd = 2.4
	e.paper_blink_warn_t = 0.0
	e.paper_blink_target = pos
	e.paper_spinning = false
	e.paper_spin_t = 0.0
	e.paper_spin_duration = 2.6
	e.paper_spin_tick = 0.0
	e.paper_spin_angle = 0.0
	e.paper_spin_cd = 2.8
	e.forge_ultimate_cd = 0.0
	e.forge_ultimate_mode = "ember_laser"
	e.forge_guard_active = false
	e.hidden = false
	if e.pattern == "bell":
		e.attack_t = 1.25
	elif e.pattern == "lantern":
		e.attack_t = 1.45
	elif e.pattern == "choir":
		e.spiral_cd = 1.7
		e.attack_t = 1.2
	elif e.pattern == "curtain":
		e.charge_cd = 3.1
		e.attack_t = 1.8
	elif e.pattern == "referee":
		e.charge_cd = 1.6
		e.attack_t = 1.3
	elif e.pattern == "finale":
		e.spiral_cd = 1.8
		e.attack_t = 1.4
	enemies.append(e)
	_add_ring(pos, 30.0, 240.0, f.accent2, 0.65, 5.0)
	_burst(pos, f.accent2, 28, 360.0, 0.8, 3.5)
	screen_flash = 0.9
	flash_color = f.accent2
	_play_sfx("boss", 0.9, -2.0)
	_add_float(pos + Vector2(0.0, -e.radius - 34.0), "“%s”登场" % e.name, f.accent2, 20, 1.5)


# ---------- enemy brains ----------
func _update_enemies(dt: float) -> void:
	puppet_gap_t = maxf(0.0, puppet_gap_t - dt)
	if puppet_turn_uid >= 0:
		var holder_alive: bool = false
		for o in enemies:
			if o.uid == puppet_turn_uid and not o.dead and String(o.ai) in ["windup", "dash", "rearm"]:
				holder_alive = true
				break
		if not holder_alive:
			puppet_turn_uid = -1
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		e.flash = max(0.0, e.flash - dt)
		e.touch_cd = max(0.0, e.touch_cd - dt)
		e.stun_t = max(0.0, e.stun_t - dt)
		e.slow_t = max(0.0, e.slow_t - dt)
		if float(e.get("break_t", 0.0)) > 0.0:
			e.break_t = maxf(0.0, float(e.break_t) - dt)
			if float(e.break_t) <= 0.0:
				e.break_vuln = 1.0
		if e.stitch_t > 0.0:
			e.stitch_t = max(0.0, e.stitch_t - dt)
			if e.stitch_t <= 0.0:
				e.stitch = 0
		if float(e.get("storm_t", 0.0)) > 0.0:
			e.storm_t = max(0.0, float(e.storm_t) - dt)
			if float(e.storm_t) <= 0.0:
				e.storm_marks = 0
		if float(e.get("hk_mark_t", 0.0)) > 0.0:
			e.hk_mark_t = maxf(0.0, float(e.hk_mark_t) - dt)
			if float(e.hk_mark_t) <= 0.0:
				e.hk_marks = 0
		if e.knock.length_squared() > 16.0:
			e.pos += e.knock * dt
			e.knock = e.knock.move_toward(Vector2.ZERO, 1550.0 * dt)
		else:
			e.knock = Vector2.ZERO
		if e.spawn_t > 0.0:
			e.spawn_t -= dt
			e.pos = _enemy_clamp(e.pos, e.radius)
			continue
		if not boss_ultimate.is_empty() and int(boss_ultimate.get("uid", -1)) == int(e.uid):
			# Signature skills advance on real time even when the boss is hit by
			# control effects; otherwise a stun could freeze the whole sequence.
			_update_boss_ultimate(dt, e)
			e.pos = _enemy_clamp(e.pos, e.radius)
			continue
		if e.stun_t > 0.0:
			if e.kind == "alarm" and e.ai == "fuse":
				# 打晕催场闹铃可以掐断引爆，必须让控制技能有明确回报。
				e.ai = "chase"
				e.ai_t = 0.0
				e.attack_t = 2.6
				e.dormant = false
				_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "走音 · 中止！", D.GOLD, 16, 0.72)
			elif e.kind == "mirrorservant" and e.ai == "guard":
				e.ai = "lowered"
				e.ai_t = MIRROR_RECOVER_TIME
				e.guard_dir = (player.pos - e.pos).normalized()
				e.dir = e.guard_dir
			e.pos = _enemy_clamp(e.pos, e.radius)
			continue
		var slow_factor = 1.0
		if e.slow_t > 0.0:
			slow_factor = 0.72 if e.is_boss else 0.55
		var sp = e.speed * slow_factor
		# Enemy clocks run a touch hotter: cooldowns, dashes and pursuers all
		# breathe with the same tempo multiplier.
		var ai_dt: float = dt * float(D.ENEMY_TEMPO)
		if e.is_boss:
			var phase_step: int = 2 if float(e.hp) / maxf(1.0, float(e.max_hp)) < 0.34 else (1 if float(e.hp) / maxf(1.0, float(e.max_hp)) < 0.67 else 0)
			if not e.boss_mini and e.spawn_t <= 0.0:
				while int(e.get("reinforce_i", 0)) < phase_step:
					e.reinforce_i = int(e.get("reinforce_i", 0)) + 1
					for rk in D.BOSS_REINFORCE[night_i]:
						var back = _spawn_enemy(String(rk), _pick_spawn_point())
						back.spawn_t = 0.34
					_add_ring(e.pos, 24.0, 145.0, D.FLOORS[night_i].accent, 0.38, 3.6)
					_add_float(e.pos + Vector2(0.0, -e.radius - 38.0), "加场！", D.GOLD, 19, 0.8)
					_play_sfx("bell", 1.05, -9.0)
			if not e.boss_mini and night_i == 0:
				# 红绒大幕 is the act-two / act-three entrance phrase: it does
				# not repeat on a timer. The first threshold starts the normal
				# closing; the second starts the faster recapitulation.
				var red_stage: int = int(e.get("red_curtain_stage", 0))
				var red_ready: bool = (red_stage == 0 and phase_step >= 1) or (red_stage == 1 and phase_step >= 2)
				if red_ready and boss_ultimate.is_empty() and e.spawn_t <= 0.0:
					_start_boss_ultimate(e)
			elif not e.boss_mini and night_i == 1:
				# The headliner permanently splits on entering phase two and
				# divides again on entering phase three. Between attack phrases
				# the smaller 3D voices remain on stage and keep moving.
				if boss_ultimate.is_empty() and e.spawn_t <= 0.0:
					var choir_stage: int = int(e.get("choir_stage", 0))
					var transform_ready: bool = (choir_stage == 0 and phase_step >= 1) or (choir_stage == 2 and phase_step >= 2)
					if transform_ready:
						_start_boss_ultimate(e)
					elif choir_stage > 0:
						e.choir_attack_cd = maxf(0.0, float(e.get("choir_attack_cd", 0.0)) - dt)
						if float(e.choir_attack_cd) <= 0.0:
							_start_boss_ultimate(e)
			elif not e.boss_mini and night_i == 2:
				# 终场铃: phase two rings one great temple bell; phase three makes
				# the boss vanish for a five-stroke peal. Each stage fires once.
				var bell_stage: int = int(e.get("bell_slam_stage", 0))
				var bell_ready: bool = (bell_stage == 0 and phase_step >= 1) or (bell_stage == 1 and phase_step >= 2)
				if bell_ready and boss_ultimate.is_empty() and e.spawn_t <= 0.0:
					_start_boss_ultimate(e)
			elif not e.boss_mini and night_i == 3:
				# 深海女伶: phase two adds a repeatable three-wave current.
				# Phase three spends the once-only tide vortex before returning
				# to wave casts on cooldown.
				e.drowned_wave_cd = maxf(0.0, float(e.get("drowned_wave_cd", 0.0)) - dt)
				if boss_ultimate.is_empty() and e.spawn_t <= 0.0:
					if phase_step >= 2 and not bool(e.get("drowned_vortex_done", false)):
						e.drowned_next_mode = "vortex"
						e.drowned_vortex_done = true
						_start_boss_ultimate(e)
					elif phase_step >= 1 and float(e.get("drowned_wave_cd", 0.0)) <= 0.0:
						e.drowned_next_mode = "waves"
						_start_boss_ultimate(e)
			elif not e.boss_mini and night_i == 4:
				_update_queen_phase_encounter(e, dt, ai_dt, sp, phase_step)
			elif not e.boss_mini and night_i == 5:
				_update_paper_moon_encounter(e, dt, sp, phase_step)
			elif not e.boss_mini and night_i == 6:
				# 熔炉歌皇 keeps its melee cast in phase one. Phase two repeats
				# the ember-laser tile burn; phase three replaces it with the
				# periodic central molten-ball rite.
				e.forge_ultimate_cd = maxf(0.0, float(e.get("forge_ultimate_cd", 0.0)) - dt)
				var forge_ratio: float = float(e.hp) / maxf(1.0, float(e.max_hp))
				var forge_phase: int = 3 if forge_ratio < 0.30 else (2 if forge_ratio < 0.62 else 1)
				if forge_phase > int(e.get("phase_i", 1)):
					e.phase_i = forge_phase
				if boss_ultimate.is_empty() and e.spawn_t <= 0.0 and forge_phase >= 2 and float(e.forge_ultimate_cd) <= 0.0:
					e.forge_ultimate_mode = "lava_rain" if forge_phase >= 3 else "ember_laser"
					e.mode = 0
					e.mode_t = 0.0
					e.air_h = 0.0
					_start_boss_ultimate(e)
			else:
				if bool(e.get("ultimate_repeat", false)):
					e.ultimate_cd = maxf(0.0, float(e.get("ultimate_cd", 0.0)) - dt)
				var ultimate_ready: bool = not bool(e.get("ultimate_used", false)) or (bool(e.get("ultimate_repeat", false)) and float(e.get("ultimate_cd", 0.0)) <= 0.0)
				if not e.boss_mini and ultimate_ready and boss_ultimate.is_empty() and float(e.hp) / maxf(1.0, float(e.max_hp)) <= 0.58:
					_start_boss_ultimate(e)
			if not boss_ultimate.is_empty() and int(boss_ultimate.get("uid", -1)) == int(e.uid):
				_update_boss_ultimate(dt, e)
			elif not e.boss_mini and night_i == 1 and int(e.get("choir_stage", 0)) > 0:
				_update_persistent_choir(e, dt)
			elif not e.boss_mini and night_i == 4:
				pass
			elif not e.boss_mini and night_i == 5:
				pass
			else:
				_update_boss(e, ai_dt, sp)
		else:
			if bool(e.get("queen_familiar", false)):
				_ai_queen_mask_familiar(e, dt, sp)
			elif String(e.species) in THEMED_AI_SPECIES:
				# Telegraphed fields age in real seconds, so their brains must too.
				# Keep the tempo boost on locomotion only; otherwise the enemy
				# finishes its wind-up before the warning on the floor does.
				_ai_themed_actor(e, dt, sp * float(D.ENEMY_TEMPO))
			elif e.kind == "puppet":
				_ai_puppet(e, ai_dt, sp)
			elif e.kind == "usher":
				_ai_usher(e, ai_dt, sp)
			elif e.kind in ["sandbag", "prompter", "mirrorservant", "silkpull", "alarm", "dancer"]:
				_ai_feature_actor(e, dt, sp)
			else:
				_ai_heckler(e, ai_dt, sp)
		e.pos = _enemy_clamp(e.pos, e.radius)
		if e.contact_dmg > 0.0 and e.touch_cd <= 0.0 and not bool(e.get("dormant", false)):
			if e.pos.distance_to(player.pos) <= e.radius + player.radius - 2.0:
				var contact_hp_before: float = float(player.hp)
				if _damage_player(e.contact_dmg, e.pos):
					e.touch_cd = 0.78
					if bool(e.get("queen_familiar", false)) and float(player.hp) < contact_hp_before:
						_heal_queen_from_familiar(e, contact_hp_before - float(player.hp))
				else:
					e.touch_cd = 0.22


func _ai_heckler(e: Dictionary, dt: float, sp: float) -> void:
	var to = player.pos - e.pos
	var d = maxf(to.length(), 0.001)
	var dir = to / d
	if d > e.radius + player.radius + 4.0:
		e.pos += dir * sp * dt
	# A little elliptical wobble gives the crowd a tipsy, hand-drawn gait.
	e.pos += Vector2(-dir.y, dir.x) * sin(sim_time * 5.2 + e.phase * 1.7) * sp * 0.22 * dt
	e.dir = dir
	e.attack_t = maxf(0.0, e.attack_t - dt)
	if e.attack_t <= 0.0 and d < 260.0:
		e.attack_t = 1.7 + e.phase * 0.35
		_flair("jeer", e.pos, dir.angle(), e.color.lightened(0.22), e.radius * 2.5, 0.3)


func _puppet_start_windup(e: Dictionary, dir: Vector2, wind_time: float) -> void:
	e.ai = "windup"
	e.ai_t = wind_time
	e.dir = dir
	e.dash_hit = false
	e.whiffed = false
	e.mark_pos = e.pos + dir * 168.0
	puppet_turn_uid = e.uid
	_flair("puppet", e.pos, dir.angle(), D.ROSE.lightened(0.2), 60.0, 0.8)
	_add_ring(e.pos, 8.0, 58.0, D.ROSE.lightened(0.14), 0.28, 2.6)


func _puppet_finish_dash(e: Dictionary) -> void:
	e.dash_left = 0
	e.whiffed = not bool(e.get("dash_hit", false))
	e.ai = "recover"
	e.ai_t = 0.82 if e.whiffed else 0.32
	puppet_turn_uid = -1
	puppet_gap_t = 0.35
	if e.whiffed:
		_add_ring(e.pos, 10.0, 82.0, D.GOLD.lightened(0.15), 0.32, 3.2)
		_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "断线 · 易伤", D.GOLD, 16, 0.85)
		_play_sfx("tick", 1.3, -10.0)


func _ai_puppet(e: Dictionary, dt: float, sp: float) -> void:
	# 提词木偶共享一个冲刺令牌。蓄力时锁死方向，命中框略收窄；
	# 空挥会断线，停下更久且更脆。第二夜起，每次冲刺可短停后改向再冲一次。
	var to: Vector2 = player.pos - e.pos
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	e.attack_t = maxf(0.0, float(e.attack_t) - dt)
	match String(e.ai):
		"wait":
			e.dir = dir
			if d > e.radius + player.radius + 8.0:
				e.pos += dir * sp * 0.78 * dt
			if e.attack_t <= 0.0 and d < 335.0 and d > 48.0 and puppet_turn_uid < 0 and puppet_gap_t <= 0.0:
				e.dash_left = 1
				_puppet_start_windup(e, dir, 0.70)
		"windup":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "dash"
				e.ai_t = 0.28
				e.dash_hit = false
				e.dash_speed = 590.0 * clampf(sp / maxf(float(e.speed), 1.0), 0.3, 1.0)
				_add_ring(e.pos, 5.0, 28.0, D.ROSE, 0.16, 2.0)
				_play_sfx("warn", 1.05, -10.0)
		"dash":
			var next_pos: Vector2 = e.pos + e.dir * float(e.dash_speed) * dt
			var blocked: bool = not _room_rect(room_i).grow(-float(e.radius)).has_point(next_pos)
			if not blocked:
				for pillar in room_pillars.get(room_i, []):
					if next_pos.distance_to(pillar.pos) < float(pillar.radius) + float(e.radius):
						blocked = true
						break
			if blocked:
				e.ai_t = 0.0
				_burst(next_pos, D.GOLD.lightened(0.1), 8, 180.0, 0.28, 2.4)
				_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "撞柱 · 断线", D.GOLD, 15, 0.62)
				camera_shake = maxf(camera_shake, 0.025)
			else:
				e.pos = next_pos
			e.touch_cd = 0.0
			if not bool(e.get("dash_hit", false)) and e.pos.distance_to(player.pos) <= e.radius + player.radius - 2.0:
				if _damage_player(e.dash_dmg, e.pos):
					e.dash_hit = true
					e.touch_cd = 0.55
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				if blocked:
					e.dash_left = 0
				if int(e.dash_left) > 1:
					e.dash_left = int(e.dash_left) - 1
					e.ai = "rearm"
					e.ai_t = 0.22
				else:
					_puppet_finish_dash(e)
		"rearm":
			e.ai_t -= dt
			e.dir = dir
			if e.ai_t <= 0.0:
				_puppet_start_windup(e, dir, 0.32)
		"recover":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "wait"
				e.whiffed = false
				e.attack_t = 3.2
		_:
			e.ai = "wait"


func _ai_usher(e: Dictionary, dt: float, sp: float) -> void:
	var to = player.pos - e.pos
	var d = maxf(to.length(), 0.001)
	var dir = to / d
	e.dir = dir
	if e.ai == "windup":
		e.ai_t -= dt
		if e.ai_t <= 0.0:
			var base_ang = dir.angle()
			_enemy_bullet(e.pos + dir * (e.radius + 5.0), Vector2.from_angle(base_ang) * 238.0, e.bullet_dmg, 7.0, e.color, true)
			_add_ring(e.pos, e.radius * 0.4, e.radius * 1.4, e.color, 0.2, 2.0)
			_flair("lantern", e.pos, base_ang, e.color.lightened(0.2), 72.0, 0.3)
			_play_sfx("tick", 1.05, -10.0)
			e.ai = "chase"
			e.attack_t = 2.0
		return
	e.attack_t = max(0.0, e.attack_t - dt)
	if d < 200.0:
		e.pos -= dir * sp * dt
	elif d > 355.0:
		e.pos += dir * sp * dt
	else:
		var side = 1.0 if int(e.phase * 7.0) % 2 == 0 else -1.0
		e.pos += Vector2(-dir.y, dir.x) * side * sp * 0.55 * dt
	if e.attack_t <= 0.0 and d < 540.0:
		e.ai = "windup"
		e.ai_t = 0.44
		_flair("lantern", e.pos, dir.angle(), e.color.lightened(0.24), 38.0, 0.44)


func _ai_feature_actor(e: Dictionary, dt: float, sp: float) -> void:
	# Six specialty enemies, each with a visible answer:
	# leave the drop circle / break the paper shield / step behind the mirror /
	# step off the red thread / interrupt the fuse / punish the puppet's whiff.
	var to: Vector2 = player.pos - e.pos
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	var kind: String = String(e.kind)
	if kind == "sandbag":
		match String(e.ai):
			"track":
				e.dir = dir
				e.air_h = 0.0
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 240.0:
					e.pos += dir * sp * 0.82 * dt
				if e.attack_t <= 0.0:
					e.ai = "mark"
					e.ai_t = 0.80
					e.mark_pos = _arena_clamp(player.pos, e.radius)
					e.slam_hit = false
					e.air_h = 0.0
					_add_ring(e.mark_pos, 14.0, 75.0, D.ROSE.lightened(0.18), 0.80, 3.4)
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "坠景 · 离开落点", D.GOLD.lightened(0.12), 16, 0.72)
					_play_sfx("warn", 0.86, -11.0)
			"mark":
				e.ai_t -= dt
				e.air_h = 0.0
				if e.ai_t <= 0.0:
					e.ai = "leap"
					e.ai_t = SANDBAG_LEAP_TIME
					e.slam_from = e.pos
					e.slam_hit = false
					_play_sfx("swing", 0.72, -6.0)
			"leap":
				# 抛出去的是沙袋本身：从起跳点沿抛物线砸到锁定落点。
				e.ai_t -= dt
				var flight: float = clampf(1.0 - e.ai_t / SANDBAG_LEAP_TIME, 0.0, 1.0)
				var start_pos: Vector2 = e.get("slam_from", e.pos)
				e.pos = start_pos.lerp(e.mark_pos, flight * flight * (3.0 - 2.0 * flight))
				e.air_h = sin(PI * flight) * 1.52
				if (e.mark_pos - start_pos).length_squared() > 1.0:
					e.dir = (e.mark_pos - start_pos).normalized()
				if e.ai_t <= 0.0:
					e.ai = "slam"
					e.ai_t = SANDBAG_IMPACT_TIME
					e.pos = e.mark_pos
					e.air_h = 0.0
					e.slam_hit = false
			"slam":
				e.ai_t -= dt
				e.air_h = 0.0
				if not bool(e.get("slam_hit", false)):
					e.slam_hit = true
					var mark: Vector2 = e.mark_pos
					_add_ring(mark, 22.0, 86.0, D.GOLD.lightened(0.18), 0.28, 4.0)
					_burst(mark, D.GOLD, 20, 290.0, 0.4, 2.8)
					camera_shake = maxf(camera_shake, 0.04)
					if player.pos.distance_to(mark) <= 75.0:
						_damage_player(e.dash_dmg, mark)
				if e.ai_t <= 0.0:
					e.ai = "recover"
					e.ai_t = SANDBAG_RECOVER_TIME
					e.dormant = true
					_add_float(e.pos + Vector2(0.0, -e.radius - 26.0), "落地 · 短暂僵直", D.GOLD, 15, 0.68, 26.0)
			"recover":
				e.ai_t -= dt
				e.air_h = 0.0
				if e.ai_t <= 0.0:
					e.ai = "track"
					e.dormant = false
					e.attack_t = maxf(1.55, 2.20 - 0.12 * float(e.ai_tier))
			_:
				e.ai = "track"
	elif kind == "dancer":
		match String(e.ai):
			"glide":
				e.dir = dir
				e.dormant = false
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 150.0:
					e.pos += dir * sp * dt
				if e.attack_t <= 0.0 and d <= 150.0:
					e.ai = "warning"
					e.ai_t = 0.80
					e.dir = dir
					_add_ring(e.pos, 16.0, 110.0, D.ROSE.lightened(0.15), 0.80, 3.2)
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "旋步将起", D.GOLD.lightened(0.12), 16, 0.72)
					_play_sfx("warn", 1.02, -11.0)
			"warning":
				e.ai_t -= dt
				e.dir = dir
				if e.ai_t <= 0.0:
					e.ai = "whirl"
					e.ai_t = 0.48
					e.whirl_hit = false
					_add_ring(e.pos, 18.0, 110.0, D.ROSE.lightened(0.15), 0.46, 3.6)
					_play_sfx("swing", 0.96, -9.0)
			"whirl":
				e.ai_t -= dt
				if not bool(e.get("whirl_hit", false)) and player.pos.distance_to(e.pos) <= 110.0:
					if _damage_player(e.dash_dmg, e.pos):
						e.whirl_hit = true
						player.dancer_slow_t = maxf(float(player.get("dancer_slow_t", 0.0)), 0.80)
						_add_float(player.pos + Vector2(0.0, -34.0), "慢了半拍", D.ROSE.lightened(0.15), 16, 0.68, 30.0)
						_add_ring(player.pos, 18.0, 76.0, D.ROSE, 0.25, 2.4)
				if e.ai_t <= 0.0:
					e.ai = "recover"
					e.ai_t = DANCER_RECOVER_TIME
					e.dormant = true
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "脱力 · 受伤加重", D.GOLD, 16, 0.74, 27.0)
					_add_ring(e.pos, 8.0, float(e.radius) + 40.0, D.GOLD, 0.3, 2.8)
			"recover":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "glide"
					e.dormant = false
					e.attack_t = 0.55
			_:
				e.ai = "glide"
	elif kind == "prompter":
		e.shield_cd = maxf(0.0, float(e.get("shield_cd", 0.0)) - dt)
		e.dir = dir
		var linked: Dictionary = {}
		var shield_owner: int = int(e.get("shield_uid", -1))
		if shield_owner >= 0:
			for o in enemies:
				if o.uid == shield_owner and not o.dead and o.hp > 0.0 and float(o.get("paper_shield", 0.0)) > 0.0:
					linked = o
					break
			if linked.is_empty():
				e.shield_uid = -1
		if String(e.ai) == "focus":
			e.ai_t -= dt
			if not linked.is_empty():
				e.dir = (linked.pos - e.pos).normalized()
			elif int(e.get("shield_target_uid", -1)) >= 0:
				for o in enemies:
					if o.uid == int(e.shield_target_uid) and not o.dead and o.hp > 0.0:
						e.dir = (o.pos - e.pos).normalized()
						break
			if e.ai_t <= 0.0:
				var target: Dictionary = {}
				var best_d: float = INF
				for o in enemies:
					if o.uid == e.uid or o.dead or o.hp <= 0.0 or bool(o.get("is_boss", false)):
						continue
					if float(o.get("paper_shield", 0.0)) > 0.0:
						continue
					var sd: float = o.pos.distance_squared_to(e.pos)
					if sd < best_d:
						best_d = sd
						target = o
				if not target.is_empty():
					var paper_amount: float = float(target.max_hp) * 0.25
					target.paper_shield = maxf(float(target.get("paper_shield", 0.0)), paper_amount)
					target.paper_shield_from = e.uid
					e.shield_uid = target.uid
					e.shield_cd = 4.5
					_add_ring(target.pos, 8.0, float(target.radius) + 44.0, D.CREAM, 0.32, 3.0)
					_burst(target.pos, D.CREAM, 12, 190.0, 0.4, 2.4)
					_add_float(target.pos + Vector2(0.0, -float(target.radius) - 34.0), "纸页护盾", D.CREAM, 16, 0.72, 28.0)
					_play_sfx("tick", 1.24, -12.0)
				else:
					e.shield_cd = 1.0
				e.ai = "chase"
			return
		if String(e.ai) == "paper":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				_enemy_bullet(e.pos + e.dir * (e.radius + 5.0), e.dir * 168.0, e.dash_dmg * 0.85, 5.0, D.CREAM, false)
				_add_ring(e.pos, 5.0, 30.0, D.CREAM, 0.2, 2.0)
				_play_sfx("tick", 1.18, -13.0)
				e.ai = "chase"
				e.shield_cd = 1.9
			return
		if d < 230.0:
			e.pos -= dir * sp * dt
		elif d > 395.0:
			e.pos += dir * sp * dt
		else:
			var side: float = 1.0 if int(e.phase * 5.0) % 2 == 0 else -1.0
			e.pos += Vector2(-dir.y, dir.x) * side * sp * 0.54 * dt
		if e.shield_cd <= 0.0 and linked.is_empty():
			var best: Dictionary = {}
			var best_d2: float = INF
			for o in enemies:
				if o.dead or o.hp <= 0.0 or o.uid == e.uid or bool(o.get("is_boss", false)):
					continue
				var sd2: float = o.pos.distance_squared_to(e.pos)
				if sd2 < best_d2:
					best_d2 = sd2
					best = o
			if not best.is_empty():
				e.ai = "focus"
				e.ai_t = 0.42
				e.shield_target_uid = best.uid
				e.dir = (best.pos - e.pos).normalized()
				_add_ring(e.pos, 6.0, 32.0, D.CREAM, 0.3, 2.2)
				_play_sfx("tick", 0.9, -14.0)
			elif d < 610.0:
				e.ai = "paper"
				e.ai_t = 0.36
				e.dir = dir
				_add_ring(e.pos, 4.0, 28.0, D.CREAM, 0.28, 1.8)
	elif kind == "mirrorservant":
		e.guard_ping = maxf(0.0, float(e.get("guard_ping", 0.0)) - dt)
		match String(e.ai):
			"open":
				e.ai_t -= dt
				e.dir = dir
				if d > 148.0:
					e.pos += dir * sp * 0.55 * dt
				if e.ai_t <= 0.0:
					e.ai = "guard"
					e.ai_t = 3.15 - 0.12 * float(maxi(0, int(e.ai_tier) - 1))
					e.guard_dir = dir
					e.dir = dir
					e.guard_ping = 0.3
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "镜面举起来了", D.GUILE_COLOR.lightened(0.22), 16, 0.65, 28.0)
					_play_sfx("tick", 0.94, -12.0)
			"guard":
				e.ai_t -= dt
				# 举镜期间一直面向玩家；最后甩出的三枚镜片也跟着最后的朝向走。
				e.guard_dir = dir
				e.dir = dir
				if e.ai_t <= 0.0:
					var glass := Color("#b9ddff")
					for k in range(3):
						var a: float = e.guard_dir.angle() + (float(k) - 1.0) * 0.24
						var shot_dir: Vector2 = Vector2.from_angle(a)
						_enemy_bullet(e.pos + shot_dir * (e.radius + 10.0), shot_dir * (182.0 + 8.0 * float(e.ai_tier)), e.bullet_dmg, 6.5, glass, false, "shard")
					_add_ring(e.pos, 10.0, 52.0, glass, 0.28, 2.6)
					_play_sfx("thread", 1.12, -11.0)
					e.ai = "lowered"
					e.ai_t = MIRROR_RECOVER_TIME
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "收镜 · 短暂破绽", D.GOLD, 16, 0.7, 26.0)
			"lowered":
				e.ai_t -= dt
				# 收镜破绽很短，但足够正面一套反击；身体朝向随玩家重新找回目标。
				e.dir = dir
				if d > 148.0:
					e.pos += e.dir * sp * 0.38 * dt
				if e.ai_t <= 0.0:
					e.ai = "guard"
					e.ai_t = 3.15 - 0.12 * float(maxi(0, int(e.ai_tier) - 1))
					e.guard_dir = e.dir
					e.guard_ping = 0.3
					_play_sfx("tick", 0.98, -13.0)
			_:
				e.ai = "open"
				e.ai_t = 0.85
	elif kind == "silkpull":
		match String(e.ai):
			"seek":
				e.dir = dir
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 334.0:
					e.pos += dir * sp * 0.82 * dt
				elif d < 258.0:
					e.pos -= dir * sp * 0.72 * dt
				else:
					var drift: float = 1.0 if int(e.phase * 3.0) % 2 == 0 else -1.0
					e.pos += Vector2(-dir.y, dir.x) * drift * sp * 0.24 * dt
				if e.attack_t <= 0.0 and d >= 250.0 and d <= 380.0:
					e.ai = "aim"
					e.ai_t = 0.70
					e.hook_dir = dir
					e.hook_max = 410.0
					e.hook_len = 0.0
					e.dir = dir
					_play_sfx("thread", 1.18, -11.0)
			"aim":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "hook"
					e.hook_len = float(e.radius) + 4.0
					e.hook_hit = false
					_play_sfx("thread", 1.36, -9.0)
			"hook":
				var old_len: float = float(e.hook_len)
				var new_len: float = minf(old_len + 980.0 * dt, float(e.get("hook_max", 410.0)))
				var hdir: Vector2 = e.hook_dir
				var steps: int = maxi(1, int(ceil(maxf(new_len - old_len, 0.01) / 8.0)))
				var end_len: float = new_len
				var hit_player: bool = false
				var stopped: bool = false
				for k in range(1, steps + 1):
					var idx: float = float(k) / float(steps)
					var probe_len: float = lerpf(old_len, new_len, idx)
					var probe: Vector2 = e.pos + hdir * probe_len
					if not _room_rect(room_i).grow(-4.0).has_point(probe):
						end_len = probe_len
						stopped = true
						break
					for pillar in room_pillars.get(room_i, []):
						if probe.distance_to(pillar.pos) < float(pillar.radius) + 4.0:
							stopped = true
							break
					if stopped:
						end_len = probe_len
						break
					if not hit_player and probe.distance_to(player.pos) <= float(player.radius) + 6.0:
						if _damage_player(e.dash_dmg, e.pos):
							hit_player = true
							end_len = probe_len
							break
				e.hook_len = end_len
				if hit_player:
					var pull: Vector2 = e.pos - player.pos
					if pull.length_squared() > 0.01:
						player.pos = _constrain_player(player.pos + pull.normalized() * 128.0)
					e.touch_cd = maxf(e.touch_cd, 0.45)
					e.hook_hit = true
					e.ai = "rest"
					player.silk_slow_t = maxf(float(player.get("silk_slow_t", 0.0)), 0.72)
					e.ai_t = SILK_HOOK_REST_TIME
					_add_ring(player.pos, 10.0, 58.0, D.GUILE_COLOR.lightened(0.18), 0.25, 2.4)
					_add_float(player.pos + Vector2(0.0, -34.0), "被牵了一步", D.GUILE_COLOR.lightened(0.15), 16, 0.7, 28.0)
					_play_sfx("thread", 0.74, -7.0)
				elif stopped or new_len >= float(e.get("hook_max", 410.0)) - 0.01:
					e.ai = "rest"
					e.ai_t = SILK_MISS_REST_TIME
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "空钩 · 垂下歇气", D.CREAM, 15, 0.72, 26.0)
					_burst(e.pos + hdir * end_len, D.GUILE_COLOR.lightened(0.2), 8, 130.0, 0.3, 2.2)
			"rest":
				e.ai_t -= dt
				e.dir = e.hook_dir if e.get("hook_dir", Vector2.ZERO).length_squared() > 0.01 else dir
				if e.ai_t <= 0.0:
					e.ai = "seek"
					e.attack_t = maxf(2.0, 2.55 - 0.12 * float(e.ai_tier))
			_:
				e.ai = "seek"
	elif kind == "alarm":
		match String(e.ai):
			"chase":
				e.dir = dir
				e.dormant = false
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 160.0:
					e.pos += dir * sp * dt
				if d <= 160.0 and e.attack_t <= 0.0:
					e.ai = "fuse"
					e.ai_t = 1.60
					e.dir = dir
					e.dormant = true
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "上发条 · 快打断", D.GOLD.lightened(0.16), 17, 0.8, 28.0)
					_play_sfx("warn", 1.0, -10.0)
			"fuse":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					var blast_pos: Vector2 = e.pos
					for k in range(3):
						_add_ring(blast_pos, 20.0, 98.0 + float(k) * 8.0, D.GOLD.lightened(0.15), 0.32 + float(k) * 0.03, 3.4)
					_burst(blast_pos, D.GOLD, 28, 360.0, 0.5, 3.2)
					screen_flash = maxf(screen_flash, 0.35)
					flash_color = D.GOLD
					camera_shake = maxf(camera_shake, 0.085)
					_play_sfx("bell", 0.66, 0.0)
					if player.pos.distance_to(blast_pos) <= 90.0:
						_damage_player(e.dash_dmg, blast_pos)
					for o in enemies.duplicate():
						if o.uid == e.uid or o.dead or o.hp <= 0.0:
							continue
						if o.pos.distance_to(blast_pos) <= 90.0 + float(o.radius) * 0.4:
							_damage_enemy(o, e.dash_dmg * 0.9, D.GOLD, false, false, blast_pos)
							_knock(o, (o.pos - blast_pos).normalized(), 170.0)
					_kill_enemy(e)
			_:
				e.ai = "chase"
	else:
		e.ai = "chase"


func _update_forge_boss(e: Dictionary, dt: float, sp: float, dist: float, ang: float, ratio: float) -> void:
	var f = D.FLOORS[night_i]
	var big: bool = String(e.pattern) == "forge_boss"
	var phase: int = (3 if ratio < 0.30 else (2 if ratio < 0.62 else 1)) if big else 1
	if phase > int(e.phase_i):
		e.phase_i = phase
		# Interrupt the old action cleanly so a form change never leaves a boss
		# visually airborne or committed to a previous lunge.
		e.mode = 0
		e.mode_t = 0.0
		e.air_h = 0.0
		e.dormant = false
		e.knock = Vector2.ZERO
		e.attack_t = 0.58
		_add_ring(e.pos, 30.0, 215.0 + 26.0 * float(phase), f.accent2, 0.58, 5.0)
		_add_ring(e.pos, 18.0, 162.0, f.accent, 0.42, 3.2)
		_burst(e.pos, f.accent2, 24 + phase * 4, 360.0, 0.68, 3.4)
		_enemy_fx_add("ring_gap", e.pos, 0.10, 0.58, 0.12, 0.0, f.accent2,
			{"r0": 34.0, "r1": 280.0 + phase * 24.0, "thick": 22.0, "gap": 1.45,
			"gap0": ang, "spin": 0.0, "look": "furnace_ring"})
		_add_float(e.pos + Vector2(0.0, -e.radius - 48.0), "炉门全开！" if phase >= 3 else "炉温上升！", f.accent2, 21, 0.95)
		screen_flash = maxf(screen_flash, 0.55)
		flash_color = f.accent2
		camera_shake = maxf(camera_shake, 0.10)
		_play_sfx("boss", 0.82, -4.0)
	# Each melee action has a locked wind-up, committed active frames and a
	# longer recovery. The recovery is the player's punish window.
	var mode: int = int(e.get("mode", 0))
	if int(e.get("forge_mode_prev", -1)) != mode:
		e.forge_mode_prev = mode
		e.forge_mode_max = maxf(float(e.get("mode_t", 0.01)), 0.01)
	if mode != 0:
		e.mode_t = float(e.mode_t) - dt
		match mode:
			1:
				# Locked wind-up before a short lunge.
				e.dir = Vector2.from_angle(float(e.lock_ang))
				e.air_h = 0.0
				if float(e.mode_t) <= 0.0:
					e.mode = 2
					e.mode_t = float(e.get("forge_active", 0.24))
					e.mode_dur = e.mode_t
					e.dormant = false
					_play_sfx("beat", 0.76 if big else 0.92, -5.0)
					camera_shake = maxf(camera_shake, 0.055 if big else 0.035)
			2:
				var dur: float = maxf(float(e.get("mode_dur", 0.24)), 0.01)
				var prog: float = clampf(1.0 - float(e.mode_t) / dur, 0.0, 1.0)
				var from_pos: Vector2 = e.get("forge_from", e.pos)
				var to_pos: Vector2 = e.get("forge_to", e.pos)
				e.pos = from_pos.lerp(to_pos, smoothstep(0.0, 1.0, prog))
				e.air_h = 0.0
				if float(e.mode_t) <= 0.0:
					e.pos = to_pos
					e.mode = 3
					e.mode_t = float(e.get("forge_recover", 0.52))
					e.dormant = true
			3:
				e.air_h = 0.0
				if float(e.mode_t) <= 0.0:
					e.mode = 0
					e.dormant = false
					e.attack_t = float(e.get("forge_wait", 0.64))
			4:
				# Leap wind-up. The target is locked to the ground marker so late
				# steering cannot silently move the hit circle away from it.
				var mark: Vector2 = e.get("forge_impact", e.pos)
				var leap_dir: Vector2 = mark - e.pos
				if leap_dir.length_squared() > 1.0:
					leap_dir = leap_dir.normalized()
					var from_ang: float = float(e.lock_ang)
					var steer: float = clampf(dt * (3.4 if big else 4.0), 0.0, 0.22)
					e.lock_ang = from_ang + angle_difference(from_ang, leap_dir.angle()) * steer
					e.dir = Vector2.from_angle(e.lock_ang)
				if float(e.mode_t) <= 0.0:
					var land_dir: Vector2 = Vector2.from_angle(e.lock_ang)
					e.mode = 5
					e.mode_t = 0.24
					e.mode_dur = 0.24
					e.forge_from = e.pos
					e.forge_to = _arena_clamp(mark - land_dir * (82.0 if big else 58.0), e.radius)
					e.dormant = false
			5:
				var jump_dur: float = maxf(float(e.get("mode_dur", 0.24)), 0.01)
				var jp: float = clampf(1.0 - float(e.mode_t) / jump_dur, 0.0, 1.0)
				var jf: Vector2 = e.get("forge_from", e.pos)
				var jt: Vector2 = e.get("forge_to", e.pos)
				e.pos = jf.lerp(jt, smoothstep(0.0, 1.0, jp))
				e.air_h = sin(jp * PI) * (0.64 if big else 0.46)
				if float(e.mode_t) <= 0.0:
					e.pos = jt
					e.air_h = 0.0
					var impact: Vector2 = e.get("forge_impact", e.pos)
					if big:
						var escape_ang: float = (player.pos - impact).angle()
						_enemy_fx_add("ring_gap", impact, 0.18, 0.70, 0.16, float(e.bullet_dmg) * 0.86, f.accent2,
							{"r0": 40.0, "r1": 264.0 + phase * 26.0, "thick": 30.0, "gap": 1.36,
							"gap0": escape_ang, "spin": 0.0, "look": "furnace_ring"})
						_add_ring(impact, 22.0, 154.0, f.accent, 0.34, 4.2)
					else:
						_enemy_fx_add("cross", impact, 0.16, 0.20, 0.22, float(e.bullet_dmg) * 0.92, f.accent,
							{"ang": float(e.lock_ang) + PI * 0.25, "arms": 4, "length": 236.0,
							"halfwidth": 22.0, "look": "forge_hammer"})
						_add_ring(impact, 18.0, 104.0, f.accent2, 0.30, 3.6)
					_burst(impact, f.accent2, 18, 310.0, 0.46, 3.0)
					camera_shake = maxf(camera_shake, 0.12 if big else 0.075)
					_play_sfx("hit", 0.68 if big else 0.84, -3.0)
					e.mode = 3
					e.mode_t = float(e.get("forge_recover", 0.62))
					e.dormant = true
			6, 7:
				if float(e.mode_t) <= 0.0:
					e.mode = 3
					e.mode_t = float(e.get("forge_recover", 0.58))
					e.dormant = true
		return
	# Between attacks the boss circles at its own preferred melee spacing.
	var max_gap: float = 292.0 if big else 214.0
	var min_gap: float = 168.0 if big else 112.0
	if dist > max_gap:
		e.pos += Vector2.from_angle(ang) * sp * dt
	elif dist < min_gap:
		e.pos -= Vector2.from_angle(ang) * sp * (0.58 if big else 0.74) * dt
	e.attack_t -= dt
	if e.attack_t > 0.0:
		return
	e.pattern_i += 1
	var seq: int = int(e.pattern_i) - 1
	if not big:
		match seq % 3:
			0:
				# 铜锤横扫：先横扫再踏步追近，收招时停在锤头一侧。
				e.lock_ang = ang
				var dir0: Vector2 = Vector2.from_angle(ang)
				_enemy_fx_add("sector", e.pos, 0.62, 0.24, 0.22, e.bullet_dmg, f.accent,
					{"ang": ang, "half": 0.55, "r0": 30.0, "r1": 232.0, "sweep": 1.02, "look": "foreman_sweep", "follow_uid": int(e.uid)})
				e.mode = 1
				e.mode_t = 0.62
				e.forge_from = e.pos
				e.forge_to = _arena_clamp(e.pos + dir0 * 116.0, e.radius)
				e.forge_active = 0.24
				e.forge_recover = 0.54
				e.forge_wait = 0.48 if ratio < 0.5 else 0.72
				e.dormant = true
			1:
				# 炉砧坠击：圆点落锤后留下十字裂缝，先逼退再封走位。
				var impact0: Vector2 = _arena_clamp(player.pos, e.radius + 10.0)
				_enemy_fx_add("circle", impact0, 0.78, 0.18, 0.26, e.bullet_dmg, f.accent,
					{"radius": 72.0, "look": "forge_mini"})
				e.mode = 4
				e.mode_t = 0.78
				e.forge_impact = impact0
				e.lock_ang = ang
				e.forge_recover = 0.58
				e.forge_wait = 0.48 if ratio < 0.5 else 0.72
				e.dormant = true
			2:
				# 拖锤突刺：细长预警对应一次更远的直线冲锋。
				e.lock_ang = ang
				var dir2: Vector2 = Vector2.from_angle(ang)
				_enemy_fx_add("sector", e.pos, 0.70, 0.20, 0.24, e.bullet_dmg, f.accent,
					{"ang": ang, "half": 0.30, "r0": 32.0, "r1": 294.0, "sweep": 0.0, "look": "foreman_thrust", "follow_uid": int(e.uid)})
				e.mode = 1
				e.mode_t = 0.70
				e.forge_from = e.pos
				e.forge_to = _arena_clamp(e.pos + dir2 * 188.0, e.radius)
				e.forge_active = 0.20
				e.forge_recover = 0.62
				e.forge_wait = 0.54 if ratio < 0.5 else 0.78
				e.dormant = true
	else:
		var order: Array = [0, 1, 3] if phase == 1 else ([0, 1, 2, 3] if phase == 2 else [1, 0, 2, 1, 3, 2])
		var kit: int = int(order[seq % order.size()])
		match kit:
			0:
				# 熔金大回斩：较慢但覆盖极宽，必须提前绕背或闪出弧线。
				e.lock_ang = ang
				var dirw: Vector2 = Vector2.from_angle(ang)
				var w_wind: float = 0.88 - 0.05 * float(phase - 1)
				var w_sweep: float = 1.58 + 0.18 * float(phase - 1)
				var w_reach: float = 308.0 + 10.0 * float(phase)
				_enemy_fx_add("sector", e.pos, w_wind, 0.38 + 0.02 * float(phase - 1), 0.26, e.bullet_dmg, f.accent,
					{"ang": ang, "half": 0.58 + 0.025 * float(phase - 1), "r0": 38.0, "r1": w_reach,
					"sweep": w_sweep, "look": "molten_cleave", "follow_uid": int(e.uid)})
				e.mode = 1
				e.mode_t = w_wind
				e.forge_from = e.pos
				e.forge_to = _arena_clamp(e.pos + dirw * (132.0 + 28.0 * float(phase)), e.radius)
				e.forge_active = 0.38 + 0.02 * float(phase - 1)
				e.forge_recover = 0.68 - 0.05 * float(phase - 1)
				e.forge_wait = 0.62 - 0.08 * float(phase - 1)
				e.dormant = true
			1:
				# 炉心坠击：跳向锁定落点，再用带缺口的环形震波追击。
				var impact1: Vector2 = _arena_clamp(player.pos, e.radius + 12.0)
				var wind1: float = 0.96 - 0.06 * float(phase - 1)
				_enemy_fx_add("circle", impact1, wind1, 0.20, 0.30, float(e.bullet_dmg) * 1.08, f.accent,
					{"radius": 78.0 + 12.0 * float(phase - 1), "look": "forge_vent"})
				e.mode = 4
				e.mode_t = wind1
				e.forge_impact = impact1
				e.lock_ang = ang
				e.forge_recover = 0.72 - 0.05 * float(phase - 1)
				e.forge_wait = 0.58 - 0.08 * float(phase - 1)
				e.dormant = true
			2:
				# 双排炉口：把玩家两侧变成延迟喷发区，逼他决定纵向还是横向走位。
				var center: Vector2 = player.pos
				var side: Vector2 = Vector2.from_angle(ang + PI * 0.5) * (112.0 + 12.0 * float(phase - 2))
				var vent_wind: float = 0.88 - 0.05 * float(phase - 2)
				for p in [center - side, center + side]:
					_enemy_fx_add("circle", _arena_clamp(p, 40.0), vent_wind, 0.24, 0.28, float(e.bullet_dmg) * 0.92, f.accent,
						{"radius": 62.0 + 6.0 * float(phase - 2), "look": "forge_vent"})
				e.mode = 6
				e.mode_t = vent_wind
				e.forge_recover = 0.60 - 0.05 * float(phase - 2)
				e.forge_wait = 0.52 - 0.08 * float(phase - 2)
				e.dormant = true
			3:
				# 炉膛排气：扩散环朝玩家方向留缺口，读得懂缺口就能穿过去。
				var exp_wind: float = 0.90 - 0.04 * float(phase - 1)
				_enemy_fx_add("ring_gap", e.pos, exp_wind, 0.82, 0.12, e.bullet_dmg, f.accent2,
					{"r0": 42.0, "r1": 318.0 + 18.0 * float(phase), "thick": 28.0,
					"gap": 1.25, "gap0": ang, "spin": 0.0, "look": "furnace_ring"})
				e.mode = 7
				e.mode_t = exp_wind
				e.forge_recover = 0.64 - 0.05 * float(phase - 1)
				e.forge_wait = 0.56 - 0.08 * float(phase - 1)
				e.dormant = true
	_play_sfx("warn", 0.73, -7.0)


func _update_boss(e: Dictionary, dt: float, sp: float) -> void:
	var f = D.FLOORS[night_i]
	var to = player.pos - e.pos
	var dist = maxf(to.length(), 0.001)
	var ang = to.angle()
	var ratio = e.hp / e.max_hp
	var shape = true
	e.dir = to / dist
	if String(e.pattern) in ["forge_mini", "forge_boss"]:
		_update_forge_boss(e, dt, sp, dist, ang, ratio)
		return
	match e.pattern:
		"bell":
			e.attack_t -= dt
			var orbit = e.phase + sim_time * 0.5
			var desired = player.pos + Vector2(cos(orbit), sin(orbit)) * 232.0
			e.pos = e.pos.move_toward(_arena_clamp(desired, e.radius + 18.0), sp * dt)
			if e.attack_t <= 0.0:
				e.pattern_i += 1
				if e.pattern_i % 3 == 0:
					_fire_fan(e.pos, ang, 4 if ratio > 0.5 else 5, 0.19, 190.0, e.bullet_dmg, f.accent2, 7.0)
				else:
					var n = 10 if ratio > 0.5 else 12
					_fire_ring(e.pos, n, e.pattern_i * 0.33 + sim_time * 0.06, 182.0, e.bullet_dmg, f.accent, 7.5, false)
				_flair("bell", e.pos, ang, f.accent2.lightened(0.12), 88.0, 0.46)
				e.attack_t = 1.62 if ratio > 0.5 else 1.28
		"curtain":
			e.attack_t -= dt
			if e.mode == 1:
				e.mode_t -= dt
				if e.mode_t <= 0.0:
					e.mode = 2
					e.mode_t = 0.34
					_play_sfx("boss", 0.8, -3.0)
			elif e.mode == 2:
				e.mode_t -= dt
				e.pos += e.dir * 585.0 * dt
				if e.touch_cd <= 0.0 and e.pos.distance_to(player.pos) <= e.radius + player.radius + 2.0:
					if _damage_player(e.dash_dmg, e.pos):
						e.touch_cd = 0.7
				if e.mode_t <= 0.0:
					e.mode = 0
					e.charge_cd = 3.7
					_fire_ring(e.pos, 12, sim_time * 0.4, 186.0, e.bullet_dmg, f.accent, 8.0, false)
					_add_ring(e.pos, 28.0, 160.0, f.accent, 0.35, 4.0)
					_flair("curtain", e.pos, e.dir.angle(), f.accent2.lightened(0.12), 150.0, 0.46)
			else:
				e.charge_cd -= dt
				if dist > 228.0:
					e.pos += e.dir * sp * dt
				elif dist < 155.0:
					e.pos -= e.dir * sp * 0.5 * dt
				if e.charge_cd <= 0.0 and dist < 560.0:
					e.mode = 1
					e.mode_t = 0.62
					_add_float(e.pos + Vector2(0.0, -e.radius - 23.0), "大幕来了！", f.accent2, 16, 0.85)
					_flair("curtain", e.pos, ang, f.accent2, 132.0, 0.6)
					_play_sfx("warn", 0.7, -3.0)
				elif e.attack_t <= 0.0:
					_fire_fan(e.pos, ang, 5, 0.16, 200.0, e.bullet_dmg, f.accent2, 7.5)
					_flair("curtain", e.pos, ang, f.accent2, 106.0, 0.42)
					e.attack_t = 1.8
		"lantern":
			var orbit2 = e.phase + sim_time * 0.48
			var desired2 = player.pos + Vector2(cos(orbit2), sin(orbit2)) * 248.0
			e.pos = e.pos.move_toward(_arena_clamp(desired2, e.radius + 18.0), sp * dt)
			if e.bursts_left > 0:
				e.burst_t -= dt
				if e.burst_t <= 0.0:
					_fire_fan(e.pos, ang, 3, 0.16, 238.0, e.bullet_dmg, f.accent2, 7.0)
					_flair("lantern", e.pos, ang, f.accent2.lightened(0.16), 80.0, 0.32)
					e.bursts_left -= 1
					e.burst_t = 0.2
			else:
				e.attack_t -= dt
				if e.attack_t <= 0.0:
					e.pattern_i += 1
					e.bursts_left = 2 if ratio > 0.5 else 3
					e.burst_t = 0.05
					e.attack_t = 2.15 if ratio > 0.5 else 1.85
					if e.pattern_i % 3 == 0:
						_fire_ring(e.pos, 8, e.phase + sim_time * 0.3, 178.0, e.bullet_dmg, f.accent, 7.0, true)
						_flair("lantern", e.pos, ang, f.accent.lightened(0.15), 122.0, 0.42)
		"choir":
			var home3: Vector2 = _room_center(room_i)
			var desired3 = Vector2(home3.x + sin(sim_time * 0.42 + e.phase) * 172.0, home3.y - 124.0 + sin(sim_time * 0.33 + e.phase) * 30.0)
			e.pos = e.pos.move_toward(desired3, sp * dt)
			if e.spiral_left > 0.0:
				e.spiral_left -= dt
				e.spiral_fire_t -= dt
				if e.spiral_fire_t <= 0.0:
					e.spiral_fire_t = 0.135
					var arms = 3 if ratio > 0.5 else 4
					e.spin += 0.27
					for k in range(arms):
						var a = e.spin + TAU * float(k) / float(arms)
						_enemy_bullet(e.pos + Vector2.from_angle(a) * 23.0, Vector2.from_angle(a) * 182.0, e.bullet_dmg, 7.5, f.accent2, true)
				if e.spiral_left <= 0.0:
					e.spiral_cd = 2.35
			else:
				e.spiral_cd -= dt
				e.attack_t -= dt
				if e.spiral_cd <= 0.0:
					e.spiral_left = 2.45
					e.spiral_fire_t = 0.03
					e.spin = sim_time
					e.attack_t = maxf(e.attack_t, 0.9)
					_add_float(e.pos + Vector2(0.0, -e.radius - 24.0), "和声！", f.accent2, 17, 0.95)
					_flair("choir", e.pos, ang, f.accent2, 128.0, 0.82)
					_play_sfx("boss", 1.1, -6.0)
				elif e.attack_t <= 0.0:
					_fire_fan(e.pos, ang, 7, 0.14, 218.0, e.bullet_dmg, f.accent, 7.5, false)
					_flair("choir", e.pos, ang, f.accent, 92.0, 0.44)
					e.attack_t = 1.88
		"referee":
			if e.mode == 1:
				e.mode_t -= dt
				if e.mode_t <= 0.0:
					e.mode = 2
					e.mode_t = 0.28
					_play_sfx("dash", 0.7, -5.0)
			elif e.mode == 2:
				e.mode_t -= dt
				e.pos += e.dir * 720.0 * dt
				if e.touch_cd <= 0.0 and e.pos.distance_to(player.pos) <= e.radius + player.radius + 2.0:
					if _damage_player(e.dash_dmg, e.pos):
						e.touch_cd = 0.55
				if e.mode_t <= 0.0:
					e.mode = 0
					e.charge_cd = 2.45
					_fire_ring(e.pos, 8, sim_time * 0.33, 195.0, e.bullet_dmg, f.accent2, 7.5, true)
			else:
				e.charge_cd -= dt
				e.attack_t -= dt
				if dist > 180.0:
					e.pos += e.dir * sp * dt
				elif dist < 100.0:
					e.pos -= e.dir * sp * 0.35 * dt
				else:
					e.pos += Vector2(-e.dir.y, e.dir.x) * sin(sim_time * 1.7 + e.phase) * sp * 0.6 * dt
				if e.charge_cd <= 0.0 and dist < 500.0:
					e.mode = 1
					e.mode_t = 0.43
					_add_ring(e.pos, e.radius + 10.0, e.radius + 58.0, f.accent2, 0.38, 3.0)
					_flair("clock", e.pos, ang, f.accent2.lightened(0.15), e.radius + 62.0, 0.43)
					_play_sfx("warn", 1.2, -6.0)
				elif e.attack_t <= 0.0:
					_fire_fan(e.pos, ang, 4, 0.17, 228.0, e.bullet_dmg, f.accent2, 7.0, true)
					_flair("clock", e.pos, ang, f.accent, 82.0, 0.32)
					e.attack_t = 1.4
		"finale":
			var want_phase = 3 if ratio <= 0.30 else (2 if ratio <= 0.62 else 1)
			if want_phase > e.phase_i:
				e.phase_i = want_phase
				_fire_ring(e.pos, 15 if want_phase == 2 else 21, sim_time * 0.4, 200.0, e.bullet_dmg, f.accent, 8.0, false)
				_add_ring(e.pos, 30.0, 240.0, f.accent2, 0.5, 5.0)
				_flair("finale", e.pos, ang, f.accent2, 230.0, 0.78)
				_add_float(e.pos + Vector2(0.0, -e.radius - 34.0), "“谢幕？”" if want_phase == 2 else "“最后一声。”", f.accent2, 21, 1.4)
				screen_flash = 0.9
				flash_color = f.accent2
				_play_sfx("boss", 0.76, -1.0)
				if want_phase == 2:
					for k in range(2):
						var p = _room_center(room_i) + Vector2(-310.0 if k == 0 else 310.0, -106.0)
						var add = _spawn_enemy(String(D.FLOOR_ENEMY_ROSTER[night_i][k % 2]), _arena_clamp(p, 30.0))
						add.spawn_t = 0.7
						add.pos = _arena_clamp(p, add.radius)
					_burst(e.pos, f.accent2, 24, 380.0, 0.7, 3.5)
			if dist > 258.0:
				e.pos += e.dir * sp * dt
			elif dist < 168.0:
				e.pos -= e.dir * sp * 0.7 * dt
			e.pos += Vector2(-e.dir.y, e.dir.x) * sin(sim_time * 0.75 + e.phase) * sp * 0.4 * dt
			if e.spiral_left > 0.0:
				e.spiral_left -= dt
				e.spiral_fire_t -= dt
				if e.spiral_fire_t <= 0.0:
					e.spiral_fire_t = 0.135 if want_phase > 1 else 0.16
					var arms2 = 2 + want_phase
					e.spin += 0.24 + 0.04 * want_phase
					for k in range(arms2):
						var a2 = e.spin + TAU * float(k) / float(arms2)
						_enemy_bullet(e.pos + Vector2.from_angle(a2) * 27.0, Vector2.from_angle(a2) * (184.0 + 9.0 * want_phase), e.bullet_dmg, 8.0, f.accent2, shape)
				if e.spiral_left <= 0.0:
					e.spiral_cd = 2.1 if want_phase > 1 else 2.8
			else:
				e.spiral_cd -= dt
				e.attack_t -= dt
				if e.spiral_cd <= 0.0:
					e.spiral_left = 2.8 if want_phase >= 3 else 2.4
					e.spiral_fire_t = 0.03
					e.spin = sim_time
					e.attack_t = maxf(e.attack_t, 1.0)
					_flair("finale", e.pos, ang, f.accent2.lightened(0.12), 156.0, 0.66)
					_play_sfx("boss", 1.0, -6.0)
				elif e.attack_t <= 0.0:
					_fire_fan(e.pos, ang, 4 + want_phase, 0.15, 228.0 + 8.0 * want_phase, e.bullet_dmg, f.accent, 8.0, false)
					_flair("finale", e.pos, ang, f.accent, 88.0, 0.4)
					e.attack_t = 1.6 - 0.12 * want_phase


func _start_boss_ultimate(e: Dictionary) -> void:
	var ni: int = clampi(night_i, 0, BOSS_ULTIMATES.size() - 1)
	var kind: String = BOSS_ULTIMATES[ni]
	var rect: Rect2 = _room_rect(room_i)
	var c: Vector2 = rect.get_center()
	var data: Dictionary = {}
	var intro := 1.0
	var duration := 5.0
	var hint_override := ""
	match kind:
		"red_curtain":
			var red_stage: int = clampi(int(e.get("red_curtain_stage", 0)) + 1, 1, 2)
			var close_time: float = 5.0 if red_stage == 1 else 3.6
			intro = 0.8
			duration = intro + close_time + 0.65
			var hook_inset_x: float = rect.size.x * 0.27
			var hook_top_y: float = rect.position.y + rect.size.y * 0.37
			var hook_bottom_y: float = rect.position.y + rect.size.y * 0.68
			var hook_nodes: Array = [
				{"id": "red_left_top", "pos": Vector2(rect.position.x + hook_inset_x, hook_top_y), "side": "left", "radius": 40.0, "active": true, "broken": false},
				{"id": "red_left_bottom", "pos": Vector2(rect.position.x + hook_inset_x, hook_bottom_y), "side": "left", "radius": 40.0, "active": true, "broken": false},
				{"id": "red_right_top", "pos": Vector2(rect.end.x - hook_inset_x, hook_top_y), "side": "right", "radius": 40.0, "active": true, "broken": false},
				{"id": "red_right_bottom", "pos": Vector2(rect.end.x - hook_inset_x, hook_bottom_y), "side": "right", "radius": 40.0, "active": true, "broken": false},
			]
			data = {
				"stage": red_stage, "intro": intro, "close_time": close_time,
				"nodes": hook_nodes, "interactions": 0,
				"secured": false, "secured_p": 1.0, "close_done": false, "started": false,
			}
			e.red_curtain_stage = red_stage
		"four_choirs":
			var choir_stage: int = 2 if float(e.hp) / maxf(float(e.max_hp), 1.0) >= 0.34 else 3
			# A transformation is a safe beat: clear old shots and leave a real
			# grace window before the independent voices begin their pattern.
			for old_shot in e_bullets:
				_burst(old_shot.pos, old_shot.color, 2, 110.0, 0.22, 1.8)
			e_bullets.clear()
			intro = 0.90
			duration = 6.30 if choir_stage == 2 else 6.50
			var choir_colors: Array = [Color("#ffad66"), Color("#72d7d1"), Color("#ef7da5"), Color("#b79bff")]
			var choir_forms: Array = []
			var resume_choir: bool = not choir_persistent.is_empty() and int(choir_persistent.get("uid", -1)) == int(e.uid) and int(choir_persistent.get("stage", 0)) == choir_stage
			if resume_choir:
				for old_form in choir_persistent.get("forms", []):
					choir_forms.append({"role": String(old_form.get("role", "voice")), "pos": old_form.pos, "radius": float(old_form.get("radius", 32.0 if choir_stage == 2 else 24.0)), "speed": float(old_form.get("speed", 160.0 if choir_stage == 2 else 155.0)), "color": old_form.get("color", choir_colors[choir_forms.size() % choir_colors.size()])})
			elif choir_stage == 2:
				choir_forms = [
					{"role": "chaser", "pos": c + Vector2(-210.0, -155.0), "radius": 32.0, "speed": 162.0, "color": choir_colors[0]},
					{"role": "cutter", "pos": c + Vector2(215.0, 155.0), "radius": 32.0, "speed": 178.0, "color": choir_colors[1]},
				]
			else:
				var four_offsets: Array = [Vector2(-225.0, -165.0), Vector2(225.0, -145.0), Vector2(195.0, 170.0), Vector2(-195.0, 185.0)]
				var four_roles: Array = ["chaser", "ambusher", "flanker", "warden"]
				var four_speeds: Array = [168.0, 176.0, 184.0, 154.0]
				for fi4 in range(4):
					choir_forms.append({"role": String(four_roles[fi4]), "pos": c + (four_offsets[fi4] as Vector2), "radius": 24.0, "speed": float(four_speeds[fi4]), "color": choir_colors[fi4]})
			data = {
				"stage": choir_stage, "center": c, "forms": choir_forms, "colors": choir_colors,
				"bullet_damage": maxf(5.0, float(e.bullet_dmg) * (0.50 if choir_stage == 2 else 0.43)),
				"fired": {}, "fire_flash": {}, "laser_hit": false,
				"player_prev": player.pos, "player_vel": Vector2.ZERO,
				"show_guide_lines": false,
				"nodes": [], "interactions": 0,
			}
			if choir_stage == 2:
				data["lead_fire_times"] = [1.75, 3.20, 4.65]
				data["flank_fire_times"] = [2.08, 3.53, 4.98]
				data["fan_count"] = 5
				data["fan_spread"] = 0.17
				data["shot_speed"] = 190.0
				data["shot_radius"] = 7.0
			else:
				var choir_times: Array = []
				for round_i in range(2):
					var row: Array = []
					for fi3 in range(4):
						row.append((1.60 if round_i == 0 else 3.08) + float(fi3) * 0.16)
					choir_times.append(row)
				data["round_times"] = choir_times
				data["fan_count"] = 4
				data["fan_spread"] = 0.16
				data["shot_speed"] = 186.0
				data["shot_radius"] = 6.5
				# After the four independent ghost volleys, the choir briefly
				# reunites for its signatures: one deliberately slow tracking beam.
				data["converge_start"] = 3.72
				data["converge_end"] = 4.30
				data["converge_from"] = []
				data["converge_cleared"] = false
				data["converge_offsets"] = [Vector2(-27.0, -16.0), Vector2(27.0, -16.0), Vector2(27.0, 16.0), Vector2(-27.0, 16.0)]
				data["laser_start"] = 4.85
				data["laser_end"] = 6.05
				data["laser_turn_speed"] = 0.38
				data["laser_damage"] = 16.0
				data["laser_half_width"] = 24.0
				data["aim_angle"] = 0.0
				data["aim_locked"] = false
				data["laser_angle"] = 0.0
				data["laser_started"] = false
		"zero_bell":
			var bell_stage: int = clampi(int(e.get("bell_slam_stage", 0)) + 1, 1, 2)
			var bells: Array = []
			if bell_stage == 1:
				intro = 0.75
				duration = 3.35
				bells = [{"idx": 0, "pos": player.pos, "spawn_t": 0.0, "track_until": 0.90, "lock_until": 1.20, "impact_t": 1.48, "vanish_t": 2.45, "radius": 82.0, "damage": 18.0, "stun": 0.75, "knock": 26.0, "track_speed": 150.0, "impacted": false, "locked_sfx": false, "seed": run_seed + 811}]
				hint_override = "钟影会慢慢跟着你；红圈锁定时立刻离开大钟落点"
			else:
				intro = 0.55
				duration = 5.60
				var peal_delay: float = 0.82
				for bi5 in range(5):
					var spawn_t: float = 0.55 + float(bi5) * peal_delay
					var impact_t: float = spawn_t + peal_delay
					bells.append({"idx": bi5, "pos": player.pos, "spawn_t": spawn_t, "track_until": spawn_t + 0.38, "lock_until": spawn_t + 0.56, "impact_t": impact_t, "vanish_t": impact_t + 0.88, "radius": 74.0, "damage": 15.0, "stun": 0.38, "knock": 16.0, "track_speed": 215.0, "initialized": false, "impacted": false, "locked_sfx": false, "seed": run_seed + 911 + bi5 * 37})
				hint_override = "终场铃退场后连砸五口大钟；避开红圈，别被钟声定住"
			data = {"stage": bell_stage, "bells": bells, "impact_count": 0, "nodes": [], "interactions": 0}
			e.bell_slam_stage = bell_stage
		"drowned_cyclone":
			var diva_mode: String = String(e.get("drowned_next_mode", "waves"))
			if diva_mode == "waves":
				intro = 0.35
				duration = 5.05
				var diva_waves: Array = []
				var start_angle: float = (player.pos - e.pos).angle()
				for wi in range(3):
					var launch_t2: float = intro + float(wi) * 1.30
					diva_waves.append({
						"idx": wi, "origin": e.pos, "angle": start_angle,
						"spawn_t": launch_t2, "launch_t": launch_t2,
						"vanish_t": launch_t2 + 1.80,
						"radius": 60.0, "radius_max": 780.0, "speed": 400.0,
						"thickness": 96.0, "half_width": 124.0, "damage": 12.0,
						"knock": 30.0, "launched": false, "hit": false,
					})
				data = {"mode": "waves", "origin": e.pos, "waves": diva_waves, "nodes": [], "interactions": 0}
				hint_override = "洋流三连发：浪墙直接出现并沿直线推进，每道相隔1.3秒；横向离开浪带"
			else:
				intro = 0.45
				duration = 5.60
				e.pos = c
				var anchor_angles: Array = [PI / 12.0, PI * 7.0 / 12.0, PI * 13.0 / 12.0]
				var coral_nodes: Array = []
				for ci in range(3):
					var ca: float = float(anchor_angles[ci])
					coral_nodes.append({
						"id": "coral_anchor_%d" % ci, "pos": c + Vector2.from_angle(ca) * 325.0,
						"radius": 42.0, "active": true, "broken": false,
						"broken_at": -1.0, "index": ci,
					})
				data = {
					"mode": "vortex", "center": c, "impact_t": 4.85,
					"pull_start": 0.65, "base_pull_min": 70.0, "base_pull_max": 150.0,
					"final_radius": 99999.0, "global_blast": true, "final_damage": 22.0, "final_knock": 52.0,
					"nodes": coral_nodes, "interactions": 0,
					"anchors_cleared": false, "final_done": false,
				}
				hint_override = "躲开螺旋吸力，打碎三处珊瑚锚；三锚尽断则涡心不会爆炸"
		"four_masks":
			intro = 0.45
			duration = 4.30
			data = {"center": c, "positions": [c + Vector2(0.0, -178.0), c + Vector2(178.0, 0.0), c + Vector2(0.0, 178.0), c + Vector2(-178.0, 0.0)], "true_i": posmod(int(e.uid) + ni * 3, 4), "seen_attack": int(player.attack_seq), "found": false, "fired": {}, "fake": {}}
			e.air_h = -8.0
		"paper_moon_bloom":
			intro = 1.0
			duration = 4.85
			data = {"center": c, "rotation": 0.0, "target": 0.0, "step": 0, "step_len": 0.90, "final_done": false, "sector_stamp": -1}
		"molten_pour":
			var forge_mode: String = String(e.get("forge_ultimate_mode", "ember_laser"))
			if forge_mode == "lava_rain":
				intro = 1.05
				duration = 7.25
				var rain_shots: Array = [1.55, 2.55, 3.55, 4.55, 5.55]
				data = {
					"mode": "lava_rain", "center": c, "start_pos": e.pos,
					"arrival": intro, "shot_times": rain_shots,
					"flight_time": 1.05, "balls": [], "next_shot": 0,
					"ball_radius": rect.size.x / 7.0 * 0.5,
					"damage": 16.0, "knock": 30.0, "guard_active": true,
					"nodes": [], "lava_tiles": [], "pulse_done": false,
				}
				e.forge_guard_active = true
				hint_override = "炉心守势减伤30%：五连熔岩球每发间隔1秒，离开各自落点"
			else:
				intro = 0.70
				duration = 8.40
				data = {
					"mode": "ember_laser", "center": c,
					"target": _arena_clamp(e.pos, 24.0), "target_tile": Rect2(),
					"target_key": -1, "target_valid": false, "beam_on": false,
					"track_speed": 255.0 * 0.80, "zap_interval": 0.72,
					"next_zap": intro + 0.35, "zap_flash": 0.0, "zaps": 0,
					"visited": {}, "lava_tiles": [], "next_key": 1,
					"pulse_done": false, "nodes": [],
				}
				e.forge_guard_active = false
				hint_override = "看准赤烬激光锁定的地砖；游标追你约204px/s，滋中即化为熔岩"
	boss_ultimate = {"kind": kind, "name": BOSS_ULTIMATE_NAMES[ni], "hint": hint_override if hint_override != "" else BOSS_ULTIMATE_HINTS[ni], "uid": int(e.uid), "elapsed": 0.0, "intro": intro, "duration": duration, "data": data}
	e.ultimate_used = true
	e.dormant = true
	e.hidden = kind in ["red_curtain", "four_choirs"] or (kind == "zero_bell" and int(data.get("stage", 1)) == 2)
	e.knock = Vector2.ZERO
	e.air_h = -8.0 if kind == "four_masks" else 0.0
	e.attack_t = 99.0
	_add_ring(e.pos, 24.0, 250.0, D.FLOORS[ni].accent2, 0.62, 5.5)
	_burst(e.pos, D.FLOORS[ni].accent2.lightened(0.15), 24, 330.0, 0.72, 3.2)
	screen_flash = maxf(screen_flash, 0.72)
	flash_color = D.FLOORS[ni].accent2
	camera_shake = maxf(camera_shake, 0.08)
	_play_sfx("boss", 0.78, -2.0)


func _try_boss_ultimate_interaction(bullet: Dictionary) -> bool:
	if boss_ultimate.is_empty():
		return false
	var data: Dictionary = boss_ultimate.data
	var nodes: Array = data.get("nodes", [])
	if nodes.is_empty():
		return false
	var seen: Dictionary = bullet.get("interact_ids", {})
	for ni in range(nodes.size()):
		var node: Dictionary = nodes[ni]
		if not bool(node.get("active", false)) or bool(node.get("broken", false)):
			continue
		var node_pos: Vector2 = node.pos
		if bullet.pos.distance_to(node_pos) > float(bullet.radius) + float(node.radius):
			continue
		var node_id: String = String(node.id)
		if seen.has(node_id):
			continue
		seen[node_id] = true
		bullet["interact_ids"] = seen
		_break_boss_ultimate_node(ni)
		return true
	return false


func _try_melee_boss_interaction(origin: Vector2, aim: Vector2, reach: float, arc: float) -> bool:
	if boss_ultimate.is_empty():
		return false
	var nodes: Array = boss_ultimate.data.get("nodes", [])
	for ni in range(nodes.size()):
		var node: Dictionary = nodes[ni]
		if not bool(node.get("active", false)) or bool(node.get("broken", false)):
			continue
		var node_pos: Vector2 = node.pos
		if _in_cone(node_pos, float(node.radius), origin, aim, reach, arc):
			_break_boss_ultimate_node(ni)
			return true
	return false


func _break_boss_ultimate_node(node_index: int) -> void:
	if boss_ultimate.is_empty():
		return
	var data: Dictionary = boss_ultimate.data
	var kind: String = String(boss_ultimate.kind)
	var nodes: Array = data.get("nodes", [])
	if node_index < 0 or node_index >= nodes.size():
		return
	var node: Dictionary = nodes[node_index]
	node.active = false
	node.broken = true
	nodes[node_index] = node
	data["nodes"] = nodes
	data["interactions"] = int(data.get("interactions", 0)) + 1
	var node_pos: Vector2 = node.pos
	var label := ""
	if kind == "red_curtain":
		var remain: int = maxi(0, 4 - int(data.get("interactions", 0)))
		if remain == 0:
			data["secured"] = true
			var close_time: float = maxf(float(data.get("close_time", 5.0)), 0.01)
			data["secured_p"] = clampf((float(boss_ultimate.elapsed) - float(data.get("intro", 0.8))) / close_time, 0.0, 1.0)
			label = "四钩尽断 · 幕布停住"
		else:
			label = "幕钩断开 · 还剩 %d" % remain
		_play_sfx("firework", 1.05, -5.0)
	elif kind == "zero_bell":
		data["core_broken"] = true
		label = "钟心裂开 · 爆发缩小"
		_play_sfx("bell", 1.16, -4.0)
	elif kind == "drowned_cyclone":
		node["broken_at"] = float(boss_ultimate.elapsed)
		nodes[node_index] = node
		var broken_here := 0
		for check_node in nodes:
			if bool(check_node.get("broken", false)):
				broken_here += 1
		if broken_here >= 3:
			data["anchors_cleared"] = true
			label = "三锚尽断 · 洋流平息"
		else:
			label = "珊瑚断裂 · 吸力减弱 %d/3" % broken_here
		_play_sfx("bell", 0.70 + 0.05 * float(broken_here), -6.0)
	var label_y: float = 86.0 if kind == "four_choirs" else (72.0 if kind in ["zero_bell", "drowned_cyclone"] else -42.0)
	_add_float(node_pos + Vector2(0.0, label_y), label, D.GOLD.lightened(0.12), 18, 0.82, 28.0)
	_add_ring(node_pos, 12.0, 86.0, D.GOLD.lightened(0.16), 0.30, 3.4)
	_burst(node_pos, D.GOLD.lightened(0.2), 15, 260.0, 0.42, 2.8)
	camera_shake = maxf(camera_shake, 0.045)


func _boss_ultimate_grade(st: Dictionary) -> int:
	var count: int = int(st.get("data", {}).get("interactions", 0))
	var kind: String = String(st.get("kind", ""))
	if kind == "red_curtain":
		return 2 if count >= 4 else (1 if count >= 1 else 0)
	if kind == "zero_bell":
		return 2 if bool(st.get("data", {}).get("core_broken", false)) else 0
	if kind == "drowned_cyclone":
		return 2 if count >= 3 else (1 if count >= 1 else 0)
	return 0


func _finish_boss_ultimate(recovered: bool = true) -> void:
	if boss_ultimate.is_empty():
		return
	var uid: int = int(boss_ultimate.get("uid", -1))
	var kind: String = String(boss_ultimate.get("kind", ""))
	var diva_mode: String = String(boss_ultimate.get("data", {}).get("mode", "waves"))
	var forge_mode: String = String(boss_ultimate.get("data", {}).get("mode", "ember_laser"))
	var grade: int = _boss_ultimate_grade(boss_ultimate)
	var choir_data: Dictionary = boss_ultimate.get("data", {}).duplicate(true) if kind == "four_choirs" and recovered else {}
	boss_ultimate.clear()
	var boss: Dictionary = _find_enemy_by_uid(uid)
	if boss.is_empty() or bool(boss.get("dead", false)):
		return
	boss.dormant = false
	boss.air_h = 0.0
	boss.hidden = false
	if kind == "four_choirs" and recovered and not choir_data.is_empty():
		var persistent_forms: Array = choir_data.get("forms", []).duplicate(true)
		var persistent_stage: int = int(choir_data.get("stage", 2))
		choir_persistent = {
			"uid": uid, "stage": persistent_stage, "center": choir_data.get("center", boss.pos),
			"forms": persistent_forms, "colors": choir_data.get("colors", []),
			"player_prev": choir_data.get("player_prev", player.pos), "player_vel": choir_data.get("player_vel", Vector2.ZERO),
		}
		boss.choir_stage = persistent_stage
		boss.choir_attack_cd = 7.2
		boss.hidden = true
		boss.radius = 32.0 if persistent_stage == 2 else 24.0
		boss.contact_dmg = 0.0
		if not persistent_forms.is_empty():
			boss.pos = persistent_forms[0].pos
	if kind == "drowned_cyclone":
		boss.drowned_wave_cd = 8.0 if diva_mode == "waves" else 3.0
	if kind == "molten_pour":
		boss.forge_guard_active = false
		boss.forge_ultimate_cd = 9.0
		boss.mode = 0
		boss.mode_t = 0.0
		boss.air_h = 0.0
		if forge_mode == "ember_laser" and float(boss.hp) / maxf(1.0, float(boss.max_hp)) <= 0.30:
			boss.forge_ultimate_cd = 0.55
	if bool(boss.get("ultimate_repeat", false)) and kind != "four_choirs":
		# The rebuilt headliners use their signature phrase as a recurring
		# second-phase theme instead of a once-only health check.
		boss.ultimate_cd = 10.0
	if recovered:
		var stun_time: float = 1.45 if grade == 0 else (1.95 if grade == 1 else 2.45)
		var break_mult: float = 1.0 if grade == 0 else (1.25 if grade == 1 else 1.45)
		boss.stun_t = maxf(float(boss.get("stun_t", 0.0)), stun_time)
		boss.break_t = stun_time
		boss.break_vuln = break_mult
		boss.attack_t = 1.8
		var break_title: String = "破绽！" if grade == 0 else ("华丽破绽！" if grade == 1 else "安可破绽！")
		var break_col: Color = D.GOLD.lightened(0.18) if grade < 2 else Color("#ffe6a6")
		_add_float(boss.pos + Vector2(0.0, -boss.radius - 42.0), break_title, break_col, 23 if grade == 0 else 25, 1.15)
		_add_ring(boss.pos, 18.0, 170.0, D.GOLD.lightened(0.1), 0.42, 4.5)
		_burst(boss.pos, D.GOLD, 18, 280.0, 0.5, 3.0)
		if grade >= 2:
			for shot in e_bullets:
				_burst(shot.pos, shot.color, 2, 130.0, 0.25, 2.0)
			e_bullets.clear()
			_add_ring(boss.pos, 24.0, 280.0, Color("#ffe6a6"), 0.48, 5.5)
		if kind == "molten_pour":
			camera_shake = maxf(camera_shake, 0.10)


func _point_segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var d: float = ab.length_squared()
	if d < 0.0001:
		return p.distance_to(a)
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / d, 0.0, 1.0))


func _choir_fire_fan(data: Dictionary, form_i: int, flash_key: String) -> void:
	var forms: Array = data.forms
	var form: Dictionary = forms[form_i]
	var origin: Vector2 = form.pos
	var color: Color = form.color
	var ang: float = (player.pos - origin).angle()
	_fire_fan(origin, ang, int(data.fan_count), float(data.fan_spread), float(data.shot_speed), float(data.bullet_damage), color, float(data.shot_radius), false)
	var flashes: Dictionary = data.get("fire_flash", {})
	flashes[flash_key] = 0.24
	data["fire_flash"] = flashes
	var form_flashes: Dictionary = data.get("form_flash", {})
	form_flashes[form_i] = 0.24
	data["form_flash"] = form_flashes
	_add_ring(origin, 10.0, float(form.radius) + 54.0, color, 0.22, 3.0)
	_burst(origin, color, 6, 180.0, 0.28, 2.4)
	_play_sfx("beat", 0.92 + 0.055 * float(form_i), -10.0)


func _choir_next_fire_time(data: Dictionary, form_i: int, t: float) -> float:
	var best: float = 999.0
	if int(data.stage) == 2:
		var times: Array = data.lead_fire_times if form_i == 0 else data.flank_fire_times
		for tm in times:
			if float(tm) > t and float(tm) < best:
				best = float(tm)
	else:
		for row in data.round_times:
			var tm2: float = float(row[form_i])
			if tm2 > t and tm2 < best:
				best = tm2
	return best


func _update_temple_bell_ultimate(st: Dictionary, dt: float) -> void:
	var t: float = float(st.elapsed)
	var data: Dictionary = st.data
	var stage: int = int(data.get("stage", 1))
	var bells: Array = data.get("bells", [])
	for bi in range(bells.size()):
		var bell: Dictionary = bells[bi]
		var age: float = t - float(bell.spawn_t)
		if age < 0.0:
			continue
		if not bool(bell.impacted):
			if not bool(bell.get("initialized", true)):
				bell.initialized = true
				# Each phase-three bell is summoned onto the player's current
				# position, then chases independently until its own lock beat.
				bell.pos = _arena_clamp(player.pos, 48.0)
			if t <= float(bell.track_until):
				var cur_pos: Vector2 = bell.pos
				var next_pos: Vector2 = cur_pos.move_toward(player.pos, float(bell.track_speed) * dt)
				bell.pos = _arena_clamp(next_pos, 48.0)
			if t >= float(bell.track_until) and not bool(bell.get("locked_sfx", false)):
				bell.locked_sfx = true
				_play_sfx("tick", 0.74 + 0.045 * float(int(bell.idx)), -8.0)
				_add_ring(bell.pos, 16.0, float(bell.radius) * 0.72, Color("#e7a65a"), 0.18, 2.6)
			if t >= float(bell.impact_t):
				bell.impacted = true
				data["impact_count"] = int(data.get("impact_count", 0)) + 1
				var hit_pos: Vector2 = bell.pos
				var landed_hit: bool = player.pos.distance_to(hit_pos) <= float(bell.radius)
				var dealt: bool = false
				if landed_hit:
					dealt = _damage_player(float(bell.damage), hit_pos, float(bell.knock))
				if dealt:
					_apply_bell_stun(float(bell.stun) * (1.0 if stage == 1 else 0.72 + 0.08 * float(int(bell.idx))))
				_add_ground_break_fx(hit_pos, 1.12 if stage == 1 else 0.84 + 0.035 * float(int(bell.idx)), int(bell.seed))
				camera_shake = maxf(camera_shake, 0.15 if stage == 1 else 0.10 + 0.012 * float(int(bell.idx)))
				screen_flash = maxf(screen_flash, 0.52 if stage == 1 else 0.34)
				flash_color = Color("#f0b35b")
				_add_ring(hit_pos, 18.0, float(bell.radius) + 46.0, Color("#f3bf6d"), 0.34, 4.8)
				_add_ring(hit_pos, 8.0, float(bell.radius) + 18.0, Color("#ffe6a5"), 0.24, 3.2)
				_burst(hit_pos, Color("#d8a35c"), 24 if stage == 1 else 16, 330.0 if stage == 1 else 265.0, 0.56, 3.3)
				_play_sfx("bell", (0.72 if stage == 1 else 0.86 + 0.055 * float(int(bell.idx))) - 0.1, -1.0)
				_play_sfx("hit", 0.72, -5.0)
				if stage == 1:
					_play_sfx("boss", 0.68, -2.0)
		bells[bi] = bell


func _queen_mask_hit_index(e: Dictionary, point: Vector2, radius: float) -> int:
	if not bool(e.get("is_boss", false)) or bool(e.get("boss_mini", false)) or night_i != 4:
		return -1
	if queen_stage_state.is_empty() or int(queen_stage_state.get("uid", -1)) != int(e.uid) or String(queen_stage_state.get("mode", "")) != "masks":
		return -1
	var masks: Array = queen_stage_state.get("masks", [])
	for i in range(masks.size()):
		var mask: Dictionary = masks[i]
		if bool(mask.get("alive", false)) and point.distance_to(mask.pos) <= radius + float(mask.radius):
			return i
	return -1


func _damage_queen_mask(e: Dictionary, mask_index: int, amount: float) -> void:
	var masks: Array = queen_stage_state.get("masks", [])
	if mask_index < 0 or mask_index >= masks.size():
		return
	var mask: Dictionary = masks[mask_index]
	if not bool(mask.get("alive", false)):
		return
	var mask_pos: Vector2 = mask.pos
	if not bool(mask.get("is_true", false)):
		mask.alive = false
		masks[mask_index] = mask
		queen_stage_state["masks"] = masks
		_add_float(mask_pos + Vector2(0.0, -44.0), "假面", Color("#f7e7d1"), 18, 0.68)
		_burst(mask_pos, Color("#e9dfc9"), 13, 220.0, 0.38, 2.6)
		_add_ring(mask_pos, 10.0, 76.0, Color("#f5dfbd"), 0.24, 3.0)
		_play_sfx("glass", 1.18, -8.0)
		return
	var applied: float = minf(amount, float(mask.hp))
	mask.hp = maxf(0.0, float(mask.hp) - applied)
	masks[mask_index] = mask
	queen_stage_state["masks"] = masks
	e.hp = maxf(0.0, float(e.hp) - applied)
	run_stats.damage_dealt += applied
	_add_float(mask_pos + Vector2(0.0, -44.0), str(int(round(applied))), Color("#ffd1df"), 17, 0.64)
	_burst(mask_pos, Color("#f5b6c6"), 7, 170.0, 0.28, 2.3)
	if float(mask.hp) <= 0.0 or float(e.hp) <= 0.0:
		for i in range(masks.size()):
			var dead_mask: Dictionary = masks[i]
			dead_mask.alive = false
			masks[i] = dead_mask
		queen_stage_state["masks"] = masks
		if float(e.hp) <= 0.0:
			queen_stage_state.clear()
			_kill_enemy(e)
			return
		_queen_release_from_masks(e)


func _enter_queen_masks(e: Dictionary) -> void:
	var c: Vector2 = _room_center(room_i)
	var mask_colors: Array = [Color("#ffb36d"), Color("#8ad8ff"), Color("#ff86a8"), Color("#c1a5ff")]
	var true_i: int = rng.randi_range(0, 3)
	var true_hp: float = maxf(140.0, float(e.max_hp) * 0.22)
	var masks: Array = []
	for i in range(4):
		var a: float = -PI * 0.5 + float(i) * PI * 0.5
		masks.append({
			"idx": i, "pos": c + Vector2.from_angle(a) * 228.0, "radius": 36.0,
			"alive": true, "is_true": i == true_i, "hp": true_hp if i == true_i else 1.0,
			"max_hp": true_hp if i == true_i else 1.0, "flash": 0.0, "color": mask_colors[i],
			"angle": a + PI,
		})
	queen_stage_state = {"uid": int(e.uid), "mode": "masks", "center": c, "masks": masks, "true_i": true_i, "elapsed": 0.0, "shot_t": 1.65, "giant_masks": [], "summon_cd": 0.0}
	e.hidden = true
	e.dormant = true
	e.contact_dmg = 0.0
	e.air_h = -8.0
	e.pos = c
	_add_float(c + Vector2(0.0, -100.0), "“猜猜，哪一张才是我？”", Color("#ffd0df"), 22, 1.2)
	_add_ring(c, 20.0, 260.0, Color("#ff9a70"), 0.5, 4.8)
	_burst(c, Color("#ffb7cb"), 28, 350.0, 0.68, 3.2)
	_play_sfx("boss", 0.92, -4.0)


func _queen_release_from_masks(e: Dictionary) -> void:
	var c: Vector2 = _room_center(room_i)
	queen_stage_state["mode"] = "queen_wait"
	queen_stage_state["queen_cd"] = 4.4
	e.hidden = false
	e.dormant = false
	e.air_h = 0.0
	e.pos = c
	e.contact_dmg = float(e.get("queen_contact", 13.0))
	e.stun_t = maxf(float(e.stun_t), 1.25)
	e.attack_t = 1.45
	_add_float(c + Vector2(0.0, -92.0), "真面现身！", D.GOLD.lightened(0.2), 25, 1.2)
	_add_ring(c, 26.0, 250.0, D.GOLD.lightened(0.16), 0.52, 5.2)
	_burst(c, Color("#ffd9e0"), 28, 390.0, 0.66, 3.4)
	_play_sfx("boss", 0.76, -3.0)


func _update_queen_masks(e: Dictionary, dt: float) -> void:
	queen_stage_state.elapsed = float(queen_stage_state.get("elapsed", 0.0)) + dt
	var elapsed: float = float(queen_stage_state.elapsed)
	var masks: Array = queen_stage_state.get("masks", [])
	for i in range(masks.size()):
		var mask: Dictionary = masks[i]
		if not bool(mask.get("alive", false)):
			continue
		var orbit_a: float = elapsed * 0.34 + float(i) * PI * 0.5
		var target: Vector2 = _arena_clamp(player.pos + Vector2.from_angle(orbit_a) * 214.0, float(mask.radius))
		var moved: Vector2 = (mask.pos as Vector2).move_toward(target, 112.0 * dt)
		mask.pos = _arena_clamp(moved, float(mask.radius))
		mask.angle = (player.pos - (mask.pos as Vector2)).angle()
		mask.flash = maxf(0.0, float(mask.get("flash", 0.0)) - dt)
		masks[i] = mask
	queen_stage_state["masks"] = masks
	var shot_t: float = float(queen_stage_state.get("shot_t", 0.0)) - dt
	if shot_t <= 0.0:
		shot_t = 2.18
		for i in range(masks.size()):
			var mask2: Dictionary = masks[i]
			if not bool(mask2.get("alive", false)):
				continue
			var origin: Vector2 = mask2.pos
			var ang: float = (player.pos - origin).angle()
			_fire_fan(origin, ang, 3, 0.16, 208.0, float(e.get("queen_bullet", e.bullet_dmg)) * 0.55, mask2.color, 6.5, false)
			mask2.flash = 0.24
			masks[i] = mask2
		queen_stage_state["masks"] = masks
		_play_sfx("bell", 0.88, -11.0)
	queen_stage_state["shot_t"] = shot_t


func _enter_queen_stage3(e: Dictionary) -> void:
	var c: Vector2 = _room_center(room_i)
	e.hidden = false
	e.dormant = false
	e.air_h = 0.0
	e.pos = c
	e.contact_dmg = float(e.get("queen_contact", 13.0))
	var facing: Vector2 = player.pos - e.pos
	e.dir = facing.normalized() if facing.length_squared() > 0.01 else Vector2.DOWN
	queen_stage_state = {
		"uid": int(e.uid), "mode": "stage3", "center": c, "masks": [], "giant_masks": [],
		"giant_cd": 1.15, "summon_cd": 1.55, "attack_t": 1.25,
		# Familiars may restore only up to the Queen's health at the instant
		# phase three began. This prevents healing from crossing back over the
		# 34% phase boundary and replaying the transformation.
		"heal_cap": clampf(float(e.hp), 0.0, float(e.max_hp)), "heal_total": 0.0,
	}
	_add_float(c + Vector2(0.0, -92.0), "“最后的面具舞。”", Color("#ffd1dc"), 24, 1.3)
	_add_ring(c, 30.0, 300.0, Color("#ff88a3"), 0.56, 5.5)
	_burst(c, Color("#ffc0cf"), 32, 410.0, 0.72, 3.5)
	_play_sfx("boss", 0.74, -2.0)


func _activate_paper_cocoon(e: Dictionary) -> void:
	if bool(e.get("paper_cocoon_active", false)):
		return
	e.paper_cocoon_active = true
	e.paper_cocoon_t = float(e.get("paper_cocoon_duration", 3.2))
	e.paper_cocoon_damage = 0.0
	e.paper_cocoon_count = int(e.get("paper_cocoon_count", 0)) + 1
	e.dormant = false
	_add_float(e.pos + Vector2(0.0, -e.radius - 42.0), "纸茧 · 减伤 80%", Color("#fff0bd"), 20, 1.0)
	_add_ring(e.pos, 20.0, 118.0, Color("#fff0bd"), 0.34, 4.2)
	_burst(e.pos, Color("#f8e6b0"), 18, 240.0, 0.46, 3.0)
	_play_sfx("cloth", 0.90, -5.0)
	camera_shake = maxf(camera_shake, 0.035)


func _update_paper_moon_encounter(e: Dictionary, dt: float, sp: float, phase_step: int) -> void:
	# Phase two: ordinary paper-moon duel, interrupted by a layered cocoon
	# each time cumulative unshielded damage reaches its threshold.
	if bool(e.get("paper_cocoon_active", false)):
		e.paper_cocoon_t = maxf(0.0, float(e.paper_cocoon_t) - dt)
		e.contact_dmg = 0.0
		if float(e.paper_cocoon_t) <= 0.0:
			e.paper_cocoon_active = false
			e.paper_cocoon_damage = 0.0
			e.contact_dmg = float(e.get("paper_base_contact", e.contact_dmg))
			_add_float(e.pos + Vector2(0.0, -e.radius - 36.0), "破茧！", Color("#ffe7a8"), 21, 0.9)
			_burst(e.pos, Color("#fff0cf"), 26, 380.0, 0.62, 3.2)
			_play_sfx("firework", 0.92, -6.0)
		return
	if phase_step < 2:
		# Preserve the familiar mobile curtain-boss duel in phase two.
		_update_boss(e, dt, sp)
		return
	# Phase three: blink beside the player, then channel a Katarina-style spin.
	e.paper_blink_target = e.get("paper_blink_target", e.pos)
	if bool(e.get("paper_spinning", false)):
		e.paper_spin_t = maxf(0.0, float(e.paper_spin_t) - dt)
		e.paper_spin_tick = float(e.paper_spin_tick) - dt
		e.paper_spin_angle = float(e.paper_spin_angle) + dt * 4.7
		if float(e.paper_spin_tick) <= 0.0 and float(e.paper_spin_t) > 0.0:
			e.paper_spin_tick = 0.15
			var arms: int = 4
			for k in range(arms):
				var a: float = float(e.paper_spin_angle) + TAU * float(k) / float(arms)
				_enemy_bullet(e.pos + Vector2.from_angle(a) * 34.0, Vector2.from_angle(a) * 225.0, float(e.bullet_dmg) * 0.55, 6.5, D.FLOORS[5].accent2, false)
			_burst(e.pos, D.FLOORS[5].accent2.lightened(0.25), 5, 190.0, 0.24, 2.2)
			_add_ring(e.pos, 12.0, 98.0, D.FLOORS[5].accent2, 0.18, 2.6)
			_play_sfx("swing", 1.15, -12.0)
		if float(e.paper_spin_t) <= 0.0:
			e.paper_spinning = false
			e.paper_spin_cd = 2.8
			e.paper_blink_cd = 1.1
			_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "转晕了…", D.GOLD, 18, 0.8)
		return
	if float(e.get("paper_blink_warn_t", 0.0)) > 0.0:
		e.paper_blink_warn_t = maxf(0.0, float(e.paper_blink_warn_t) - dt)
		if float(e.paper_blink_warn_t) <= 0.0:
			var old_pos: Vector2 = e.pos
			e.pos = _arena_clamp(e.get("paper_blink_target", e.pos), e.radius + 4.0)
			_burst(old_pos, Color("#fff0bd"), 18, 260.0, 0.44, 2.8)
			_add_ring(old_pos, 16.0, 104.0, Color("#fff0bd"), 0.28, 3.2)
			_burst(e.pos, D.FLOORS[5].accent2.lightened(0.2), 22, 320.0, 0.5, 3.1)
			e.paper_spinning = true
			e.paper_spin_t = float(e.get("paper_spin_duration", 2.2))
			e.paper_spin_tick = 0.04
			e.paper_spin_angle = sim_time
			_add_float(e.pos + Vector2(0.0, -e.radius - 34.0), "千纸旋舞！", Color("#ffe6a1"), 21, 0.9)
			_play_sfx("boss", 1.08, -5.0)
		return
	e.paper_blink_cd = maxf(0.0, float(e.get("paper_blink_cd", 0.0)) - dt)
	if float(e.paper_blink_cd) <= 0.0:
		var away: Vector2 = e.pos - player.pos
		if away.length_squared() < 25.0:
			away = Vector2.from_angle(float(e.phase) + sim_time * 0.37)
		var target: Vector2 = _arena_clamp(player.pos + away.normalized() * 132.0, e.radius + 6.0)
		e.paper_blink_target = target
		e.paper_blink_warn_t = 0.46
		_add_float(target + Vector2(0.0, -30.0), "纸月将临", Color("#fff0bd"), 17, 0.72)
		_play_sfx("warn", 1.12, -8.0)
	else:
		var orbit: Vector2 = player.pos + Vector2.from_angle(sim_time * 0.8 + e.phase) * 240.0
		e.pos = e.pos.move_toward(_arena_clamp(orbit, e.radius + 12.0), sp * 0.56 * dt)


func _update_queen_phase_encounter(e: Dictionary, dt: float, ai_dt: float, sp: float, phase_step: int) -> void:
	if phase_step < 1:
		if queen_stage_state.is_empty():
			_update_boss(e, ai_dt, sp)
		return
	if phase_step >= 2:
		if queen_stage_state.is_empty() or int(queen_stage_state.get("uid", -1)) != int(e.uid) or String(queen_stage_state.get("mode", "")) != "stage3":
			_enter_queen_stage3(e)
		_update_queen_stage3(e, dt, sp)
		return
	if queen_stage_state.is_empty() or int(queen_stage_state.get("uid", -1)) != int(e.uid):
		_enter_queen_masks(e)
		_update_queen_masks(e, dt)
		return
	if String(queen_stage_state.get("mode", "")) == "masks":
		_update_queen_masks(e, dt)
		return
	queen_stage_state["queen_cd"] = maxf(0.0, float(queen_stage_state.get("queen_cd", 0.0)) - dt)
	_update_boss(e, ai_dt, sp)
	if float(queen_stage_state.get("queen_cd", 0.0)) <= 0.0 and float(e.hp) / maxf(float(e.max_hp), 1.0) >= 0.34:
		_enter_queen_masks(e)


func _update_queen_stage3(e: Dictionary, dt: float, sp: float) -> void:
	var state: Dictionary = queen_stage_state
	var to_player: Vector2 = player.pos - e.pos
	var dist: float = maxf(to_player.length(), 0.001)
	var dir: Vector2 = to_player / dist
	if dist > 270.0:
		e.pos += dir * sp * 0.55 * dt
	elif dist < 178.0:
		e.pos -= dir * sp * 0.62 * dt
	e.pos += Vector2(-dir.y, dir.x) * sin(sim_time * 1.3 + e.phase) * sp * 0.38 * dt
	e.pos = _enemy_clamp(e.pos, e.radius)
	# Keep the visible Queen (and her 3D rig) facing the player after every
	# strafe. Previously only shots used this direction while e.dir stayed stale.
	var final_facing: Vector2 = player.pos - e.pos
	e.dir = final_facing.normalized() if final_facing.length_squared() > 0.01 else dir
	var attack_t: float = float(state.get("attack_t", 0.0)) - dt
	if attack_t <= 0.0:
		attack_t = 2.25
		_fire_fan(e.pos, dir.angle(), 5, 0.14, 214.0, float(e.get("queen_bullet", e.bullet_dmg)) * 0.72, D.FLOORS[4].accent2, 7.0, false)
		_burst(e.pos, Color("#ffb5c8"), 9, 210.0, 0.32, 2.6)
		_play_sfx("swing", 1.02, -8.0)
	state["attack_t"] = attack_t
	var giant_cd: float = float(state.get("giant_cd", 0.0)) - dt
	if giant_cd <= 0.0:
		giant_cd = 3.25
		var gdir: Vector2 = dir
		var giants: Array = state.get("giant_masks", [])
		giants.append({"pos": e.pos + gdir * 54.0, "vel": gdir * 242.0, "age": 0.0, "life": 3.3, "radius": 46.0, "damage": float(e.get("queen_bullet", e.bullet_dmg)) * 0.92, "knock": 26.0, "angle": gdir.angle(), "hit": false})
		state["giant_masks"] = giants
		_add_float(e.pos + Vector2(0.0, -78.0), "巨面！", Color("#ffd0dd"), 19, 0.72)
		_play_sfx("boss", 1.05, -7.0)
	state["giant_cd"] = giant_cd
	var giants2: Array = state.get("giant_masks", [])
	for gi in range(giants2.size() - 1, -1, -1):
		var gm: Dictionary = giants2[gi]
		gm.age = float(gm.age) + dt
		gm.pos = (gm.pos as Vector2) + (gm.vel as Vector2) * dt
		if not bool(gm.hit) and (gm.pos as Vector2).distance_to(player.pos) <= float(gm.radius) + float(player.radius):
			gm.hit = true
			if _damage_player(float(gm.damage), gm.pos, float(gm.knock)):
				camera_shake = maxf(camera_shake, 0.09)
		if float(gm.age) >= float(gm.life) or not _room_rect(room_i).grow(45.0).has_point(gm.pos):
			giants2.remove_at(gi)
		else:
			giants2[gi] = gm
	state["giant_masks"] = giants2
	var summon_cd: float = float(state.get("summon_cd", 0.0)) - dt
	if summon_cd <= 0.0:
		summon_cd = 7.4
		var alive_familiars := 0
		for other in enemies:
			if not other.dead and bool(other.get("queen_familiar", false)) and int(other.get("queen_owner_uid", -1)) == int(e.uid):
				alive_familiars += 1
		var spawn_count: int = clampi(3, 0, 5 - alive_familiars)
		for k in range(spawn_count):
			var fa: float = float(k) * TAU / 3.0 + float(anim_time) * 0.55
			var fpos: Vector2 = _arena_clamp(e.pos + Vector2.from_angle(fa) * 118.0, 24.0)
			_spawn_queen_mask_familiar(e, fpos)
		if spawn_count > 0:
			_add_float(e.pos + Vector2(0.0, -78.0), "假面眷属 · 伤害回流！", Color("#ff9fbe"), 18, 0.86)
			_play_sfx("bell", 1.22, -10.0)
	state["summon_cd"] = summon_cd
	queen_stage_state = state


func _spawn_queen_mask_familiar(owner: Dictionary, pos: Vector2) -> Dictionary:
	var e: Dictionary = _base_enemy_fields("queen_mask_familiar", pos, night_i)
	uid_counter += 1
	e.uid = uid_counter
	e.name = "假面眷属"
	e.species = "queen_mask_familiar"
	e.model = "queen_mask_familiar"
	e.is_boss = false
	e.boss_mini = false
	e.queen_familiar = true
	e.queen_owner_uid = int(owner.uid)
	e.queen_lifetime = 10.0
	e.radius = 16.0 + float(floor_i) * 1.5
	e.hp = 34.0 + float(floor_i) * 16.0
	e.max_hp = e.hp
	e.speed = 205.0 + float(floor_i) * 12.0
	e.contact_dmg = 5.0 + float(floor_i)
	e.color = Color("#ff8fb4")
	e.ai = "queen_familiar"
	e.attack_t = 999.0
	e.spawn_t = 0.26
	enemies.append(e)
	_add_ring(pos, 8.0, 52.0, Color("#ffafc7"), 0.24, 2.8)
	_burst(pos, Color("#ffc4d5"), 8, 190.0, 0.32, 2.4)
	return e


func _ai_queen_mask_familiar(e: Dictionary, dt: float, sp: float) -> void:
	e.queen_lifetime = float(e.get("queen_lifetime", 10.0)) - dt
	if float(e.queen_lifetime) <= 0.0:
		e.hp = 0.0
		e.dead = true
		return
	var to_player: Vector2 = player.pos - e.pos
	var dist: float = maxf(to_player.length(), 0.001)
	var dir: Vector2 = to_player / dist
	e.pos += dir * sp * dt
	e.pos += Vector2(-dir.y, dir.x) * sin(sim_time * 5.2 + e.phase) * sp * 0.32 * dt
	e.dir = dir


func _heal_queen_from_familiar(familiar: Dictionary, actual_damage: float) -> void:
	if actual_damage <= 0.0 or queen_stage_state.is_empty() or String(queen_stage_state.get("mode", "")) != "stage3":
		return
	var owner: Dictionary = _find_enemy_by_uid(int(familiar.get("queen_owner_uid", -1)))
	if owner.is_empty() or bool(owner.get("dead", false)):
		return
	var heal_cap: float = minf(float(queen_stage_state.get("heal_cap", float(owner.hp))), float(owner.max_hp))
	var heal: float = minf(actual_damage * 0.75, maxf(0.0, heal_cap - float(owner.hp)))
	if heal <= 0.0:
		return
	owner.hp = minf(heal_cap, float(owner.hp) + heal)
	queen_stage_state["heal_total"] = float(queen_stage_state.get("heal_total", 0.0)) + heal
	_add_float(owner.pos + Vector2(0.0, -float(owner.radius) - 38.0), "眷属回流 +%d" % int(round(heal)), Color("#ff9fbe"), 19, 0.86, 28.0)
	_add_ring(owner.pos, 12.0, 104.0, Color("#ffadc7"), 0.34, 3.4)
	_burst(owner.pos, Color("#ffc3d4"), 12, 230.0, 0.38, 2.6)


func _choir_independent_target(index: int, count: int, forms: Array, player_pos: Vector2, player_vel: Vector2, now: float) -> Vector2:
	# Pac-Man-style split goals: every voice pursues a different tile ahead of
	# or beside the player instead of following the same ring. The result is a
	# moving pincer that can be read from each body's direction.
	var lead_pos: Vector2 = forms[0].pos if not forms.is_empty() else player_pos
	var move_speed: float = player_vel.length()
	var moving_player: bool = move_speed > 12.0
	var move_dir: Vector2 = player_vel.normalized() if moving_player else (lead_pos - player_pos).normalized()
	if move_dir.length_squared() < 0.1:
		move_dir = Vector2.RIGHT.rotated(now * 0.35)
	var side: Vector2 = Vector2(-move_dir.y, move_dir.x)
	if count <= 2:
		if index == 0:
			if moving_player:
				return player_pos + move_dir * minf(move_speed * 0.10, 18.0) + (lead_pos - player_pos).normalized() * 54.0
			return player_pos + (lead_pos - player_pos).normalized() * 96.0
		var chaser_side: float = (lead_pos - player_pos).dot(side)
		var pincer_side: float = -1.0 if chaser_side >= 0.0 else 1.0
		if moving_player:
			return player_pos + move_dir * minf(move_speed * 0.48, 96.0) + side * pincer_side * 188.0
		return player_pos + move_dir * 152.0 + side * pincer_side * 112.0
	match index:
		0:
			if moving_player:
				return player_pos + move_dir * minf(move_speed * 0.08, 16.0) + (lead_pos - player_pos).normalized() * 54.0
			return player_pos + (lead_pos - player_pos).normalized() * 98.0
		1:
			# Ambusher: four-tiles-ahead analogue, cutting off the path of retreat.
			if moving_player:
				return player_pos + move_dir * minf(move_speed * 0.82, 150.0)
			return player_pos + move_dir * 158.0
		2:
			# Flanker: vector from the chaser through an ahead-anchor, like Inky.
			var anchor: Vector2 = player_pos + move_dir * (minf(move_speed * 0.38, 76.0) if moving_player else 72.0)
			return anchor + (anchor - lead_pos) * 0.56 + side * 96.0
		_:
			# Warden: chases from afar, then wheels to the opposite flank once close.
			var own_pos: Vector2 = forms[index].pos if index < forms.size() else player_pos
			var from_player: Vector2 = own_pos - player_pos
			if from_player.length() > 245.0 or from_player.length_squared() < 1.0:
				if moving_player:
					return player_pos + move_dir * minf(move_speed * 0.20, 34.0) + from_player.normalized() * 52.0
				return player_pos + from_player.normalized() * 228.0
			return player_pos - from_player.normalized() * 225.0 + side * 92.0


func _advance_choir_forms(data: Dictionary, dt: float) -> void:
	var forms: Array = data.get("forms", [])
	if forms.is_empty() or dt <= 0.0:
		return
	var prev: Vector2 = data.get("player_prev", player.pos)
	var vel: Vector2 = (player.pos - prev) / dt
	if vel.length() > 230.0:
		vel = vel.normalized() * 230.0
	data["player_prev"] = player.pos
	data["player_vel"] = vel
	for fi in range(forms.size()):
		var form: Dictionary = forms[fi]
		var target: Vector2 = _choir_independent_target(fi, forms.size(), forms, player.pos, vel, float(anim_time) + float(sim_time) * 0.5)
		var target_pos: Vector2 = _arena_clamp(target, float(form.radius))
		var moved: Vector2 = (form.pos as Vector2).move_toward(target_pos, float(form.speed) * dt)
		form["pos"] = _arena_clamp(moved, float(form.radius))
		form["target"] = target_pos
		forms[fi] = form
	# Ghosts never stack into one blob: a light separation keeps all voices
	# readable and preserves the feeling of being surrounded from several sides.
	var min_gap: float = 88.0 if forms.size() >= 4 else 104.0
	for i in range(forms.size()):
		for j in range(i + 1, forms.size()):
			var fi_form: Dictionary = forms[i]
			var fj_form: Dictionary = forms[j]
			var delta: Vector2 = (fi_form.pos as Vector2) - (fj_form.pos as Vector2)
			var gap: float = delta.length()
			if gap >= min_gap:
				continue
			var away: Vector2 = delta / gap if gap > 0.01 else Vector2.from_angle(float(i + j) * 1.3)
			var correction: float = (min_gap - gap) * 0.5
			var ri: float = float(fi_form.radius)
			var rj: float = float(fj_form.radius)
			fi_form["pos"] = _arena_clamp((fi_form.pos as Vector2) + away * correction, ri)
			fj_form["pos"] = _arena_clamp((fj_form.pos as Vector2) - away * correction, rj)
			forms[i] = fi_form
			forms[j] = fj_form
	data["forms"] = forms


func _update_split_choir_ultimate(st: Dictionary, dt: float) -> void:
	var t: float = float(st.elapsed)
	var intro: float = float(st.intro)
	var data: Dictionary = st.data
	if t < intro:
		return
	var forms: Array = data.get("forms", [])
	var flashes: Dictionary = data.get("fire_flash", {})
	for key in flashes.keys():
		flashes[key] = maxf(0.0, float(flashes[key]) - dt)
	data["fire_flash"] = flashes
	var form_flashes: Dictionary = data.get("form_flash", {})
	for key in form_flashes.keys():
		form_flashes[key] = maxf(0.0, float(form_flashes[key]) - dt)
	data["form_flash"] = form_flashes
	if int(data.stage) == 2:
		# Two permanent voices keep chasing with separate Pac-Man-style goals.
		_advance_choir_forms(data, dt)
	else:
		# Four ghosts hunt independently during both scatter rounds, then the
		# same four bodies deliberately reunite for the shared slow-turning beam.
		var conv_start: float = float(data.get("converge_start", 3.72))
		var conv_end: float = float(data.get("converge_end", 4.30))
		if t < conv_start:
			_advance_choir_forms(data, dt)
		elif t < conv_end:
			if not bool(data.get("converge_cleared", false)):
				data["converge_cleared"] = true
				for shot in e_bullets:
					_burst(shot.pos, shot.color, 2, 120.0, 0.24, 2.0)
				e_bullets.clear()
				_play_sfx("deflect", 1.18, -8.0)
			var froms: Array = data.get("converge_from", [])
			if froms.is_empty():
				for form in forms:
					froms.append(form.pos)
				data["converge_from"] = froms
			var cu: float = smoothstep(0.0, 1.0, clampf((t - conv_start) / maxf(conv_end - conv_start, 0.01), 0.0, 1.0))
			var offsets: Array = data.converge_offsets
			for fi in range(forms.size()):
				var form2: Dictionary = forms[fi]
				form2["pos"] = (froms[fi] as Vector2).lerp(data.center + (offsets[fi] as Vector2), cu)
				forms[fi] = form2
			data["forms"] = forms
		else:
			var offsets2: Array = data.converge_offsets
			for fi in range(forms.size()):
				var form3: Dictionary = forms[fi]
				form3["pos"] = data.center + (offsets2[fi] as Vector2)
				forms[fi] = form3
			data["forms"] = forms
	forms = data.get("forms", forms)
	var fired: Dictionary = data.get("fired", {})
	if int(data.stage) == 2:
		var lead_times: Array = data.lead_fire_times
		for i in range(lead_times.size()):
			var key_l: String = "lead_%d" % i
			if t >= float(lead_times[i]) and not fired.has(key_l):
				fired[key_l] = true
				_choir_fire_fan(data, 0, key_l)
		var flank_times: Array = data.flank_fire_times
		for i in range(flank_times.size()):
			var key_f: String = "flank_%d" % i
			if t >= float(flank_times[i]) and not fired.has(key_f):
				fired[key_f] = true
				_choir_fire_fan(data, 1, key_f)
	else:
		var times_grid: Array = data.round_times
		for round_i in range(times_grid.size()):
			var row: Array = times_grid[round_i]
			for fi in range(row.size()):
				var key_r: String = "round_%d_voice_%d" % [round_i, fi]
				if t >= float(row[fi]) and not fired.has(key_r):
					fired[key_r] = true
					_choir_fire_fan(data, fi, key_r)
		var conv_end2: float = float(data.get("converge_end", 4.30))
		var laser_start: float = float(data.get("laser_start", 4.85))
		var laser_end: float = float(data.get("laser_end", 6.05))
		if t >= conv_end2 and t < laser_start and not bool(data.get("aim_locked", false)):
			data["aim_angle"] = (player.pos - data.center).angle()
			data["aim_locked"] = true
		if t >= laser_start and t < laser_end:
			if not bool(data.get("laser_started", false)):
				data["laser_started"] = true
				data["laser_angle"] = float(data.get("aim_angle", (player.pos - data.center).angle()))
				_play_sfx("boss", 1.06, -4.0)
				_add_ring(data.center, 20.0, 190.0, Color("#ffd47a"), 0.36, 4.0)
			else:
				var desired: float = (player.pos - data.center).angle()
				var diff: float = angle_difference(float(data.laser_angle), desired)
				data["laser_angle"] = float(data.laser_angle) + clampf(diff, -float(data.laser_turn_speed) * dt, float(data.laser_turn_speed) * dt)
			if not bool(data.get("laser_hit", false)):
				var beam_dir: Vector2 = Vector2.from_angle(float(data.laser_angle))
				var dist: float = _point_segment_distance(player.pos, data.center, data.center + beam_dir * 1600.0)
				if dist <= float(data.laser_half_width) + float(player.radius) * 0.35:
					data["laser_hit"] = true
					if _damage_player(float(data.laser_damage), data.center, 24.0):
						camera_shake = maxf(camera_shake, 0.10)
						_add_ring(player.pos, 14.0, 110.0, Color("#ffd47a"), 0.28, 3.4)
	data["fired"] = fired


func _update_persistent_choir(e: Dictionary, dt: float) -> void:
	if choir_persistent.is_empty() or int(choir_persistent.get("uid", -1)) != int(e.uid):
		return
	var forms: Array = choir_persistent.get("forms", [])
	if forms.is_empty():
		return
	# Between bullet phrases the permanent voices do not freeze or regroup:
	# they continue hunting with their individual ghost goals and readable speed.
	_advance_choir_forms(choir_persistent, dt)
	forms = choir_persistent.get("forms", forms)
	var logical_pos: Vector2 = forms[0].pos
	var nearest_dist: float = logical_pos.distance_squared_to(player.pos)
	for form in forms:
		var candidate_dist: float = (form.pos as Vector2).distance_squared_to(player.pos)
		if candidate_dist < nearest_dist:
			nearest_dist = candidate_dist
			logical_pos = form.pos
	e.pos = logical_pos
	e.dir = (player.pos - e.pos).normalized() if e.pos.distance_squared_to(player.pos) > 1.0 else Vector2.DOWN


func _persistent_choir_hit_pos(e: Dictionary, point: Vector2, radius: float) -> Variant:
	if not boss_ultimate.is_empty() and String(boss_ultimate.get("kind", "")) == "four_choirs":
		if int(boss_ultimate.get("uid", -1)) == int(e.uid):
			for form in boss_ultimate.get("data", {}).get("forms", []):
				if point.distance_to(form.pos) <= radius + float(form.radius):
					return form.pos
	elif not e.boss_mini and int(e.get("choir_stage", 0)) > 0 and not choir_persistent.is_empty() and int(choir_persistent.get("uid", -1)) == int(e.uid):
		for form in choir_persistent.get("forms", []):
			if point.distance_to(form.pos) <= radius + float(form.radius):
				return form.pos
	return null


func _update_boss_ultimate(dt: float, boss: Dictionary) -> void:
	if boss_ultimate.is_empty() or bool(boss.get("dead", false)) or float(boss.hp) <= 0.0:
		_finish_boss_ultimate(false)
		return
	var st: Dictionary = boss_ultimate
	st.elapsed = float(st.elapsed) + dt
	var t: float = float(st.elapsed)
	var intro: float = float(st.intro)
	var data: Dictionary = st.data
	var kind: String = String(st.kind)
	boss.dormant = true
	boss.knock = Vector2.ZERO
	boss.dir = (player.pos - boss.pos).normalized()
	var rect: Rect2 = _room_rect(room_i)
	match kind:
		"red_curtain":
			var close_time: float = float(data.close_time)
			if bool(data.get("secured", false)) and not bool(data.close_done):
				# All four hooks are gone: hold the pinned tableau briefly, then
				# move straight into the break instead of waiting out a dead stage.
				var pinned_end: float = intro + close_time - 0.55
				if t < pinned_end:
					st.elapsed = pinned_end
					t = pinned_end
			if t >= intro and not bool(data.get("started", false)):
				data["started"] = true
				_play_sfx("curtain", 0.72, -5.0)
			if t >= intro + close_time and not bool(data.close_done):
				data.close_done = true
				var all_hooks: Array = data.get("nodes", [])
				for hi in range(all_hooks.size()):
					var hn: Dictionary = all_hooks[hi]
					hn.active = false
					all_hooks[hi] = hn
				data["nodes"] = all_hooks
				if not bool(data.secured):
					camera_shake = maxf(camera_shake, 0.11)
					_play_sfx("curtain", 0.70, -2.0)
					screen_flash = maxf(screen_flash, 0.52)
					flash_color = Color("#c92c49")
					_add_ring(rect.get_center(), 24.0, 360.0, Color("#d9324e"), 0.38, 5.0)
					_burst(rect.get_center(), Color("#d9324e"), 20, 360.0, 0.5, 3.0)
					_damage_player(13.0, rect.get_center(), 0.0)
		"four_choirs":
			_update_split_choir_ultimate(st, dt)
			var choir_forms_now: Array = data.get("forms", [])
			if not choir_forms_now.is_empty():
				var logical_form: Dictionary = choir_forms_now[0]
				var logical_gap: float = (logical_form.pos as Vector2).distance_squared_to(player.pos)
				for candidate in choir_forms_now:
					var gap_now: float = (candidate.pos as Vector2).distance_squared_to(player.pos)
					if gap_now < logical_gap:
						logical_gap = gap_now
						logical_form = candidate
				boss.pos = logical_form.pos
		"zero_bell":
			_update_temple_bell_ultimate(st, dt)
		"drowned_cyclone":
			_update_drowned_current_ultimate(st, boss, dt)
		"four_masks":
			_update_four_masks_ultimate(st, boss, dt)
			if boss_ultimate.is_empty():
				return
		"paper_moon_bloom":
			var step_len: float = float(data.step_len)
			if t >= intro and int(data.step) < 3 and t >= intro + float(int(data.step)) * step_len:
				data.step = int(data.step) + 1
				data.target = float(data.target) + PI * 0.25
				_play_sfx("swing", 0.86 + 0.05 * float(data.step), -5.0)
			data.rotation = move_toward(float(data.rotation), float(data.target), dt * PI / 0.34)
			if t >= intro + 0.28 and not bool(data.final_done):
				var rel: Vector2 = player.pos - data.center
				var rel_len: float = rel.length()
				var unsafe: bool = rel_len < 42.0 or rel_len > 820.0
				if not unsafe:
					var local_a: float = wrapf(rel.angle() - float(data.rotation), -PI, PI)
					var sector: int = posmod(int(round(local_a / (PI * 0.25))), 8)
					unsafe = sector % 2 == 1
				if unsafe and int(data.sector_stamp) != int(floor(t / 0.22)):
					data.sector_stamp = int(floor(t / 0.22))
					_damage_player(7.0, data.center, 12.0)
			if t >= intro + 3.0 * step_len + 0.30 and not bool(data.final_done):
				data.final_done = true
				camera_shake = maxf(camera_shake, 0.10)
				_add_ring(data.center, 20.0, 920.0, Color("#f5e6b2"), 0.56, 6.5)
				_burst(data.center, Color("#f5e6b2"), 28, 340.0, 0.62, 3.0)
				_play_sfx("bell", 0.78, -3.0)
				var final_rel: Vector2 = player.pos - data.center
				var final_a: float = wrapf(final_rel.angle() - float(data.target), -PI, PI)
				var final_sector: int = posmod(int(round(final_a / (PI * 0.25))), 8)
				if final_sector != 0 or final_rel.length() < 42.0 or final_rel.length() > 820.0:
					_damage_player(18.0, data.center, 32.0)
		"molten_pour":
			_update_molten_pour_ultimate(st, boss, dt, rect)
	if not boss_ultimate.is_empty() and float(st.elapsed) >= float(st.duration):
		_finish_boss_ultimate(true)


func _update_drowned_current_ultimate(st: Dictionary, boss: Dictionary, dt: float) -> void:
	var t: float = float(st.elapsed)
	var data: Dictionary = st.data
	if String(data.get("mode", "waves")) == "waves":
		var waves: Array = data.waves
		for wi in range(waves.size()):
			var wv: Dictionary = waves[wi]
			if t < float(wv.spawn_t):
				continue
			var origin: Vector2 = wv.origin
			if not bool(wv.get("launched", false)) and t >= float(wv.launch_t):
				# No tracing warning: the wave appears on its launch beat, aimed at
				# the player's position at that instant, then travels straight.
				wv.angle = (player.pos - origin).angle()
				wv.launched = true
				wv["front"] = float(wv.radius)
				_play_sfx("beat", 0.82 + 0.05 * float(wi), -7.0)
			if bool(wv.get("launched", false)) and t < float(wv.vanish_t):
				var flight: float = maxf(0.0, t - float(wv.launch_t))
				var front: float = minf(float(wv.radius_max), float(wv.radius) + flight * float(wv.speed))
				wv["front"] = front
				var rel: Vector2 = player.pos - origin
				var wave_dir: Vector2 = Vector2.from_angle(float(wv.angle))
				var wave_side: Vector2 = Vector2(-wave_dir.y, wave_dir.x)
				var along: float = rel.dot(wave_dir)
				var lateral: float = absf(rel.dot(wave_side))
				var inside_band: bool = along >= front - float(wv.thickness) * 0.62 and along <= front + float(wv.thickness) * 0.38
				var inside_strip: bool = lateral <= float(wv.half_width)
				if not bool(wv.hit) and inside_band and inside_strip:
					wv.hit = true
					if _damage_player(float(wv.damage), origin, float(wv.knock)):
						camera_shake = maxf(camera_shake, 0.08)
						screen_flash = maxf(screen_flash, 0.26)
						flash_color = Color("#68d8e2")
			waves[wi] = wv
		data.waves = waves
		return
	var center: Vector2 = data.center
	boss.pos = center
	var impact_t: float = float(data.impact_t)
	var cleared: bool = bool(data.anchors_cleared)
	if cleared and not bool(data.final_done) and t < impact_t - 0.35:
		st.elapsed = impact_t - 0.35
		t = impact_t - 0.35
	var nodes: Array = data.get("nodes", [])
	var broken_count := 0
	for node in nodes:
		if bool(node.get("broken", false)):
			broken_count += 1
	var pull_factor: float = 1.0 - float(broken_count) / 3.0
	var pull_progress: float = clampf((t - float(data.pull_start)) / maxf(impact_t - float(data.pull_start), 0.01), 0.0, 1.0)
	data["pull_progress"] = pull_progress
	data["pull_factor"] = pull_factor
	if t >= float(data.pull_start) and t < impact_t and not cleared:
		var base_pull: float = lerpf(float(data.base_pull_min), float(data.base_pull_max), smoothstep(0.0, 1.0, pull_progress))
		var pull_speed: float = base_pull * pull_factor
		var to_center: Vector2 = center - player.pos
		if to_center.length_squared() > 0.01 and pull_speed > 0.01:
			player.pos = _constrain_player(player.pos + to_center.normalized() * pull_speed * dt)
		if not bool(data.get("pull_started", false)):
			data["pull_started"] = true
			_play_sfx("warn", 0.70, -4.0)
	if t >= impact_t and not bool(data.final_done):
		data.final_done = true
		_play_sfx("boss", 0.72, -2.0)
		if not cleared:
			camera_shake = maxf(camera_shake, 0.14)
			_finish_drowned_burst_feedback(center)
			var blast_away: Vector2 = player.pos - center
			var blast_origin: Vector2 = center if blast_away.length_squared() > 1.0 else center + Vector2(0.0, -1.0)
			# The tide only calms when all three coral anchors are broken.
			# Otherwise the final eruption fills the whole arena.
			_damage_player(float(data.final_damage), blast_origin, float(data.final_knock))
		else:
			screen_flash = maxf(screen_flash, 0.22)
			flash_color = Color("#8fe7df")
			_play_sfx("clear", 0.82, -8.0)


func _finish_drowned_burst_feedback(center: Vector2) -> void:
	# The heavy splash is built in 3D by diorama; keep only the screen-space
	# flash and light particles here as impact punctuation.
	_burst(center, Color("#7fd8ee"), 26, 390.0, 0.6, 3.2)
	_add_ring(center, 28.0, 180.0, Color("#bdeff2"), 0.44, 4.8)
	screen_flash = maxf(screen_flash, 0.48)
	flash_color = Color("#8fe7df")


func _update_four_masks_ultimate(st: Dictionary, boss: Dictionary, _dt: float) -> void:
	var t: float = float(st.elapsed)
	var data: Dictionary = st.data
	var positions: Array = data.positions
	if not bool(data.found) and t >= float(st.intro) + 0.10 and t <= 2.20:
		var seq: int = int(player.attack_seq)
		if seq != int(data.seen_attack):
			data.seen_attack = seq
			var aim: Vector2 = player.facing.normalized()
			var picked := -1
			var best := 116.0
			for i in range(positions.size()):
				var rel: Vector2 = positions[i] - player.pos
				var dd: float = rel.length()
				if dd < best and (dd < 46.0 or (dd > 0.01 and aim.dot(rel / dd) > 0.28)):
					best = dd
					picked = i
			if picked >= 0:
				if picked == int(data.true_i):
					data.found = true
					for pos in positions:
						_burst(pos, D.GOLD.lightened(0.2), 14, 290.0, 0.52, 3.0)
						_add_ring(pos, 8.0, 92.0, D.CREAM, 0.34, 3.5)
					_play_sfx("glass", 1.08, -3.0)
					_finish_boss_ultimate(true)
					return
				data.fake[picked] = t
				_add_float(positions[picked] + Vector2(0.0, -42.0), "假面", Color("#e9dfc9"), 18, 0.62)
				_burst(positions[picked], Color("#e9dfc9"), 12, 210.0, 0.36, 2.5)
				_play_sfx("tick", 1.22, -6.0)
	if t >= 2.20:
		if not bool(data.get("volley_started", false)):
			data.volley_started = true
			_add_float(data.center + Vector2(0.0, -72.0), "四面合幕！", Color("#ffd0d8"), 22, 0.82)
			_play_sfx("warn", 0.76, -3.0)
		for i in range(4):
			var fire_t: float = 2.20 + float(i) * 0.15
			if t >= fire_t and not data.fired.has(i):
				data.fired[i] = true
				var pos2: Vector2 = positions[i]
				_fire_ring(pos2, 6, (player.pos - pos2).angle(), 195.0, float(boss.bullet_dmg) * 0.55, D.FLOORS[night_i].accent2, 7.5, false)
				_burst(pos2, D.FLOORS[night_i].accent2, 12, 225.0, 0.36, 2.6)
	if t >= 3.58:
		_finish_boss_ultimate(true)


func _update_molten_pour_ultimate(st: Dictionary, boss: Dictionary, dt: float, rect: Rect2) -> void:
	if String(st.data.get("mode", "ember_laser")) == "lava_rain":
		_update_forge_lava_rain(st, boss, dt)
	else:
		_update_forge_ember_laser(st, boss, dt, rect)


func _update_forge_ember_laser(st: Dictionary, boss: Dictionary, dt: float, rect: Rect2) -> void:
	var t: float = float(st.elapsed)
	var intro: float = float(st.intro)
	var data: Dictionary = st.data
	var tiles: Array = data.lava_tiles
	for i in range(tiles.size() - 1, -1, -1):
		if t >= float(tiles[i].expires):
			tiles.remove_at(i)
	data["lava_tiles"] = tiles
	data["zap_flash"] = maxf(0.0, float(data.get("zap_flash", 0.0)) - dt * 4.8)
	var active_end: float = float(st.duration) - 0.72
	var beam_on: bool = t >= intro and t <= active_end
	data["beam_on"] = beam_on
	if beam_on:
		var target: Vector2 = data.target
		var to_player: Vector2 = player.pos - target
		var step_len: float = minf(to_player.length(), float(data.track_speed) * dt)
		if to_player.length_squared() > 0.0001:
			target += to_player.normalized() * step_len
		target = _arena_clamp(target, 18.0)
		data["target"] = target
		var tw: float = rect.size.x / 7.0
		var th: float = rect.size.y / 7.0
		var col: int = clampi(int(floor((target.x - rect.position.x) / tw)), 0, 6)
		var row: int = clampi(int(floor((target.y - rect.position.y) / th)), 0, 6)
		var key: int = row * 7 + col
		var tile := Rect2(rect.position.x + float(col) * tw, rect.position.y + float(row) * th, tw, th)
		data["target_key"] = key
		data["target_tile"] = tile
		data["target_valid"] = col != 3 and row != 3
		if t >= float(data.next_zap):
			data["next_zap"] = float(data.next_zap) + float(data.zap_interval)
			data["zap_flash"] = 1.0
			data["zaps"] = int(data.get("zaps", 0)) + 1
			if bool(data.target_valid) and not data.visited.has(key) and tiles.size() < 16:
				data.visited[key] = true
				data.next_key = int(data.next_key) + 1
				tiles.append({"tile": tile, "born": t, "hot_until": t + 0.35, "expires": t + 3.90, "key": int(data.next_key)})
				data["lava_tiles"] = tiles
				_add_ring(tile.get_center(), 10.0, 86.0, Color("#ff7a38"), 0.28, 3.4)
				_burst(tile.get_center(), Color("#ffd36a"), 12, 230.0, 0.42, 2.8)
				camera_shake = maxf(camera_shake, 0.035)
				_play_sfx("firework", 0.72, -8.0)
	else:
		data["target_valid"] = false
	if t >= active_end and not bool(data.pulse_done):
		data.pulse_done = true
		data.beam_on = false
		camera_shake = maxf(camera_shake, 0.07)
		_play_sfx("boss", 0.72, -4.0)
		_add_ring(boss.pos, 26.0, 260.0, D.FLOORS[night_i].accent2, 0.42, 4.8)
		_burst(boss.pos, Color("#ffb45c"), 24, 360.0, 0.60, 3.2)


func _update_forge_lava_rain(st: Dictionary, boss: Dictionary, dt: float) -> void:
	var t: float = float(st.elapsed)
	var data: Dictionary = st.data
	var center: Vector2 = data.center
	var arrival: float = float(data.arrival)
	if t <= arrival:
		var move_u: float = smoothstep(0.0, 1.0, clampf(t / maxf(arrival, 0.01), 0.0, 1.0))
		boss.pos = (data.start_pos as Vector2).lerp(center, move_u)
		boss.air_h = 0.0
	else:
		boss.pos = center
		boss.air_h = 0.0
	var shots: Array = data.shot_times
	var balls: Array = data.balls
	var next_shot: int = int(data.get("next_shot", 0))
	while next_shot < shots.size() and t >= float(shots[next_shot]):
		var flight: float = float(data.flight_time)
		var radius: float = float(data.ball_radius)
		var landing: Vector2 = _arena_clamp(player.pos, minf(radius, 96.0))
		balls.append({
			"idx": next_shot, "from": boss.pos + Vector2(0.0, -34.0), "to": landing,
			"launch_t": t, "impact_t": t + flight, "flight_time": flight,
			"landed": false, "radius": radius, "damage": float(data.damage),
			"knock": float(data.knock), "arc_height": 168.0 + 10.0 * float(next_shot),
		})
		data["next_shot"] = next_shot + 1
		next_shot += 1
		_play_sfx("curtain", 0.74 + 0.035 * float(next_shot), -7.0)
	data["balls"] = balls
	for bi in range(balls.size()):
		var ball: Dictionary = balls[bi]
		if bool(ball.landed) or t < float(ball.impact_t):
			continue
		ball.landed = true
		balls[bi] = ball
		var landing_pos: Vector2 = ball.to
		var radius2: float = float(ball.radius)
		if player.pos.distance_to(landing_pos) <= radius2:
			_damage_player(float(ball.damage), landing_pos, float(ball.knock))
		camera_shake = maxf(camera_shake, 0.13)
		screen_flash = maxf(screen_flash, 0.40)
		flash_color = Color("#ff8b3d")
		_add_ring(landing_pos, 18.0, radius2 + 92.0, Color("#ffb24f"), 0.38, 4.4)
		_add_ring(landing_pos, 8.0, radius2 + 46.0, Color("#ffe29a"), 0.30, 3.0)
		_burst(landing_pos, Color("#ff8a38"), 28, 390.0, 0.64, 3.5)
		_play_sfx("hit", 0.62, -3.0)
		_play_sfx("firework", 0.68, -7.0)
	if t >= float(st.duration) - 0.60 and not bool(data.pulse_done):
		data.pulse_done = true
		_play_sfx("boss", 0.72, -4.0)


func _update_legacy_molten_pour_ultimate(st: Dictionary, boss: Dictionary, dt: float, rect: Rect2) -> void:
	var t: float = float(st.elapsed)
	var intro: float = float(st.intro)
	var data: Dictionary = st.data
	var tiles: Array = data.lava_tiles
	for i in range(tiles.size() - 1, -1, -1):
		if t >= float(tiles[i].expires):
			tiles.remove_at(i)
	if t >= intro and t < 5.78 and tiles.size() < 16:
		var pour: Vector2 = data.pour
		var ang: float = float(data.angle)
		var desired: float = (player.pos - pour).angle()
		var turn_speed: float = 2.05 * clampf((t - intro) / 0.38, 0.28, 1.0)
		ang += clampf(angle_difference(ang, desired), -turn_speed * dt, turn_speed * dt)
		var next_pos: Vector2 = pour + Vector2.from_angle(ang) * 255.0 * dt
		var clamped: Vector2 = _arena_clamp(next_pos, 24.0)
		var tw: float = rect.size.x / 7.0
		var th: float = rect.size.y / 7.0
		var cur_c: int = clampi(int(floor((pour.x - rect.position.x) / tw)), 0, 6)
		var cur_r: int = clampi(int(floor((pour.y - rect.position.y) / th)), 0, 6)
		var next_c: int = clampi(int(floor((clamped.x - rect.position.x) / tw)), 0, 6)
		var next_r: int = clampi(int(floor((clamped.y - rect.position.y) / th)), 0, 6)
		var next_key: int = next_r * 7 + next_c
		var cur_key: int = cur_r * 7 + cur_c
		var blocked: bool = clamped.distance_to(next_pos) > 0.8
		if not blocked and data.visited.has(next_key) and next_key != cur_key:
			blocked = true
		if blocked:
			var side: float = 1.0 if int(data.next_key) % 2 == 0 else -1.0
			data.angle = ang + side * 1.75 * dt
		else:
			data.pour = clamped
			data.angle = ang
			if not data.visited.has(next_key):
				data.visited[next_key] = true
				data.next_key = int(data.next_key) + 1
				# The centre row and column remain a permanent safe return belt.
				if next_c != 3 and next_r != 3:
					var tr := Rect2(rect.position.x + float(next_c) * tw, rect.position.y + float(next_r) * th, tw, th)
					tiles.append({"tile": tr, "born": t, "hot_until": t + 0.35, "expires": t + 3.90, "key": next_key})
					_add_ring(tr.get_center(), 8.0, 64.0, D.FLOORS[night_i].accent2, 0.24, 3.0)
					_burst(tr.get_center(), Color("#ffd36a"), 5, 140.0, 0.30, 2.3)
	if t >= 5.78 and not bool(data.pulse_done):
		data.pulse_done = true
		camera_shake = maxf(camera_shake, 0.12)
		_play_sfx("boss", 0.70, -2.0)
		_add_ring(boss.pos, 26.0, 310.0, D.FLOORS[night_i].accent2, 0.52, 5.5)
		_burst(boss.pos, Color("#ffd36a"), 34, 430.0, 0.72, 3.5)
		screen_flash = maxf(screen_flash, 0.55)
		flash_color = D.FLOORS[night_i].accent2


# ---------- player: movement, attacks, skills ----------
func _arena_clamp(p: Vector2, r: float) -> Vector2:
	var rect: Rect2 = _room_rect(room_i)
	var bp := Vector2(
		clampf(p.x, rect.position.x + r, rect.end.x - r),
		clampf(p.y, rect.position.y + r, rect.end.y - r)
	)
	return _push_out_pillars(bp, r)


func _update_player(dt: float) -> void:
	player.flash = maxf(0.0, player.flash - dt)
	player.silk_slow_t = maxf(0.0, float(player.get("silk_slow_t", 0.0)) - dt)
	player.bell_stun_t = maxf(0.0, float(player.get("bell_stun_t", 0.0)) - dt)
	player.iframe = maxf(0.0, player.iframe - dt)
	player.attack_cd = maxf(0.0, player.attack_cd - dt)
	player.skill_cd = maxf(0.0, player.skill_cd - dt)
	player.dash_cd = maxf(0.0, player.dash_cd - dt)
	player.guard_cd = maxf(0.0, float(player.get("guard_cd", 0.0)) - dt)
	player.echo_t = maxf(0.0, float(player.get("echo_t", 0.0)) - dt)
	player.rhythm_t = maxf(0.0, float(player.get("rhythm_t", 0.0)) - dt)
	player.buzzer_t = maxf(0.0, float(player.get("buzzer_t", 0.0)) - dt)
	player.jz_cap_cd = maxf(0.0, float(player.get("jz_cap_cd", 0.0)) - dt)
	player.cloth_cd = maxf(0.0, float(player.get("cloth_cd", 0.0)) - dt)
	player.hk_combo_t = maxf(0.0, float(player.get("hk_combo_t", 0.0)) - dt)
	if player.hk_combo_t <= 0.0:
		player.hk_combo = 0
	player.hk_echo_t = maxf(0.0, float(player.get("hk_echo_t", 0.0)) - dt)
	player.hk_haste_t = maxf(0.0, float(player.get("hk_haste_t", 0.0)) - dt)
	player.spike_push_t = maxf(0.0, float(player.get("spike_push_t", 0.0)) - dt)
	player.hk_step_t = maxf(0.0, float(player.get("hk_step_t", 0.0)) - dt)
	player.hk_field_t = maxf(0.0, float(player.get("hk_field_t", 0.0)) - dt)
	player.hk_skill_haste_t = maxf(0.0, float(player.get("hk_skill_haste_t", 0.0)) - dt)
	player.hk_swing_t = maxf(0.0, float(player.get("hk_swing_t", 0.0)) - dt)
	if float(player.get("hk_shield_t", 0.0)) > 0.0:
		player.hk_shield_t = maxf(0.0, float(player.hk_shield_t) - dt)
		if player.hk_shield_t <= 0.0:
			player.hk_shield = 0.0
	if bool(player.get("hk_still_guard", false)):
		player.hk_still_t = maxf(0.0, float(player.get("hk_still_t", 0.0)) - dt)
		if float(player.hk_still_t) <= 0.0:
			player.hk_still_guard = false
			_add_ring(player.pos, 8.0, 46.0, D.GUILE_COLOR.lightened(0.12), 0.24, 2.2)
			_burst(player.pos, D.GUILE_COLOR.lightened(0.16), 5, 120.0, 0.26, 1.8)
	if _path_rank("hk_guard") >= 1 and float(player.get("hk_shield", 0.0)) <= 0.0 and float(player.get("hk_shield_t", 0.0)) <= 0.0 and float(player.get("hk_guard_cd", 0.0)) <= 0.0:
		player.hk_shield = 26.0
		player.hk_shield_t = 0.0
		_add_float(player.pos + Vector2(0.0, -46.0), "护拍蓄势", D.GUILE_COLOR.lightened(0.14), 14, 0.58)
	if float(player.get("hk_echo_t", 0.0)) > 0.0 and float(player.hk_echo_t) <= 0.1 and not bool(player.get("hk_echo_done", false)):
		player.hk_echo_done = true
		_huike_afterimage()
	player.hk_guard_cd = maxf(0.0, float(player.get("hk_guard_cd", 0.0)) - dt)
	if float(player.get("cloth_expire", 0.0)) > 0.0:
		player.cloth_expire = maxf(0.0, float(player.cloth_expire) - dt)
		if player.cloth_expire <= 0.0:
			player.cloth_layers = 0
	if player.rhythm_t <= 0.0:
		player.rhythm_stack = 0
	if _path_rank("xiang_guard") >= 1 and player.guard_cd <= 0.0 and not bool(player.get("guard_ready", false)):
		player.guard_ready = true
		player.guard_cd = 12.0
		_add_ring(player.pos, 6.0, 48.0, D.POISE_COLOR, 0.22, 2.6)
		_add_float(player.pos + Vector2(0.0, -44.0), "护台就绪", D.POISE_COLOR.lightened(0.15), 15, 0.55)
	input_grace = maxf(0.0, input_grace - dt)
	var sparking: bool = player.spark_t > 0.0
	var mv = _move_input()
	if float(player.get("bell_stun_t", 0.0)) > 0.0:
		mv = Vector2.ZERO
	if _keyboard_only():
		_sync_keyboard_facing()
	else:
		var aim_vec = _aim_world() - player.pos
		if aim_vec.length_squared() > 9.0 and player.charge_t <= 0.0 and not sparking:
			player.facing = aim_vec.normalized()
	player.encore_t = maxf(0.0, player.encore_t - dt)
	if player.encore_t > 0.0:
		player.encore_tick -= dt
		# Absorb floating point dust so frame slices never skip the fourth beat.
		while player.encore_tick <= 0.0001 and player.encore_cycle < 4:
			player.encore_tick += 1.0
			_encore_pulse()
	if player.tempest_t > 0.0:
		var tempest_was_active: bool = true
		player.tempest_t = maxf(0.0, player.tempest_t - dt)
		player.tempest_tick -= dt
		while player.tempest_tick <= 0.0001 and player.tempest_t > 0.0:
			player.tempest_tick += float(player.tempest_rate)
			_tempest_strike()
	if player.fusillade_t > 0.0:
		# 谢幕连珠: a held trigger. The gaps shorten and the fan opens as the
		# final curtain falls; the last half second adds a golden closing shot.
		player.fusillade_aim = player.facing.normalized()
		player.fusillade_t = maxf(0.0, player.fusillade_t - dt)
		player.fusillade_tick -= dt
		while player.fusillade_tick <= 0.0001 and player.fusillade_t > 0.0:
			var fire_progress: float = clampf(1.0 - player.fusillade_t / maxf(0.1, float(player.get("fusillade_duration", 2.0))), 0.0, 1.0)
			player.fusillade_tick += lerpf(0.185, 0.092, fire_progress)
			_fire_fusillade()
	if player.charge_t > 0.0:
		# 扛台冲撞: a short, steering-locked run that shrugs off damage and shots.
		player.charge_t = maxf(0.0, player.charge_t - dt)
		player.iframe = maxf(player.iframe, 0.1)
		player.pos += player.charge_dir * 840.0 * dt
		player.walk_t += dt * 18.0
		player.moving = true
		var c2: Color = _actor_def("xiang").accent
		var ram_dmg: float = (22.0 + _weapon_damage(_weapon()) * 0.55) * _skill_power()
		for e in enemies:
			if e.dead or e.hp <= 0.0 or player.charge_hit.has(e.uid):
				continue
			if e.pos.distance_to(player.pos) <= player.radius + e.radius + 18.0:
				player.charge_hit[e.uid] = true
				if _damage_enemy(e, ram_dmg, c2, false, false) > 0.0:
					_knock(e, player.charge_dir, 520.0)
					_apply_stun(e, 0.25)
					_burst(e.pos, c2, 12, 280.0, 0.36, 2.8)
					_add_ring(e.pos, 12.0, 72.0, D.GOLD, 0.24, 3.0)
					_play_sfx("hit", 0.8, -5.0)
		for bi in range(e_bullets.size() - 1, -1, -1):
			if e_bullets[bi].pos.distance_to(player.pos) <= player.radius + float(e_bullets[bi].radius) + 22.0:
				_burst(e_bullets[bi].pos, c2, 4, 160.0, 0.25, 2.2)
				e_bullets.remove_at(bi)
		_add_ring(player.pos, 13.0, 42.0, c2, 0.2, 3.0)
	elif sparking:
		# 雷光换场: hold the chosen direction and cut straight through anything on the line.
		var old_pos: Vector2 = player.pos
		var cyan: Color = _actor_def("jingzhe").accent
		player.spark_t = maxf(0.0, player.spark_t - dt)
		player.iframe = maxf(player.iframe, 0.08)
		player.pos += player.spark_dir * 1040.0 * dt
		player.walk_t += dt * 20.0
		player.moving = true
		for e in enemies:
			if e.dead or e.hp <= 0.0 or player.spark_hit.has(e.uid):
				continue
			if e.pos.distance_to(player.pos) <= player.radius + e.radius + 34.0:
				player.spark_hit[e.uid] = true
				var spark_bonus: float = 1.25 if int(e.get("storm_marks", 0)) > 0 else 1.0
				if _damage_enemy(e, float(player.spark_dmg) * spark_bonus, cyan, false, false) > 0.0:
					_knock(e, player.spark_dir, 180.0)
					_burst(e.pos, cyan, 10, 250.0, 0.32, 2.7)
					_add_ring(e.pos, 8.0, 56.0, D.GUILE_COLOR, 0.2, 2.6)
					screen_flash = maxf(screen_flash, 0.28)
					flash_color = cyan
					_play_sfx("tick", 1.1, -8.0)
		for bi in range(e_bullets.size() - 1, -1, -1):
			if e_bullets[bi].pos.distance_to(player.pos) <= player.radius + float(e_bullets[bi].radius) + 30.0:
				_burst(e_bullets[bi].pos, cyan, 4, 160.0, 0.24, 2.2)
				e_bullets.remove_at(bi)
		player.spark_fx_t -= dt
		if player.spark_fx_t <= 0.0:
			player.spark_fx_t = 0.045
			_burst(player.pos, D.GUILE_COLOR.lightened(0.2), 5, 190.0, 0.28, 2.4)
		if old_pos.distance_to(player.pos) > 1.0:
			_flair("storm_trail", old_pos, player.spark_dir.angle(), cyan, old_pos.distance_to(player.pos) + 18.0, 0.18)
	elif player.dash_t > 0.0:
		player.dash_t -= dt
		player.pos += player.dash_dir * 1120.0 * dt
		player.walk_t += dt * 18.0
		player.moving = true
		if _path_rank("jz_step") >= 2:
			for e in enemies:
				if e.dead or e.hp <= 0.0 or player.dash_mark_hit.has(e.uid):
					continue
				if e.pos.distance_to(player.pos) <= player.radius + e.radius + 28.0:
					player.dash_mark_hit[e.uid] = true
					_apply_storm_mark(e)
					if _path_rank("jz_step") >= 3:
						player.skill_cd = maxf(0.0, player.skill_cd - 0.25)
		# 疾电换场: every dash, not only the lightning skill, closes with a ring.
		if _path_rank("jz_step") >= 1 and player.dash_t <= 0.0 and not bool(player.get("dash_ring_done", false)):
			player.dash_ring_done = true
			_spark_end_ring()
		if _has_trinket("spotlight") and player.dash_t <= 0.0 and not bool(player.get("spotlight_done", false)):
			player.spotlight_done = true
			_trinket_spotlight()
	elif mv.length_squared() > 0.0:
		var walk_speed := float(D.CHARS[player.char].speed) * (1.0 + 0.03 * float(_char_level(player.char) - 1))
		if _is_actor("huike"):
			if float(player.get("hk_skill_haste_t", 0.0)) > 0.0:
				walk_speed *= 1.35
			elif float(player.get("hk_haste_t", 0.0)) > 0.0 or (_path_rank("hk_flow") >= 2 and float(player.get("hk_step_t", 0.0)) > 0.0):
				walk_speed *= 1.2
		if float(player.get("silk_slow_t", 0.0)) > 0.0:
			walk_speed *= 0.58
		if player.fusillade_t > 0.0:
			walk_speed *= 0.74
		player.pos += mv * walk_speed * dt
		player.walk_t += dt * 11.0
		player.moving = true
	else:
		# No idle rocking. The walk cycle only advances on real movement.
		player.moving = false
		player.walk_t = 0.0
	if float(player.get("spike_push_t", 0.0)) > 0.0 and player.get("spike_push", Vector2.ZERO) != Vector2.ZERO:
		player.pos += (player.spike_push as Vector2) * SPIKE_PUSH_SPEED * dt
		player.moving = true
		player.walk_t += dt * 8.0
	player.pos = _constrain_player(player.pos)
	var attack_held: bool = Input.is_key_pressed(_key_of("attack"))
	if not _keyboard_only():
		attack_held = attack_held or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if input_grace <= 0.0 and float(player.get("bell_stun_t", 0.0)) <= 0.0 and attack_held and player.attack_cd <= 0.0 and player.fusillade_t <= 0.0:
		_do_attack()


func _in_cone(point: Vector2, point_radius: float, origin: Vector2, dir: Vector2, reach: float, arc: float) -> bool:
	var delta = point - origin
	var dist = delta.length()
	if dist - point_radius > reach:
		return false
	if dist <= point_radius:
		return true
	var angular = absf(dir.angle_to(delta / dist))
	var allowance = arc * 0.5 + asin(clampf(point_radius / dist, 0.0, 1.0))
	return angular <= allowance


func _do_attack() -> void:
	if player.attack_cd > 0.0:
		return
	var w = _weapon()
	var wd = _weapon_damage(w)
	var aim = player.facing.normalized()
	if aim.length_squared() < 0.01:
		aim = Vector2.UP
	if _has_trinket("buzzer") and float(player.get("buzzer_t", 0.0)) > 0.0:
		# 倒彩哨子：受伤后的三秒内，下一击把憋着的气一起打出去。
		player.buzzer_t = 0.0
		wd *= 1.8
		_add_ring(player.pos, 10.0, 54.0, D.ROSE.lightened(0.18), 0.24, 3.0)
		_burst(player.pos + aim * 30.0, D.GOLD.lightened(0.12), 10, 230.0, 0.3, 2.6)
		_play_sfx("beat", 1.25, -8.0)
	player.attack_cd = _weapon_cd(w)
	player.attack_seq += 1
	run_stats.attacks += 1
	if w.kind == "arc" or w.kind == "staff":
		_try_melee_boss_interaction(player.pos, aim, float(w.range), float(w.arc))
	if w.kind == "arc" or w.kind == "staff":
		var hk_staff: bool = w.kind == "staff"
		var hk_swing_reach: float = w.range
		var hk_swing_arc: float = w.arc
		var hk_dmg: float = wd
		var hk_boosted: bool = hk_staff and bool(player.get("hk_boost", false))
		var hk_borrowed: bool = hk_staff and bool(player.get("hk_borrow", false))
		var hk_turning: bool = hk_staff and _path_rank("hk_flow") >= 2 and float(player.get("hk_step_t", 0.0)) > 0.0
		if hk_boosted:
			hk_dmg *= 1.5
			player.hk_boost = false
		if hk_borrowed:
			hk_dmg *= 1.5
			hk_swing_reach *= 1.18
			player.hk_borrow = false
		if hk_turning:
			hk_swing_arc = TAU
			hk_swing_reach *= 1.2
			player.hk_step_t = 0.0
		if hk_staff:
			player.hk_swing_t = 0.24
			player.hk_swing_arc = hk_swing_arc
			player.hk_swing_reach = hk_swing_reach
			player.hk_swing_full = hk_turning
			player.hk_swing_dir = aim
		_add_slash(player.pos, aim.angle(), hk_swing_reach, hk_swing_arc, w.color.lightened(0.08) if hk_staff else w.color, 0.20 if hk_staff else 0.16)
		if hk_staff:
			_add_slash(player.pos, aim.angle() - 0.14, hk_swing_reach * 0.97, hk_swing_arc * 0.86, D.GOLD.lightened(0.12), 0.16)
			_add_ring(player.pos + aim * 30.0, 16.0, hk_swing_reach * 0.62, D.GUILE_COLOR.lightened(0.18), 0.17, 2.2)
		var hk_sweep_hits := 0
		var hk_sweep_hit_any := false
		for e in enemies:
			if e.dead or e.hp <= 0.0:
				continue
			if _in_cone(e.pos, e.radius, player.pos, aim, hk_swing_reach, hk_swing_arc):
				var dir = (e.pos - player.pos).normalized()
				if dir.length_squared() < 0.01:
					dir = aim
				var dealt = _damage_enemy(e, hk_dmg, w.color if not hk_staff else D.GUILE_COLOR.lightened(0.15), true, true, null, true)
				if dealt > 0.0:
					hk_sweep_hit_any = true
					hk_sweep_hits += 1
					if _is_actor("feiling"):
						_curtain_bonus(e, wd, w.color)
					if _is_actor("jingzhe"):
						_apply_storm_mark(e)
					_knock(e, dir, _weapon_knock(w))
					_burst(e.pos, w.color, 3, 110.0, 0.22, 2.0)
					_play_sfx("hit", 0.97 + fx_rng.randf_range(-0.08, 0.08), -7.0)
					if hk_staff and not e.dead and e.hp > 0.0:
						_huike_mark(e)
						if hk_borrowed and not e.dead and e.hp > 0.0:
							_huike_mark(e)
						if float(player.get("hk_field_t", 0.0)) > 0.0:
							var extra: float = wd * 0.32
							_damage_enemy(e, extra, D.GOLD.lightened(0.16), false, false)
							_add_ring(e.pos, 6.0, 42.0, D.GOLD.lightened(0.14), 0.16, 2.0)
				elif hk_staff:
					# A fully absorbed hit can still count as touching the beat.
					hk_sweep_hit_any = true
					hk_sweep_hits += 1
		# Every red/green melee swing can parry incoming shots with its actual arc.
		var cut := 0
		for bi in range(e_bullets.size() - 1, -1, -1):
			var shot = e_bullets[bi]
			if _in_cone(shot.pos, float(shot.radius) + 4.0, player.pos, aim, w.range + 18.0, w.arc + 0.22):
				_burst(shot.pos, w.color.lightened(0.15), 5, 150.0, 0.28, 2.2)
				e_bullets.remove_at(bi)
				cut += 1
		if cut > 0:
			_add_ring(player.pos, w.range * 0.35, w.range + 12.0, D.CREAM, 0.16, 2.2)
			_play_sfx("tick", 1.25, -9.0)
		_play_sfx("swing", 0.95 + fx_rng.randf_range(-0.08, 0.08), -11.0)
		if hk_staff and hk_sweep_hit_any:
			if _path_rank("hk_tempo") >= 1:
				player.hk_combo = mini(3, int(player.get("hk_combo", 0)) + 1)
				player.hk_combo_t = 2.4
			if _path_rank("hk_tempo") >= 2 and int(player.get("hk_combo", 0)) >= 3:
				player.hk_echo_t = 0.14
				player.hk_echo_done = false
				player.hk_echo_dir = aim
				player.hk_echo_pos = player.pos
				player.hk_echo_power = wd * 0.55
			if _path_rank("hk_flow") >= 1:
				player.dash_cd = maxf(0.0, float(player.dash_cd) - 0.28)
			if hk_turning and _path_rank("hk_flow") >= 2:
				player.hk_haste_t = maxf(float(player.get("hk_haste_t", 0.0)), 1.5)
				if _path_rank("hk_flow") >= 3:
					player.dash_cd = maxf(0.0, float(player.dash_cd) - 0.25 * float(hk_sweep_hits))
					if hk_sweep_hits >= 2:
						player.hp = minf(float(player.max_hp), float(player.hp) + float(player.max_hp) * 0.03)
						_add_float(player.pos + Vector2(0.0, -48.0), "回身续拍 +%d" % int(round(float(player.max_hp) * 0.03)), D.POISE_COLOR, 14, 0.55)
	elif w.kind == "bullet" or w.kind == "drumwave" or w.kind == "silkline" or w.kind == "cubebolt":
		_spawn_player_bullet(w, aim.angle(), wd, true)
		if w.kind == "drumwave":
			_add_ring(player.pos + aim * 30.0, 12.0, 58.0, w.color, 0.2, 3.6)
			_burst(player.pos + aim * 32.0, w.color, 6, 150.0, 0.22, 2.2)
			_play_sfx("beat", 1.5, -17.0)
		elif w.kind == "silkline":
			_burst(player.pos + aim * 28.0, w.color, 4, 170.0, 0.16, 1.8)
			_play_sfx("thread", 1.65, -19.0)
		elif w.kind == "cubebolt":
			_add_ring(player.pos + aim * 3.0, 4.0, 36.0, w.color, 0.18, 2.8)
			_burst(player.pos + aim * 30.0, w.color, 7, 160.0, 0.24, 2.4)
			_play_sfx("swing", 0.7, -13.0)
		else:
			_add_ring(player.pos + aim * 24.0, 5.0, 26.0, w.color, 0.16, 2.0)
			_play_sfx("swing", 0.8, -9.0)
	elif w.kind == "twin":
		# 双响礼花枪: two narrow shots, one from each hand. The small angle
		# between them rewards standing at a sensible range.
		var prev_seq: int = int(player.get("twin_volley_seq", -1))
		var prev_expected: int = int(player.get("twin_expected_main", 0))
		if prev_seq == int(player.attack_seq) - 1 and prev_expected > 0 and int(player.get("twin_main_hits", 0)) < prev_expected:
			player.streak = 0
		var streak_now: int = int(player.get("streak", 0))
		var boosted: bool = _path_rank("fl_finale") >= 2 and streak_now >= 2
		var spare_pearl: bool = _path_rank("fl_finale") >= 1 and streak_now >= 1 and not boosted
		player.twin_volley_seq = int(player.attack_seq)
		player.twin_hit_uids = {}
		player.twin_b0 = -1
		player.twin_b1 = -1
		player.twin_bloom_done = false
		player.twin_link_left = (2 if _path_rank("fl_luck") >= 2 else 0)
		player.twin_reserved = {}
		player.twin_chain_len = 0
		player.twin_main_hits = 0
		player.twin_boost_volley = boosted
		player.twin_bloom_enabled = _path_rank("fl_luck") >= 1
		if boosted:
			player.streak = 0
		var main_count: int = 4 if boosted else (3 if spare_pearl else 2)
		player.twin_expected_main = main_count
		for k in range(main_count):
			var off: float = (float(k) - float(main_count - 1) * 0.5) * float(w.spread)
			if boosted:
				off = (float(k) - 1.5) * float(w.spread) * 1.85
			elif spare_pearl:
				off = (float(k) - 1.0) * float(w.spread) * 1.15
			_spawn_player_bullet(w, aim.angle() + off, wd if k < 2 else wd * (0.55 if spare_pearl and not boosted else 0.72), true)
			var shot = p_bullets[p_bullets.size() - 1]
			shot["barrel"] = k
			shot["streak_required"] = true
			shot["volley_seq"] = int(player.attack_seq)
			shot["pearl_shot"] = spare_pearl and not boosted and k == 2
			if shot.pearl_shot:
				shot.color = D.CREAM
				shot.spin = 3.0
		if boosted and _path_rank("fl_finale") >= 3:
			_fire_curtain_finale(w, aim.angle(), wd)
		_add_ring(player.pos + aim * 24.0, 5.0, 27.0, w.color, 0.16, 2.0)
		_burst(player.pos + aim * 28.0, w.color.lightened(0.12), 4, 120.0, 0.2, 2.0)
		_play_sfx("swing", 1.24, -10.0)
	elif w.kind == "fan":
		for k in range(w.count):
			var a = aim.angle() + (float(k) - float(w.count - 1) * 0.5) * w.spread
			_spawn_player_bullet(w, a, wd, true)
		_add_ring(player.pos + aim * 24.0, 5.0, 30.0, w.color, 0.16, 2.0)
		_play_sfx("swing", 1.1, -10.0)
	elif w.kind == "wand":
		_fire_jz_wand(aim, wd)
	if w.kind == "drumwave":
		if _path_rank("ati_accent") >= 1 and player.attack_seq % 4 == 0 and not p_bullets.is_empty():
			p_bullets[p_bullets.size() - 1]["heavy"] = true
		if _path_rank("ati_tempo") >= 3 and int(player.rhythm_stack) >= 6:
			for side in [-1.0, 1.0]:
				_spawn_player_bullet(w, aim.angle() + side * 0.28, wd * 0.65, true)
				p_bullets[p_bullets.size() - 1]["chord"] = true
			player.rhythm_stack = 0
			_add_float(player.pos + Vector2(0.0, -46.0), "满堂响！", D.GOLD, 19, 0.65)
			_play_sfx("tick", 1.35, -7.0)
	if w.kind == "cubebolt" and _path_rank("xiang_fan") >= 1:
		if player.attack_seq % (2 if _path_rank("xiang_fan") >= 3 else 3) == 0:
			for side in [-1.0, 1.0]:
				_spawn_player_bullet(w, aim.angle() + side * 0.24, wd * 0.6, true)
				var extra = p_bullets[p_bullets.size() - 1]
				extra["small_cube"] = true
				extra.radius = maxf(8.0, float(extra.radius) * 0.74)
				extra.life *= 0.7
				extra.hits_left = 0
			_add_float(player.pos + Vector2(0.0, -46.0), "机关连响", D.GOLD, 17, 0.55)
	if _is_actor("ati") and player.attack_seq % (2 if _path_rank("ati_tempo") >= 2 else 3) == 0:
		_do_afterbeat()


func _spawn_player_bullet(w: Dictionary, ang: float, wd: float, basic_attack: bool = false) -> void:
	if p_bullets.size() >= MAX_PLAYER_BULLETS:
		p_bullets.pop_front()
	var dir = Vector2.from_angle(ang)
	var vis = "note"
	if w.kind == "fan":
		vis = "paper"
	elif w.kind == "twin":
		vis = "salute"
	elif w.kind == "drumwave":
		vis = "wave"
	elif w.kind == "silkline":
		vis = "silkline"
	elif w.kind == "cubebolt":
		vis = "cubebolt"
	var pierce_bonus: int = 1 if (w.kind == "silkline" and _path_rank("white_needle") >= 1) else 0
	p_bullets.append({
		"kind": w.kind, "vis": vis, "pos": player.pos + dir * 24.0, "vel": dir * _weapon_speed(w),
		"damage": wd, "radius": w.radius, "knock": _weapon_knock(w), "color": w.color, "base_color": w.color,
		"hit_ids": {}, "hits_left": int(w.pierce) + pierce_bonus, "life": w.range / maxf(1.0, _weapon_speed(w)),
		"age": 0.0, "returning": false, "rot": ang, "spin": (5.0 if w.kind == "fan" else 0.0),
		"basic_attack": basic_attack,
	})


# ---------- v1.5: 回风拖云 / 彩幕 / 头彩连门 / 压轴连珠 ----------
func _handle_twin_hit(e: Dictionary, b: Dictionary, hit_dmg: float) -> void:
	if not _is_actor("feiling"):
		return
	_curtain_bonus(e, hit_dmg, b.color)
	if int(b.get("volley_seq", -1)) != int(player.get("twin_volley_seq", -2)):
		return
	var uid: int = int(e.uid)
	var is_new: bool = not player.twin_hit_uids.has(uid)
	if is_new:
		player.twin_hit_uids[uid] = true
		player.twin_chain_len = int(player.get("twin_chain_len", 0)) + 1
	var barrel: int = int(b.get("barrel", -1))
	var is_link: bool = bool(b.get("chain_shot", false))
	if not is_link and (barrel == 0 or barrel == 1):
		if barrel == 0:
			player.twin_b0 = uid
			player.twin_b0_pos = e.pos
		else:
			player.twin_b1 = uid
			player.twin_b1_pos = e.pos
		player.twin_pair_hits = int(player.get("twin_pair_hits", 0)) + 1
		if int(player.twin_pair_hits) >= 2 and not bool(player.get("twin_pair_done", false)):
			player.twin_pair_done = true
			_on_twin_pair_complete()
	if bool(b.get("streak_required", false)):
		player.twin_main_hits = int(player.get("twin_main_hits", 0)) + 1
		if int(player.get("twin_expected_main", 0)) > 0 and int(player.twin_main_hits) >= int(player.twin_expected_main):
			if not bool(player.get("twin_boost_volley", false)):
				player.streak = int(player.get("streak", 0)) + 1
				var s: int = int(player.streak)
				if s > 0:
					_add_float(player.pos + Vector2(0.0, -54.0), "连拍 ×%d" % s, D.GOLD, 15, 0.52)
	if bool(player.get("twin_bloom_enabled", false)) and not bool(player.get("twin_bloom_done", false)) and not is_link:
		if int(player.get("twin_b0", -1)) >= 0 and int(player.get("twin_b1", -1)) >= 0 and int(player.twin_b0) != int(player.twin_b1):
			_twin_luck_bloom()
	if _path_rank("fl_luck") >= 3 and int(player.get("twin_chain_len", 0)) >= 3 and not bool(player.get("twin_bloom_done", false)):
		_twin_luck_payoff(e.pos)


func _on_twin_pair_complete() -> void:
	var cloth_rank: int = _path_rank("fl_rain")
	if cloth_rank < 1:
		return
	var c: Dictionary = _actor_def("feiling")
	var before: int = int(player.get("cloth_layers", 0))
	var added: int = 0
	if before < 2:
		player.cloth_layers = before + 1
		added = 1
	player.cloth_expire = 5.0
	if added > 0:
		_add_float(player.pos + Vector2(0.0, -58.0), "彩幕 ×%d" % int(player.cloth_layers), D.CREAM, 15, 0.52)
		_add_ring(player.pos, 20.0, 66.0, c.accent, 0.24, 3.0)
		_burst(player.pos, c.accent, 9, 190.0, 0.3, 2.2)
	if cloth_rank >= 3 and float(player.get("cloth_cd", 0.0)) <= 0.0 and _inside_rain(player.pos):
		if int(player.cloth_layers) < 2:
			player.cloth_layers = int(player.cloth_layers) + 1
			_add_float(player.pos + Vector2(0.0, -74.0), "满幕再加一层", D.GUILE_COLOR.lightened(0.22), 15, 0.55)
			_add_ring(player.pos, 12.0, 86.0, D.GUILE_COLOR.lightened(0.2), 0.24, 3.0)
		player.cloth_cd = 1.0
		player.cloth_expire = 5.0


func _twin_luck_bloom() -> void:
	player.twin_bloom_done = true
	var c: Dictionary = _actor_def("feiling")
	var wd: float = _weapon_damage(_weapon())
	var pos_list: Array[Vector2] = []
	for slot in [0, 1]:
		var uid: int = int(player.get("twin_b%d" % slot, -1))
		if uid < 0:
			continue
		var at: Vector2 = player.get("twin_b%d_pos" % slot, player.pos)
		pos_list.append(at)
		for e in enemies:
			if not e.dead and int(e.uid) == uid:
				at = e.pos
				pos_list[pos_list.size() - 1] = at
				_damage_enemy(e, wd * 0.50, D.GOLD, false, false)
				break
		_add_ring(at, 10.0, 76.0, D.GOLD.lightened(0.12), 0.3, 3.2)
		_burst(at, c.accent, 12, 250.0, 0.36, 2.6)
		_flair("twin_bloom", at, fx_rng.randf_range(0.0, TAU), D.CREAM, 72.0, 0.42)
	_add_float(player.pos + Vector2(0.0, -52.0), "开彩！", D.GOLD.lightened(0.12), 19, 0.62)
	_play_sfx("firework", 1.08, -7.0)
	if _path_rank("fl_luck") < 2 or int(player.get("twin_link_left", 0)) <= 0:
		return
	var reserved: Dictionary = player.get("twin_reserved", {})
	for j in range(pos_list.size()):
		if int(player.get("twin_link_left", 0)) <= 0:
			break
		var best: Dictionary = {}
		var best_d: float = 340.0
		for e in enemies:
			if e.dead or e.hp <= 0.0 or player.twin_hit_uids.has(e.uid) or reserved.has(e.uid):
				continue
			var d: float = pos_list[j].distance_to(e.pos)
			if d <= best_d:
				best_d = d
				best = e
		if best.is_empty():
			continue
		reserved[best.uid] = true
		player.twin_link_left = int(player.twin_link_left) - 1
		_spawn_luck_link(pos_list[j], best.pos, j)
	player.twin_reserved = reserved


func _spawn_luck_link(from_at: Vector2, target_at: Vector2, slot: int) -> void:
	var c: Dictionary = _actor_def("feiling")
	var w = _weapon()
	var dir: Vector2 = target_at - from_at
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var speed: float = _weapon_speed(w) * 1.06
	var dist: float = from_at.distance_to(target_at)
	p_bullets.append({
		"kind": "twin", "vis": "salute", "pos": from_at + dir * 26.0, "vel": dir * speed,
		"damage": _weapon_damage(w) * 0.55, "radius": 8.0, "knock": _weapon_knock(w) * 0.5,
		"color": D.CREAM, "base_color": c.accent, "hit_ids": {}, "hits_left": 0,
		"life": clampf(dist / speed + 0.12, 0.26, 0.9), "age": 0.0, "returning": false,
		"rot": dir.angle(), "spin": 2.2, "barrel": 4 + slot, "chain_shot": true,
		"volley_seq": int(player.attack_seq), "streak_required": false,
	})
	_add_ring(from_at, 8.0, 52.0, D.GOLD.lightened(0.15), 0.2, 2.4)
	_burst(from_at + dir * 20.0, D.GOLD.lightened(0.12), 8, 200.0, 0.28, 2.3)
	_flair("twin_link", from_at, dir.angle(), D.GOLD.lightened(0.15), 75.0, 0.28)


func _twin_luck_payoff(at: Vector2) -> void:
	var c: Dictionary = _actor_def("feiling")
	zones.append({
		"kind": "luck_payoff", "pos": at, "radius": 88.0, "life": 0.52, "max_life": 0.52,
		"tick": 0.0, "tick_rate": 99.0, "spin": anim_time, "triggered": false, "color": D.GOLD,
	})
	_add_float(at + Vector2(0.0, -32.0), "头彩 · 满堂！", D.GOLD.lightened(0.16), 20, 0.72)
	_play_sfx("firework", 0.86, -5.0)


func _jz_wand_tip(aim: Vector2) -> Vector2:
	var f: Vector2 = aim.normalized()
	if f.length_squared() < 0.01:
		f = Vector2.UP
	# Matches diorama._populate_jingzhe(): the left-hand baton tip is at local
	# (-0.716, 1.057, 0.425), and player_view is scaled by 1.22. With the
	# player's yaw mapping, local x points along (f.y, -f.x) in the play plane.
	return player.pos + (Vector2(f.y, -f.x) * -0.716 + f * 0.425) * 1.22


func _fire_jz_wand(aim: Vector2, wd: float) -> void:
	# v1.14: 惊蛰's normal attack is a single, non-piercing lightning laser.
	# All damage/slow/mark resolution is instant; the p_bullet record below is
	# a short-lived render record only (never enters the generic collision loop).
	var w: Dictionary = _weapon()
	var dir: Vector2 = aim.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.UP
	var origin: Vector2 = _jz_wand_tip(dir)
	var width: float = maxf(4.0, float(w.radius))
	var reach: float = float(w.range)
	var bounds: Rect2 = _room_rect(room_i).grow(-2.0)
	var wall_t := 1000000.0
	if absf(dir.x) > 0.0001:
		wall_t = minf(wall_t, ((bounds.end.x if dir.x > 0.0 else bounds.position.x) - origin.x) / dir.x)
	if absf(dir.y) > 0.0001:
		wall_t = minf(wall_t, ((bounds.end.y if dir.y > 0.0 else bounds.position.y) - origin.y) / dir.y)
	if wall_t > 0.0 and wall_t < reach:
		reach = wall_t
	var post_hit: Dictionary = _pillar_segment_hit(origin, origin + dir * reach, width)
	if not post_hit.is_empty():
		reach = clampf(origin.distance_to(post_hit.pos), 4.0, reach)
	var best: Dictionary = {}
	var best_t := INF
	var best_along := 0.0
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		var rel: Vector2 = e.pos - origin
		var along: float = rel.dot(dir)
		var rr: float = float(e.radius) + width
		if along + rr < 0.0 or along - rr > reach:
			continue
		var across: float = absf(rel.x * dir.y - rel.y * dir.x)
		if across > rr:
			continue
		var t_hit: float = along - sqrt(maxf(0.0, rr * rr - across * across))
		if t_hit < best_t:
			best_t = t_hit
			best = e
			best_along = along
	var end_pos: Vector2 = origin + dir * reach
	var slowdown_radius: float = float(w.get("slow_radius", 64.0))
	if not best.is_empty():
		# Stop on the first enemy: the beam endpoint is its ray projection.
		end_pos = origin + dir * clampf(best_along, 0.0, reach)
		var hit_pos: Vector2 = best.pos
		var dealt: float = _damage_enemy(best, float(wd), w.color, true, true, null, true)
		if dealt > 0.0:
			for other in enemies.duplicate():
				if other.dead or other.hp <= 0.0:
					continue
				if other.pos.distance_to(hit_pos) <= slowdown_radius + float(other.radius):
					other.slow_t = maxf(other.slow_t, float(w.get("slow", 0.85)))
					if _is_actor("jingzhe"):
						_apply_storm_mark(other)
			_burst(hit_pos, w.color, 8, 210.0, 0.26, 2.4)
			_add_ring(hit_pos, 6.0, slowdown_radius, D.GUILE_COLOR.lightened(0.2), 0.24, 2.4)
			_flair("thunder_spark", hit_pos, fx_rng.randf_range(0.0, TAU), w.color, float(best.radius) + 25.0, 0.22)
			_play_sfx("wand_zap", 1.0 + fx_rng.randf_range(-0.05, 0.05), -8.0)
			if _path_rank("jz_cloud") >= 2 and float(player.get("jz_cap_cd", 0.0)) <= 0.0:
				player.jz_cap_cd = 0.16
				_jz_wand_guard(hit_pos)
	var beam_len: float = origin.distance_to(end_pos)
	if _path_rank("jz_cloud") >= 1 and beam_len > 12.0:
		_spawn_jz_strike_volley(origin, dir, beam_len)
	p_bullets.append({
		"kind": "wand_laser", "vis": "wand_laser", "pos": origin, "origin": origin, "end": end_pos,
		"age": 0.0, "life": 0.20, "max_life": 0.20, "rot": dir.angle(), "spin": 0.0,
		"color": w.color, "base_color": w.color, "radius": width, "knock": 0.0, "damage": wd,
		"hit_ids": {}, "hits_left": 0, "seed": fx_rng.randi_range(0, 1073741823),
		"aim": dir, "beam_len": beam_len,
		"target_uid": int(best.uid) if not best.is_empty() else -1,
	})
	_play_sfx("wand_fire", 1.0 + fx_rng.randf_range(-0.04, 0.04), -7.0)


func _fire_curtain_finale(w: Dictionary, ang: float, wd: float) -> void:
	var c: Dictionary = _actor_def("feiling")
	var dir: Vector2 = Vector2.from_angle(ang)
	p_bullets.append({
		"kind": "twin", "vis": "salute", "pos": player.pos + dir * 32.0, "vel": dir * (_weapon_speed(w) * 1.22),
		"damage": wd * 1.30, "radius": 15.0, "knock": _weapon_knock(w) * 1.4, "color": D.CREAM,
		"base_color": c.accent, "hit_ids": {}, "hits_left": 3, "life": 0.76, "age": 0.0,
		"returning": false, "rot": ang, "spin": 3.2, "barrel": 9, "volley_seq": int(player.attack_seq),
		"streak_required": false, "final_big": true,
	})
	_add_float(player.pos + Vector2(0.0, -66.0), "压轴！", D.GOLD.lightened(0.16), 22, 0.66)
	_add_ring(player.pos + dir * 26.0, 6.0, 62.0, D.CREAM, 0.24, 3.0)
	_burst(player.pos + dir * 32.0, D.CREAM, 14, 290.0, 0.34, 2.8)
	_play_sfx("firework", 0.78, -4.0)


func _find_enemy_by_uid(uid: int) -> Dictionary:
	for e in enemies:
		if int(e.uid) == uid:
			return e
	return {}


func _spawn_jz_strike_volley(origin: Vector2, dir: Vector2, beam_len: float) -> void:
	# v1.15: the old lingering cloud wakes became these three clean sky strikes.
	# Their order follows the shot, so the closest bolt lands first.
	var bounds: Rect2 = _room_rect(room_i).grow(-18.0)
	var points: Array = []
	for frac in [0.30, 0.62, 0.94]:
		var at: Vector2 = origin + dir * beam_len * float(frac)
		points.append(Vector2(clampf(at.x, bounds.position.x, bounds.end.x),
			clampf(at.y, bounds.position.y, bounds.end.y)))
	_queue_jz_strikes(points)


func _spawn_jz_detonation_strikes(at: Vector2) -> void:
	# Path tier three: after an arc-sign detonation, extend a short chain of
	# three more bolts away from the caster. Strikes mark with from_cloud=true,
	# so those added marks cannot recursively schedule another volley.
	var dir: Vector2 = at - player.pos
	if dir.length_squared() < 1.0:
		dir = player.facing
	dir = dir.normalized()
	if dir.length_squared() < 0.5:
		dir = Vector2.UP
	var bounds: Rect2 = _room_rect(room_i).grow(-18.0)
	var points: Array = []
	for offset in [0.0, 72.0, 144.0]:
		var p: Vector2 = at + dir * float(offset)
		points.append(Vector2(clampf(p.x, bounds.position.x, bounds.end.x),
			clampf(p.y, bounds.position.y, bounds.end.y)))
	_queue_jz_strikes(points)


func _queue_jz_strikes(points: Array) -> void:
	var wd: float = _weapon_damage(_weapon())
	for i in range(points.size()):
		zones.append({
			"kind": "jz_strike", "pos": points[i], "radius": 64.0,
			"life": 0.48, "max_life": 0.48, "age": 0.0, "delay": 0.03 + 0.105 * float(i),
			"triggered": false, "spin": fx_rng.randf_range(0.0, TAU), "volley": i,
			"color": D.GUILE_COLOR, "dmg": 5.2 + wd * 0.20,
			"seed": fx_rng.randi_range(0, 1073741823),
		})


func _resolve_jz_strike(z: Dictionary) -> void:
	var at: Vector2 = z.pos
	var hits: int = 0
	for e in enemies.duplicate():
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(at) > float(z.radius) + float(e.radius):
			continue
		var dealt: float = _damage_enemy(e, float(z.dmg), D.GUILE_COLOR.lightened(0.25), false, false)
		if dealt <= 0.0 or e.dead or e.hp <= 0.0:
			continue
		hits += 1
		_apply_stun(e, 0.14)
		_apply_storm_mark(e, true)
	_burst(at, D.GUILE_COLOR.lightened(0.32), 10, 280.0, 0.30, 2.5)
	_burst(at, D.CREAM, 5, 190.0, 0.24, 2.0)
	screen_flash = maxf(screen_flash, 0.30)
	flash_color = D.GUILE_COLOR.lightened(0.16)
	# One quiet, short synthesized thump per bolt; no rising pitch or late rumble.
	_play_sfx("jz_strike", 1.0, -8.0)


func _jz_wand_guard(at: Vector2) -> void:
	var c: Dictionary = _actor_def("jingzhe")
	var radius: float = 124.0
	var wd: float = _weapon_damage(_weapon())
	var hit_any: bool = false
	for e in enemies.duplicate():
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(at) <= radius + e.radius:
			_damage_enemy(e, 10.0 + wd * 0.24, D.GUILE_COLOR.lightened(0.22), false, false)
			if e.dead or e.hp <= 0.0:
				continue
			if _is_actor("jingzhe"):
				_apply_storm_mark(e)
			hit_any = true
	var cleared: int = 0
	for bi in range(e_bullets.size() - 1, -1, -1):
		if e_bullets[bi].pos.distance_to(at) <= radius + float(e_bullets[bi].radius):
			_burst(e_bullets[bi].pos, D.CREAM, 4, 180.0, 0.24, 2.2)
			e_bullets.remove_at(bi)
			cleared += 1
	_add_ring(at, 24.0, radius + 10.0, D.GUILE_COLOR.lightened(0.25), 0.34, 4.4)
	_add_ring(at, 8.0, 66.0, D.CREAM, 0.22, 2.8)
	_burst(at, D.GUILE_COLOR.lightened(0.25), 22, 330.0, 0.36, 2.7)
	_flair("jz_catch", at, 0.0, D.GUILE_COLOR, radius, 0.38)
	screen_flash = maxf(screen_flash, 0.28)
	flash_color = c.accent
	if hit_any or cleared > 0:
		_add_float(at + Vector2(0.0, -54.0), "引雷护身", D.GUILE_COLOR.lightened(0.25), 17, 0.55)
	if cleared > 0:
		_play_sfx("deflect", 1.1, -7.0)
	_play_sfx("wand_zap", 1.05, -7.0)


func _break_curtain_cloth() -> void:
	var c: Dictionary = _actor_def("feiling")
	player.cloth_layers = maxi(0, int(player.get("cloth_layers", 0)) - 1)
	player.iframe = maxf(player.iframe, 0.24)
	var at: Vector2 = player.pos
	_add_ring(at, 18.0, 96.0, c.accent, 0.32, 3.6)
	_burst(at, c.color, 18, 300.0, 0.4, 2.7)
	_flair("cloth_burst", at, anim_time, D.CREAM, 104.0, 0.38)
	_add_float(at + Vector2(0.0, -54.0), "彩幕碎了", D.CREAM, 18, 0.62)
	_play_sfx("cloth", 1.0, -6.0)
	if _path_rank("fl_rain") >= 2:
		zones.append({
			"kind": "petal_screen", "pos": at, "radius": 110.0, "life": 2.0, "max_life": 2.0,
			"tick": 0.1, "tick_rate": 0.4, "spin": anim_time, "triggered": false,
			"color": c.color, "slow": 0.9, "dmg": 4.0 + _weapon_damage(_weapon()) * 0.14,
		})


func _do_afterbeat(encore: bool = false) -> void:
	var reach = 108.0 * (1.35 if _path_rank("ati_refrain") >= 3 else 1.0)
	var wd = _weapon_damage(_weapon())
	var dmg = (wd * 0.55 + 4.0) * (1.15 if _path_rank("ati_refrain") >= 3 else 1.0)
	var hits: int = 0
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(player.pos) <= reach + e.radius:
			var dir = (e.pos - player.pos).normalized()
			if dir.length_squared() < 0.01:
				dir = player.facing
			if _damage_enemy(e, dmg, D.GOLD, false, false) > 0.0:
				_knock(e, dir, 190.0)
				hits += 1
	var glow: Color = D.GOLD.lightened(0.14) if encore else D.GOLD
	if hits > 0 and not encore and _path_rank("ati_tempo") >= 1:
		_add_rhythm(hits)
	if hits > 0 and _path_rank("ati_refrain") >= 1:
		player.skill_cd = maxf(0.0, player.skill_cd - minf(float(hits) * 0.3, 1.8))
	_add_ring(player.pos, 22.0, reach + 16.0, D.GOLD, 0.3, 4.0)
	_burst(player.pos, glow, 10 if not encore else 16, 190.0 if not encore else 270.0, 0.35, 2.4)
	_flair("drum", player.pos, player.facing.angle(), glow, reach * 0.8, 0.34)
	_play_sfx("beat", 0.95, -7.0)


func _curtain_bonus(e: Dictionary, base_dmg: float, col: Color) -> void:
	# 接彩: once per swing, hitting a different target from the previous swing
	# earns a small golden encore. It never triggers from skills or from the
	# same target twice in one attack.
	if not _is_actor("feiling") or e.dead or e.hp <= 0.0:
		return
	if int(player.curtain_seq) == int(player.attack_seq):
		return
	player.curtain_seq = int(player.attack_seq)
	if int(player.curtain_last_uid) == int(e.uid):
		return
	player.curtain_last_uid = int(e.uid)
	var bonus: float = base_dmg * 0.30
	if _damage_enemy(e, bonus, D.CREAM, false, false) <= 0.0:
		return
	var c = _actor_def("feiling")
	_burst(e.pos, c.accent, 5, 170.0, 0.24, 2.2)
	_add_ring(e.pos, 5.0, float(e.radius) + 22.0, D.CREAM, 0.2, 2.2)
	_add_float(e.pos + Vector2(0.0, -e.radius - 26.0), "接彩", c.accent.lightened(0.16), 13, 0.52, 30.0)
	_flair("petal_spark", e.pos, anim_time * 1.8, c.accent, float(e.radius) + 20.0, 0.25)


func _fire_fusillade() -> void:
	if player.is_empty() or not player.alive or state != STATE_PLAY:
		return
	var c = D.CHARS[player.char]
	var wd: float = _weapon_damage(_weapon())
	var sp: float = _skill_power()
	var progress: float = clampf(1.0 - float(player.fusillade_t) / maxf(0.1, float(player.get("fusillade_duration", 2.0))), 0.0, 1.0)
	var aim: Vector2 = player.fusillade_aim.normalized()
	if aim.length_squared() < 0.01:
		aim = player.facing.normalized()
	var base_ang: float = aim.angle()
	var volley: int = 3 if progress < 0.52 else 4
	var spread: float = lerpf(0.175, 0.335, progress)
	var pellet: float = (4.0 + wd * 0.16) * sp
	var origin: Vector2 = player.pos + aim * 28.0
	for k in range(volley):
		var u: float = 0.0
		if volley > 1:
			u = float(k) / float(volley - 1) * 2.0 - 1.0
		var ang: float = base_ang + u * spread + fx_rng.randf_range(-0.012, 0.012)
		var dir: Vector2 = Vector2.from_angle(ang)
		var tone: Color = c.accent if (k + int(player.fusillade_no)) % 2 == 0 else c.color.lightened(0.16)
		p_bullets.append({
			"kind": "fusillade", "vis": "petal", "pos": origin + dir * (4.0 + float(k % 2) * 3.0),
			"vel": dir * 980.0, "damage": pellet, "radius": 5.5, "knock": 38.0, "color": tone,
			"hit_ids": {}, "hits_left": 0, "life": 0.61, "age": 0.0, "returning": false,
			"rot": ang, "spin": 0.0, "petal": k,
		})
	# A closing golden shot every beat in the last half second.
	if progress > 0.72:
		var final_count: int = 1
		for fk in range(final_count):
			var final_off: float = (float(fk) - float(final_count - 1) * 0.5) * 0.075
			var dir2: Vector2 = Vector2.from_angle(base_ang + final_off + fx_rng.randf_range(-0.013, 0.013))
			p_bullets.append({
				"kind": "fusillade", "vis": "salute_final", "pos": origin + aim * 8.0,
				"vel": dir2 * 1050.0, "damage": pellet * 2.6, "radius": 10.0, "knock": 100.0,
				"color": D.CREAM, "hit_ids": {}, "hits_left": 1, "life": 0.62, "age": 0.0,
				"returning": false, "rot": dir2.angle(), "spin": 0.0, "petal": fk,
			})
		_add_ring(origin, 8.0, 48.0, D.CREAM, 0.18, 2.4)
		_play_sfx("tick", 1.38, -9.0)
	player.fusillade_no = int(player.fusillade_no) + 1
	_burst(origin, c.accent if progress < 0.52 else D.CREAM, 3, 130.0, 0.17, 1.8)


func _duet_next_target(from_enemy: Dictionary, visited: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = 340.0
	for e in enemies:
		if e.dead or e.hp <= 0.0 or visited.has(e.uid):
			continue
		var d: float = from_enemy.pos.distance_to(e.pos)
		if d <= best_dist:
			best_dist = d
			best = e
	return best


func _try_dash() -> void:
	if state != STATE_PLAY or float(player.get("bell_stun_t", 0.0)) > 0.0 or player.dash_cd > 0.0 or player.dash_t > 0.0 or player.spark_t > 0.0:
		return
	var mv = _move_input()
	var dir = mv if mv.length_squared() > 0.0 else player.facing.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.UP
	var c = D.CHARS[player.char]
	player.dash_dir = dir
	player.dash_t = 0.16
	player.dash_mark_hit = {}
	player.dash_ring_done = false
	player.spotlight_done = false
	player.dash_cd = 1.1 * (0.85 if _has_trinket("boots") else 1.0)
	if _path_rank("hk_flow") >= 2:
		player.hk_step_t = 2.0
	player.iframe = maxf(player.iframe, 0.23)
	_add_ring(player.pos, 6.0, 44.0, c.accent, 0.22, 2.5)
	_burst(player.pos, c.color, 8, 190.0, 0.3, 2.2)
	_play_sfx("dash", 0.95, -8.0)


func _clamped_cursor(max_dist: float, margin: float) -> Vector2:
	var vec = _aim_world() - player.pos
	if vec.length_squared() < 36.0:
		vec = player.facing * minf(max_dist, 100.0)
	vec = vec.limit_length(max_dist)
	var target = player.pos + vec
	var rect: Rect2 = _room_rect(room_i)
	target.x = clampf(target.x, rect.position.x + margin, rect.end.x - margin)
	target.y = clampf(target.y, rect.position.y + margin + 30.0, rect.end.y - margin)
	return target


func _use_skill() -> bool:
	_sync_keyboard_facing()
	var used: bool = _use_skill_impl()
	if used and not player.is_empty() and state == STATE_PLAY:
		if _is_actor("ati"):
			var refrain: int = _path_rank("ati_refrain")
			if refrain >= 2:
				player.echo_t = 4.0
				_add_float(player.pos + Vector2(0.0, -50.0), "连演拍", D.GUILE_COLOR.lightened(0.15), 17, 0.55)
			if refrain >= 3:
				_do_afterbeat(true)
	return used


func _use_skill_impl() -> bool:
	if state != STATE_PLAY or player.is_empty() or float(player.get("bell_stun_t", 0.0)) > 0.0 or player.skill_cd > 0.0:
		return false
	var ci = player.char
	var c = D.CHARS[ci]
	var def: Dictionary = _equipped_skill(ci)
	var sid := String(def.id)
	player.skill_id = sid
	var cd = _skill_cd(c)
	player.skill_cd = cd
	player.skill_cd_max = cd
	player.spark_ended = false
	if _has_trinket("playbill") and bool(player.get("playbill_ready", false)):
		player.playbill_ready = false
		player.skill_cd = cd * 0.60
		_add_float(player.pos + Vector2(0.0, -50.0), "节目单 · 返场冷却", D.GUILE_COLOR.lightened(0.15), 15, 0.6)
		_add_ring(player.pos, 8.0, 44.0, D.GUILE_COLOR, 0.2, 2.4)
	var sp = _skill_power()
	var wd = _weapon_damage(_weapon())
	var aim = player.facing.normalized()
	if sid == "forte":
		# 强拍: a directional opening beat that also clears shots in its fan.
		var cone_reach := 190.0
		var cone_arc := 1.72
		var hits := 0
		for e in enemies:
			if e.dead or e.hp <= 0.0:
				continue
			if _in_cone(e.pos, e.radius, player.pos, aim, cone_reach, cone_arc):
				var hit_dir = (e.pos - player.pos).normalized()
				if hit_dir.length_squared() < 0.01:
					hit_dir = aim
				if _damage_enemy(e, (34.0 + wd * 1.05) * sp, c.accent, false, false) > 0.0:
					_knock(e, hit_dir, 620.0)
					_apply_stun(e, 0.8)
					_burst(e.pos, D.GOLD, 8, 230.0, 0.34, 2.7)
					hits += 1
		for bi in range(e_bullets.size() - 1, -1, -1):
			var shot = e_bullets[bi]
			if _in_cone(shot.pos, float(shot.radius) + 4.0, player.pos, aim, cone_reach + 18.0, cone_arc + 0.2):
				_burst(shot.pos, D.GOLD, 4, 150.0, 0.26, 2.2)
				e_bullets.remove_at(bi)
		_add_slash(player.pos, aim.angle(), cone_reach, cone_arc, c.accent, 0.26)
		_add_ring(player.pos, 24.0, cone_reach * 0.58, D.GOLD, 0.23, 3.2)
		_burst(player.pos + aim * 54.0, D.GOLD, 18, 330.0, 0.4, 3.0)
		_flair("drum", player.pos, aim.angle(), D.GOLD, cone_reach + 12.0, 0.38)
		if hits > 0:
			_add_float(player.pos + Vector2(0.0, -48.0), "强拍！", D.GOLD, 20, 0.65)
		screen_flash = 0.72
		flash_color = c.accent
		_play_sfx("beat", 0.9, 0.0)
		_play_sfx("swing", 0.78, -3.0)
	elif sid == "sync":
		# 切分音: a single loud note crosses the room. It changes key when it
		# hits a wall: three softer little notes carry on, each with two bounces.
		p_bullets.append({
			"kind": "note_core", "vis": "note", "pos": player.pos + aim * 30.0,
			"vel": aim * 900.0, "damage": (28.0 + wd * 1.0) * sp, "radius": 14.0,
			"knock": 180.0, "color": D.GOLD, "hit_ids": {}, "hits_left": 9999,
			"life": 1.6, "age": 0.0, "returning": false, "rot": aim.angle(), "spin": 2.0,
		})
		_add_ring(player.pos + aim * 26.0, 8.0, 50.0, c.accent, 0.2, 3.0)
		_burst(player.pos + aim * 24.0, D.GOLD, 10, 220.0, 0.3, 2.5)
		_add_float(player.pos + Vector2(0.0, -48.0), "起音", D.GOLD, 17, 0.5)
		_play_sfx("tick", 1.1, -7.0)
	elif sid == "encore":
		player.encore_t = 3.25
		player.encore_tick = 1.0
		player.encore_cycle = 0
		_encore_pulse()
	elif sid == "shuriken":
		# 惊雷请柬: a piercing, spinning invitation that signs whoever it touches.
		p_bullets.append({
			"kind": "shuriken", "vis": "shuriken", "pos": player.pos + aim * 28.0,
			"vel": aim * 1020.0, "damage": (19.0 + wd * 0.55) * sp, "radius": 17.0,
			"knock": 110.0, "color": c.accent, "hit_ids": {}, "hits_left": 2,
			"life": 0.76, "age": 0.0, "returning": false, "rot": aim.angle(), "spin": 20.0,
		})
		_add_ring(player.pos + aim * 26.0, 6.0, 42.0, c.accent, 0.19, 3.0)
		_burst(player.pos + aim * 26.0, D.GUILE_COLOR.lightened(0.2), 10, 250.0, 0.3, 2.5)
		_flair("thunder_spark", player.pos + aim * 30.0, aim.angle(), c.accent, 38.0, 0.17)
		_play_sfx("tick", 1.45, -7.0)
		_play_sfx("swing", 0.72, -10.0)
	elif sid == "thunderstep":
		# 雷光换场: commit to one direction, pass through the crowd and electronise every shot on the way.
		player.spark_dir = aim
		player.spark_t = 0.28
		player.spark_hit = {}
		player.spark_fx_t = 0.0
		player.spark_dmg = (28.0 + wd * 0.9) * sp
		player.facing = aim
		player.iframe = maxf(player.iframe, 0.42)
		_add_ring(player.pos, 12.0, 76.0, c.accent, 0.24, 3.6)
		_burst(player.pos - aim * 8.0, c.accent, 16, 280.0, 0.36, 2.9)
		_flair("thunder_spark", player.pos + aim * 30.0, aim.angle(), c.accent, 66.0, 0.24)
		_add_float(player.pos + Vector2(0.0, -50.0), "换场！", D.CREAM, 20, 0.58)
		_play_sfx("thread", 0.65, -3.0)
		_play_sfx("tick", 0.9, -7.0)
	elif sid == "tempest":
		# 满堂雷动: leave a moving thundercloud over the stage. Every nearby target is struck and marked.
		player.tempest_t = 4.2
		player.tempest_rate = 0.62
		player.tempest_tick = 0.62
		player.tempest_amp = 0
		player.tempest_finale = false
		_add_ring(player.pos, 18.0, 310.0, D.GUILE_COLOR, 0.38, 4.6)
		_add_ring(player.pos, 8.0, 114.0, c.accent, 0.3, 3.2)
		_burst(player.pos, D.GUILE_COLOR.lightened(0.28), 34, 430.0, 0.6, 3.4)
		_flair("thunder_ring", player.pos, 0.0, D.GUILE_COLOR.lightened(0.2), 310.0, 0.48)
		screen_flash = 0.95
		flash_color = D.GUILE_COLOR
		_play_sfx("boss", 1.35, -13.0)
		_play_sfx("tick", 0.85, -4.0)
		_tempest_strike()
	elif sid == "duet":
		# 一箭双簧: the headlining shot, then a brighter second beat on the
		# nearest other audience member it can reach.
		var duet_dmg: float = (22.0 + wd * 0.82) * sp
		p_bullets.append({
			"kind": "duet", "vis": "salute", "pos": player.pos + aim * 30.0,
			"vel": aim * 1080.0, "damage": duet_dmg, "radius": 15.0,
			"knock": 170.0, "color": c.accent, "hit_ids": {}, "hits_left": 1,
			"life": 0.62, "age": 0.0, "returning": false, "rot": aim.angle(), "spin": 0.0,
			"bounced": false, "bounce_mult": 1.55, "bounce_range": 340.0,
			"chains_done": 0,
		})
		_add_ring(player.pos + aim * 28.0, 6.0, 42.0, c.color, 0.2, 3.0)
		_burst(player.pos + aim * 30.0, c.accent, 12, 240.0, 0.3, 2.6)
		_add_float(player.pos + Vector2(0.0, -44.0), "头彩！", c.accent.lightened(0.16), 18, 0.58)
		_play_sfx("swing", 0.95, -6.0)
		_play_sfx("tick", 1.25, -9.0)
	elif sid == "rain":
		# 满台彩雨: an area that damages and slows on every beat, and knocks
		# down one hostile projectile per beat. It is an area the player can
		# move around, not another burst in front of her.
		var rain_at = _clamped_cursor(255.0, 60.0)
		zones.append({
			"kind": "confetti", "pos": rain_at, "radius": 128.0, "life": 2.6, "max_life": 2.6,
			"tick": 0.0, "tick_rate": 0.32, "spin": 0.0, "triggered": false,
			"color": c.color, "slow": 0.48,
		})
		_add_ring(rain_at, 16.0, 132.0, c.accent, 0.32, 3.2)
		_add_ring(rain_at, 4.0, 86.0, D.GUILE_COLOR.lightened(0.18), 0.28, 2.4)
		_burst(rain_at + Vector2(0.0, -24.0), c.accent, 22, 310.0, 0.48, 2.8)
		_add_float(rain_at + Vector2(0.0, -36.0), "彩雨开场", D.CREAM, 17, 0.7)
		_play_sfx("thread", 1.08, -3.0)
		_play_sfx("tick", 1.1, -8.0)
	elif sid == "fusillade":
		# 谢幕连珠: a held trigger for two seconds. Normal firing is suspended;
		# movement is slowed while the squad keeps firing and the fan accelerates.
		var fus_duration: float = 2.0
		player.fusillade_duration = fus_duration
		player.fusillade_t = fus_duration
		player.fusillade_tick = 0.0
		player.fusillade_aim = aim
		player.fusillade_no = 0
		player.facing = aim
		player.iframe = maxf(player.iframe, 0.16)
		_add_ring(player.pos, 16.0, 112.0, c.color, 0.28, 3.8)
		_add_ring(player.pos, 8.0, 64.0, D.CREAM, 0.24, 2.8)
		_burst(player.pos + aim * 30.0, c.accent, 20, 280.0, 0.38, 2.8)
		_add_float(player.pos + Vector2(0.0, -48.0), "谢幕连珠！", D.CREAM, 20, 0.65)
		screen_flash = 0.55
		flash_color = c.color
		_play_sfx("beat", 0.95, -7.0)
		_play_sfx("swing", 0.8, -5.0)
	elif sid == "snare":
		var target = _clamped_cursor(225.0, 60.0)
		zones.append({
			"kind": "thread", "pos": target, "radius": 86.0, "life": 3.2, "max_life": 3.2,
			"tick": 0.05, "tick_rate": 0.36, "spin": 0.0, "triggered": false, "color": c.accent,
		})
		_add_ring(target, 10.0, 86.0, c.accent, 0.32, 3.0)
		_burst(target, c.accent, 12, 190.0, 0.4, 2.4)
		_flair("snare_weave", target, 0.0, c.accent, 86.0, 0.4)
		_play_sfx("thread", 1.0, -2.0)
	elif sid == "needles":
		var base_ang: float = aim.angle()
		for k in range(9):
			var ang: float = base_ang + float(k - 4) * 0.135 + fx_rng.randf_range(-0.025, 0.025)
			var dir = Vector2.from_angle(ang)
			p_bullets.append({
				"kind": "bullet", "vis": "needle", "pos": player.pos + dir * 26.0,
				"vel": dir * 720.0, "damage": (10.0 + wd * 0.28) * sp,
				"radius": 8.0, "knock": 55.0, "color": c.accent, "hit_ids": {}, "hits_left": 3,
				"life": 0.92, "age": 0.0, "returning": false, "rot": ang, "spin": 0.0,
			})
		_add_ring(player.pos + aim * 26.0, 8.0, 58.0, c.accent, 0.22, 3.2)
		_burst(player.pos + aim * 20.0, D.CREAM, 14, 280.0, 0.34, 2.4)
		_flair("needle_fan", player.pos, base_ang, c.accent, 160.0, 0.28)
		_play_sfx("thread", 0.85, -3.0)
		_play_sfx("swing", 1.25, -8.0)
	elif sid == "curtaincall":
		var dist: float = 620.0
		var line_end: Vector2 = player.pos + aim * dist
		for e in enemies:
			if e.dead or e.hp <= 0.0:
				continue
			var t: float = clampf((e.pos - player.pos).dot(aim), 0.0, dist)
			var near: Vector2 = player.pos + aim * t
			if e.pos.distance_to(near) <= e.radius + 30.0:
				var finisher: bool = e.hp <= e.max_hp * 0.35
				var cut_damage: float = (72.0 + wd * 1.55) * sp * (1.6 if finisher else 1.0)
				_damage_enemy(e, cut_damage, c.accent, false, false)
				if finisher:
					_add_float(e.pos + Vector2(0.0, -e.radius - 26.0), "处决", D.GOLD, 17, 0.72)
				_knock(e, aim, 460.0)
				_apply_stun(e, 0.42)
		_add_ring(player.pos, 16.0, 88.0, D.CREAM, 0.24, 4.0)
		_add_slash(player.pos, aim.angle(), dist * 0.72, 0.12, c.accent, 0.3)
		_burst(line_end, c.accent, 26, 360.0, 0.52, 3.2)
		_flair("curtain_cut", player.pos, aim.angle(), c.accent.lightened(0.22), dist, 0.5)
		for k in range(9):
			_burst(player.pos + aim * (60.0 + float(k) * 64.0), D.CREAM, 3, 170.0, 0.4, 2.2)
		screen_flash = 0.9
		flash_color = c.accent
		_play_sfx("thread", 0.72, 0.0)
		_play_sfx("hit", 0.78, -3.0)
	elif sid == "trapdoor":
		var target2 = _clamped_cursor(195.0, 60.0)
		zones.append({
			"kind": "trap", "pos": target2, "radius": 100.0, "life": 0.62, "max_life": 0.62,
			"tick": 0.0, "tick_rate": 0.0, "spin": 0.0, "triggered": false, "burst_age": 0.0,
			"color": D.GOLD, "power": 1.0, "kick": 560.0, "stun": 0.75,
		})
		_burst(target2, D.GOLD, 8, 120.0, 0.28, 2.2)
		_flair("drum", target2, 0.0, D.GOLD.darkened(0.12), 70.0, 0.25)
		_play_sfx("tick", 0.75, -3.0)
	elif sid == "ram":
		player.charge_dir = aim
		player.charge_t = 0.28
		player.charge_hit = {}
		player.facing = aim
		player.iframe = maxf(player.iframe, 0.34)
		_add_ring(player.pos, 16.0, 78.0, c.accent, 0.24, 4.0)
		_burst(player.pos - aim * 16.0, c.accent, 14, 260.0, 0.35, 2.8)
		_add_float(player.pos + Vector2(0.0, -48.0), "借过！", D.GOLD, 20, 0.62)
		_play_sfx("swing", 0.72, -3.0)
		_play_sfx("beat", 1.1, -8.0)
	elif sid == "curtaindrop":
		waves.append({
			"pos": player.pos + aim * 34.0, "dir": aim, "speed": 700.0, "width": 72.0,
			"half_len": 170.0, "damage": (34.0 + wd * 0.8) * sp, "knock": 460.0,
			"stun": 0.8, "life": 0.55, "age": 0.0, "color": c.accent, "hit_ids": {}, "fx_t": 0.0,
		})
		_add_ring(player.pos, 20.0, 124.0, c.accent, 0.3, 4.2)
		_burst(player.pos + aim * 44.0, c.accent, 20, 320.0, 0.48, 3.2)
		_flair("drum", player.pos + aim * 36.0, aim.angle(), D.GOLD, 132.0, 0.36)
		screen_flash = 0.72
		flash_color = c.accent
		_play_sfx("beat", 0.66, -2.0)
		_play_sfx("thread", 0.85, -5.0)
	elif sid == "rewind":
		_huike_cast_rewind(aim, wd, sp)
	elif sid == "stillfield":
		_huike_cast_field(aim, wd, sp)
	elif sid == "stealstep":
		_huike_cast_step()
	return true


func _encore_pulse() -> void:
	var c: Dictionary = D.CHARS[player.char]
	var cycle: int = int(player.encore_cycle)
	var final: bool = cycle >= 3
	var reach: float = 158.0 + float(cycle) * 23.0
	var wd: float = _weapon_damage(_weapon())
	var dmg: float = (16.0 + wd * 0.42) * _skill_power() * (1.65 if final else 1.0)
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(player.pos) <= reach + e.radius:
			var dir: Vector2 = e.pos - player.pos
			if dir.length_squared() < 0.01:
				dir = Vector2.UP
			if _damage_enemy(e, dmg, D.GOLD if final else c.accent, false, false) > 0.0:
				_knock(e, dir.normalized(), 640.0 if final else 320.0)
				_apply_stun(e, 0.95 if final else 0.16)
				_burst(e.pos, D.GOLD if final else c.accent, 8 if final else 5, 230.0, 0.36, 2.6)
	_add_ring(player.pos, 26.0, reach + 10.0, D.GOLD if final else c.accent, 0.34 if final else 0.25, 5.0 if final else 3.2)
	_burst(player.pos, D.GOLD if final else D.CREAM, 28 if final else 12, 360.0 if final else 230.0, 0.5, 3.4 if final else 2.6)
	_flair("drum", player.pos, -PI * 0.5, D.GOLD if final else c.accent, reach + 12.0, 0.38)
	if final:
		_flair("finale", player.pos, anim_time, D.GOLD, reach + 24.0, 0.6)
		_add_float(player.pos + Vector2(0.0, -52.0), "安可！", D.GOLD, 22, 0.7)
		screen_flash = 0.85
		flash_color = c.accent
		_play_sfx("boss", 1.18, -13.0)
	_play_sfx("beat", 0.92 + 0.07 * float(cycle), -5.0)
	player.encore_cycle = cycle + 1


func _apply_storm_mark(e: Dictionary, from_cloud: bool = false) -> void:
	if e.dead or e.hp <= 0.0:
		return
	e.storm_marks = int(e.get("storm_marks", 0)) + 1
	e.storm_t = 6.0
	var c: Dictionary = _actor_def("jingzhe")
	_burst(e.pos, D.GUILE_COLOR.lightened(0.25), 5, 150.0, 0.28, 2.2)
	_flair("storm_mark", e.pos, 0.0, c.accent, float(e.radius) + 16.0, 0.26)
	if int(e.storm_marks) >= (2 if _path_rank("jz_ink") >= 2 else 4):
		_storm_detonate(e, not from_cloud)


func _storm_detonate(center_e: Dictionary, allow_cloud: bool = true) -> void:
	var c: Dictionary = _actor_def("jingzhe")
	var at: Vector2 = center_e.pos
	center_e.storm_marks = 0
	center_e.storm_t = 0.0
	var ink: int = _path_rank("jz_ink")
	var blast_radius: float = 118.0 * (1.3 if ink >= 1 else 1.0)
	var dmg: float = (24.0 + _weapon_damage(_weapon()) * 0.85) * _skill_power() * (1.3 if ink >= 1 else 1.0)
	_add_float(at + Vector2(0.0, -center_e.radius - 30.0), "雷签炸场", c.accent, 19, 0.84)
	_flair("thunder_burst", at, fx_rng.randf_range(0.0, TAU), c.accent, blast_radius, 0.44)
	_flair("thunder_ring", at, 0.0, D.GUILE_COLOR.lightened(0.2), blast_radius, 0.38)
	_add_ring(at, 8.0, blast_radius + 6.0, c.accent, 0.32, 4.4)
	_add_ring(at, 20.0, 88.0, D.CREAM, 0.23, 2.4)
	_burst(at, c.accent, 28, 390.0, 0.46, 3.2)
	_burst(at, D.GUILE_COLOR.lightened(0.3), 18, 250.0, 0.38, 2.6)
	screen_flash = maxf(screen_flash, 0.62)
	flash_color = D.GUILE_COLOR
	_play_sfx("boss", 1.5, -14.0)
	_play_sfx("tick", 0.95, -4.0)
	for other in enemies.duplicate():
		if other.dead or other.hp <= 0.0:
			continue
		var dist: float = other.pos.distance_to(at)
		if dist > blast_radius + other.radius:
			continue
		var hit_dmg: float = dmg if other.uid == center_e.uid else dmg * 0.62
		var dir: Vector2 = (other.pos - at).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2.UP
		_damage_enemy(other, hit_dmg, c.accent, false, false)
		if other.dead or other.hp <= 0.0:
			continue
		_apply_stun(other, 1.0 if other.uid == center_e.uid else 0.55)
		_knock(other, dir, 380.0 if other.uid == center_e.uid else 190.0)
		if other.uid != center_e.uid:
			_burst(other.pos, c.accent, 5, 200.0, 0.3, 2.4)
			_flair("storm_bolt", other.pos, fx_rng.randf_range(0.0, TAU), D.GUILE_COLOR.lightened(0.15), float(other.radius) + 14.0, 0.2)
			if ink >= 3 and not other.dead:
				other.storm_marks = mini(3, int(other.get("storm_marks", 0)) + 1)
				other.storm_t = 6.0
	if allow_cloud and _path_rank("jz_cloud") >= 3:
		_spawn_jz_detonation_strikes(at)


func _tempest_strike() -> void:
	if player.is_empty() or int(player.get("char", -1)) != 3:
		return
	var c: Dictionary = _actor_def("jingzhe")
	var origin: Vector2 = player.pos
	var reach: float = 300.0
	var picks: Array = []
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(origin) <= reach + e.radius:
			picks.append(e)
	picks.sort_custom(func(a, b):
		var ma: int = int(a.get("storm_marks", 0))
		var mb: int = int(b.get("storm_marks", 0))
		if ma != mb:
			return ma > mb
		return a.pos.distance_squared_to(origin) < b.pos.distance_squared_to(origin)
	)
	if not picks.is_empty():
		_add_ring(origin, 34.0, reach + 8.0, D.GUILE_COLOR, 0.28, 2.6)
	for e in picks:
		if e.dead or e.hp <= 0.0:
			continue
		var dmg: float = (13.0 + _weapon_damage(_weapon()) * 0.32) * _skill_power()
		if int(e.get("storm_marks", 0)) > 0:
			dmg *= 1.25
		var target_point: Vector2 = e.pos + Vector2(fx_rng.randf_range(-6.0, 6.0), fx_rng.randf_range(-3.0, 3.0))
		_flair("storm_bolt", target_point, fx_rng.randf_range(0.0, TAU), c.accent, float(e.radius) + 19.0, 0.26)
		_damage_enemy(e, dmg, c.accent, false, false)
		if e.dead or e.hp <= 0.0:
			_burst(e.pos, c.accent, 10, 240.0, 0.35, 2.6)
			continue
		_burst(e.pos, D.GUILE_COLOR.lightened(0.3), 7, 180.0, 0.3, 2.4)
		_add_ring(e.pos, 6.0, float(e.radius) + 44.0, D.GUILE_COLOR.lightened(0.22), 0.2, 2.2)
		_apply_storm_mark(e)
	if picks.is_empty():
		# Idle thunder flickers across the cloud even when nobody is in range.
		var flick: Vector2 = origin + Vector2.from_angle(fx_rng.randf_range(0.0, TAU)) * fx_rng.randf_range(130.0, 260.0)
		_flair("thunder_spark", flick, fx_rng.randf_range(0.0, TAU), D.GUILE_COLOR.lightened(0.25), 32.0, 0.15)
	_play_sfx("tick", 1.25 + fx_rng.randf_range(-0.12, 0.12), -14.0)


# ---------- damage, healing & death ----------
func _knock(e: Dictionary, dir: Vector2, force: float) -> void:
	if e.dead or dir.length_squared() < 0.001:
		return
	var factor = 0.15 if e.is_boss else 1.0
	e.knock += dir.normalized() * force * factor


func _apply_stun(e: Dictionary, seconds: float) -> void:
	if e.dead:
		return
	e.stun_t = maxf(e.stun_t, seconds * (0.35 if e.is_boss else 1.0))


func _apply_stitch(e: Dictionary) -> void:
	e.stitch_t = 4.0
	e.stitch += 1
	var cut: int = _path_rank("white_cut")
	if e.stitch < (2 if cut >= 2 else 3):
		return
	e.stitch = 1 if cut >= 2 else 0
	var col = _actor_def("white").accent
	_add_float(e.pos + Vector2(0.0, -e.radius - 24.0), "锁边", col, 18, 0.75)
	var lock_radius: float = 78.0 * (1.3 if _path_rank("white_knot") >= 3 else 1.0)
	_add_ring(e.pos, 10.0, lock_radius, col, 0.28, 3.0)
	_burst(e.pos, col, 10, 230.0, 0.36, 2.5)
	var burst_damage = 7.0 + _weapon_damage(_weapon()) * 0.55
	for other in enemies:
		if other.dead or other.hp <= 0.0:
			continue
		if other.pos.distance_to(e.pos) <= lock_radius + other.radius:
			_damage_enemy(other, burst_damage, col, false, false)
	if cut >= 3:
		var target_e: Dictionary = {}
		var nearest: float = 1e9
		for other in enemies:
			if other.dead or other.hp <= 0.0 or other.uid == e.uid:
				continue
			var d: float = other.pos.distance_to(e.pos)
			if d < nearest and d < 620.0:
				nearest = d
				target_e = other
		var aim: Vector2 = (target_e.pos - e.pos).normalized() if not target_e.is_empty() else player.facing.normalized()
		if aim.length_squared() < 0.01:
			aim = Vector2.UP
		_spawn_player_bullet(_weapon(), aim.angle(), _weapon_damage(_weapon()) * 1.8)
		if not p_bullets.is_empty():
			var final_cut = p_bullets[p_bullets.size() - 1]
			final_cut.pos = e.pos + aim * 14.0
			final_cut.color = D.ROSE.lightened(0.15)
			final_cut.life = 0.82
			_flair("curtain_cut", e.pos, aim.angle(), D.ROSE.lightened(0.15), 120.0, 0.25)
			_add_float(e.pos + Vector2(0.0, -e.radius - 38.0), "落幕剪！", D.ROSE.lightened(0.15), 16, 0.6)
	_play_sfx("hit", 1.35, -5.0)


func _is_guard_blocking(e: Dictionary, source_pos: Vector2) -> bool:
	if e.kind != "mirrorservant" or String(e.ai) != "guard":
		return false
	var incoming: Vector2 = source_pos - e.pos
	if incoming.length_squared() < 0.01:
		return false
	# 镜面只偏折正前方的伤害（120° 扇面内只吃 25%），不反弹，也不无敌。
	return e.dir.dot(incoming.normalized()) >= cos(deg_to_rad(60.0))


func _damage_enemy(e: Dictionary, amount: float, color: Color = Color(0, 0, 0, 0), is_weapon: bool = false, allow_stitch: bool = true, source_pos: Variant = null, counts_combo: bool = false) -> float:
	if e.dead or e.hp <= 0.0:
		return 0.0
	if bool(e.get("is_boss", false)) and not queen_stage_state.is_empty() and int(queen_stage_state.get("uid", -1)) == int(e.uid) and String(queen_stage_state.get("mode", "")) == "masks":
		return 0.0
	if not boss_ultimate.is_empty() and int(boss_ultimate.get("uid", -1)) == int(e.uid) and bool(e.get("hidden", false)) and String(boss_ultimate.get("kind", "")) != "four_choirs":
		return 0.0
	var origin: Vector2 = player.pos if source_pos == null else Vector2(source_pos)
	var guarded: bool = _is_guard_blocking(e, origin)
	var amount_f = float(amount)
	if bool(e.get("forge_guard_active", false)):
		amount_f *= 0.70
	if bool(e.get("is_boss", false)) and not bool(e.get("boss_mini", false)) and night_i == 5:
		if bool(e.get("paper_cocoon_active", false)):
			amount_f *= 0.20
			_add_float(e.pos + Vector2(fx_rng.randf_range(-8.0, 8.0), -e.radius - 22.0), "纸茧减伤 · -%d" % int(round(amount_f)), Color("#ffe9a8"), 15, 0.52)
		else:
			var threshold: float = maxf(140.0, float(e.max_hp) * 0.10)
			var accumulated: float = float(e.get("paper_cocoon_damage", 0.0)) + amount_f
			if accumulated >= threshold and float(e.hp) - amount_f > float(e.max_hp) * 0.34:
				e.paper_cocoon_damage = 0.0
				_activate_paper_cocoon(e)
			else:
				e.paper_cocoon_damage = accumulated
	if guarded:
		amount_f *= 0.25
		if float(e.get("guard_ping", 0.0)) <= 0.0:
			e.guard_ping = 0.42
			_play_sfx("tick", 0.86, -10.0)
			_add_ring(e.pos, float(e.radius) * 0.7, float(e.radius) + 32.0, D.GUILE_COLOR.lightened(0.2), 0.2, 2.4)
			_add_float(e.pos + Vector2(0.0, -e.radius - 29.0), "镜面偏折 · 绕背打满", D.GUILE_COLOR.lightened(0.18), 15, 0.72, 24.0)
	if e.kind == "puppet" and bool(e.get("whiffed", false)):
		amount_f *= 1.25
	if e.kind == "dancer" and String(e.ai) in ["recover", "muse_recover"]:
		amount_f *= 1.25
	if bool(e.get("is_boss", false)) and float(e.get("break_t", 0.0)) > 0.0:
		amount_f *= float(e.get("break_vuln", 1.0))
	if String(e.species) == "wisteria_maid" and String(e.ai) == "vine_recover":
		amount_f *= 1.5
	if _has_trinket("gloves") and e.hp <= e.max_hp * 0.30:
		amount_f *= 1.25
	# 提词鬼的纸页盾：独立血条，可被任意伤害打穿；持盾者倒下或施法者倒下即散。
	var paper = float(e.get("paper_shield", 0.0))
	if paper > 0.0:
		var absorbed: float = minf(paper, amount_f)
		e.paper_shield = paper - absorbed
		amount_f -= absorbed
		_add_float(e.pos + Vector2(fx_rng.randf_range(-8.0, 8.0), -e.radius - 18.0), "纸页 -%d" % int(round(absorbed)), D.CREAM, 14, 0.52)
		_burst(e.pos, D.CREAM, 5, 140.0, 0.26, 2.0)
		_play_sfx("tick", 0.9, -14.0)
		if float(e.paper_shield) <= 0.0:
			e.paper_shield = 0.0
			e.paper_shield_from = -1
			for caster in enemies:
				if caster.kind == "prompter" and int(caster.get("shield_uid", -1)) == e.uid:
					caster.shield_uid = -1
			_burst(e.pos + Vector2(0.0, -e.radius * 0.45), D.CREAM, 16, 220.0, 0.38, 2.4)
			_add_ring(e.pos, 8.0, float(e.radius) + 48.0, D.CREAM, 0.24, 2.8)
			_add_float(e.pos + Vector2(0.0, -e.radius - 38.0), "破页！", D.GOLD.lightened(0.12), 19, 0.65, 26.0)
			_play_sfx("swing", 1.32, -9.0)
		if amount_f <= 0.0:
			return absorbed
	e.hp -= amount_f
	e.flash = 0.12
	run_stats.damage_dealt += amount_f
	if counts_combo:
		_record_basic_hit()
	# Keep hit weight in flashes/particles/sound. Only larger single hits nudging
	# the camera slightly avoids a rattling frame while holding movement keys.
	if amount_f >= 32.0:
		camera_shake = maxf(camera_shake, clampf(amount_f * 0.00028, 0.0, 0.022))
	var col = color if color.a > 0.0 else D.CREAM
	_add_float(e.pos + Vector2(fx_rng.randf_range(-10.0, 10.0), -e.radius - 7.0), str(int(round(amount_f))), col, 15, 0.66)
	if e.hp <= 0.0:
		_kill_enemy(e)
		return amount_f
	if is_weapon and allow_stitch and _is_actor("white"):
		_apply_stitch(e)
	return amount_f


func _record_basic_hit() -> void:
	hit_chain += 1
	best_hit_chain = maxi(best_hit_chain, hit_chain)
	hit_chain_t = 2.2
	hit_chain_flash = minf(1.0, hit_chain_flash + 0.8)
	if hit_chain % 12 == 0:
		player.skill_cd = maxf(0.0, float(player.skill_cd) - 0.75)
		_add_float(player.pos + Vector2(0.0, -42.0), "全场喝彩！技能冷却 -0.75s", D.GOLD, 16, 0.95, 30.0)
		_add_ring(player.pos, 26.0, 62.0, D.GOLD, 0.3, 2.4)
		_play_sfx("tick", 1.4, -5.0)
		if _has_trinket("bell"):
			_heal(3.0)
			player.dash_cd = 0.0


func _kill_enemy(e: Dictionary) -> void:
	if e.dead:
		return
	e.dead = true
	e.hp = 0.0
	# 提词鬼倒台，自己写的纸页护盾也要一起消失，不能留下无法解释的无敌血条。
	if e.kind == "prompter":
		for o in enemies:
			if o.uid != e.uid and not o.dead and int(o.get("paper_shield_from", -1)) == e.uid:
				o.paper_shield = 0.0
				o.paper_shield_from = -1
				_add_float(o.pos + Vector2(0.0, -o.radius - 32.0), "纸页飘散", D.CREAM, 15, 0.72, 26.0)
				_burst(o.pos, D.CREAM, 10, 180.0, 0.34, 2.2)
	if bool(e.get("is_clone", false)):
		_burst(e.pos, D.GUILE_COLOR.lightened(0.25), 18, 290.0, 0.42, 2.6)
		_add_ring(e.pos, 8.0, 74.0, D.GUILE_COLOR.lightened(0.2), 0.26, 2.8)
		_play_sfx("thread", 1.42, -8.0)
		var still_mirrored: bool = false
		for c in enemies:
			if not c.dead and bool(c.get("is_clone", false)):
				still_mirrored = true
				break
		if not still_mirrored:
			for m in enemies:
				if m.dead or m.kind != "mirrorservant" or bool(m.get("is_clone", false)):
					continue
				m.exposed_t = 3.1
				m.ai = "exposed"
				m.ai_t = 3.1
				m.attack_t = 2.2
				m.flash = 0.16
				_add_float(m.pos + Vector2(0.0, -m.radius - 30.0), "破绽！", D.GUILE_COLOR.lightened(0.24), 22, 0.95)
				_add_ring(m.pos, 10.0, 108.0, D.GUILE_COLOR.lightened(0.24), 0.34, 3.8)
				_burst(m.pos, D.GUILE_COLOR.lightened(0.24), 22, 310.0, 0.45, 2.8)
				_play_sfx("tick", 0.86, -6.0)
				break
		return
	run_stats.kills += 1
	if e.is_boss:
		camera_shake = maxf(camera_shake, 0.14)
	else:
		camera_shake = maxf(camera_shake, 0.055)
	var f = D.FLOORS[night_i]
	if e.is_boss:
		run_stats.boss_kills += 1
		_burst(e.pos, f.accent2, 48, 480.0, 0.95, 4.6)
		_burst(e.pos, f.accent, 24, 260.0, 0.9, 3.6)
		_add_ring(e.pos, 24.0, 330.0, f.accent2, 0.8, 5.5)
		screen_flash = 1.0
		flash_color = f.accent2
		_play_sfx("boss", 0.65, 0.0)
		_play_sfx("down", 0.8, -2.0)
		_add_float(e.pos + Vector2(0.0, -18.0), "大 幕 落 下", f.accent2, 25, 1.6)
		var others = []
		for o in enemies:
			if o.uid != e.uid and not o.dead:
				others.append(o)
		for o in others:
			_kill_enemy(o)
	else:
		_burst(e.pos, e.color, 11, 250.0, 0.45, 2.8)
		_add_ring(e.pos, e.radius * 0.4, e.radius * 2.2, D.GOLD, 0.3, 2.5)
		_play_sfx("down", 0.95 + fx_rng.randf_range(-0.08, 0.08), -10.0)


func _apply_bell_stun(seconds: float) -> void:
	if player.is_empty() or not bool(player.get("alive", false)):
		return
	player.bell_stun_t = maxf(float(player.get("bell_stun_t", 0.0)), seconds)
	player.charging = false
	player.charge_t = 0.0
	player.spark_t = 0.0
	player.fusillade_t = 0.0
	player.dash_t = 0.0
	_add_float(player.pos + Vector2(0.0, -48.0), "钟震眩晕", Color("#ffd37a"), 18, 0.72, 28.0)
	_add_ring(player.pos, 14.0, 58.0, Color("#ffd37a"), 0.24, 3.0)


func _damage_player(amount: float, from_pos: Vector2, push_distance: float = 15.0) -> bool:
	if state != STATE_PLAY or not player.alive or player.iframe > 0.0:
		return false
	if _has_trinket("mask") and bool(player.get("mask_ready", false)):
		# 无面面具：每间房第一次受击被脸接下，只留一秒无敌。
		player.mask_ready = false
		player.iframe = maxf(player.iframe, 1.0)
		_add_float(player.pos + Vector2(0.0, -42.0), "无面面具", D.POISE_COLOR.lightened(0.15), 16, 0.7)
		_add_ring(player.pos, 12.0, 78.0, D.POISE_COLOR, 0.32, 3.0)
		_burst(player.pos, D.POISE_COLOR.lightened(0.2), 12, 240.0, 0.34, 2.6)
		_play_sfx("tick", 1.1, -8.0)
		return false
	if _is_actor("huike") and bool(player.get("hk_still_guard", false)):
		# 停格石台的一击护盾：整次攻击（无论原本多少伤害）都由它吃下。
		# 与普通耐久盾分开结算，避免把整次伤害继续扣进生命。
		player.hk_still_guard = false
		player.hk_still_t = 0.0
		player.iframe = maxf(player.iframe, 0.16)
		_huike_break_shield()
		_add_float(player.pos + Vector2(0.0, -42.0), "石台 · 一击碎盾", D.GUILE_COLOR.lightened(0.2), 15, 0.62)
		_burst(player.pos, D.GUILE_COLOR.lightened(0.24), 10, 210.0, 0.3, 2.4)
		_play_sfx("tick", 0.92, -9.0)
		return true
	if _is_actor("huike") and float(player.get("hk_shield", 0.0)) > 0.0:
		var hk_used: float = minf(float(player.hk_shield), amount)
		player.hk_shield = float(player.hk_shield) - hk_used
		amount -= hk_used
		if _path_rank("hk_guard") >= 2 and hk_used > 0.0:
			player.hk_borrow = true
		_add_float(player.pos + Vector2(0.0, -42.0), "护拍 -%d" % int(round(hk_used)), D.GUILE_COLOR.lightened(0.18), 15, 0.55)
		_burst(player.pos, D.GUILE_COLOR.lightened(0.22), 7, 170.0, 0.28, 2.2)
		if float(player.hk_shield) <= 0.001:
			player.hk_shield = 0.0
			player.hk_shield_t = 0.0
			player.hk_guard_cd = 8.0
			_huike_break_shield()
		if amount <= 0.001:
			player.iframe = maxf(player.iframe, 0.16)
			_play_sfx("tick", 0.86, -12.0)
			return true
	if _path_rank("fl_rain") >= 1 and int(player.get("cloth_layers", 0)) > 0 and float(player.get("cloth_expire", 0.0)) > 0.0:
		_break_curtain_cloth()
		return true
	if _path_rank("xiang_guard") >= 1 and bool(player.get("guard_ready", false)):
		player.guard_ready = false
		player.guard_cd = 12.0
		player.iframe = maxf(player.iframe, 0.25)
		_break_guard()
		return true
	var dmg = amount * _taken_multiplier()
	player.hp -= dmg
	run_stats.hits_taken += 1
	if _has_trinket("buzzer"):
		player.buzzer_t = 3.0
	player.flash = 0.2
	player.iframe = maxf(float(player.get("iframe", 0.0)), 0.62)
	hit_chain = 0
	hit_chain_t = 0.0
	camera_shake = maxf(camera_shake, 0.075)
	screen_flash = 0.5
	flash_color = D.ROSE
	_add_float(player.pos + Vector2(0.0, -30.0), "-%d" % int(round(dmg)), D.ROSE, 17, 0.85)
	_burst(player.pos, D.ROSE, 7, 210.0, 0.36, 2.8)
	_play_sfx("hurt", 1.0, -2.0)
	var push = player.pos - from_pos
	if push.length_squared() > 1.0:
		if push_distance > 0.0:
			player.pos = _constrain_player(player.pos + push.normalized() * push_distance)
	if player.hp <= 0.0:
		if player.second_wind:
			player.hp = 1.0
			player.second_wind = false
			player.iframe = 1.2
			_add_float(player.pos + Vector2(0.0, -50.0), "压箱底！", D.GOLD, 24, 1.25)
			_add_ring(player.pos, 20.0, 185.0, D.GOLD, 0.48, 5.5)
			_burst(player.pos, D.GOLD, 32, 420.0, 0.7, 3.6)
			var blast = 36.0
			for e in enemies:
				if e.dead or e.hp <= 0.0:
					continue
				if e.pos.distance_to(player.pos) <= 185.0 + e.radius:
					var dir = (e.pos - player.pos).normalized()
					if dir.length_squared() < 0.01:
						dir = Vector2.UP
					_damage_enemy(e, blast, D.GOLD, false, false)
					_knock(e, dir, 560.0)
					_apply_stun(e, 0.65)
			screen_flash = 1.0
			flash_color = D.GOLD
			_play_sfx("beat", 0.72, 0.0)
		else:
			player.hp = 0.0
			_player_die()
	return true


func _break_guard() -> void:
	var at: Vector2 = player.pos
	var c: Dictionary = _actor_def("xiang")
	var guard_rank: int = _path_rank("xiang_guard")
	var guard_power: float = _weapon_damage(_weapon())
	player.guard_break_seq = int(player.get("guard_break_seq", 0)) + 1
	# 浅金冲击圈对应三面小盾的颜色。第二幕起半径正好对上击退判定范围；
	# 第一幕只有格挡，不虚报震开范围。
	var guard_end: float = 144.0 if guard_rank >= 2 else 96.0
	_add_ring(at, 16.0, guard_end, D.GOLD.lightened(0.14), 0.34, 4.0)
	_burst(at, D.GOLD.lightened(0.28), 20 if guard_rank >= 2 else 14, 300.0, 0.42, 2.8)
	_add_float(at + Vector2(0.0, -44.0), "护台碎了！", D.GOLD.lightened(0.18), 19, 0.65)
	camera_shake = maxf(camera_shake, 0.13 if guard_rank >= 2 else 0.065)
	_play_sfx("hit", 1.05, -6.0)
	if guard_rank >= 2:
		for e in enemies.duplicate():
			if e.dead or e.hp <= 0.0:
				continue
			if e.pos.distance_to(at) <= 144.0 + e.radius:
				var dir: Vector2 = (e.pos - at).normalized()
				if dir.length_squared() < 0.01:
					dir = Vector2.UP
				_damage_enemy(e, guard_power * 0.6, D.POISE_COLOR, false, false)
				_knock(e, dir, 260.0)
				_apply_stun(e, 0.35)
	if guard_rank >= 3:
		_heal(player.max_hp * 0.08)
		player.iframe = maxf(player.iframe, 0.9)
		var aim: Vector2 = player.facing.normalized()
		if aim.length_squared() < 0.01:
			aim = Vector2.UP
		_spawn_player_bullet(_weapon(), aim.angle(), guard_power * 1.5)
		if not p_bullets.is_empty():
			var big = p_bullets[p_bullets.size() - 1]
			big.guard_cube = true
			big.radius = float(big.radius) * 1.35
			big.life = float(big.life) * 1.35
			big.color = D.GOLD.lightened(0.18)
			big.knock = _weapon_knock(_weapon()) * 1.5
			_add_float(at + Vector2(0.0, -62.0), "压不垮！", D.GOLD.lightened(0.12), 20, 0.7)
		_flair("thunder_ring", at, 0.0, D.GOLD, 116.0, 0.32)


func _player_die() -> void:
	boss_ultimate.clear()
	player.alive = false
	state = STATE_DEAD
	_settle_run(false)
	var c = D.CHARS[player.char]
	_burst(player.pos, c.color, 32, 330.0, 0.9, 4.0)
	_add_ring(player.pos, 18.0, 190.0, c.accent, 0.55, 4.0)
	_play_sfx("hurt", 0.62, -1.0)
	_play_sfx("boss", 0.6, -7.0)


# ---------- enemy projectiles ----------
func _fire_ring(origin: Vector2, count: int, offset: float, speed: float, dmg: float, color: Color, radius: float = 7.5, floor_shape: bool = true) -> void:
	for k in range(count):
		var a = offset + TAU * float(k) / float(count)
		_enemy_bullet(origin + Vector2.from_angle(a) * 26.0, Vector2.from_angle(a) * speed, dmg, radius, color, floor_shape)


func _fire_fan(origin: Vector2, angle: float, count: int, spread: float, speed: float, dmg: float, color: Color, radius: float = 7.0, floor_shape: bool = true) -> void:
	for k in range(count):
		var a = angle + (float(k) - float(count - 1) * 0.5) * spread
		_enemy_bullet(origin + Vector2.from_angle(a) * 23.0, Vector2.from_angle(a) * speed, dmg, radius, color, floor_shape)


func _enemy_bullet(pos: Vector2, vel: Vector2, dmg: float, radius: float, color: Color, floor_shape: bool = true, shape_override: String = "") -> Dictionary:
	if e_bullets.size() >= MAX_ENEMY_BULLETS:
		e_bullets.pop_front()
	var shape_id = shape_override if shape_override != "" else (D.BULLET_SHAPES[night_i] if floor_shape else "note")
	var shot := {
		"pos": pos, "vel": vel, "damage": dmg, "radius": radius, "color": color,
		"shape": shape_id, "life": 5.2, "age": 0.0, "rot": vel.angle(),
		"spin": (2.1 if shape_id == "gear" else -1.2 if shape_id == "moon" else 0.0),
	}
	e_bullets.append(shot)
	return shot


func _update_enemy_bullets(dt: float) -> void:
	for i in range(e_bullets.size() - 1, -1, -1):
		var b = e_bullets[i]
		var old_pos: Vector2 = b.pos
		b.age += dt
		b.life -= dt
		if bool(b.get("bubble_fly", false)):
			if b.age < float(b.get("fly_time", 0.0)):
				b.pos = old_pos + b.vel * dt
			else:
				b.pos = Vector2(b.pop_pos)
			b.rot += b.spin * dt
			if b.age >= float(b.get("arrive_at", 0.6)):
				e_bullets.remove_at(i)
				_enemy_fx_add("circle", Vector2(b.pop_pos), 0.12, 0.14, 0.22, float(b.damage), b.color, {"radius": 52.0, "look": "bubble"})
				_play_sfx("firework", 0.8, -14.0)
			continue
		if bool(b.get("boomerang", false)):
			if b.age < float(b.get("out_time", 0.62)):
				b.vel = b.vel.rotated(float(b.get("curve", 0.0)) * dt)
			else:
				var home_pos: Vector2 = Vector2(b.get("origin", old_pos))
				for owner in enemies:
					if int(owner.uid) == int(b.get("owner_uid", -1)) and not owner.dead:
						home_pos = owner.pos
						break
				var back_vec: Vector2 = home_pos - b.pos
				if back_vec.length() <= 30.0:
					e_bullets.remove_at(i)
					continue
				b.vel = b.vel.move_toward(back_vec.normalized() * float(b.get("return_speed", 430.0)), 2200.0 * dt)
			b.pos = old_pos + b.vel * dt
			b.rot += (b.vel.angle() - float(b.get("rot", 0.0))) * 0.55 + dt * 5.4
			if b.age > float(b.get("max_age", 2.4)):
				e_bullets.remove_at(i)
				continue
			if not bool(b.get("hit_player", false)) and b.pos.distance_to(player.pos) <= b.radius + player.radius - 2.0:
				if _damage_player(b.damage, b.pos - b.vel.normalized() * 12.0):
					b.hit_player = true
			continue
		if bool(b.get("homing", false)):
			b.home_t = maxf(0.0, float(b.get("home_t", 0.0)) - dt)
			if b.home_t > 0.0:
				var seek: Vector2 = player.pos - b.pos
				if seek.length_squared() > 0.01:
					# 限角转向，保留速度；不要每帧归一化原始速度，否则反向目标会永远转不过来。
					var home_dir: Vector2 = seek.normalized()
					var current_dir: Vector2 = b.vel.normalized() if b.vel.length_squared() > 0.01 else home_dir
					var turn: float = clampf(current_dir.angle_to(home_dir), -dt * 6.5, dt * 6.5)
					b.vel = current_dir.rotated(turn) * float(b.get("speed", 265.0))
		b.pos += b.vel * dt
		b.rot += b.spin * dt
		if int(b.get("bounce_left", -1)) >= 0:
			var wr: Rect2 = _room_rect(room_i).grow(-float(b.radius))
			var wn := Vector2.ZERO
			if b.pos.x < wr.position.x:
				b.pos.x = wr.position.x
				wn = Vector2.RIGHT
			elif b.pos.x > wr.end.x:
				b.pos.x = wr.end.x
				wn = Vector2.LEFT
			if b.pos.y < wr.position.y:
				b.pos.y = wr.position.y
				wn = Vector2.DOWN
			elif b.pos.y > wr.end.y:
				b.pos.y = wr.end.y
				wn = Vector2.UP
			if wn != Vector2.ZERO:
				b.vel = b.vel.bounce(wn)
				b.rot = b.vel.angle()
				b.bounce_left = int(b.bounce_left) - 1
				_play_sfx("tick", 1.35, -15.0)
				if int(b.bounce_left) <= 0:
					e_bullets.remove_at(i)
					continue
		if b.life <= 0.0 or not _room_rect(room_i).grow(24.0).has_point(b.pos):
			e_bullets.remove_at(i)
			continue
		var pillar_hit: Dictionary = _pillar_segment_hit(old_pos, b.pos, float(b.radius))
		if not pillar_hit.is_empty():
			if int(b.get("bounce_left", -1)) >= 0:
				var bn: Vector2 = (pillar_hit.pos - b.pos)
				if bn.length_squared() < 0.01:
					bn = -b.vel.normalized()
				bn = bn.normalized()
				b.vel = b.vel.bounce(bn)
				b.pos = pillar_hit.pos + bn * (float(b.radius) + 1.5)
				b.rot = b.vel.angle()
				b.bounce_left = int(b.bounce_left) - 1
				_play_sfx("tick", 1.35, -15.0)
				if int(b.bounce_left) <= 0:
					e_bullets.remove_at(i)
				continue
			_burst(pillar_hit.pos, b.color, 4, 130.0, 0.22, 2.0)
			_play_sfx("tick", 1.5, -17.0)
			e_bullets.remove_at(i)
			continue
		if b.pos.distance_to(player.pos) <= b.radius + player.radius - 2.0:
			if _damage_player(b.damage, b.pos - b.vel.normalized() * 12.0):
				_burst(b.pos, b.color, 4, 130.0, 0.24, 2.1)
				e_bullets.remove_at(i)


func _enemy_fx_add(shape_id: String, center: Vector2, windup: float, active: float, linger: float, dmg: float, color: Color, opts: Dictionary = {}) -> Dictionary:
	if enemy_fx.size() >= MAX_ENEMY_FX:
		return {}
	var f: Dictionary = opts.duplicate(true)
	f["id"] = enemy_fx_seq
	enemy_fx_seq += 1
	f["shape"] = shape_id
	f["pos"] = center
	f["windup"] = maxf(0.0, windup)
	f["active"] = maxf(0.001, active)
	f["linger"] = maxf(0.0, linger)
	f["dmg"] = dmg
	f["color"] = color
	f["age"] = 0.0
	f["hit"] = false
	if shape_id == "sector":
		f["cur_ang"] = float(f.get("ang", 0.0))
	elif shape_id == "ring_gap":
		f["cur_r"] = float(f.get("r0", 60.0))
		f["cur_gap"] = float(f.get("gap0", 0.0))
	enemy_fx.append(f)
	return f


func _enemy_fx_hit_test(f: Dictionary, point: Vector2) -> bool:
	var shape: String = String(f.shape)
	var v: Vector2 = point - Vector2(f.pos)
	var pr: float = float(player.radius)
	var dist: float = v.length()
	if shape == "circle" or shape == "drop":
		return v.length() <= float(f.get("radius", 50.0)) + pr * 0.65
	if shape == "sector":
		if dist > float(f.r1) + pr * 0.5 or dist < float(f.get("r0", 0.0)) - pr * 0.5:
			return false
		return absf(angle_difference(float(f.cur_ang), v.angle())) <= float(f.half)
	if shape == "ring_gap":
		# The mesh grows outward from r0 to r1, so its visible thickness grows
		# with its current radius. Match that instead of promising the r1 band
		# width while the ring is still small.
		var band: float = float(f.get("thick", 20.0)) * float(f.cur_r) / maxf(float(f.r1), 1.0) + pr * 0.65
		if absf(dist - float(f.cur_r)) > band:
			return false
		return absf(angle_difference(v.angle(), float(f.cur_gap))) > float(f.gap) * 0.5
	if shape == "cross":
		for k in range(int(f.get("arms", 4))):
			var a: float = float(f.ang) + TAU * float(k) / float(f.arms)
			var axis: Vector2 = Vector2.from_angle(a)
			var along: float = v.dot(axis)
			if along < 0.0 or along > float(f.length):
				continue
			if absf(v.dot(Vector2.from_angle(a + PI * 0.5))) <= float(f.halfwidth):
				return true
		return false
	if shape == "spikes":
		for pt in f.get("points", []):
			if point.distance_to(Vector2(pt)) <= float(f.get("radius", 24.0)) + pr * 0.6:
				return true
		return false
	return false


func _update_enemy_fx(dt: float) -> void:
	for i in range(enemy_fx.size() - 1, -1, -1):
		var f: Dictionary = enemy_fx[i]
		if f.has("follow_uid"):
			var owner: Dictionary = _find_enemy_by_uid(int(f.follow_uid))
			if owner.is_empty() or bool(owner.get("dead", false)) or float(owner.get("stun_t", 0.0)) > 0.0:
				enemy_fx.remove_at(i)
				continue
			# Keep the locked facing, but let the origin travel with the caster.
			# A shove therefore carries the warning/active fan with the enemy
			# instead of leaving a ghost cone behind on the old tile.
			f.pos = owner.pos
		f.age = float(f.age) + dt
		var windup: float = float(f.windup)
		var active: float = float(f.active)
		var shape: String = String(f.shape)
		if shape == "sector" and f.has("sweep"):
			var st: float = clampf((float(f.age) - windup) / maxf(active, 0.001), 0.0, 1.0)
			f.cur_ang = float(f.ang) + float(f.sweep) * (st - 0.5)
		elif shape == "ring_gap":
			var rt: float = clampf((float(f.age) - windup) / maxf(active, 0.001), 0.0, 1.0)
			f.cur_r = lerpf(float(f.r0), float(f.r1), rt)
			f.cur_gap = float(f.gap0) + float(f.get("spin", 0.0)) * float(f.age)
		if float(f.age) >= windup and float(f.age) <= windup + active and not bool(f.hit) and float(f.dmg) > 0.0:
			if _enemy_fx_hit_test(f, player.pos):
				f.hit = true
				_damage_player(float(f.dmg), f.pos)
		if float(f.age) >= windup + active + float(f.linger):
			enemy_fx.remove_at(i)


func _update_player_bullets(dt: float) -> void:
	for i in range(p_bullets.size() - 1, -1, -1):
		var b = p_bullets[i]
		var old_pos: Vector2 = b.pos
		b.age += dt
		b.life -= dt
		b.rot += b.spin * dt
		var remove_it = false
		if b.kind == "wand_laser":
			# Visual-only record: damage/slow/marks were resolved when the beam
			# was fired. Refresh its geometry every frame so the arc remains
			# attached to the moving wand instead of hanging in old screen space.
			var aim: Vector2 = b.get("aim", Vector2.from_angle(float(b.rot)))
			var hand_aim: Vector2 = player.facing.normalized()
			if hand_aim.length_squared() < 0.5:
				hand_aim = aim
			b.origin = _jz_wand_tip(hand_aim)
			var target: Dictionary = _find_enemy_by_uid(int(b.get("target_uid", -1))) if int(b.get("target_uid", -1)) >= 0 else {}
			if not target.is_empty() and not bool(target.get("dead", false)) and float(target.get("hp", 0.0)) > 0.0:
				b.end = target.pos
			else:
				b.end = b.origin + aim * float(b.get("beam_len", 120.0))
			if b.life <= 0.0:
				p_bullets.remove_at(i)
			continue
		if b.kind == "note_core":
			b.pos += b.vel * dt
			var wall_rect: Rect2 = _room_rect(room_i).grow(-float(b.radius) * 0.45)
			if not wall_rect.has_point(b.pos):
				var wall_hit: Vector2 = Vector2(clampf(b.pos.x, wall_rect.position.x, wall_rect.end.x), clampf(b.pos.y, wall_rect.position.y, wall_rect.end.y))
				var wall_n := Vector2.ZERO
				if b.vel.x > 0.0 and b.pos.x > wall_rect.end.x:
					wall_n.x = -1.0
				elif b.vel.x < 0.0 and b.pos.x < wall_rect.position.x:
					wall_n.x = 1.0
				if b.vel.y > 0.0 and b.pos.y > wall_rect.end.y:
					wall_n.y = -1.0
				elif b.vel.y < 0.0 and b.pos.y < wall_rect.position.y:
					wall_n.y = 1.0
				if wall_n == Vector2.ZERO:
					wall_n = -b.vel.normalized()
				var after_dir: Vector2 = b.vel.normalized().bounce(wall_n).normalized()
				if after_dir.length_squared() < 0.01:
					after_dir = b.vel.normalized().rotated(PI)
				_add_ring(wall_hit, 5.0, 46.0, D.GOLD, 0.24, 2.8)
				_burst(wall_hit, D.CREAM, 12, 220.0, 0.32, 2.4)
				_flair("drum", wall_hit, after_dir.angle(), D.GOLD, 44.0, 0.24)
				for k in range(3):
					var kid_dir: Vector2 = after_dir.rotated((float(k) - 1.0) * 0.36)
					p_bullets.append({
						"kind": "note_small", "vis": "note", "pos": wall_hit + kid_dir * 22.0,
						"vel": kid_dir * 790.0, "damage": float(b.damage) * 0.42, "radius": 10.0,
						"knock": float(b.knock) * 0.55, "color": D.GOLD.lightened(0.12),
						"hit_ids": {}, "hits_left": 9999, "life": 1.8, "age": 0.0,
						"returning": false, "rot": kid_dir.angle(), "spin": 2.4, "bounces_left": 2,
					})
				_play_sfx("tick", 1.4, -8.0)
				_play_sfx("swing", 1.15, -12.0)
				remove_it = true
			elif b.life <= 0.0:
				remove_it = true
		elif b.kind == "note_small":
			b.pos += b.vel * dt
			var bounce_rect: Rect2 = _room_rect(room_i).grow(-float(b.radius) * 0.55)
			var did_bounce := false
			if (b.vel.x > 0.0 and b.pos.x > bounce_rect.end.x) or (b.vel.x < 0.0 and b.pos.x < bounce_rect.position.x):
				b.vel.x = -b.vel.x
				b.pos.x = clampf(b.pos.x, bounce_rect.position.x, bounce_rect.end.x)
				did_bounce = true
			if (b.vel.y > 0.0 and b.pos.y > bounce_rect.end.y) or (b.vel.y < 0.0 and b.pos.y < bounce_rect.position.y):
				b.vel.y = -b.vel.y
				b.pos.y = clampf(b.pos.y, bounce_rect.position.y, bounce_rect.end.y)
				did_bounce = true
			if did_bounce:
				b.bounces_left = int(b.bounces_left) - 1
				b.rot = b.vel.angle()
				b.pos += b.vel.normalized() * 3.0
				_add_ring(b.pos, 4.0, 24.0, D.GOLD, 0.16, 1.8)
				_burst(b.pos, D.GOLD, 4, 120.0, 0.2, 1.8)
				_play_sfx("tick", 1.55, -14.0)
				if int(b.bounces_left) < 0:
					remove_it = true
			if b.life <= 0.0:
				remove_it = true
		elif b.kind == "chrono":
			if not bool(b.get("returning", false)):
				if not bool(b.get("dwelling", false)):
					var wall_rect: Rect2 = _room_rect(room_i).grow(-12.0)
					var step: float = minf((b.vel as Vector2).length() * dt, maxf(float(b.get("range_left", 0.0)), 0.0))
					b.pos += (b.vel as Vector2).normalized() * step
					b["range_left"] = float(b.get("range_left", 0.0)) - step
					var reached_end: bool = float(b.range_left) <= 0.0
					if not wall_rect.has_point(b.pos):
						b.pos = Vector2(clampf(b.pos.x, wall_rect.position.x, wall_rect.end.x), clampf(b.pos.y, wall_rect.position.y, wall_rect.end.y))
						reached_end = true
					if reached_end:
						# 最远处短暂停留：装置自身高速自转；离开此格是一次独立的命中机会。
						b.dwelling = true
						b.dwell_t = 0.0
						b.range_left = 0.0
						b.vel = Vector2.ZERO
						b.hit_ids.clear()
						b.spin = 17.5
						_add_ring(b.pos, 20.0 * REWIND_SIZE, 118.0 * REWIND_SIZE, D.GUILE_COLOR.lightened(0.18), 0.38, 3.8)
						_add_ring(b.pos, 7.0 * REWIND_SIZE, 66.0 * REWIND_SIZE, D.GOLD.lightened(0.14), 0.28, 2.8)
						_burst(b.pos, D.GUILE_COLOR.lightened(0.22), 16, 250.0, 0.38, 2.6)
						_add_float(b.pos + Vector2(0.0, -34.0), "停 · 回拨", D.GOLD.lightened(0.16), 16, 0.46)
						_play_sfx("tick", 0.72, -9.0)
						for e in enemies.duplicate():
							if e.dead or e.hp <= 0.0:
								continue
							if e.pos.distance_to(b.pos) <= 102.0 * REWIND_SIZE + float(e.radius):
								e.slow_t = maxf(e.slow_t, 1.35)
								_huike_mark(e)
				else:
					b.dwell_t = float(b.get("dwell_t", 0.0)) + dt
					if float(b.dwell_t) >= float(b.get("dwell_duration", 0.36)):
						b.dwelling = false
						b.returning = true
						b.hit_ids.clear()
						b.color = D.GUILE_COLOR.lightened(0.25)
						b.spin = 13.0
						_add_ring(b.pos, 10.0 * REWIND_SIZE, 56.0 * REWIND_SIZE, D.GOLD.lightened(0.15), 0.24, 2.6)
						_play_sfx("tick", 1.06, -13.0)
			else:
				var home: Vector2 = player.pos - b.pos
				if home.length() < 30.0:
					_add_ring(player.pos, 8.0 * REWIND_SIZE, 44.0 * REWIND_SIZE, D.GUILE_COLOR.lightened(0.2), 0.2, 2.6)
					remove_it = true
				else:
					b.pos += home.normalized() * float(b.get("return_speed", 900.0)) * dt
			if float(b.get("age", 0.0)) > 3.1:
				remove_it = true
		elif b.kind == "riff":
			var turn_at: float = float(b.get("return_at", 0.42))
			if not b.returning and b.age >= turn_at:
				b.returning = true
				b.hit_ids.clear()
				if b.kind == "riff":
					b.spin = 8.8
					_add_ring(b.pos, 8.0, 50.0, b.color, 0.22, 3.0)
					_burst(b.pos, b.color, 7, 170.0, 0.28, 2.5)
					_add_float(b.pos + Vector2(0.0, -26.0), "回拍", b.color, 14, 0.46)
			if b.returning:
				var delta = player.pos - b.pos
				if delta.length() < 28.0:
					remove_it = true
				else:
					var chase_speed: float = float(b.get("return_speed", 900.0))
					b.pos += delta.normalized() * chase_speed * dt
			else:
				b.pos += b.vel * dt
			if b.age > 2.4:
				remove_it = true
			if b.kind == "riff" and (b.life <= 0.0 or not _room_rect(room_i).grow(34.0).has_point(b.pos)):
				remove_it = true
		else:
			b.pos += b.vel * dt
			if b.life <= 0.0 or not _room_rect(room_i).grow(30.0).has_point(b.pos):
				remove_it = true
		var was_bounced: bool = bool(b.get("bounced", false))
		var duet_chained: bool = false
		var twin_chained: bool = false
		if not remove_it and _try_boss_ultimate_interaction(b):
			# The aimed shot breaks the special stage mechanism instead of passing
			# through to the boss. Every ordinary projectile follows this path, so
			# the interaction stays available to every ranged build.
			remove_it = true
		if not remove_it:
			var p_hit: Dictionary = _pillar_segment_hit(old_pos, b.pos, float(b.radius))
			if not p_hit.is_empty():
				_burst(p_hit.pos, b.color, 5, 150.0, 0.24, 2.2)
				_add_ring(p_hit.pos, 4.0, 28.0, b.color.lightened(0.12), 0.2, 2.2)
				_play_sfx("tick", 1.48, -17.0)
				remove_it = true
		if not remove_it:
			for e in enemies:
				if e.dead or e.hp <= 0.0:
					continue
				var queen_mask_hit: int = _queen_mask_hit_index(e, b.pos, float(b.radius))
				if queen_mask_hit >= 0:
					if not b.hit_ids.has(e.uid):
						b.hit_ids[e.uid] = true
						_damage_queen_mask(e, queen_mask_hit, float(b.damage))
						remove_it = true
					break
				var choir_form_hit: Variant = _persistent_choir_hit_pos(e, b.pos, float(b.radius))
				if choir_form_hit == null:
					if b.pos.distance_to(e.pos) > b.radius + e.radius:
						continue
				else:
					e.pos = Vector2(choir_form_hit)
				if b.hit_ids.has(e.uid):
					continue
				if b.kind == "chrono" and int(b.get("hit_counts", {}).get(e.uid, 0)) >= 2:
					continue
				b.hit_ids[e.uid] = true
				if b.kind == "chrono":
					b.hit_counts[e.uid] = int(b.hit_counts.get(e.uid, 0)) + 1
				var hit_dmg: float = float(b.damage)
				if bool(b.get("returning", false)):
					hit_dmg *= float(b.get("return_mult", 1.0))
				if b.kind == "shuriken" and int(e.get("storm_marks", 0)) > 0:
					hit_dmg *= 1.25
				if b.vis == "silkline":
					if _path_rank("white_cut") >= 1 and e.hp <= e.max_hp * 0.30:
						hit_dmg *= 1.3
					if _path_rank("white_knot") >= 3 and _in_knot(e):
						hit_dmg *= 1.3
				var dealt = _damage_enemy(e, hit_dmg, b.color, true, true, null, bool(b.get("basic_attack", false)))
				if dealt > 0.0:
					if b.kind == "chrono" and not e.dead and e.hp > 0.0:
						e.slow_t = maxf(e.slow_t, float(b.get("return_slow", 1.25)) if bool(b.get("returning", false)) else 0.75)
						_huike_mark(e)
					if b.kind == "twin":
						b["hit_any"] = true
						_handle_twin_hit(e, b, hit_dmg)
					var dir = (e.pos - b.pos).normalized()
					if dir.length_squared() < 0.01:
						dir = Vector2.from_angle(b.rot)
					_knock(e, dir, b.knock)
					_burst(e.pos, b.color, 3, 110.0, 0.24, 2.0)
					if b.kind == "drumwave":
						if bool(b.get("heavy", false)) and not bool(b.get("heavy_done", false)):
							b.heavy_done = true
							_knock(e, dir, float(b.knock) * 0.35)
							_apply_stun(e, 0.35)
							_add_float(e.pos + Vector2(0.0, -e.radius - 24.0), "重音！", D.GOLD, 18, 0.58)
							_heavy_echo(e, hit_dmg, dir)
						if bool(b.get("basic_attack", false)) and _path_rank("ati_tempo") >= 1:
							_add_rhythm(1)
					if b.vis == "silkline":
						var was_slowed: bool = e.slow_t > 0.0 and not e.dead
						if _path_rank("white_needle") >= 1:
							e.slow_t = maxf(e.slow_t, 1.1 if _path_rank("white_needle") >= 2 else 0.6)
						if was_slowed and _path_rank("white_knot") >= 1:
							player.dash_cd = maxf(0.0, player.dash_cd - 0.35)
						if was_slowed and _path_rank("white_knot") >= 2 and not bool(b.get("knot_proc", false)) and not e.dead:
							b.knot_proc = true
							_spawn_knot(e.pos, hit_dmg)
						if _path_rank("white_needle") >= 2 and int(b.get("needle_speedups", 0)) < 3:
							b.needle_speedups = int(b.get("needle_speedups", 0)) + 1
							b.vel *= 1.16
						if _path_rank("white_needle") >= 3 and int(b.get("chains_done", 0)) < 1:
							var nt: Dictionary = _nearest_unhit(b, e)
							if not nt.is_empty():
								var nd: Vector2 = (nt.pos - e.pos).normalized()
								b.chains_done = 1
								b.hit_ids.erase(e.uid)
								b.damage = hit_dmg * 0.6
								b.vel = nd * maxf(620.0, b.vel.length())
								b.rot = nd.angle()
								b.hits_left = maxi(int(b.hits_left), 1)
								b.color = D.CREAM
								_add_ring(e.pos, 6.0, 36.0, D.CREAM, 0.2, 2.4)
					if b.kind == "cubebolt":
						var is_small: bool = bool(b.get("small_cube", false))
						if _path_rank("xiang_weight") >= 1 and (not is_small or _path_rank("xiang_fan") >= 3):
							e.crush_stacks = int(e.get("crush_stacks", 0)) + 1
							if int(e.crush_stacks) >= 3 and not e.dead:
								e.crush_stacks = 0
								var crush_dmg: float = hit_dmg * 0.6
								_damage_enemy(e, crush_dmg, D.POISE_COLOR, false, false)
								_apply_stun(e, 0.35)
								_add_float(e.pos + Vector2(0.0, -e.radius - 26.0), "压场！", D.POISE_COLOR, 18, 0.62)
								_add_ring(e.pos, 10.0, 104.0, D.POISE_COLOR, 0.28, 3.6)
								if _path_rank("xiang_weight") >= 2:
									for other in enemies.duplicate():
										if other.dead or other.hp <= 0.0 or other.uid == e.uid:
											continue
										if other.pos.distance_to(e.pos) <= 128.0 + other.radius:
											_damage_enemy(other, crush_dmg * 0.55, D.POISE_COLOR, false, false)
											_knock(other, (other.pos - e.pos).normalized(), 230.0)
											other.slow_t = maxf(other.slow_t, 0.8)
								if _path_rank("xiang_weight") >= 3:
									var missing_hp: float = maxf(0.0, float(player.max_hp) - float(player.hp))
									if missing_hp > 0.0:
										_heal(minf(6.0, missing_hp * 0.04))
									player.dash_cd = 0.0
						if is_small and _path_rank("xiang_fan") >= 2 and not bool(b.get("cube_chain", false)):
							var nx: Dictionary = _nearest_unhit(b, e)
							if not nx.is_empty():
								var nd2: Vector2 = (nx.pos - e.pos).normalized()
								b.cube_chain = true
								b.hit_ids.erase(e.uid)
								b.damage = hit_dmg * 0.5
								b.vel = nd2 * maxf(640.0, b.vel.length())
								b.rot = nd2.angle()
								b.hits_left = maxi(int(b.hits_left), 1)
								_add_ring(e.pos, 5.0, 32.0, D.GOLD, 0.18, 2.2)
					if b.kind == "shuriken":
						_flair("thunder_spark", e.pos, fx_rng.randf_range(0.0, TAU), b.color, float(e.radius) + 25.0, 0.22)
						_burst(e.pos, D.GUILE_COLOR.lightened(0.25), 6, 200.0, 0.3, 2.4)
						_add_ring(e.pos, 5.0, float(e.radius) + 34.0, b.color, 0.18, 2.4)
					elif _is_actor("jingzhe") and b.kind != "jz_finish":
						# 其余惊蛰投射物命中时沿用原有的叠签规则。
						_apply_storm_mark(e)
					if b.kind == "duet":
						_burst(e.pos, D.CREAM, 7, 210.0, 0.3, 2.5)
						_add_ring(e.pos, 6.0, float(e.radius) + 32.0, b.color, 0.22, 2.6)
					elif b.kind == "fusillade":
						_burst(e.pos, b.color.lightened(0.12), 3, 135.0, 0.24, 2.0)
					if bool(b.get("returning", false)):
						var slow_for: float = float(b.get("return_slow", 0.0))
						if slow_for > 0.0:
							e.slow_t = maxf(e.slow_t, slow_for)
						if b.kind == "riff":
							_add_ring(e.pos, 8.0, 46.0, b.color, 0.18, 2.5)
					_play_sfx("hit", 0.98 + fx_rng.randf_range(-0.08, 0.08), -8.0)
					if b.kind == "duet" and not was_bounced:
						# 一箭双簧's own two-beat bounce stays independent of the new paths.
						var max_chains: int = 2
						var chains_done: int = int(b.get("chains_done", 0))
						if chains_done < max_chains - 1:
							var next_e: Dictionary = _duet_next_target(e, b.hit_ids)
							if not next_e.is_empty():
								if not b.has("duet_base"):
									b["duet_base"] = float(b.damage)
								var bounce_dir: Vector2 = (next_e.pos - b.pos).normalized()
								if bounce_dir.length_squared() < 0.01:
									bounce_dir = Vector2.from_angle(b.rot)
								b.bounced = true
								duet_chained = true
								b.chains_done = chains_done + 1
								b.damage = float(b.duet_base) * 1.55 * pow(0.85, float(chains_done))
								b.vel = bounce_dir * 1140.0
								b.rot = bounce_dir.angle()
								b.hits_left = 1
								b.life = maxf(float(b.life), 0.46)
								b.color = _actor_def("feiling").accent.lightened(0.15)
								var beat_name: String = "头彩！" if chains_done == 0 else "双响！"
								_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), beat_name, D.CREAM, 17, 0.55, 30.0)
								_add_ring(e.pos, 12.0, float(e.radius) + 52.0, D.CREAM, 0.24, 3.0)
								_burst(e.pos, _actor_def("feiling").color, 11, 250.0, 0.3, 2.5)
								_play_sfx("tick", 1.46, -7.0)
				if b.kind == "duet":
					if not duet_chained:
						b.hits_left = -1
						remove_it = true
						break
				elif b.kind != "riff":
					b.hits_left -= 1
					if b.hits_left < 0:
						remove_it = true
						break
		if remove_it:
			if b.kind == "twin" and bool(b.get("streak_required", false)) and not bool(b.get("hit_any", false)) and int(b.get("volley_seq", -1)) == int(player.get("twin_volley_seq", -2)):
				player.streak = 0
			p_bullets.remove_at(i)


# ---------- thread snare, trapdoor zones & the moving curtain gate ----------
func _update_waves(dt: float) -> void:
	for i in range(waves.size() - 1, -1, -1):
		var w = waves[i]
		var dir: Vector2 = w.dir
		var reach_side: float = float(w.half_len)
		var half_width: float = float(w.width) * 0.5
		w.age += dt
		w.life -= dt
		w.pos += dir * float(w.speed) * dt
		for e in enemies:
			if e.dead or e.hp <= 0.0 or w.hit_ids.has(e.uid):
				continue
			var delta: Vector2 = e.pos - w.pos
			if absf(delta.dot(dir)) <= half_width + e.radius and absf(delta.x * dir.y - delta.y * dir.x) <= reach_side + e.radius:
				w.hit_ids[e.uid] = true
				if _damage_enemy(e, w.damage, w.color, false, false) > 0.0:
					_knock(e, dir, float(w.knock))
					_apply_stun(e, float(w.stun))
					_burst(e.pos, D.GOLD, 14, 320.0, 0.48, 3.2)
					_add_ring(e.pos, 14.0, 92.0, D.GOLD, 0.28, 3.6)
					_add_float(e.pos + Vector2(0.0, -e.radius - 24.0), "落闸", D.GOLD, 18, 0.72)
					_play_sfx("hit", 0.72, -4.0)
		for bi in range(e_bullets.size() - 1, -1, -1):
			var shot = e_bullets[bi]
			var bd: Vector2 = shot.pos - w.pos
			if absf(bd.dot(dir)) <= half_width + float(shot.radius) and absf(bd.x * dir.y - bd.y * dir.x) <= reach_side + float(shot.radius):
				_burst(shot.pos, w.color, 4, 170.0, 0.28, 2.5)
				e_bullets.remove_at(bi)
		w.fx_t -= dt
		if w.fx_t <= 0.0:
			w.fx_t = 0.05
			var side_vec: Vector2 = Vector2(-dir.y, dir.x)
			var spark_pos: Vector2 = w.pos + side_vec * fx_rng.randf_range(-reach_side, reach_side) + dir * fx_rng.randf_range(-half_width, half_width)
			_burst(spark_pos, D.GOLD, 2, 150.0, 0.34, 2.4)
		if w.life <= 0.0:
			waves.remove_at(i)


func _update_zones(dt: float) -> void:
	for i in range(zones.size() - 1, -1, -1):
		var z = zones[i]
		z.spin += dt
		if z.kind == "hk_field":
			_update_hk_field(z, dt)
			if z.life <= 0.0:
				zones.remove_at(i)
			continue
		if z.kind == "jz_strike":
			z.age = float(z.get("age", 0.0)) + dt
			z.life -= dt
			if not bool(z.get("triggered", false)) and z.life > 0.0 and z.age >= float(z.get("delay", 0.0)):
				z.triggered = true
				_resolve_jz_strike(z)
			if z.life <= 0.0:
				zones.remove_at(i)
			continue
		elif z.kind == "petal_screen":
			z.life -= dt
			z.tick -= dt
			z.spin += dt * 1.6
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				var screen_hits: int = 0
				for e in enemies.duplicate():
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= float(z.radius) + e.radius:
						_damage_enemy(e, float(z.dmg), z.color.lightened(0.15), false, false)
						if not e.dead and e.hp > 0.0:
							e.slow_t = maxf(e.slow_t, float(z.get("slow", 0.9)))
							screen_hits += 1
				var cleared_cloth: int = 0
				for bi in range(e_bullets.size() - 1, -1, -1):
					if e_bullets[bi].pos.distance_to(z.pos) <= float(z.radius) + float(e_bullets[bi].radius) * 0.5:
						_burst(e_bullets[bi].pos, D.CREAM, 4, 170.0, 0.24, 2.2)
						e_bullets.remove_at(bi)
						cleared_cloth += 1
				if screen_hits > 0 or cleared_cloth > 0:
					_play_sfx("cloth", 1.3 + fx_rng.randf_range(-0.08, 0.08), -17.0)
			if z.life <= 0.0:
				_burst(z.pos, z.color.lightened(0.1), 14, 230.0, 0.35, 2.4)
				_add_ring(z.pos, 24.0, float(z.radius) + 4.0, D.CREAM, 0.24, 2.4)
				zones.remove_at(i)
		elif z.kind == "luck_payoff":
			z.life -= dt
			if z.life <= 0.0:
				zones.remove_at(i)
				var payoff_col: Color = D.GOLD
				var payoff_dmg: float = _weapon_damage(_weapon()) * 0.95
				for e in enemies.duplicate():
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= float(z.radius) + e.radius:
						_damage_enemy(e, payoff_dmg, payoff_col, false, false)
						if e.dead or e.hp <= 0.0:
							continue
						var pdir: Vector2 = (e.pos - z.pos).normalized()
						if pdir.length_squared() < 0.01:
							pdir = Vector2.UP
						_knock(e, pdir, 330.0)
						_burst(e.pos, D.CREAM, 9, 230.0, 0.32, 2.5)
				_add_ring(z.pos, 14.0, float(z.radius) + 26.0, payoff_col, 0.34, 4.2)
				_add_ring(z.pos, 6.0, float(z.radius) * 0.62, D.CREAM, 0.23, 2.8)
				_burst(z.pos, D.GOLD, 30, 380.0, 0.48, 3.0)
				_flair("twin_finale_boom", z.pos, z.spin, D.CREAM, float(z.radius) + 18.0, 0.46)
				screen_flash = maxf(screen_flash, 0.42)
				flash_color = D.GOLD
				_play_sfx("firework", 0.72, -3.0)
				camera_shake = maxf(camera_shake, 0.09)
		elif z.kind == "thread":
			z.life -= dt
			z.tick -= dt
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				var dmg = 9.5 * _skill_power()
				for e in enemies:
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= z.radius + e.radius:
						_damage_enemy(e, dmg, z.color, false, false)
						e.slow_t = maxf(e.slow_t, 0.36)
				_play_sfx("tick", 1.15, -15.0)
			if z.life <= 0.0:
				zones.remove_at(i)
		elif z.kind == "confetti":
			z.life -= dt
			z.tick -= dt
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				if bool(z.get("hostile", false)):
					# 发条舞姬的彩屑雨：只伤玩家，不替玩家清弹或伤其他敌人。
					var hurt: bool = false
					if player.pos.distance_to(z.pos) <= float(z.radius) + float(player.radius) * 0.42:
						if _damage_player(float(z.get("dmg", 6.0)), z.pos):
							hurt = true
							player.silk_slow_t = maxf(float(player.get("silk_slow_t", 0.0)), 0.22)
					var enemy_sprinkle: Vector2 = Vector2(fx_rng.randf_range(-58.0, 58.0), fx_rng.randf_range(-40.0, 40.0))
					_burst(z.pos + enemy_sprinkle, z.color if hurt else D.CREAM, 2, 95.0, 0.28, 1.8)
					if hurt:
						_play_sfx("tick", 1.18, -15.0)
					if z.life <= 0.0:
						zones.remove_at(i)
					continue
				var rain_dmg: float = 8.0
				var hit_count: int = 0
				for e in enemies.duplicate():
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= z.radius + e.radius:
						_damage_enemy(e, rain_dmg, z.color, false, false)
						e.slow_t = maxf(e.slow_t, float(z.get("slow", 0.48)))
						hit_count += 1
				# One hostile shot is washed out per beat; it gives the rain a
				# defensive use without deleting an entire bullet pattern.
				var cleared: int = 0
				var clear_cap: int = 1
				for bi in range(e_bullets.size() - 1, -1, -1):
					if e_bullets[bi].pos.distance_to(z.pos) <= z.radius and cleared < clear_cap:
						_burst(e_bullets[bi].pos, D.CREAM, 4, 160.0, 0.25, 2.2)
						e_bullets.remove_at(bi)
						hit_count += 1
						cleared += 1
				if hit_count > 0:
					_play_sfx("tick", 1.18, -15.0)
				var sprinkle: Vector2 = Vector2(fx_rng.randf_range(-62.0, 62.0), fx_rng.randf_range(-46.0, 46.0))
				_burst(z.pos + sprinkle, z.color if hit_count > 0 else D.CREAM, 2, 95.0, 0.28, 1.8)
			if z.life <= 0.0:
				zones.remove_at(i)
		elif z.kind == "silk":
			z.life -= dt
			z.spin += dt * 1.35
			z.tick -= dt
			if z.life > 0.0 and player.pos.distance_to(z.pos) <= float(z.radius) + float(player.radius) * 0.38:
				player.silk_slow_t = maxf(float(player.get("silk_slow_t", 0.0)), 0.24)
				if z.tick <= 0.0:
					z.tick = z.tick_rate
					if _damage_player(float(z.power), z.pos):
						_add_float(player.pos + Vector2(0.0, -34.0), "缠丝", z.color.lightened(0.18), 13, 0.48)
			if z.life <= 0.0:
				zones.remove_at(i)
		elif z.kind == "knot":
			z.life -= dt
			z.tick -= dt
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				for e in enemies:
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= float(z.radius) + e.radius:
						_damage_enemy(e, float(z.power), z.color, false, false)
						e.slow_t = maxf(e.slow_t, 0.7)
				_add_ring(z.pos, 10.0, float(z.radius) + 8.0, z.color, 0.2, 2.0)
				_play_sfx("thread", 1.25, -15.0)
			if z.life <= 0.0:
				zones.remove_at(i)
		else:
			z.life -= dt
			if not z.triggered and z.life <= 0.0:
				z.triggered = true
				z.life = 0.34
				z["burst_age"] = 0.0
				_trigger_trap(z)
			elif z.triggered:
				z["burst_age"] = float(z.get("burst_age", 0.0)) + dt
				if z.life <= 0.0:
					zones.remove_at(i)


func _trigger_trap(z: Dictionary) -> void:
	var power: float = float(z.get("power", 1.0))
	var color: Color = z.get("color", D.GOLD)
	var dmg = (30.0 + _weapon_damage(_weapon()) * 0.5) * _skill_power() * power
	var kick: float = float(z.get("kick", 520.0))
	var stun_for: float = float(z.get("stun", 0.65))
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(z.pos) <= z.radius + e.radius:
			var dir = (e.pos - z.pos).normalized()
			if dir.length_squared() < 0.01:
				dir = Vector2.UP
			_damage_enemy(e, dmg, color, false, false)
			_knock(e, dir, kick)
			_apply_stun(e, stun_for)
	_add_ring(z.pos, 24.0, z.radius + 36.0, color, 0.32, 4.2)
	_burst(z.pos, color, 27 if power < 1.5 else 44, 390.0, 0.56, 3.3)
	if power >= 1.5:
		_add_ring(z.pos, 24.0, z.radius * 1.26, D.CREAM, 0.52, 6.0)
		_flair("finale", z.pos, anim_time, D.GOLD.lightened(0.15), z.radius + 48.0, 0.58)
	screen_flash = 0.85
	flash_color = color
	_play_sfx("beat", 0.84, 0.0)
	_play_sfx("hit", 0.82, -5.0)


# ---------- transient effects ----------
func _add_float(pos: Vector2, text: String, color: Color, size: int = 15, life: float = 0.8, vy: float = 42.0) -> void:
	if not bool(profile.settings.get("damage_numbers", true)) and (text.is_valid_int() or text.begins_with("+")):
		return
	if floaters.size() >= MAX_FLOATERS:
		return
	floaters.append({"pos": pos, "text": I18N.t(text), "color": color, "size": size, "life": life, "max_life": life, "vy": vy})


func _add_ring(pos: Vector2, r0: float, r1: float, color: Color, life: float = 0.35, width: float = 3.0) -> void:
	if rings.size() >= MAX_RINGS:
		return
	rings.append({"pos": pos, "r0": r0, "r1": r1, "color": color, "life": life, "max_life": life, "width": width})


func _add_slash(pos: Vector2, ang: float, reach: float, arc: float, color: Color, life: float = 0.16) -> void:
	if slashes.size() >= MAX_SLASHES:
		return
	slashes.append({"pos": pos, "ang": ang, "range": reach, "arc": arc, "color": color, "life": life, "max_life": life})


func _burst(pos: Vector2, color: Color, count: int = 8, speed: float = 180.0, life: float = 0.45, size: float = 3.2) -> void:
	count = mini(maxi(count, 0), MAX_PARTICLES - particles.size())
	for i in range(count):
		var a = fx_rng.randf_range(0.0, TAU)
		var spd = speed * fx_rng.randf_range(0.25, 1.0)
		particles.append({
			"pos": pos + Vector2.from_angle(a) * fx_rng.randf_range(0.0, 8.0),
			"vel": Vector2.from_angle(a) * spd, "life": life * fx_rng.randf_range(0.65, 1.1),
			"max_life": life, "color": color, "size": size * fx_rng.randf_range(0.6, 1.25),
			"gravity": 80.0, "drag": 2.2,
		})


func _flair(kind: String, pos: Vector2, ang: float, color: Color, radius: float = 70.0, life: float = 0.4) -> void:
	if flairs.size() >= MAX_FLAIRS:
		return
	flairs.append({"kind": kind, "pos": pos, "ang": ang, "color": color, "radius": radius,
		"life": life, "max_life": life})


func _add_ground_break_fx(world_pos: Vector2, strength: float = 1.0, seed_value: int = 1) -> void:
	var gr := RandomNumberGenerator.new()
	gr.seed = seed_value
	var bounds: Rect2 = _room_rect(room_i).grow(-18.0)
	var lines: Array = []
	var root_count: int = 9 + gr.randi_range(0, 2)
	for ri in range(root_count):
		var base_ang: float = TAU * float(ri) / float(root_count) + gr.randf_range(-0.22, 0.22)
		var seg_count: int = gr.randi_range(3, 5)
		var target_len: float = gr.randf_range(55.0, 128.0) * strength
		var cur: Vector2 = world_pos + Vector2.from_angle(base_ang) * gr.randf_range(7.0, 17.0)
		var pts := PackedVector2Array([cur])
		var ang: float = base_ang
		for _si in range(seg_count):
			ang += gr.randf_range(-0.32, 0.32)
			var step: float = target_len / float(seg_count) * gr.randf_range(0.74, 1.18)
			cur += Vector2.from_angle(ang) * step
			cur = Vector2(clampf(cur.x, bounds.position.x, bounds.end.x), clampf(cur.y, bounds.position.y, bounds.end.y))
			pts.append(cur)
		lines.append({"pts": pts, "width": gr.randf_range(3.2, 6.8) * strength})
		if ri % 2 == 0 and pts.size() >= 3:
			var fork_start: Vector2 = pts[gr.randi_range(1, pts.size() - 2)]
			var fork_ang: float = ang + (1.0 if gr.randf() < 0.5 else -1.0) * gr.randf_range(0.48, 0.92)
			var fork := PackedVector2Array([fork_start])
			var fp: Vector2 = fork_start
			for _fi in range(gr.randi_range(2, 3)):
				fork_ang += gr.randf_range(-0.28, 0.28)
				fp += Vector2.from_angle(fork_ang) * gr.randf_range(10.0, 24.0) * strength
				fp = Vector2(clampf(fp.x, bounds.position.x, bounds.end.x), clampf(fp.y, bounds.position.y, bounds.end.y))
				fork.append(fp)
			lines.append({"pts": fork, "width": gr.randf_range(1.4, 2.8) * strength, "branch": true})
	var pit := PackedVector2Array()
	for pi in range(12):
		var pa: float = TAU * float(pi) / 12.0
		pit.append(world_pos + Vector2.from_angle(pa) * gr.randf_range(11.0, 20.0) * strength)
	ground_cracks.append({"pos": world_pos, "age": 0.0, "life": 3.2, "lines": lines, "pit": pit, "seed": seed_value})
	var palette: Array = [Color("#40353a"), Color("#6e5148"), Color("#a17b5e"), Color("#d1a269")]
	for _di in range(14):
		var da: float = gr.randf_range(0.0, TAU)
		var burst: float = gr.randf_range(80.0, 245.0) * strength
		ground_debris.append({
			"pos": world_pos + Vector2.from_angle(da) * gr.randf_range(6.0, 24.0), "vel": Vector2.from_angle(da) * burst,
			"z": gr.randf_range(2.0, 12.0), "vz": gr.randf_range(185.0, 390.0) * strength,
			"rot": gr.randf_range(0.0, TAU), "spin": gr.randf_range(-8.0, 8.0),
			"size": gr.randf_range(3.0, 8.0), "age": 0.0, "life": gr.randf_range(0.78, 1.28),
			"color": palette[gr.randi_range(0, palette.size() - 1)],
		})


func _draw_ground_break_fx() -> void:
	if diorama == null:
		return
	for crack in ground_cracks:
		var fade: float = clampf((float(crack.life) - float(crack.age)) / 0.8, 0.0, 1.0)
		if fade <= 0.0:
			continue
		var pit_screen := PackedVector2Array()
		for pp in crack.pit:
			pit_screen.append(diorama.screen_of(pp, 0.047))
		if pit_screen.size() >= 3:
			draw_colored_polygon(pit_screen, Color(0.075, 0.045, 0.05, 0.72 * fade))
			var pit_outline: PackedVector2Array = pit_screen.duplicate()
			pit_outline.append(pit_outline[0])
			draw_polyline(pit_outline, Color(0.86, 0.62, 0.38, 0.50 * fade), 1.8, true)
		for line in crack.lines:
			var pts_screen := PackedVector2Array()
			for wp in line.pts:
				pts_screen.append(diorama.screen_of(wp, 0.046 + (0.001 if bool(line.get("branch", false)) else 0.0)))
			if pts_screen.size() < 2:
				continue
			var lw: float = float(line.width)
			draw_polyline(pts_screen, Color(0.045, 0.025, 0.035, 0.84 * fade), maxf(1.1, lw), true)
			draw_polyline(pts_screen, Color(0.92, 0.69, 0.45, 0.44 * fade), maxf(0.8, lw * 0.24), true)
	for chip in ground_debris:
		var ca: float = clampf(1.0 - float(chip.age) / maxf(float(chip.life), 0.01), 0.0, 1.0)
		if ca <= 0.0:
			continue
		var cp: Vector2 = diorama.screen_of(Vector2(chip.pos), 0.055 + float(chip.z))
		var half: float = float(chip.size) * (0.72 + 0.28 * ca)
		var rot: float = float(chip.rot)
		var chip_poly := PackedVector2Array()
		for v in [Vector2(-1.0, -0.5), Vector2(0.7, -0.8), Vector2(1.0, 0.6), Vector2(-0.6, 0.75)]:
			chip_poly.append(cp + (Vector2(v) * half).rotated(rot))
		var cc: Color = chip.color
		draw_colored_polygon(chip_poly, Color(cc.r, cc.g, cc.b, ca))
		var chip_outline := PackedVector2Array([chip_poly[0], chip_poly[1], chip_poly[2], chip_poly[3], chip_poly[0]])
		draw_polyline(chip_outline, Color(1.0, 0.82, 0.58, 0.36 * ca), 1.0, true)


func _update_effects(dt: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		rings[i].life -= dt
		if rings[i].life <= 0.0:
			rings.remove_at(i)
	for i in range(slashes.size() - 1, -1, -1):
		slashes[i].life -= dt
		if slashes[i].life <= 0.0:
			slashes.remove_at(i)
	for i in range(floaters.size() - 1, -1, -1):
		var f = floaters[i]
		f.life -= dt
		f.pos.y -= f.vy * dt
		if f.life <= 0.0:
			floaters.remove_at(i)
	for i in range(flairs.size() - 1, -1, -1):
		flairs[i].life -= dt
		if flairs[i].life <= 0.0:
			flairs.remove_at(i)
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p.life -= dt
		if p.life <= 0.0:
			particles.remove_at(i)
			continue
		p.vel.y += p.gravity * dt
		p.vel *= maxf(0.0, 1.0 - p.drag * dt)
		p.pos += p.vel * dt
	for i in range(ground_cracks.size() - 1, -1, -1):
		var crack: Dictionary = ground_cracks[i]
		crack.age = float(crack.age) + dt
		if float(crack.age) >= float(crack.life):
			ground_cracks.remove_at(i)
	for i in range(ground_debris.size() - 1, -1, -1):
		var chip: Dictionary = ground_debris[i]
		chip.age = float(chip.age) + dt
		chip.pos = Vector2(chip.pos) + Vector2(chip.vel) * dt
		chip.z = float(chip.z) + float(chip.vz) * dt
		chip.vz = float(chip.vz) - 860.0 * dt
		chip.rot = float(chip.rot) + float(chip.spin) * dt
		if float(chip.z) <= 0.0 and float(chip.vz) < 0.0:
			chip.z = 0.0
			chip.vz = -float(chip.vz) * 0.28
			chip.vel = Vector2(chip.vel) * 0.56
			chip.spin = float(chip.spin) * 0.62
		if float(chip.age) >= float(chip.life):
			ground_debris.remove_at(i)


# ---------- drawing primitives ----------
func _alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


func _fill_round(rect: Rect2, color: Color, radius: int = 12, border: Color = Color(0, 0, 0, 0), border_w: int = 1) -> void:
	ui_style.bg_color = color
	ui_style.corner_radius_top_left = radius
	ui_style.corner_radius_top_right = radius
	ui_style.corner_radius_bottom_left = radius
	ui_style.corner_radius_bottom_right = radius
	var bw = border_w if border.a > 0.0 else 0
	ui_style.border_width_left = bw
	ui_style.border_width_right = bw
	ui_style.border_width_top = bw
	ui_style.border_width_bottom = bw
	ui_style.border_color = border
	draw_style_box(ui_style, rect)


func _txt(font: Font, pos: Vector2, text: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(font, pos, I18N.t(text), align, width, size, color)


func _tw(font: Font, text: String, size: int) -> float:
	return font.get_string_size(I18N.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _center(font: Font, text: String, cx: float, y: float, size: int, color: Color) -> void:
	var w = _tw(font, text, size)
	draw_string(font, Vector2(cx - w * 0.5, y), I18N.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _oval_pts(center: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 24) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(n):
		var a = TAU * float(i) / float(n)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


func _oval(center: Vector2, rx: float, ry: float, color: Color, rot: float = 0.0) -> void:
	draw_colored_polygon(_oval_pts(center, rx, ry, rot), color)


func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _polyline(points: Array, color: Color, width: float = 2.0, closed: bool = false) -> void:
	var pts = PackedVector2Array(points)
	if closed and pts.size() > 1:
		pts.append(pts[0])
	draw_polyline(pts, color, width, true)


func _draw_shadow(pos: Vector2, radius: float, alpha: float = 0.3) -> void:
	draw_set_transform(pos + Vector2(0.0, radius * 0.52), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, radius * 1.12, Color(0.02, 0.02, 0.05, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------- main draw entry ----------
func _draw() -> void:
	if state == STATE_MENU:
		ui.draw_title()
	elif state == STATE_LOBBY:
		ui.draw_lobby_scene()
		if stats_open:
			ui.draw_lobby_stats()
		elif lobby_panel != "":
			ui.draw_lobby_panel()
	elif state == STATE_SETTINGS:
		ui.draw_settings()
	else:
		_draw_world_fx_3d()
		if portal_active:
			_draw_portal()
		ui.draw_hud()
		_draw_boss_identities_overlay()
		match state:
			STATE_REWARD:
				ui.draw_reward()
			STATE_CURTAIN:
				ui.draw_curtain()
			STATE_PAUSE:
				ui.draw_pause()
			STATE_DEAD:
				ui.draw_dead()
			STATE_VICTORY:
				ui.draw_victory()
		if state == STATE_PLAY:
			if stats_open:
				ui.draw_stats_panel()
			elif map_open:
				ui.draw_big_map_graph()
			else:
				_draw_reticle()
				_draw_hit_chain()
				if room_i == 0 and not room_active:
					ui.draw_rest_prompt()
			if _can_use_dressing():
				_draw_dressing_prompt()
			if pending_clear_reward:
				_draw_clear_banner()
	if run_loading > 0.0 and not is_instance_valid(loading_overlay):
		_draw_run_loading()


func _draw_run_loading() -> void:
	var p: float = clampf(run_loading / loading_total, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color("#080a12"))
	var nf = D.FLOORS[_night_index_at(_loading_target_act())]
	_center(f_display, "正在转场" if loading_next_floor else "正在上台", 640.0, 286.0, 46, D.CREAM)
	var nlabel := D.night_label(_loading_target_act())
	_center(f_sans, "%s  ·  %s" % [nlabel, nf.title], 640.0, 348.0, 22, D.GOLD)
	if nf.has("tagline"):
		_center(f_sans, String(nf.tagline), 640.0, 390.0, 15, D.MUTED)
	_center(f_sans, "时间  %s    ·    难度  本轮统一" % _fmt_time(float(run_stats.get("time", 0.0))), 640.0, 412.0, 14, D.CREAM)
	draw_rect(Rect2(390.0, 424.0, 500.0, 6.0), Color("#2b2535"))
	draw_rect(Rect2(390.0, 424.0, 500.0 * p, 6.0), D.GOLD)
	_center(f_mono, "%d%%" % int(p * 100.0), 640.0, 462.0, 13, D.MUTED)


func _draw_clear_banner() -> void:
	var a: float = clampf(clear_wait / 0.18, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.025, 0.04, 0.28 * a))
	draw_rect(Rect2(360.0, 278.0, 560.0, 132.0), Color(0.035, 0.043, 0.075, 0.96 * a))
	draw_line(Vector2(400.0, 302.0), Vector2(880.0, 302.0), _alpha(D.GOLD, 0.8 * a), 1.0)
	_center(f_display, "演 毕", 640.0, 344.0, 44, _alpha(D.CREAM, a))
	_center(f_sans, "本场肃清  ·  下一场奖励即将开场", 640.0, 386.0, 14, _alpha(D.GOLD, a))


func _draw_dressing_prompt() -> void:
	if diorama == null:
		return
	var top: Vector2 = diorama.screen_of(_dressing_pos(), 2.25)
	_center(f_sans, "化妆间  ·  按 %s 互动" % _key_name("interact"), top.x, top.y, 17, D.CREAM)


func _draw_portal() -> void:
	if diorama == null:
		return
	var pulse: float = 0.5 + 0.5 * sin(anim_time * 4.2)
	var c1: Color = D.GOLD if not portal_done else D.GUILE_COLOR
	# The gate itself is modelled in 3D by diorama (spiked brass dais and
	# ascending light rings). Only its readable prompt remains as UI here.
	var top: Vector2 = diorama.screen_of(portal_pos, 2.13 + pulse * 0.12)
	_center(f_sans, "按 %s  " % _key_name("interact") + ("谢幕" if portal_done else "前往下一夜"), top.x, top.y, 17, D.CREAM)
	if player.pos.distance_to(portal_pos) <= 76.0:
		_center(f_sans, "站上传送门并按 %s" % _key_name("interact"), top.x, top.y - 23.0, 12, c1)


# ---------- projected effects over the 3D stage ----------
func _ring3(center: Vector2, radius: float, segments: int = 32, h: float = 0.045) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments + 1):
		var ang := TAU * float(i) / float(segments)
		pts.append(diorama.screen_of(center + Vector2.from_angle(ang) * radius, h))
	return pts


func _draw_world_fx_3d() -> void:
	if diorama == null or state == STATE_MENU:
		return
	for wv in waves:
		# A rolling iron gate: a translucent band, a bright front line, and
		# short upright light strips that make the direction obvious.
		var wdir: Vector2 = wv.dir
		var wside: Vector2 = Vector2(-wdir.y, wdir.x)
		var wl: float = float(wv.half_len)
		var wa: Vector2 = diorama.screen_of(wv.pos - wside * wl, 0.08)
		var wb: Vector2 = diorama.screen_of(wv.pos + wside * wl, 0.08)
		var wfade: float = clampf(float(wv.life) * 2.8, 0.0, 1.0)
		draw_line(wa, wb, _alpha(wv.color, 0.16 * wfade), maxf(2.0, float(wv.width) * 0.48), true)
		draw_line(wa, wb, _alpha(wv.color, 0.38 * wfade), maxf(2.0, float(wv.width) * 0.18), true)
		draw_line(wa, wb, _alpha(D.CREAM, 0.88 * wfade), 2.8, true)
		for k in range(-8, 9):
			var foot: Vector2 = wv.pos + wside * (wl * float(k) / 8.0) - wdir * float(wv.width) * 0.36
			var head: Vector2 = foot + wdir * float(wv.width) * 0.8
			draw_line(diorama.screen_of(foot, 0.05), diorama.screen_of(head, 0.15), _alpha(D.CREAM, 0.45 * wfade), 1.6, true)
	for z in zones:
		if z.kind == "thread":
			_draw_web_3d(z.pos, z.radius, z.color, 0.88 * clampf(z.life * 4.0, 0.0, 1.0), z.spin * 0.38)
		elif z.kind == "confetti":
			_draw_confetti_rain_3d(z)
		elif z.kind == "silk":
			_draw_web_3d(z.pos, z.radius, z.color, clampf(float(z.life) * 4.0, 0.0, 1.0), z.spin)
		elif z.kind == "knot":
			_draw_web_3d(z.pos, z.radius, z.color, 0.8 * clampf(float(z.life) * 4.0, 0.0, 1.0), z.spin)
	if night_i == 6:
		_draw_lava_fx_3d()
	if state == STATE_PLAY and not player.is_empty() and player.alive:
		_draw_jingzhe_fx()
		if _is_actor("feiling"):
			_draw_feiling_fx()
		elif _is_actor("huike"):
			_draw_huike_fx()
		_draw_weapon_fx_3d()
		if float(player.get("lava_burn_t", 0.0)) > 0.0:
			_draw_lava_burn_3d()
	for fl in flairs:
		_draw_flair_3d(fl)
	for r in rings:
		var k = 1.0 - clampf(r.life / r.max_life, 0.0, 1.0)
		var radius = lerpf(r.r0, r.r1, 1.0 - pow(1.0 - k, 2.0))
		var a = clampf(r.life / r.max_life, 0.0, 1.0)
		var pts := _ring3(r.pos, radius, 32)
		draw_polyline(pts, _alpha(r.color, a * 0.9), maxf(1.0, r.width * (0.4 + a * 0.6)), true)
	for s in slashes:
		var a2 = clampf(s.life / s.max_life, 0.0, 1.0)
		var a0 = s.ang - s.arc * 0.5
		var a1 = s.ang + s.arc * 0.5
		var wedge := PackedVector2Array([diorama.screen_of(s.pos, 0.08)])
		for j in range(13):
			wedge.append(diorama.screen_of(s.pos + Vector2.from_angle(lerpf(a0, a1, float(j) / 12.0)) * s.range, 0.08))
		draw_colored_polygon(wedge, _alpha(s.color, a2 * 0.14))
		var rim := PackedVector2Array()
		var inner := PackedVector2Array()
		for j in range(13):
			var ang = lerpf(a0, a1, float(j) / 12.0)
			rim.append(diorama.screen_of(s.pos + Vector2.from_angle(ang) * s.range, 0.09))
			inner.append(diorama.screen_of(s.pos + Vector2.from_angle(ang) * s.range * 0.72, 0.09))
		draw_polyline(rim, _alpha(s.color, a2 * 0.95), 3.0 + 3.0 * a2, true)
		draw_polyline(inner, _alpha(s.color, a2 * 0.35), 1.6, true)
	for p in particles:
		var pa = clampf(p.life / p.max_life, 0.0, 1.0)
		var sp = diorama.screen_of(p.pos, maxf(0.08, float(p.size) * 0.016))
		draw_circle(sp, maxf(0.8, float(p.size) * (0.4 + pa * 0.6)), _alpha(p.color, 0.9 * pa))
	for fl in floaters:
		var fa = clampf(fl.life / fl.max_life, 0.0, 1.0)
		var fsize = int(fl.size)
		var ff = f_display if fsize >= 18 else f_sans
		var w = _tw(ff, fl.text, fsize)
		var base = diorama.screen_of(fl.pos + Vector2(0.0, 8.0), 0.2)
		var fp = Vector2(base.x - w * 0.5, base.y)
		draw_string(ff, fp + Vector2(1.2, 1.5), fl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.03, 0.02, 0.05, minf(0.72, fa * 1.2)))
		draw_string(ff, fp, fl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, _alpha(fl.color, minf(1.0, fa * 1.6)))
	if state == STATE_PLAY and not player.is_empty() and player.alive and player.skill_cd <= 0.0:
		if _is_actor("white"):
			_draw_cast_preview_3d(_actor_def("white").accent, 225.0, 86.0)
		elif _is_actor("xiang"):
			_draw_cast_preview_3d(D.GOLD, 195.0, 86.0)
	if not boss_ultimate.is_empty():
		_draw_boss_ultimate_3d()
	_draw_enemy_feedback_3d()
	if screen_flash > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), _alpha(flash_color, minf(0.16, screen_flash * 0.06)))


func _draw_lava_fx_3d() -> void:
	if diorama == null:
		return
	for fi in range(room_lava.get(room_i, []).size()):
		var field: Dictionary = room_lava[room_i][fi]
		var seed_f: float = float(int(field.get("seed", 1)) % 97) * 0.173
		for ti in range(field.get("tiles", []).size()):
			var tr: Rect2 = field.tiles[ti]
			var tc: Vector2 = tr.get_center()
			# Two small heat tongues per converted tile. They stay inside the
			# rectangular tile footprint, so the whole hazard still reads as
			# molten floor rather than a separate circular prop.
			for k in range(2):
				var phase: float = seed_f + float(ti) * 1.37 + float(k) * 2.8
				var a: float = phase + sin(anim_time * 0.72 + phase) * 0.28
				var spread: float = minf(tr.size.x, tr.size.y) * (0.15 + 0.05 * sin(anim_time * 0.9 + phase * 1.8))
				var p: Vector2 = tc + Vector2.from_angle(a) * spread
				var flick: float = 0.55 + 0.45 * sin(anim_time * 5.4 + phase * 3.0)
				var low: Vector2 = diorama.screen_of(p, 0.11)
				var mid: Vector2 = diorama.screen_of(p + Vector2.from_angle(a + 1.2) * (5.0 + 2.5 * flick), 0.24 + 0.09 * flick)
				var tip: Vector2 = diorama.screen_of(p + Vector2.from_angle(a - 0.6) * (8.0 + 4.0 * flick), 0.34 + 0.14 * flick)
				draw_line(low, mid, _alpha(Color("#ff692a"), 0.16 + 0.18 * flick), 3.0, true)
				draw_line(low.lerp(mid, 0.35), mid.lerp(tip, 0.72), _alpha(Color("#ffd36a"), 0.32 + 0.28 * flick), 1.4, true)
				draw_circle(tip.lerp(mid, 0.45), 1.0 + 0.7 * flick, _alpha(Color("#ffe7a2"), 0.40 + 0.28 * flick))


func _draw_lava_burn_3d() -> void:
	if diorama == null or player.is_empty():
		return
	var remain: float = clampf(float(player.get("lava_burn_t", 0.0)) / LAVA_BURN_DURATION, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(anim_time * 15.0)
	var c: Color = Color("#ff7a2d").lerp(Color("#ffd46d"), pulse * 0.45)
	draw_polyline(_ring3(player.pos, 25.0 + 3.0 * pulse, 28, 0.072), _alpha(c, 0.42 + 0.34 * remain), 2.4, true)
	draw_polyline(_ring3(player.pos, 31.0 + 2.0 * (1.0 - pulse), 26, 0.068), _alpha(Color("#ffd36a"), 0.18 + 0.20 * remain), 1.4, true)
	for k in range(4):
		var a: float = anim_time * 2.6 + float(k) * TAU * 0.25
		var root: Vector2 = player.pos + Vector2.from_angle(a) * (9.0 + 2.0 * sin(anim_time * 4.0 + float(k)))
		var sway: Vector2 = Vector2(sin(anim_time * 7.0 + float(k) * 1.7), -0.55) * (5.0 + 3.0 * pulse)
		var low: Vector2 = diorama.screen_of(root, 0.13)
		var mid: Vector2 = diorama.screen_of(root + sway * 0.45, 0.36 + 0.08 * pulse)
		var tip: Vector2 = diorama.screen_of(root + sway, 0.57 + 0.10 * pulse)
		draw_line(low, mid, _alpha(Color("#ff6a26"), 0.52 + 0.24 * remain), 3.0, true)
		draw_line(mid, tip, _alpha(Color("#ffd06a"), 0.68 + 0.22 * pulse), 1.8, true)
		draw_circle(tip, 1.7 + pulse, _alpha(Color("#fff0b0"), 0.64 + 0.24 * pulse))


func _world_poly(points: Array, height: float = 0.06) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(diorama.screen_of(Vector2(p), height))
	return out


func _world_rect_quad(rect: Rect2, height: float = 0.06) -> PackedVector2Array:
	return _world_poly([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)], height)


func _world_band_quad(a: Vector2, b: Vector2, half_width: float, height: float = 0.07) -> PackedVector2Array:
	var n: Vector2 = Vector2(-(b - a).y, (b - a).x).normalized() * half_width
	return _world_poly([a + n, b + n, b - n, a - n], height)


func _draw_split_choir_ultimate(_st: Dictionary) -> void:
	# Split-choir bullets have no telegraph lines, fan rays or target lanes.
	# Their warning is the inhaling 3D body and weapon head pose in diorama.gd.
	return


func _draw_red_curtain_closing(st: Dictionary, rect: Rect2) -> void:
	var t: float = float(st.elapsed)
	var intro: float = float(st.intro)
	var data: Dictionary = st.data
	var close_time: float = float(data.close_time)
	var raw_p: float = clampf((t - intro) / maxf(close_time, 0.01), 0.0, 1.0) if t > intro else 0.0
	var close_p: float = smoothstep(0.0, 1.0, raw_p)
	if bool(data.get("secured", false)):
		close_p = minf(close_p, float(data.get("secured_p", 0.0)))
	var close_end: float = intro + close_time
	var recover_u: float = clampf((t - close_end) / maxf(float(st.duration) - close_end, 0.01), 0.0, 1.0) if t > close_end else 0.0
	var fade: float = 1.0 - smoothstep(0.0, 1.0, recover_u)
	var cover: float = lerpf(0.14, 0.50, close_p)
	var panel_w: float = rect.size.x * cover
	var left_rect := Rect2(rect.position, Vector2(panel_w, rect.size.y))
	var right_rect := Rect2(Vector2(rect.end.x - panel_w, rect.position.y), Vector2(panel_w, rect.size.y))
	var gap_l: float = left_rect.end.x
	var gap_r: float = right_rect.position.x
	var gap_w: float = maxf(0.0, gap_r - gap_l)
	if fade > 0.02:
		if gap_w > 4.0:
			var light_a: float = (0.13 + 0.10 * (1.0 - close_p)) * fade
			draw_colored_polygon(_world_rect_quad(Rect2(Vector2(gap_l, rect.position.y + 10.0), Vector2(gap_w, rect.size.y - 20.0)), 0.050), Color(1.0, 0.71, 0.29, light_a))
			var beam_half: float = clampf(gap_w * 0.34, 14.0, 92.0)
			var gap_mid: float = (gap_l + gap_r) * 0.5
			draw_colored_polygon(_world_rect_quad(Rect2(Vector2(gap_mid - beam_half, rect.position.y + 22.0), Vector2(beam_half * 2.0, rect.size.y - 44.0)), 0.058), Color(1.0, 0.91, 0.64, (0.10 + 0.08 * (1.0 - close_p)) * fade))
		var secure_glow: float = 0.18 if bool(data.get("secured", false)) else 0.0
		var panels: Array = [left_rect, right_rect]
		for pi in range(2):
			var pr: Rect2 = panels[pi]
			if pr.size.x <= 8.0:
				continue
			if pr.size.x > 20.0:
				draw_colored_polygon(_world_rect_quad(pr.grow(8.0), 0.047), Color(0.065, 0.004, 0.018, 0.20 * fade))
			draw_colored_polygon(_world_rect_quad(pr, 0.088), Color(0.27, 0.012, 0.045, (0.30 + 0.12 * close_p) * fade))
			var pleats: int = clampi(int(round(pr.size.x / 64.0)), 3, 11)
			var pleat_w: float = pr.size.x / float(pleats)
			for k in range(pleats):
				var fold: Rect2 = Rect2(Vector2(pr.position.x + float(k) * pleat_w + pleat_w * 0.10, pr.position.y + 10.0), Vector2(maxf(3.0, pleat_w * 0.76), pr.size.y - 20.0))
				var lit: bool = (k + pi) % 2 == 0
				var fold_col: Color = Color(0.76, 0.055, 0.125, (0.11 + 0.07 * close_p) * fade) if lit else Color(0.13, 0.006, 0.025, (0.15 + 0.07 * close_p) * fade)
				draw_colored_polygon(_world_rect_quad(fold, 0.101), fold_col)
				var seam_x: float = pr.position.x + float(k + 1) * pleat_w
				draw_colored_polygon(_world_rect_quad(Rect2(Vector2(seam_x - 2.0, pr.position.y + 13.0), Vector2(4.0, pr.size.y - 26.0)), 0.105), Color(0.10, 0.004, 0.02, 0.20 * fade))
			var edge_x: float = pr.end.x if pi == 0 else pr.position.x
			var hem_x: float = edge_x - 10.0 if pi == 0 else edge_x + 1.0
			draw_colored_polygon(_world_rect_quad(Rect2(Vector2(hem_x, pr.position.y + 5.0), Vector2(9.0, pr.size.y - 10.0)), 0.118), Color(1.0, 0.66, 0.28, (0.58 + 0.26 * close_p + secure_glow) * fade))
			draw_colored_polygon(_world_rect_quad(Rect2(Vector2(hem_x + (2.0 if pi == 0 else 3.0), pr.position.y + 5.0), Vector2(3.0, pr.size.y - 10.0)), 0.121), Color(1.0, 0.90, 0.64, (0.40 + 0.20 * close_p + secure_glow) * fade))
			if fade > 0.02:
				for tk in range(7):
					var ty: float = rect.position.y + 54.0 + float(tk) * (rect.size.y - 108.0) / 6.0
					var root_w: Vector2 = Vector2(edge_x + (-5.0 if pi == 0 else 5.0), ty)
					var swing: float = sin(t * 5.0 + float(tk) * 0.86 + float(pi) * 1.7) * (3.2 + 3.0 * close_p)
					var root_s: Vector2 = diorama.screen_of(root_w, 0.13)
					var tip_s: Vector2 = diorama.screen_of(root_w + Vector2(swing, 0.0), 0.31)
					draw_line(root_s, tip_s, Color(1.0, 0.70, 0.32, 0.58 * fade), 1.5, true)
					draw_circle(tip_s, 2.7, Color(1.0, 0.88, 0.58, 0.72 * fade))
		for node in data.get("nodes", []):
			var hook_pos: Vector2 = node.pos
			var hook_screen: Vector2 = diorama.screen_of(hook_pos, 0.182)
			if bool(node.get("broken", false)):
				for shard_i in range(5):
					var shard_a: float = float(shard_i) * TAU / 5.0 + 0.35
					var shard_p: Vector2 = hook_screen + Vector2.from_angle(shard_a) * 17.0
					draw_line(shard_p, shard_p + Vector2.from_angle(shard_a) * 10.0, Color(1.0, 0.78, 0.38, 0.68 * fade), 2.5, true)
			elif bool(node.get("active", false)):
				var hook_pulse: float = 0.5 + 0.5 * sin(t * 10.0 + hook_pos.x * 0.01)
				draw_colored_polygon(_ring3(hook_pos, 25.0 + 2.0 * hook_pulse, 26, 0.180), Color(1.0, 0.78, 0.34, 0.30 + 0.14 * hook_pulse))
				draw_polyline(_ring3(hook_pos, 36.0, 30, 0.184), Color(1.0, 0.90, 0.58, 0.70 + 0.22 * hook_pulse), 2.4, true)
				draw_circle(hook_screen, 6.8 + 1.6 * hook_pulse, Color(1.0, 0.95, 0.74, 0.94))
				for hook_i in range(4):
					var ha: float = float(hook_i) * PI * 0.5 + t * 0.8
					draw_line(hook_screen + Vector2.from_angle(ha) * 19.0, hook_screen + Vector2.from_angle(ha) * 32.0, Color(1.0, 0.85, 0.48, 0.82), 2.2, true)


func _draw_temple_bell_screen(base: Vector2, bell_scale: float, tilt: float, alpha: float, squash_y: float, tongue_swing: float) -> void:
	if alpha <= 0.005:
		return
	var s: float = bell_scale
	var h: float = 112.0 * s
	var w: float = 43.0 * s
	var bronze_dark := Color(0.20, 0.135, 0.10, alpha)
	var bronze := Color(0.43, 0.285, 0.18, alpha)
	var bronze_hi := Color(0.72, 0.49, 0.25, alpha * 0.86)
	var gold := Color(0.96, 0.73, 0.34, alpha * 0.90)
	var patina := Color(0.25, 0.55, 0.50, alpha * 0.58)
	var patina_hi := Color(0.46, 0.72, 0.62, alpha * 0.42)
	var P := func(x: float, y: float) -> Vector2:
		return base + Vector2(x * w, y * h * squash_y).rotated(tilt)
	# Broad silhouette: narrow crown, swelling shoulders and a flared temple lip.
	var silhouette := PackedVector2Array([
		P.call(-0.36, -0.88), P.call(-0.54, -0.77), P.call(-0.74, -0.57), P.call(-0.88, -0.34),
		P.call(-0.98, -0.15), P.call(-1.13, -0.055), P.call(-1.10, 0.005), P.call(1.10, 0.005),
		P.call(1.13, -0.055), P.call(0.98, -0.15), P.call(0.88, -0.34), P.call(0.74, -0.57),
		P.call(0.54, -0.77), P.call(0.36, -0.88),
	])
	var outer := PackedVector2Array()
	for p in silhouette:
		outer.append(base + ((p as Vector2) - base) * 1.055)
	draw_colored_polygon(outer, bronze_dark)
	draw_colored_polygon(silhouette, bronze)
	# Lit left shoulder and shadowed right flank give the bell a rounded body.
	var lit_side := PackedVector2Array([P.call(-0.32, -0.84), P.call(-0.50, -0.74), P.call(-0.68, -0.56), P.call(-0.82, -0.34), P.call(-0.90, -0.17), P.call(-0.53, -0.19), P.call(-0.39, -0.43), P.call(-0.22, -0.70)])
	draw_colored_polygon(lit_side, bronze_hi)
	var shadow_side := PackedVector2Array([P.call(0.58, -0.73), P.call(0.68, -0.56), P.call(0.82, -0.34), P.call(0.90, -0.16), P.call(0.98, -0.065), P.call(0.27, -0.085), P.call(0.30, -0.43), P.call(0.20, -0.71)])
	draw_colored_polygon(shadow_side, Color(0.10, 0.065, 0.055, alpha * 0.42))
	# Oxidised verdigris gathers on the shoulder and under the relief bands.
	for band_y in [-0.72, -0.23]:
		var band := PackedVector2Array()
		for step_i in range(11):
			var u: float = float(step_i) / 10.0
			var bx: float = lerpf(-0.68, 0.68, u)
			var curve: float = -0.045 * sin(u * PI) + 0.018 * sin(u * TAU)
			band.append(P.call(bx, band_y + curve))
		draw_polyline(band, patina, 5.2 * s, true)
		draw_polyline(band, patina_hi, 1.8 * s, true)
	# Embossed brass belts and a wave-scroll pattern across the waist.
	for relief_y in [-0.665, -0.49, -0.255, -0.105]:
		var belt := PackedVector2Array()
		for step_b in range(9):
			var ub: float = float(step_b) / 8.0
			belt.append(P.call(lerpf(-0.64, 0.64, ub), relief_y - 0.032 * sin(ub * PI)))
		draw_polyline(belt, Color(0.99, 0.79, 0.42, alpha * 0.58), 2.0 * s, true)
	# Rows of protruding bell studs. Each gets a dark under-shadow and gold crown.
	var stud_rows: Array = [[-0.565, [-0.43, -0.215, 0.0, 0.215, 0.43]], [-0.425, [-0.52, -0.31, -0.10, 0.10, 0.31, 0.52]], [-0.30, [-0.46, -0.23, 0.0, 0.23, 0.46]]]
	for row in stud_rows:
		var ry3: float = float(row[0])
		for sx in row[1]:
			var sc: Vector2 = P.call(float(sx), ry3)
			draw_circle(sc + Vector2(1.2, 1.5) * s, 3.25 * s, Color(0.11, 0.065, 0.045, alpha * 0.76))
			draw_circle(sc, 2.55 * s, gold.darkened(0.18))
			draw_circle(sc - Vector2(0.8, 0.9) * s, 0.9 * s, Color(1.0, 0.90, 0.60, alpha * 0.86))
	# Cloud-scroll arcs between the stud rows.
	for scroll_i in range(5):
		var center_x: float = (float(scroll_i) - 2.0) * 0.24
		var scroll_c: Vector2 = P.call(center_x, -0.345 + 0.012 * sin(float(scroll_i) * 1.7))
		draw_arc(scroll_c, 6.0 * s, -2.45, 0.72, 10, Color(0.20, 0.11, 0.075, alpha * 0.64), 1.6 * s, true)
	# Crown ears with curled dragon handles and a central gold finial.
	for side in [-1.0, 1.0]:
		var ear_c: Vector2 = P.call(side * 0.23, -0.935)
		draw_arc(ear_c, 0.145 * w, 0.15, PI * 1.42, 18, bronze_dark, 6.0 * s, true)
		draw_arc(ear_c, 0.135 * w, -0.12, PI * 1.35, 18, gold, 3.0 * s, true)
		var curl: Vector2 = P.call(side * 0.33, -0.975)
		draw_arc(curl, 0.075 * w, 0.1, PI * 1.72, 14, gold.darkened(0.12), 2.4 * s, true)
	var finial: Vector2 = P.call(0.0, -0.985)
	draw_circle(finial, 0.105 * w, bronze_dark)
	draw_circle(finial, 0.082 * w, gold)
	draw_circle(finial - Vector2(2.0, 2.5) * s, 0.030 * w, Color(1.0, 0.95, 0.70, alpha * 0.92))
	# Dark open mouth, swinging bronze tongue and thick gilded lip.
	var mouth_c: Vector2 = P.call(0.0, -0.040)
	draw_colored_polygon(_oval_pts(mouth_c, 1.03 * w, 0.205 * w, tilt, 24), Color(0.055, 0.035, 0.035, alpha * 0.96))
	var tongue_root: Vector2 = P.call(0.03, -0.155)
	var tongue_tip: Vector2 = mouth_c + Vector2(tongue_swing * 8.0 * s, 0.095 * w).rotated(tilt)
	draw_line(tongue_root, tongue_tip, Color(0.34, 0.22, 0.12, alpha * 0.94), 5.0 * s, true)
	draw_circle(tongue_tip, 0.105 * w, gold.darkened(0.08))
	draw_circle(tongue_tip - Vector2(1.2, 1.4) * s, 0.035 * w, Color(1.0, 0.93, 0.67, alpha * 0.86))
	var lip: PackedVector2Array = _oval_pts(mouth_c, 1.08 * w, 0.235 * w, tilt, 28)
	lip.append(lip[0])
	draw_polyline(lip, bronze_dark, 7.0 * s, true)
	draw_polyline(lip, gold, 3.2 * s, true)
	for glint_i in range(5):
		var ga: float = -2.35 + float(glint_i) * 0.38
		var gp: Vector2 = mouth_c + Vector2(cos(ga) * 1.0 * w, sin(ga) * 0.21 * w).rotated(tilt)
		draw_circle(gp, 2.0 * s, Color(1.0, 0.92, 0.64, alpha * (0.72 - 0.08 * float(glint_i))))


func _draw_temple_bell_ultimate(st: Dictionary) -> void:
	var t: float = float(st.elapsed)
	var data: Dictionary = st.data
	var stage: int = int(data.get("stage", 1))
	var bells: Array = data.get("bells", [])
	# While the phase-three boss is gone, a short warm bell-shaped haze hangs in
	# its place before the first bronze shadow drops into view.
	if stage == 2 and t < 0.58 and not data.bells.is_empty():
		var fog_p: Vector2 = diorama.screen_of(data.bells[0].pos, 0.46)
		var fog_a: float = clampf(t / 0.55, 0.0, 1.0) * (1.0 - clampf((t - 0.40) / 0.18, 0.0, 1.0))
		draw_circle(fog_p, 38.0 + 20.0 * fog_a, Color(0.94, 0.68, 0.30, 0.08 + 0.12 * fog_a))
		draw_circle(fog_p + Vector2(0.0, 12.0), 22.0 + 16.0 * fog_a, Color(1.0, 0.85, 0.52, 0.08 + 0.12 * fog_a))
	for bell in bells:
		var age: float = t - float(bell.spawn_t)
		if age < 0.0:
			continue
		var pos: Vector2 = bell.pos
		var radius: float = float(bell.radius)
		var ground_p: Vector2 = diorama.screen_of(pos, 0.054)
		var impact_age: float = age - float(bell.impact_t)
		var life_age: float = float(bell.vanish_t) - age
		if impact_age < 0.0:
			var tracking: bool = t <= float(bell.track_until)
			var locking: bool = t > float(bell.track_until) and t < float(bell.impact_t)
			var lock_u: float = clampf((t - float(bell.track_until)) / maxf(float(bell.impact_t) - float(bell.track_until), 0.01), 0.0, 1.0)
			var ring_col: Color = Color("#f3c269").lerp(Color("#df4e4e"), clampf((t - float(bell.track_until) + 0.085) / 0.22, 0.0, 1.0))
			var pulse: float = 0.5 + 0.5 * sin(t * 12.0 + float(int(bell.idx)) * 1.1)
			var ring_r: float = radius * (1.0 + 0.045 * pulse if tracking else 1.0)
			var ring_pts: PackedVector2Array = _ring3(pos, ring_r, 48, 0.060)
			draw_colored_polygon(ring_pts, Color(ring_col.r, ring_col.g, ring_col.b, 0.055 + (0.08 if locking else 0.025) * lock_u))
			draw_polyline(ring_pts, Color(ring_col.r, ring_col.g, ring_col.b, 0.60 if tracking else 0.82 + 0.15 * lock_u), 2.2 + 1.4 * lock_u, true)
			if locking:
				var shrink_r: float = radius * lerpf(1.34, 0.96, smoothstep(0.0, 1.0, lock_u))
				draw_polyline(_ring3(pos, shrink_r, 44, 0.065), Color(1.0, 0.76, 0.40, 0.50 + 0.42 * lock_u), 2.6 + 1.2 * lock_u, true)
				for tick_i in range(8):
					var ta: float = TAU * float(tick_i) / 8.0 + t * 0.55
					var tp0: Vector2 = diorama.screen_of(pos + Vector2.from_angle(ta) * radius * 0.74, 0.066)
					var tp1: Vector2 = diorama.screen_of(pos + Vector2.from_angle(ta) * radius * 0.94, 0.066)
					draw_line(tp0, tp1, Color(0.90, 0.28, 0.25, 0.56 + 0.34 * lock_u), 2.4, true)
			var drop_start: float = float(bell.lock_until)
			var drop_u: float = clampf((t - drop_start) / maxf(float(bell.impact_t) - drop_start, 0.01), 0.0, 1.0) if t > drop_start else 0.0
			var air_h: float = lerpf(1.72, 0.0, drop_u * drop_u)
			var bell_origin: Vector2 = diorama.screen_of(pos, 0.07 + air_h)
			var fall_scale: float = radius / 82.0
			var fall_alpha: float = clampf(0.22 + age / maxf(float(bell.track_until) - float(bell.spawn_t), 0.01) * 0.55, 0.0, 0.86)
			var fall_tilt: float = sin(age * 4.8 + float(int(bell.idx))) * (0.075 if t < drop_start else lerpf(0.055, 0.0, drop_u))
			var shadow_r: float = radius * lerpf(0.42, 0.90, 1.0 - air_h / 1.72)
			draw_colored_polygon(_ring3(pos, shadow_r, 34, 0.051), Color(0.08, 0.045, 0.045, 0.10 + 0.28 * drop_u))
			draw_colored_polygon(_ring3(pos, shadow_r * 0.58, 30, 0.052), Color(0.06, 0.035, 0.035, 0.10 + 0.20 * drop_u))
			_draw_temple_bell_screen(bell_origin, fall_scale, fall_tilt, fall_alpha, 1.0, 0.0)
		else:
			var fade: float = clampf(life_age / 0.34, 0.0, 1.0)
			if fade <= 0.0:
				continue
			var land_scale: float = radius / 82.0
			var bounce_age: float = clampf(impact_age, 0.0, 0.42)
			var squash: float = 0.875 + 0.125 * smoothstep(0.0, 0.16, bounce_age) + 0.018 * sin(bounce_age * 22.0) * exp(-bounce_age * 8.0)
			var tongue: float = sin(impact_age * 12.5) * exp(-impact_age * 2.5) * (0.85 if stage == 1 else 0.62)
			var land_origin: Vector2 = diorama.screen_of(pos, 0.075)
			draw_colored_polygon(_ring3(pos, radius * 1.05, 36, 0.050), Color(0.07, 0.04, 0.045, 0.56 * fade))
			draw_colored_polygon(_ring3(pos, radius * 0.68, 32, 0.051), Color(0.04, 0.025, 0.03, 0.46 * fade))
			_draw_temple_bell_screen(land_origin, land_scale, 0.0, fade, squash, tongue)
			if impact_age < 0.34:
				var wake: float = 1.0 - impact_age / 0.34
				draw_polyline(_ring3(pos, lerpf(radius * 0.68, radius * 1.48, impact_age / 0.34), 42, 0.068), Color(1.0, 0.78, 0.39, 0.58 * wake), 3.0, true)
				draw_polyline(_ring3(pos, lerpf(radius * 0.45, radius * 1.15, impact_age / 0.34), 38, 0.071), Color(1.0, 0.92, 0.67, 0.40 * wake), 1.8, true)


func _draw_boss_ultimate_3d() -> void:
	if diorama == null or boss_ultimate.is_empty():
		return
	var st: Dictionary = boss_ultimate
	var kind: String = String(st.kind)
	var t: float = float(st.elapsed)
	var intro: float = float(st.intro)
	var data: Dictionary = st.data
	var accent: Color = D.FLOORS[clampi(night_i, 0, D.FLOORS.size() - 1)].accent2
	var rect: Rect2 = _room_rect(room_i)
	match kind:
		"red_curtain":
			_draw_red_curtain_closing(st, rect)
		"four_choirs":
			_draw_split_choir_ultimate(st)
		"zero_bell":
			# Temple bells, target sigils, impact rings, stone chips and floor
			# fractures are real world-space meshes in diorama.gd.
			pass
		"drowned_cyclone":
			# Waves, depth spiral, coral anchors and impact droplets are real 3D
			# meshes synchronised by diorama._sync_diva_current_3d().
			pass
		"four_masks":
			var positions: Array = data.positions
			var pulse: float = 0.5 + 0.5 * sin(t * PI * 2.0)
			for i in range(positions.size()):
				var sp3: Vector2 = diorama.screen_of(positions[i], 0.72)
				if t < 2.20 and not bool(data.found):
					var mask_charge: float = clampf((t - float(st.intro)) / (2.20 - float(st.intro)), 0.0, 1.0)
					draw_circle(sp3, 35.0 + 12.0 * mask_charge, Color(0.96, 0.87, 0.68, 0.045 + 0.11 * mask_charge))
				elif data.fired.has(i):
					draw_circle(sp3, 39.0, Color(1.0, 0.42, 0.55, 0.14))
				if data.fake.has(i):
					var age: float = t - float(data.fake[i])
					if age < 0.28:
						sp3 += Vector2(sin(age * 77.0) * 6.0, 0.0)
				for plume in range(3):
					var pa: float = -0.55 + float(plume) * 0.55
					var pp3: Vector2 = sp3 + Vector2(sin(pa) * 23.0, -28.0 - cos(pa) * 12.0)
					var petal := PackedVector2Array([pp3 + Vector2(-5.0, 7.0), pp3 + Vector2(0.0, -13.0), pp3 + Vector2(6.0, 7.0)])
					draw_colored_polygon(petal, Color(0.90, 0.74, 0.60, 0.62))
				draw_colored_polygon(_oval_pts(sp3, 25.0, 32.0, 0.0, 22), Color(0.96, 0.90, 0.83, 0.90))
				draw_colored_polygon(_oval_pts(sp3 + Vector2(-9.0, -3.0), 7.0, 3.4, -0.12, 14), Color(0.12, 0.09, 0.15, 0.90))
				draw_colored_polygon(_oval_pts(sp3 + Vector2(9.0, -3.0), 7.0, 3.4, 0.12, 14), Color(0.12, 0.09, 0.15, 0.90))
				draw_colored_polygon(_oval_pts(sp3 + Vector2(0.0, 11.0), 5.0, 2.4, 0.0, 12), Color(0.65, 0.20, 0.27, 0.88))
				var is_true: bool = i == int(data.true_i)
				var feather_a: float = (0.48 + 0.48 * pulse) if is_true else 0.34
				var feather_c: Color = Color(1.0, 0.97, 0.84) if is_true else Color(0.72, 0.74, 0.80)
				draw_colored_polygon(_oval_pts(sp3 + Vector2(0.0, -17.0), 3.8, 10.0, 0.0, 12), Color(feather_c.r, feather_c.g, feather_c.b, feather_a))
		"paper_moon_bloom":
			var cc3: Vector2 = data.center
			var rot: float = float(data.rotation)
			var half_ang: float = PI * 0.125 - 0.012
			var petal_outer := 820.0
			for i in range(8):
				var ca: float = rot + float(i) * PI * 0.25
				var wedge := PackedVector2Array()
				for k in range(9):
					var aa2: float = ca - half_ang + 2.0 * half_ang * float(k) / 8.0
					wedge.append(diorama.screen_of(cc3 + Vector2.from_angle(aa2) * petal_outer, 0.075))
				for k in range(8, -1, -1):
					var aa3: float = ca - half_ang * 0.84 + 2.0 * half_ang * 0.84 * float(k) / 8.0
					wedge.append(diorama.screen_of(cc3 + Vector2.from_angle(aa3) * 40.0, 0.075))
				if i % 2 == 0:
					draw_colored_polygon(wedge, Color(0.97, 0.91, 0.70, 0.25))
				else:
					draw_colored_polygon(wedge, Color(0.16, 0.055, 0.19, 0.46))
					var core := PackedVector2Array()
					for k in range(9):
						var ac: float = ca - half_ang * 0.62 + 2.0 * half_ang * 0.62 * float(k) / 8.0
						core.append(diorama.screen_of(cc3 + Vector2.from_angle(ac) * 690.0, 0.08))
					for k in range(8, -1, -1):
						var ac2: float = ca - half_ang * 0.50 + 2.0 * half_ang * 0.50 * float(k) / 8.0
						core.append(diorama.screen_of(cc3 + Vector2.from_angle(ac2) * 250.0, 0.08))
					draw_colored_polygon(core, Color(0.92, 0.31, 0.48, 0.15))
			# Final moon-bloom range: the whole room is tinted as the blast zone,
			# while the crane's single white petal is restored brighter on top.
			if t >= 3.20:
				var moon_charge: float = clampf((t - 3.20) / 0.80, 0.0, 1.0) if not bool(data.final_done) else clampf(1.0 - (t - 4.00) / 0.50, 0.0, 1.0)
				if moon_charge > 0.0:
					draw_colored_polygon(_world_rect_quad(rect.grow(36.0), 0.06), Color(0.95, 0.82, 0.55, 0.055 + 0.17 * moon_charge))
					var safe_ang: float = float(data.target)
					var safe_petal := PackedVector2Array()
					for k in range(11):
						var sa: float = safe_ang - half_ang * 1.05 + 2.0 * half_ang * 1.05 * float(k) / 10.0
						safe_petal.append(diorama.screen_of(cc3 + Vector2.from_angle(sa) * petal_outer, 0.085))
					for k in range(10, -1, -1):
						var sb: float = safe_ang - half_ang * 0.96 + 2.0 * half_ang * 0.96 * float(k) / 10.0
						safe_petal.append(diorama.screen_of(cc3 + Vector2.from_angle(sb) * 40.0, 0.085))
					draw_colored_polygon(safe_petal, Color(1.0, 0.97, 0.82, 0.26 + 0.22 * moon_charge))
			if rot > 0.01 or t >= 3.20:
				var bird_ang: float = float(data.target) if t >= 3.20 else rot
				var bird_sp: Vector2 = diorama.screen_of(cc3 + Vector2.from_angle(bird_ang) * 190.0, 0.28)
				draw_colored_polygon(_oval_pts(bird_sp, 3.0, 13.0, bird_ang + PI * 0.5, 14), Color(1.0, 0.99, 0.92, 0.95))
				draw_colored_polygon(_oval_pts(bird_sp + Vector2.from_angle(bird_ang + 1.1) * 8.0, 3.0, 8.0, bird_ang + 0.8, 12), Color(1.0, 0.98, 0.88, 0.88))
		"molten_pour":
			# The ember laser, target tile, molten spheres, trajectories and impact
			# rings are all actual 3D nodes owned by diorama.gd.
			pass
	var banner := Rect2(315.0, 146.0, 650.0, 52.0)
	draw_rect(Rect2(banner.position + Vector2(0.0, 3.0), banner.size), Color(0.02, 0.015, 0.04, 0.66))
	draw_rect(banner, Color(0.055, 0.035, 0.075, 0.92))
	draw_rect(banner, _alpha(accent, 0.84), false, 1.2)
	_center(f_display, "专属大招 · %s" % String(st.name), 640.0, banner.position.y + 20.0, 16, D.CREAM.lightened(0.08))
	_center(f_sans, String(st.hint), 640.0, banner.position.y + 41.0, 12, _alpha(D.CREAM, 0.88))


func _draw_enemy_feedback_3d() -> void:
	# 提词鬼与垂丝吊伶不使用贴地直条：一个在半空打起电弧，一个在指掌间卷丝。
	# 吊伶只在实际出钩的瞬间画出真正够到人的软鞭丝，预览期不提前泄露整段路。
	if diorama == null or state != STATE_PLAY:
		return
	for e in enemies:
		if bool(e.get("dead", false)) or float(e.get("spawn_t", 0.0)) > 0.0:
			continue
		if bool(e.get("is_boss", false)):
			continue
		var kind := String(e.kind)
		if kind == "prompter" and String(e.ai) == "focus":
			_draw_prompt_arcs_3d(e)
		elif kind == "silkpull":
			if String(e.ai) == "aim":
				_draw_silk_wind_3d(e)
			elif String(e.ai) == "hook":
				_draw_silk_whip_3d(e)


func _draw_boss_identities_overlay() -> void:
	if state != STATE_PLAY:
		return
	for e in enemies:
		if bool(e.get("dead", false)) or float(e.get("spawn_t", 0.0)) > 0.0 or not bool(e.get("is_boss", false)):
			continue
		if not boss_ultimate.is_empty() and int(boss_ultimate.get("uid", -1)) == int(e.uid):
			continue
		_draw_boss_identity_3d(e)


func _draw_boss_identity_3d(e: Dictionary) -> void:
	# A boss needs to read as a boss before the name bar is found. This crowned
	# world-space tag follows the rig and uses different scale for a miniboss
	# and an act owner, while leaving the actual 3D silhouette unobscured.
	if diorama == null:
		return
	var big: bool = not bool(e.get("boss_mini", false))
	var accent: Color = D.FLOORS[clampi(night_i, 0, D.FLOORS.size() - 1)].accent2
	# Project the sculpted crown's actual world height after the rig's current
	# air offset, bob and pulse scale. The tag therefore stays glued to the head
	# through lunges, leaps and knockback instead of drifting to one side.
	var anchor_height: float = 3.08 if big else 2.42
	var view: Dictionary = diorama.enemy_views.get(int(e.uid), {})
	if not view.is_empty():
		var root: Node3D = view.get("root", null)
		var rig: Node3D = view.get("rig", null)
		if is_instance_valid(root) and is_instance_valid(rig):
			var local_top: float = float(root.get_meta("visual_top", anchor_height))
			anchor_height = root.position.y + (rig.position.y + local_top) * root.scale.y
	var anchor: Vector2 = diorama.screen_of(e.pos, anchor_height)
	var role: String = "场主" if big else "小头目"
	var label := "%s  ·  %s" % [role, String(e.name)]
	var font_size: int = 15 if big else 13
	var tw: float = _tw(f_display if big else f_sans, label, font_size)
	var half_w: float = tw * 0.5 + 24.0
	# Only clamp against real screen/HUD edges; never apply an artificial
	# horizontal offset that would detach the badge from its owner.
	var tag := Vector2(clampf(anchor.x, 20.0 + half_w, 1260.0 - half_w), maxf(anchor.y - 2.0, 168.0))
	var box := Rect2(tag.x - half_w, tag.y - 24.0, tw + 48.0, 26.0 if big else 23.0)
	# Dark backing keeps the tag legible over bright lava and skill trails.
	draw_rect(Rect2(box.position + Vector2(0.0, 3.0), box.size), Color(0.03, 0.02, 0.05, 0.72))
	draw_rect(box, Color(0.07, 0.045, 0.085, 0.92))
	draw_rect(box, _alpha(accent, 0.78), false, 1.2)
	draw_rect(Rect2(box.position, Vector2(4.0, box.size.y)), _alpha(accent, 0.98))
	_center(f_display if big else f_sans, label, tag.x, box.position.y + (17.5 if big else 16.0), font_size, D.CREAM)
	# Crown: a three-peak gold silhouette with a pulsing furnace gem. Extra
	# wing strokes for the act owner make the two boss ranks distinct at a glance.
	var crown_y: float = tag.y - 30.0
	var w: float = 14.0 if big else 11.0
	var crown := PackedVector2Array([
		Vector2(tag.x - w, crown_y + 8.0), Vector2(tag.x - w * 0.78, crown_y - 5.0),
		Vector2(tag.x - w * 0.30, crown_y + 2.0), Vector2(tag.x, crown_y - 10.0),
		Vector2(tag.x + w * 0.30, crown_y + 2.0), Vector2(tag.x + w * 0.78, crown_y - 5.0),
		Vector2(tag.x + w, crown_y + 8.0),
	])
	draw_colored_polygon(crown, accent.lightened(0.12))
	draw_polyline(PackedVector2Array([crown[0], crown[1], crown[2], crown[3], crown[4], crown[5], crown[6]]), _alpha(D.CREAM, 0.74), 1.2, true)
	draw_circle(Vector2(tag.x, crown_y + 2.0), 2.6 + 0.5 * sin(anim_time * 8.0), D.ROSE.lightened(0.18))
	if big:
		for side in [-1.0, 1.0]:
			var a := Vector2(tag.x + side * 20.0, crown_y + 1.0)
			var b := Vector2(tag.x + side * 31.0, crown_y - 5.0)
			var c := Vector2(tag.x + side * 26.0, crown_y + 8.0)
			draw_polyline(PackedVector2Array([a, b, c]), _alpha(accent, 0.78), 1.6, true)


func _draw_prompt_arcs_3d(e: Dictionary) -> void:
	var tid := int(e.get("shield_target_uid", -1))
	var target := {}
	for other in enemies:
		if int(other.uid) == tid and not bool(other.get("dead", false)):
			target = other
			break
	if target.is_empty() or (target.pos as Vector2).distance_squared_to(e.pos as Vector2) < 4.0:
		return
	var span: Vector2 = (target.pos as Vector2) - (e.pos as Vector2)
	var k: float = 1.0 - clampf(float(e.ai_t) / 0.42, 0.0, 1.0)
	var grow: float = smoothstep(0.0, 1.0, clampf(k * 1.7, 0.0, 1.0))
	var from: Vector2 = diorama.screen_of(e.pos + span.normalized() * float(e.radius) * 0.2, 0.68)
	var at_target: Vector2 = diorama.screen_of(target.pos, 0.76)
	var to: Vector2 = from.lerp(at_target, grow)
	var axis: Vector2 = (to - from).normalized()
	if axis.length_squared() < 0.5:
		return
	var normal := Vector2(-axis.y, axis.x)
	var frame: float = floor(anim_time * 28.0)
	var uidf := float(int(e.uid))
	# 一层淡紫辉光托住两条交错的抖动电弧；外紫、内金，像扯亮一盏提词灯。
	draw_line(from, to, _alpha(Color("#8d86ff"), 0.16 * grow), 11.0, true)
	_draw_screen_bolt(from, to, frame * 1.713 + uidf * 0.37 + 1.3, Color("#c9b4ff"), 0.88, 2.25)
	_draw_screen_bolt(from.lerp(to, 0.045), to, frame * 2.137 + uidf * 0.51 + 5.6, Color("#ffe9b7"), 0.95, 1.28)
	for i in range(4):
		var phase: float = fposmod(anim_time * (1.8 + 0.3 * float(i)) + 0.13 * float(i), 1.0)
		var bell: float = sin(phase * PI)
		var spark: Vector2 = from.lerp(to, phase) + normal * sin(anim_time * 20.0 + float(i) * 1.7) * 13.0 * bell
		var spark_col: Color = Color("#fff2c8") if i % 2 == 0 else Color("#d8c4ff")
		draw_circle(spark, (1.2 + 2.2 * bell) * (0.55 + 0.45 * grow), _alpha(spark_col, 0.85 * grow))
	if grow > 0.92:
		# 电弧抵达，纸盾将成：在目标周围收一圈纸金色的小转印。
		var turn: float = anim_time * 2.6
		draw_arc(at_target, 17.0 + 3.0 * sin(anim_time * 18.0), turn, turn + TAU * 0.68, 18, _alpha(Color("#ffe6ad"), 0.58), 2.0, true)
		draw_arc(at_target, 24.0 + 2.0 * sin(anim_time * 13.0 + 1.3), turn + 2.4, turn + 2.4 + TAU * 0.42, 16, _alpha(Color("#cab6ff"), 0.50), 1.6, true)


func _draw_silk_wind_3d(e: Dictionary) -> void:
	var dir: Vector2 = e.get("hook_dir", e.dir)
	if dir.length_squared() < 0.01:
		dir = e.dir
	dir = dir.normalized()
	var k: float = 1.0 - clampf(float(e.ai_t) / 0.70, 0.0, 1.0)
	var chest: Vector2 = diorama.screen_of(e.pos + dir * float(e.radius) * 0.10, 0.46)
	var ahead: Vector2 = diorama.screen_of(e.pos + dir * 70.0, 0.46)
	var fwd: Vector2 = (ahead - chest).normalized()
	if fwd.length_squared() < 0.5:
		fwd = Vector2(1.0, 0.0)
	var side := Vector2(-fwd.y, fwd.x)
	var spin: float = anim_time
	# 两只大手的指掌间各卷一团丝线；只画半开的回旋丝弧，不画闭合光环。
	for sd in [-1.0, 1.0]:
		var hub: Vector2 = chest + side * sd * (23.0 + 5.0 * k) + fwd * (3.0 + 5.0 * k)
		draw_circle(hub, 12.0 + 4.0 * k, _alpha(Color("#ffbfd6"), 0.07 + 0.07 * k))
		for j in range(3):
			var rr: float = (8.0 + 4.5 * float(j)) * (0.76 + 0.36 * k)
			var start: float = spin * (5.4 + 0.8 * float(j)) * sd + float(j) * 1.9 + sd * 0.8
			var sweep: float = PI * (0.72 + 0.13 * float(j)) + 0.28 * sin(spin * 6.0 + float(j))
			var arc_col: Color = Color("#ffe4d6") if j == 1 else Color("#ffc4df")
			draw_arc(hub, rr, start, start + sweep, 16, _alpha(arc_col, 0.42 + 0.25 * k), 2.0 + 0.5 * k, true)
		# 抽出来的一截细丝从掌侧游向中前方，像纺锤在收线。
		var thread := PackedVector2Array()
		for i in range(11):
			var t: float = float(i) / 10.0
			var base: Vector2 = hub.lerp(chest + fwd * (12.0 + 8.0 * k), t)
			thread.append(base + side * sd * sin(t * PI * 2.0) * (5.0 + 4.0 * k) * (1.0 - t * 0.35) + fwd * sin(t * PI) * 5.0)
		draw_polyline(thread, _alpha(Color("#ffe9d7"), 0.62 + 0.2 * k), 1.8, true)
	# 胸前的收线花：四片半旋丝叶随着蓄力逐渐收紧。
	var bloom: Vector2 = chest + fwd * (11.0 + 8.0 * k)
	draw_circle(bloom, 19.0 + 6.0 * k, _alpha(Color("#ffcfdc"), 0.045 + 0.035 * k))
	for j in range(4):
		var start2: float = spin * (3.2 + 0.3 * float(j)) + float(j) * TAU / 4.0
		var rr2: float = (11.0 + 6.0 * k) * (1.0 - 0.11 * float(j))
		draw_arc(bloom, rr2, start2, start2 + PI * 0.84, 10, _alpha(Color("#ffe9d2"), 0.5 + 0.28 * k), 2.1, true)
	for i in range(5):
		var a: float = spin * (2.6 + float(i) * 0.27) + float(i) * 1.57
		var p: Vector2 = bloom + Vector2.from_angle(a) * (18.0 + 10.0 * k + sin(spin * 7.0 + float(i)) * 4.0)
		draw_circle(p, 1.2 + 1.6 * k, _alpha(Color("#fff2d6"), 0.6 + 0.28 * k))


func _draw_silk_whip_3d(e: Dictionary) -> void:
	var dir: Vector2 = e.get("hook_dir", e.dir)
	if dir.length_squared() < 0.01:
		dir = e.dir
	dir = dir.normalized()
	var reach: float = float(e.get("hook_len", 0.0))
	if reach <= 1.0:
		return
	var start_base: Vector2 = e.pos + dir * float(e.radius) * 0.45
	var from: Vector2 = diorama.screen_of(start_base, 0.24)
	var to: Vector2 = diorama.screen_of(start_base + dir * reach, 0.24)
	var axis: Vector2 = (to - from).normalized()
	if axis.length_squared() < 0.5:
		return
	var side := Vector2(-axis.y, axis.x)
	var colors: Array = [Color("#fff1da"), Color("#ffc9df"), Color("#c5e8ff")]
	for j in range(3):
		var pts := PackedVector2Array()
		for i in range(23):
			var t: float = float(i) / 22.0
			var h: float = 0.24 + 0.10 * sin(t * PI)
			var p: Vector2 = diorama.screen_of(start_base + dir * (reach * t), h)
			var amp: float = sin(t * PI) * (1.5 + 8.0 * t) * (1.0 + 0.22 * float(j))
			var phase: float = t * TAU * (1.45 + 0.12 * float(j)) - anim_time * (26.0 + 3.0 * float(j)) + float(j) * 2.3
			pts.append(p + side * sin(phase) * amp)
		draw_polyline(pts, _alpha(colors[j], 0.13), 10.0, true)
		draw_polyline(pts, _alpha(colors[j], 0.55), 4.0, true)
		draw_polyline(pts, _alpha((colors[j] as Color).lightened(0.3), 0.92), 1.45, true)
	# 丝鞭尽头的花结：真正甩到的位置才亮起，不提前铺路。
	var tip_screen: Vector2 = diorama.screen_of(start_base + dir * reach, 0.30)
	draw_circle(tip_screen, 12.0, _alpha(Color("#ffdbe6"), 0.18))
	for j in range(6):
		var ang: float = anim_time * 8.0 + float(j) * TAU / 6.0
		var tip: Vector2 = tip_screen + Vector2.from_angle(ang) * (9.0 + 2.5 * sin(anim_time * 18.0 + float(j)))
		draw_line(tip_screen.lerp(tip, 0.25), tip, _alpha(Color("#ffe8c7"), 0.92), 2.0, true)
		draw_circle(tip, 2.0, _alpha(Color("#fff5df"), 0.96))
	draw_circle(tip_screen, 3.2, _alpha(Color("#fff7e5"), 0.98))


func _draw_web_3d(pos: Vector2, radius: float, color: Color, alpha: float, spin: float) -> void:
	if alpha <= 0.005:
		return
	for j in range(3):
		draw_polyline(_ring3(pos, radius * (0.34 + 0.3 * j), 30, 0.035 + 0.018 * j),
			_alpha(color, alpha * (0.78 - 0.15 * j)), 2.4 - 0.4 * j, true)
	for j in range(6):
		var a = spin + float(j) * PI / 6.0
		draw_line(diorama.screen_of(pos, 0.03), diorama.screen_of(pos + Vector2.from_angle(a) * radius, 0.075),
			_alpha(color, alpha * 0.38), 1.0, true)
	for j in range(12):
		var a2 = spin + float(j) * TAU / 12.0
		var b2 = spin + float(j + 3) * TAU / 12.0
		draw_line(diorama.screen_of(pos + Vector2.from_angle(a2) * radius * 0.94, 0.07),
			diorama.screen_of(pos + Vector2.from_angle(b2) * radius * 0.94, 0.07),
			_alpha(color, alpha * 0.42), 1.15, true)
	draw_polyline(_ring3(pos, radius, 42, 0.085), _alpha(color.lightened(0.25), alpha * 0.95), 2.8, true)
	draw_polyline(_ring3(pos, radius * 0.96, 42, 0.09), _alpha(D.CREAM, alpha * 0.35), 1.0, true)
	for j in range(6):
		var tip = pos + Vector2.from_angle(spin * 1.7 + float(j) * TAU / 6.0) * radius * 0.96
		draw_circle(diorama.screen_of(tip, 0.11), 2.8, _alpha(D.CREAM, alpha * 0.9))


func _draw_screen_bolt(a: Vector2, b: Vector2, seed: float, color: Color, alpha: float, width: float = 2.0) -> void:
	if alpha <= 0.005:
		return
	var span: Vector2 = b - a
	var length: float = span.length()
	if length < 2.0:
		return
	var axis: Vector2 = span / length
	var normal: Vector2 = Vector2(-axis.y, axis.x)
	var points := PackedVector2Array()
	var segments: int = 9
	for i in range(segments + 1):
		var t: float = float(i) / float(segments)
		var shape: float = sin(t * PI)
		var shake: float = sin(seed * 2.71 + float(i) * 4.63) * fposmod(seed * 0.37 + float(i) * 0.73, 1.0)
		points.append(a + span * t + normal * shake * shape * minf(18.0, length * 0.13))
	draw_polyline(points, _alpha(color, alpha * 0.16), width * 5.2, true)
	draw_polyline(points, _alpha(color, alpha * 0.62), width * 2.3, true)
	draw_polyline(points, _alpha(color.lightened(0.55), alpha * 0.98), width, true)
	draw_polyline(points, _alpha(D.CREAM, alpha * 0.9), maxf(0.8, width * 0.45), true)
	if length > 76.0:
		var branch_start: Vector2 = points[3]
		var side: float = 1.0 if sin(seed * 3.9) >= 0.0 else -1.0
		var branch_end: Vector2 = branch_start + normal * side * length * 0.18 - axis * length * 0.085
		var fork := PackedVector2Array([branch_start, branch_start.lerp(branch_end, 0.52) + normal * side * 5.0, branch_end])
		draw_polyline(fork, _alpha(color, alpha * 0.26), width * 2.6, true)
		draw_polyline(fork, _alpha(color.lightened(0.45), alpha * 0.9), maxf(1.0, width * 0.65), true)


func _draw_huike_fx() -> void:
	if not _is_actor("huike") or diorama == null:
		return
	var brass: Color = D.GOLD.lightened(0.14)
	var aqua: Color = D.GUILE_COLOR.lightened(0.2)
	var cream: Color = D.CREAM
	# A complete sweep reads as a pale-gold fan with a cyan inner echo.
	var swing: float = float(player.get("hk_swing_t", 0.0))
	if swing > 0.0:
		var aim: Vector2 = player.get("hk_swing_dir", player.facing)
		if aim.length_squared() < 0.01:
			aim = Vector2.RIGHT
		var sweep_arc: float = clampf(float(player.get("hk_swing_arc", 1.58)), 0.5, TAU)
		var sweep_reach: float = float(player.get("hk_swing_reach", D.WEAPONS.staff.range))
		var k: float = 1.0 - clampf(swing / 0.24, 0.0, 1.0)
		var a0: float = aim.angle() - sweep_arc * 0.5
		for j in range(3):
			var rim := PackedVector2Array()
			var rim_r: float = sweep_reach * (0.63 + 0.115 * float(j)) * (1.2 if sweep_arc >= TAU - 0.01 else 1.0)
			for q in range(25):
				var aa: float = a0 + sweep_arc * float(q) / 24.0
				rim.append(diorama.screen_of(player.pos + Vector2.from_angle(aa) * rim_r, 0.11 + 0.035 * float(j)))
			var tone: Color = aqua if j == 0 else (cream if j == 1 else brass)
			draw_polyline(rim, _alpha(tone, (0.32 + 0.22 * k) * (1.0 - 0.18 * float(j))), 2.1, true)
	# 停格石台、回环刻轮与回刻的护盾现在都由 diorama.gd 的真实 3D 模型绘制。
	# Three small beat marks orbit above each marked target.
	for e in enemies:
		if bool(e.get("dead", false)):
			continue
		var mk: int = int(e.get("hk_marks", 0))
		if mk <= 0:
			continue
		var top: Vector2 = diorama.screen_of(e.pos, maxf(0.6, float(e.radius) * 0.016 * 2.35 + 0.15))
		for j in range(mk):
			var pos: Vector2 = top + Vector2((float(j) - 1.0) * 11.0, -6.0 - sin(anim_time * 3.0 + float(j)) * 2.0)
			draw_circle(pos, 4.2, _alpha(D.GOLD, 0.18))
			draw_arc(pos, 3.0, 0.0, TAU, 14, _alpha(D.GOLD.lightened(0.24), 0.98 if j < mk else 0.35), 1.8, true)
			draw_circle(pos + Vector2.from_angle(-anim_time * 2.2) * 1.4, 1.1, _alpha(D.CREAM, 0.86))
func _draw_weapon_fx_3d() -> void:
	# Each actor's signature weapon has its own silhouette instead of sharing
	# one generic glowing pellet. These are projected from the same 3D points
	# the projectiles actually travel through.
	for b in p_bullets:
		var vis: String = String(b.get("vis", ""))
		if vis != "wave" and vis != "silkline" and vis != "cubebolt" and vis != "note":
			continue
		var bpos: Vector2 = b.pos
		var ang: float = float(b.rot)
		var dir := Vector2.from_angle(ang)
		var col: Color = b.get("color", D.GOLD)
		var fade: float = clampf(float(b.life) * 4.0, 0.0, 1.0)
		if vis == "wave":
			var wrad: float = maxf(35.0, float(b.radius) * 2.45)
			for ring_i in range(4):
				var rr: float = wrad * (0.56 + 0.23 * float(ring_i)) + sin(float(b.age) * 30.0 + float(ring_i) * 1.4) * 2.6
				var arcpts := PackedVector2Array()
				for j in range(17):
					var aa: float = ang - 0.64 + 1.28 * float(j) / 16.0
					arcpts.append(diorama.screen_of(bpos + Vector2.from_angle(aa) * rr - dir * (8.0 - float(ring_i) * 4.0), 0.18))
				draw_polyline(arcpts, _alpha(col, (0.26 + float(ring_i) * 0.18) * fade), 2.2 + float(ring_i) * 1.05, true)
			# a short core ripple drifting behind the main crest
			var cpt: Vector2 = diorama.screen_of(bpos - dir * 16.0, 0.18)
			draw_arc(cpt, 10.0 + sin(float(b.age) * 34.0) * 2.5, ang + PI - 0.68, ang + PI + 0.68, 12, _alpha(D.CREAM, 0.56 * fade), 2.4, true)
		elif vis == "silkline":
			var h: Vector2 = diorama.screen_of(bpos, 0.22)
			var t: Vector2 = diorama.screen_of(bpos - dir * 52.0, 0.2)
			draw_line(t, h, _alpha(col, 0.15 * fade), 8.0, true)
			draw_line(t, h, _alpha(col, 0.96 * fade), 2.8, true)
			draw_line(t + Vector2(0.0, 1.0), h + Vector2(0.0, 1.0), _alpha(D.CREAM, 0.72 * fade), 1.1, true)
			draw_circle(h, 2.8, _alpha(D.CREAM, fade))
		elif vis == "cubebolt":
			var c: Vector2 = diorama.screen_of(bpos, 0.2 + sin(float(b.age) * 12.0) * 0.025)
			var side := Vector2(-dir.y, dir.x)
			var ht := 13.0
			var pts := PackedVector2Array([c + dir * ht + side * ht, c + dir * ht - side * ht, c - dir * ht - side * ht, c - dir * ht + side * ht])
			draw_circle(c, 21.0, _alpha(col, 0.15 * fade))
			draw_colored_polygon(pts, col.lightened(0.14))
			var cl := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
			draw_polyline(cl, D.CREAM.darkened(0.12), 2.0, true)
			draw_line(c - side * 5.0, c + side * 5.0, _alpha(Color("#8d652d"), 0.8), 2.0, true)
			draw_line(c - dir * 5.0, c + dir * 5.0, _alpha(D.CREAM, 0.7), 1.8, true)
			draw_circle(c + dir * ht * 0.46 + side * ht * 0.22, 2.4, _alpha(D.CREAM, 0.95))
		elif vis == "note":
			var c2: Vector2 = diorama.screen_of(bpos, 0.29)
			var big: bool = String(b.get("kind", "")) == "note_core"
			var ns: float = 1.72 if big else 1.18
			draw_circle(c2, 18.0 if big else 10.0, _alpha(col, (0.16 if big else 0.1) * fade))
			draw_set_transform(c2, ang, Vector2(ns, ns))
			# dark under-stroke keeps the little note readable over bright sparks
			draw_circle(Vector2(-6.0, 8.0), 8.5, Color(0.08, 0.06, 0.11, 0.7))
			draw_circle(Vector2(-6.0, 8.0), 7.2, col.lightened(0.12))
			draw_circle(Vector2(-7.6, 7.0), 2.7, _alpha(D.CREAM, 0.86))
			draw_line(Vector2(0.4, 6.0), Vector2(0.4, -18.0), col.lightened(0.15), 3.4, true)
			draw_line(Vector2(0.4, -18.0), Vector2(15.0, -12.5), col.lightened(0.15), 3.4, true)
			draw_line(Vector2(15.0, -12.5), Vector2(15.0, -3.2), col.lightened(0.15), 3.4, true)
			draw_circle(Vector2(15.0, -3.2), 2.4, col.lightened(0.25))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_jingzhe_fx() -> void:
	var c: Dictionary = _actor_def("jingzhe")
	var cyan: Color = D.GUILE_COLOR
	if _is_actor("jingzhe"):
		var tempest: float = float(player.get("tempest_t", 0.0))
		if tempest > 0.0:
			var fade: float = clampf(tempest / 0.35, 0.0, 1.0)
			var spin: float = anim_time * 1.1
			var origin: Vector2 = player.pos
			draw_circle(diorama.screen_of(origin, 0.045), 88.0 * fade, Color(0.18, 0.52, 0.9, 0.055 * fade))
			draw_polyline(_ring3(origin, 300.0, 56, 0.06), _alpha(cyan, 0.52 * fade), 2.4, true)
			draw_polyline(_ring3(origin, 286.0, 56, 0.055), _alpha(c.accent, 0.28 * fade), 1.2, true)
			for j in range(18):
				var tick: float = spin * (1.0 if j % 2 == 0 else -0.6) + float(j) * TAU / 18.0
				var inner: Vector2 = origin + Vector2.from_angle(tick) * (282.0 if j % 2 == 0 else 290.0)
				var outer: Vector2 = origin + Vector2.from_angle(tick + 0.016) * 308.0
				draw_line(diorama.screen_of(inner, 0.06), diorama.screen_of(outer, 0.09), _alpha(c.accent, 0.72 * fade), 1.8, true)
			# A drifting little thundercloud follows the caller.
			var cloud: Vector2 = diorama.screen_of(origin, 2.22)
			var drift: Vector2 = Vector2(sin(anim_time * 2.0) * 4.0, sin(anim_time * 3.7) * 2.0)
			for j in range(4):
				var puff: Vector2 = cloud + drift + Vector2((float(j) - 1.5) * 17.0, sin(anim_time * 3.1 + float(j) * 1.8) * 3.0)
				draw_circle(puff, 16.0 - absf(float(j) - 1.5) * 2.6, Color(0.055, 0.10, 0.19, 0.66 * fade))
				draw_arc(puff, 14.0, PI * 1.1, PI * 1.85, 10, _alpha(cyan, 0.34 * fade), 1.2, true)
			if fposmod(anim_time, 0.72) < 0.14:
				draw_line(cloud + Vector2(25.0, 13.0) + drift, cloud + Vector2(12.0, 30.0), _alpha(c.accent, 0.75 * fade), 1.6, true)
				draw_line(cloud + Vector2(12.0, 30.0), cloud + Vector2(25.0, 31.0), _alpha(D.CREAM, 0.65 * fade), 1.2, true)
	# A living spinning bolt for every plain and threshold-return stroke.
	for b in p_bullets:
		if b.kind != "shuriken":
			continue
		var center: Vector2 = diorama.screen_of(b.pos, 0.25)
		var dir: Vector2 = b.vel.normalized()
		var side: Vector2 = Vector2(-dir.y, dir.x)
		for j in range(1, 5):
			var trail: Vector2 = center - dir * float(j) * 11.0 + side * sin(anim_time * 42.0 + float(j) * 1.7) * float(j) * 2.5
			var trail_prev: Vector2 = center - dir * float(j - 1) * 11.0 + side * sin(anim_time * 42.0 + float(j - 1) * 1.7) * float(j - 1) * 2.5
			draw_line(trail, trail_prev, _alpha(cyan.lightened(0.2), 0.58 - 0.1 * float(j)), 2.3 - 0.25 * float(j), true)
		draw_circle(center, 25.0, Color(0.35, 0.77, 1.0, 0.10))
		draw_circle(center, 16.0, Color(0.45, 0.81, 1.0, 0.13))
		var star := PackedVector2Array()
		for j in range(8):
			var a: float = float(b.rot) + float(j) * PI * 0.25
			var rad: float = 23.0 if j % 2 == 0 else 8.0
			star.append(center + Vector2.from_angle(a) * rad)
		star.append(star[0])
		draw_colored_polygon(star, _alpha(c.accent.lightened(0.32), 0.95))
		draw_polyline(star, _alpha(D.CREAM, 0.95), 1.6, true)
		draw_line(center, center + Vector2.from_angle(float(b.rot)) * 16.0, _alpha(D.CREAM, 0.72), 1.6, true)
		draw_circle(center, 3.2, D.CREAM)
		draw_arc(center, 28.0, float(b.rot), float(b.rot) + PI * 1.35, 18, _alpha(cyan, 0.92), 2.1, true)
		draw_arc(center, 19.0, float(b.rot) + PI, float(b.rot) + PI * 1.6, 12, _alpha(D.CREAM, 0.6), 1.2, true)
	# Three 雷签 on an enemy detonate into a close-range thunderclap.
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		var marks: int = int(e.get("storm_marks", 0))
		if marks <= 0:
			continue
		var top: Vector2 = diorama.screen_of(e.pos, maxf(0.56, float(e.radius) * 0.016 * 2.35 + 0.1))
		var lift: float = top.y - 9.0 + sin(anim_time * 5.0 + e.pos.x * 0.02) * 2.0
		var ring_alpha: float = 0.38 + 0.16 * sin(anim_time * 7.0 + e.pos.y * 0.02)
		draw_polyline(_ring3(e.pos, float(e.radius) + 15.0, 26, 0.06), _alpha(cyan, ring_alpha), 1.7, true)
		for j in range(3):
			var diamond := PackedVector2Array()
			var pc := Vector2(top.x + float(j - 1) * 10.5, lift)
			for corner in [Vector2(0, -4.4), Vector2(4.2, 0), Vector2(0, 4.4), Vector2(-4.2, 0)]:
				diamond.append(pc + corner)
			diamond.append(diamond[0])
			if j < marks:
				draw_colored_polygon(diamond, _alpha(c.accent if j < marks - 1 else D.CREAM, 0.98))
				draw_polyline(diamond, D.CREAM, 1.1, true)
			else:
				draw_polyline(diamond, _alpha(cyan, 0.52), 1.1, true)


func _draw_confetti_rain_3d(z: Dictionary) -> void:
	var pos: Vector2 = z.pos
	var radius: float = z.radius
	var col: Color = z.color
	var spin: float = float(z.get("spin", 0.0))
	var fade: float = clampf(float(z.life) * 3.2, 0.0, 1.0) * clampf(spin * 9.0, 0.0, 1.0)
	if fade <= 0.01:
		return
	# A little constellation of spotlights on the boards: the footprint
	# stays legible against the parquet, without a solid bright disc.
	var floor_glow := _ring3(pos, radius, 44, 0.058)
	draw_colored_polygon(floor_glow, _alpha(col, 0.075 * fade))
	draw_polyline(floor_glow, _alpha(D.CREAM, 0.46 * fade), 2.1, true)
	draw_polyline(_ring3(pos, radius * 0.73, 36, 0.065), _alpha(col.lightened(0.2), 0.58 * fade), 1.8, true)
	for j in range(4):
		var a0: float = spin * 0.85 + float(j) * PI * 0.5
		var arc := PackedVector2Array()
		for k in range(13):
			arc.append(diorama.screen_of(pos + Vector2.from_angle(a0 + float(k) * 0.105) * radius * 0.86, 0.08))
		draw_polyline(arc, _alpha(D.GUILE_COLOR.lightened(0.22), 0.78 * fade), 2.2, true)
		var end_w: Vector2 = pos + Vector2.from_angle(a0 + 1.26) * radius * 0.86
		var star_end: Vector2 = diorama.screen_of(end_w, 0.11)
		draw_circle(star_end, 3.2, _alpha(D.CREAM, 0.86 * fade))
	# Stage light from above: two thin translucent beams cross in the middle.
	var beams := [Vector2(-46.0, -9.0), Vector2(48.0, 12.0)]
	for b in beams:
		var top_pt: Vector2 = diorama.screen_of(pos + b, 2.7)
		var foot_pt: Vector2 = diorama.screen_of(pos + b * 0.22, 0.08)
		draw_line(top_pt, foot_pt, _alpha(col.lightened(0.24), 0.085 * fade), 15.0, true)
		draw_line(top_pt, foot_pt, _alpha(D.CREAM, 0.12 * fade), 2.0, true)
	# Falling paper petals and confetti: each one is a tiny four-corner leaf
	# tumbling down a slightly different lane.
	var tones: Array[Color] = [D.CREAM, D.GOLD, col, D.GUILE_COLOR.lightened(0.2), D.ROSE.lightened(0.12)]
	for k in range(54):
		var lane: float = float((k * 37 + 13) % 101) / 100.0
		var seed_b: float = float((k * 59 + 7) % 89) / 88.0
		var local: Vector2 = Vector2.from_angle(float(k) * 2.399 + seed_b * 1.7) * radius * (0.1 + 0.84 * sqrt(seed_b))
		var fall: float = fposmod(spin * (0.63 + lane * 0.56) + float(k) * 0.317, 1.0)
		var high: Vector2 = diorama.screen_of(pos + local, 0.1 + (1.0 - fall) * 2.68)
		var ground: Vector2 = diorama.screen_of(pos + local, 0.075)
		var tone: Color = tones[(k + int(spin * 2.3)) % tones.size()]
		var size_x: float = 4.1 + lane * 2.6
		var size_y: float = 1.55 + seed_b * 1.15
		var ang: float = float(k) * 0.91 + spin * (1.8 + lane * 2.3)
		var u: Vector2 = Vector2.from_angle(ang)
		var v: Vector2 = Vector2(-u.y, u.x)
		var taper: Vector2 = u * (0.65 + 0.35 * absf(sin(ang * 1.15)))
		var leaf := PackedVector2Array([
			high - taper * size_x,
			high + v * size_y,
			high + taper * size_x,
			high - v * size_y,
			high - taper * size_x,
		])
		var leaf_alpha: float = (1.0 - fall * 0.18) * fade
		draw_line(high - u * size_x * 0.4, high - u * size_x * 3.3, _alpha(tone, 0.19 * leaf_alpha), 1.2, true)
		draw_colored_polygon(leaf, _alpha(tone, 0.94 * leaf_alpha))
		draw_polyline(leaf, _alpha(D.CREAM, 0.56 * leaf_alpha), 0.9, true)
		draw_line(high - u * size_x * 0.58, high + u * size_x * 0.58, _alpha(col.darkened(0.25), 0.42 * leaf_alpha), 0.8, true)
		# The first instant of landing leaves a small expanding ripple.
		if fall > 0.86:
			var hit_k: float = (fall - 0.86) / 0.14
			draw_arc(ground, 2.0 + hit_k * 6.0, 0.0, TAU, 12, _alpha(tone, (1.0 - hit_k) * 0.64 * fade), 1.2, true)
	for k in range(14):
		var g2: float = fposmod(spin * 1.25 + float(k) * 0.137, 1.0)
		var gp: Vector2 = pos + Vector2.from_angle(float(k) * 2.71 + g2 * 1.9) * radius * (0.25 + 0.65 * fposmod(g2 * 2.7, 1.0))
		draw_circle(diorama.screen_of(gp, 0.08 + 0.05 * float(k % 3)), 1.5 + 2.6 * g2, _alpha(tones[k % tones.size()], (1.0 - g2) * 0.58 * fade))


func _draw_feiling_fx() -> void:
	if not _is_actor("feiling"):
		return
	_draw_feiling_bullets_3d()
	var rose: Color = D.ROSE.lightened(0.12)
	var gold: Color = D.GOLD
	var rain: Color = D.GUILE_COLOR.lightened(0.2)
	# The reticle "baton" marks the last target of the first hit; it turns
	# while the attack sequence is alive so the ricochet has a readable origin.
	var target_uid: int = int(player.get("curtain_last_uid", -1))
	if target_uid >= 0:
		for e in enemies:
			if e.dead or e.hp <= 0.0 or int(e.uid) != target_uid:
				continue
			var target_top: Vector2 = diorama.screen_of(e.pos, maxf(0.6, float(e.radius) * 0.016 * 2.35 + 0.14))
			var turn: float = anim_time * 1.8
			for j in range(3):
				var aa: float = turn + float(j) * TAU / 3.0
				draw_arc(target_top, 15.0 + float(j) * 1.7, aa, aa + 1.35, 12, _alpha(gold, 0.82 - 0.15 * float(j)), 2.0, true)
				draw_line(target_top + Vector2.from_angle(aa + 1.35) * (17.0 + float(j) * 1.7), target_top + Vector2.from_angle(aa + 1.35) * (23.0 + float(j) * 1.7), _alpha(D.CREAM, 0.8), 1.7, true)
			for j in range(4):
				var kr: Vector2 = target_top + Vector2.from_angle(turn * 1.4 + float(j) * PI * 0.5) * 23.0
				draw_circle(kr, 2.2, _alpha(rose, 0.9))
	# Curtain-call fusillade: a spreading cone of tiny pinpoint lights on the
	# boards, three breathing trace lines, and a circular countdown at the feet.
	var ft: float = float(player.get("fusillade_t", 0.0))
	if ft > 0.0:
		var aim: Vector2 = player.get("fusillade_aim", player.facing)
		if aim.length_squared() < 0.01:
			aim = Vector2.RIGHT
		aim = aim.normalized()
		var full: float = maxf(0.1, float(player.get("fusillade_duration", 2.0)))
		var prog: float = clampf(1.0 - ft / full, 0.0, 1.0)
		var spread: float = lerpf(0.175, 0.335, prog)
		var reach: float = 505.0
		var ap: Vector2 = diorama.screen_of(player.pos, 0.045)
		var left: Vector2 = diorama.screen_of(player.pos + aim.rotated(-spread) * reach, 0.055)
		var right: Vector2 = diorama.screen_of(player.pos + aim.rotated(spread) * reach, 0.055)
		var end_c: Vector2 = diorama.screen_of(player.pos + aim * reach, 0.06)
		draw_polyline(PackedVector2Array([ap, left]), _alpha(gold, 0.28), 1.5, true)
		draw_polyline(PackedVector2Array([ap, right]), _alpha(gold, 0.28), 1.5, true)
		draw_polyline(PackedVector2Array([left, end_c, right]), _alpha(rose, 0.22), 1.2, true)
		for j in range(5):
			var lane_t: float = absf(float(j - 2)) / 2.0
			var lane_a: float = aim.angle() + (float(j - 2) * 0.5) * spread
			var pulse: Vector2 = player.pos + Vector2.from_angle(lane_a) * reach * fposmod(anim_time * 1.35 + float(j) * 0.217, 1.0)
			draw_circle(diorama.screen_of(pulse, 0.12), 3.0, _alpha(rose if j % 2 == 0 else gold, 0.72))
			draw_polyline(_ring3(player.pos + Vector2.from_angle(lane_a) * reach * (0.2 + 0.73 * prog), 12.0, 16, 0.06), _alpha(D.CREAM, (1.0 - lane_t) * 0.22), 1.2, true)
		var muzzle_w: Vector2 = player.pos + aim * 29.0
		var muzzle_s: Vector2 = diorama.screen_of(muzzle_w, 0.34)
		var star_radius: float = 13.0 + 3.0 * sin(anim_time * 27.0)
		for j in range(8):
			var ma: float = float(j) * PI * 0.25 + anim_time * 2.8
			var rr: float = star_radius if j % 2 == 0 else star_radius * 0.46
			draw_line(muzzle_s, muzzle_s + Vector2.from_angle(ma) * rr, _alpha(D.CREAM if j % 2 == 0 else rose, 0.86), 1.8, true)
		draw_circle(muzzle_s, 5.4, _alpha(D.CREAM, 0.95))
		draw_circle(muzzle_s, 9.0, _alpha(gold, 0.2))
		var foot_s: Vector2 = diorama.screen_of(player.pos, 0.17)
		draw_arc(foot_s, 39.0, -PI * 0.5, -PI * 0.5 + TAU, 44, _alpha(D.CREAM, 0.18), 2.0, true)
		draw_arc(foot_s, 39.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 40, _alpha(gold, 0.9), 3.2, true)
		draw_circle(foot_s + Vector2.from_angle(-PI * 0.5 + TAU * prog) * 39.0, 3.0, D.CREAM)
	# Decorative, short-lived music-hall notes peeling off the twin pistols'
	# afterimages. They are tied to the attack sequence so idle is quiet.
	if float(player.get("attack_cd", 0.0)) > 0.0 and _is_actor("feiling"):
		var a = float(player.get("attack_seq", 0)) * 0.19 + anim_time
		var hand_l: Vector2 = diorama.screen_of(player.pos + player.facing.rotated(0.42) * 23.0, 0.42)
		var hand_r: Vector2 = diorama.screen_of(player.pos + player.facing.rotated(-0.42) * 23.0, 0.42)
		for j in range(2):
			var off: Vector2 = Vector2(sin(a * 3.0 + float(j)) * 5.0, -9.0 - float(j) * 8.0 - absf(sin(a * 5.0 + float(j) * 1.6)) * 5.0)
			var p: Vector2 = (hand_l if j == 0 else hand_r) + off
			draw_arc(p + Vector2(0.0, 3.0), 3.0, 0.0, PI * 1.12, 12, _alpha(gold if j == 0 else rose, 0.55), 1.4, true)
			draw_line(p + Vector2(3.0, 3.0), p + Vector2(3.0, -4.0), _alpha(D.CREAM, 0.52), 1.3, true)


func _draw_feiling_bullets_3d() -> void:
	# The fifth act's lead projectiles are not plain orbs: every twin shot and
	# ricochet is a folded four-petal firework with a satin ribbon behind it,
	# while the curtain-call rain is made of tiny rose and gold rose petals.
	for b in p_bullets:
		var vis: String = String(b.get("vis", ""))
		if vis != "salute" and vis != "salute_final" and vis != "petal":
			continue
		var center: Vector2 = diorama.screen_of(b.pos, 0.27)
		var ang: float = float(b.rot)
		var dir: Vector2 = Vector2.from_angle(ang)
		var col: Color = b.color
		var radius: float = float(b.radius)
		if vis == "salute" or vis == "salute_final":
			var finale: bool = vis == "salute_final"
			var rr: float = maxf(10.0, radius * 0.92)
			if finale:
				rr *= 1.36
			elif String(b.get("kind", "")) == "duet":
				rr *= 1.18
			# A ribbon of fading silk and little drifting sequins.
			for j in range(6):
				var drift: float = float(j) / 6.0
				var behind: Vector2 = center - dir * rr * (0.7 + float(j) * 1.02)
				draw_circle(behind, rr * 0.24 * (1.0 - drift), _alpha(col.lightened(0.28), 0.38 * (1.0 - drift)))
				if j % 2 == 0:
					var side: Vector2 = Vector2(-dir.y, dir.x)
					var sequin: Vector2 = behind + side * sin(anim_time * 31.0 + float(j) * 1.9) * rr * 0.5 * drift
					draw_circle(sequin, maxf(1.2, rr * 0.095 * (1.0 - drift * 0.6)), _alpha(D.CREAM, 0.76 - 0.5 * drift))
			draw_circle(center, rr * 1.92, Color(col.r, col.g, col.b, 0.065))
			draw_circle(center, rr * 1.28, Color(col.r, col.g, col.b, 0.13))
			# Four large outer petals, then a counter-rotated inner blossom.
			for j in range(4):
				var axis: Vector2 = Vector2.from_angle(ang + float(j) * PI * 0.5)
				var ortho: Vector2 = Vector2(-axis.y, axis.x)
				var petal_long: float = rr * (1.52 if j % 2 == 0 else 1.22)
				var petal_wide: float = rr * (0.53 if j % 2 == 0 else 0.4)
				var petal: PackedVector2Array = PackedVector2Array([
					center + axis * rr * 0.16,
					center + axis * petal_long * 0.55 + ortho * petal_wide,
					center + axis * petal_long,
					center + axis * petal_long * 0.55 - ortho * petal_wide,
				])
				var coat: Color = col.lightened(0.26) if (j % 2 == 0 and not finale) else D.CREAM
				draw_colored_polygon(petal, _alpha(coat, 0.96))
				var outline: PackedVector2Array = petal.duplicate()
				outline.append(petal[0])
				draw_polyline(outline, _alpha(D.CREAM if not finale else D.GOLD, 0.82), 1.5, true)
			for j in range(4):
				var axis2: Vector2 = Vector2.from_angle(ang + PI * 0.25 + float(j) * PI * 0.5)
				var ortho2: Vector2 = Vector2(-axis2.y, axis2.x)
				var inner: PackedVector2Array = PackedVector2Array([
					center,
					center + axis2 * rr * 0.56 + ortho2 * rr * 0.18,
					center + axis2 * rr * 0.78,
					center + axis2 * rr * 0.56 - ortho2 * rr * 0.18,
				])
				draw_colored_polygon(inner, _alpha(D.GOLD if j % 2 == 0 else col, 0.92))
			draw_circle(center, rr * 0.27, D.CREAM)
			draw_circle(center, rr * 0.13, col.lightened(0.24))
			if finale:
				draw_arc(center, rr * 1.58, ang - 0.7, ang + PI * 1.4, 24, _alpha(D.CREAM, 0.62), 2.0, true)
		else:
			# Each droplet of 满台彩雨 is a slender falling rose petal rather
			# than a neon dot. It stretches along its current velocity.
			var pr: float = maxf(4.5, radius)
			var petal_len: float = pr * 1.9 + 4.0
			var petal_wide: float = pr * 0.84
			var perp: Vector2 = Vector2(-dir.y, dir.x)
			draw_circle(center, petal_len * 1.55, Color(col.r, col.g, col.b, 0.085))
			for j in range(4):
				var ghost: Vector2 = center - dir * (petal_len * 0.6 + float(j) * petal_len * 0.62)
				draw_circle(ghost, maxf(1.2, petal_wide * (0.42 - float(j) * 0.075)), _alpha(col.lightened(0.24), 0.5 - float(j) * 0.1))
			var leaf: PackedVector2Array = PackedVector2Array([
				center - dir * petal_len * 0.92,
				center + dir * petal_len * 0.12 + perp * petal_wide,
				center + dir * petal_len,
				center + dir * petal_len * 0.12 - perp * petal_wide,
			])
			draw_colored_polygon(leaf, _alpha(col.lightened(0.3), 0.96))
			var leaf_edge: PackedVector2Array = leaf.duplicate()
			leaf_edge.append(leaf[0])
			draw_polyline(leaf_edge, _alpha(D.CREAM, 0.88), 1.25, true)
			draw_line(center - dir * petal_len * 0.72, center + dir * petal_len * 0.78, _alpha(D.CREAM, 0.68), 1.05, true)
			draw_circle(center + dir * petal_len * 0.12, petal_wide * 0.3, _alpha(D.CREAM, 0.58))


func _draw_flair_3d(fl: Dictionary) -> void:
	var k = 1.0 - clampf(float(fl.life) / maxf(float(fl.max_life), 0.001), 0.0, 1.0)
	var col: Color = fl.color
	var ang: float = fl.ang
	var r: float = fl.radius
	var c: Vector2 = fl.pos
	var dir = Vector2.from_angle(ang)
	var perp = Vector2(-dir.y, dir.x)
	match String(fl.kind):
		"drum":
			for j in range(3):
				var t = clampf(k * 1.25 - 0.12 * j, 0.0, 1.0)
				if t <= 0.0:
					continue
				var rad = r * (0.38 + 0.67 * t) * (1.0 - 0.08 * j)
				draw_polyline(_ring3(c, rad, 40, 0.05 + 0.018 * j),
					_alpha(col, (1.0 - t) * (0.9 - 0.16 * j)), 3.6 - 0.7 * j, true)
			if k < 0.86:
				for j in range(12):
					var a = ang + float(j) * TAU / 12.0
					var p0 = c + Vector2.from_angle(a) * r * (0.64 + 0.38 * k)
					var p1 = c + Vector2.from_angle(a) * r * (0.77 + 0.38 * k)
					draw_line(diorama.screen_of(p0, 0.08), diorama.screen_of(p1, 0.08),
						_alpha(D.CREAM, (1.0 - k) * 0.8), 1.8, true)
		"jz_wake_pulse", "jz_cloud_tick":
			var jr: float = r * (0.98 + 0.15 * k)
			draw_polyline(_ring3(c, jr, 38, 0.065), _alpha(col.lightened(0.15), (1.0 - k) * 0.82), 2.4, true)
			draw_polyline(_ring3(c, jr * 0.74, 30, 0.08), _alpha(D.CREAM, (1.0 - k) * 0.38), 1.4, true)
			for j in range(5):
				var ja: float = ang + float(j) * TAU / 5.0
				var jp: Vector2 = c + Vector2.from_angle(ja) * r * (0.28 + 0.56 * k)
				draw_circle(diorama.screen_of(jp, 0.1), maxf(1.4, 3.6 * (1.0 - k)), _alpha(D.CREAM, (1.0 - k) * 0.8))
		"twin_finale_boom":
			for j in range(8):
				var fa: float = ang + float(j) * TAU / 8.0
				var f0: float = r * (0.24 + 0.45 * k)
				var f1: float = r * (0.44 + 0.58 * k)
				draw_line(diorama.screen_of(c + Vector2.from_angle(fa) * f0, 0.08),
					diorama.screen_of(c + Vector2.from_angle(fa) * f1, 0.08),
					_alpha(col, (1.0 - k) * 0.9), 3.0, true)
			draw_polyline(_ring3(c, r * (0.4 + 0.55 * k), 40, 0.07), _alpha(D.GOLD, (1.0 - k) * 0.8), 2.5, true)
		"snare_weave":
			_draw_web_3d(c, r * (0.35 + 0.65 * minf(1.0, k * 3.0)), col, (1.0 - k) * 0.85, k * 2.0)
		"trap_burst":
			var rr = r * (0.32 + 0.68 * k)
			for j in range(4):
				var a0 = PI * 0.25 + float(j) * PI * 0.5
				draw_line(diorama.screen_of(c + Vector2.from_angle(a0) * rr, 0.1),
					diorama.screen_of(c + Vector2.from_angle(a0 + PI * 0.5) * rr, 0.1),
					_alpha(col, (1.0 - k) * 0.9), 3.0, true)
			for j in range(10):
				var a1 = float(j) * TAU / 10.0 + 0.2
				draw_line(diorama.screen_of(c + Vector2.from_angle(a1) * r * 0.32, 0.08),
					diorama.screen_of(c + Vector2.from_angle(a1 + 0.07) * r * (0.58 + 0.4 * k), 0.08),
					_alpha(col.lightened(0.18), (1.0 - k) * 0.8), 2.3, true)
		"jeer":
			for j in range(3):
				var rad = r * (0.5 + 0.17 * j + 0.3 * k)
				for side in [-1.0, 1.0]:
					draw_line(diorama.screen_of(c + dir * rad + perp * side * 5.0, 0.08),
						diorama.screen_of(c + dir * (rad + 11.0) + perp * side * 13.0, 0.08),
						_alpha(col, (1.0 - k) * (0.85 - 0.12 * j)), 2.2, true)
		"puppet":
			for j in range(-1, 2):
				var off = float(j) * r * 0.36
				draw_line(diorama.screen_of(c + perp * off * 0.35 - dir * r * 0.42, 0.2),
					diorama.screen_of(c + perp * off + dir * r * (0.5 + 0.42 * k), 0.2),
					_alpha(col.lightened(0.18), (1.0 - k) * 0.8), 1.5, true)
				draw_line(diorama.screen_of(c + perp * off + dir * r * (0.5 + 0.42 * k) - perp * 8.0, 0.2),
					diorama.screen_of(c + perp * off + dir * r * (0.5 + 0.42 * k) + perp * 8.0, 0.2),
					_alpha(D.CREAM, (1.0 - k) * 0.65), 1.2, true)
		"lantern":
			for j in range(5):
				var a2 = ang + (float(j) - 2.0) * 0.34 + sin(k * 5.0 + float(j)) * 0.12
				var p = c + Vector2.from_angle(a2) * r * (0.55 + 0.3 * k + 0.08 * sin(float(j) * 2.3))
				draw_circle(diorama.screen_of(p, 0.3 + 0.04 * sin(float(j))), maxf(2.2, 3.6 * (1.0 - k) + 1.2),
					_alpha(col.lightened(0.14 + 0.08 * sin(float(j))), (1.0 - k) * 0.9))
			var arc_pts = PackedVector2Array()
			for j in range(13):
				var aa = ang - 0.7 + 1.4 * float(j) / 12.0
				arc_pts.append(diorama.screen_of(c + Vector2.from_angle(aa) * r * (0.35 + 0.45 * k), 0.06))
			draw_polyline(arc_pts, _alpha(col, (1.0 - k) * 0.55), 1.6, true)
		"bell":
			for j in range(3):
				var rad2 = r * (0.32 + 0.25 * j + 0.62 * k)
				var pts = PackedVector2Array()
				for s in range(19):
					var aa2 = ang - 0.84 + 1.68 * float(s) / 18.0
					pts.append(diorama.screen_of(c + Vector2.from_angle(aa2) * rad2, 0.08 + 0.022 * j))
				draw_polyline(pts, _alpha(col, (1.0 - k) * (0.9 - 0.16 * j)), 2.9 - 0.45 * j, true)
		"curtain":
			for j in range(3):
				var pts2 = PackedVector2Array()
				for s in range(17):
					var t2 = float(s) / 16.0
					var lat = sin(t2 * PI) * sin(t2 * PI * (2.0 + 0.3 * j) + k * 4.2) * r * 0.24
					pts2.append(diorama.screen_of(c + dir * r * t2 + perp * lat, 0.1 + 0.03 * j))
				draw_polyline(pts2, _alpha(col, (1.0 - k) * (0.86 - 0.14 * j)), 3.5 - 0.45 * j, true)
		"choir":
			for j in range(3):
				var base = ang + k * 2.1 + float(j) * TAU / 3.0
				for m in range(2):
					var rad3 = r * (0.55 + 0.13 * m + 0.3 * k)
					var pts3 = PackedVector2Array()
					for s in range(11):
						var aa3 = base + 0.07 * m + 0.72 * float(s) / 10.0
						pts3.append(diorama.screen_of(c + Vector2.from_angle(aa3) * rad3, 0.07 + 0.025 * m))
					draw_polyline(pts3, _alpha(col, (1.0 - k) * (0.82 - 0.18 * m)), 2.6 - 0.45 * m, true)
				var tip2 = c + Vector2.from_angle(base + 0.75) * r * (0.55 + 0.3 * k)
				draw_circle(diorama.screen_of(tip2, 0.11), 2.6 * (1.0 - k) + 0.8, _alpha(col.lightened(0.22), (1.0 - k) * 0.9))
		"clock":
			for j in range(16):
				var a3 = float(j) * TAU / 16.0
				var r_in = 0.86 if j % 4 == 0 else 0.91
				draw_line(diorama.screen_of(c + Vector2.from_angle(a3) * r * r_in, 0.07),
					diorama.screen_of(c + Vector2.from_angle(a3) * r, 0.07), _alpha(col, 0.48 + 0.3 * k), 1.6, true)
			draw_polyline(_ring3(c, r, 36, 0.06), _alpha(col, 0.6), 2.0, true)
			draw_polyline(_ring3(c, r * (0.16 + 0.42 * k), 24, 0.065), _alpha(col.lightened(0.25), (1.0 - k) * 0.8), 2.6, true)
			draw_line(diorama.screen_of(c, 0.09), diorama.screen_of(c + Vector2.from_angle(ang) * r * 0.78, 0.09),
				_alpha(col.lightened(0.25), 0.88), 2.4, true)
			draw_line(diorama.screen_of(c, 0.095), diorama.screen_of(c + Vector2.from_angle(ang + PI * 0.5 + k * 1.5) * r * 0.55, 0.095),
				_alpha(D.CREAM, 0.7), 1.8, true)
		"finale":
			for j in range(2):
				var rad4 = r * (0.32 + 0.74 * k) * (1.0 - 0.24 * j)
				draw_polyline(_ring3(c, rad4, 50, 0.05 + 0.035 * j),
					_alpha(col if j == 0 else D.GOLD.lightened(0.2), (1.0 - k) * (0.92 - 0.25 * j)), 3.4 - 0.6 * j, true)
			for j in range(12):
				var a4 = ang + k * 1.3 + float(j) * TAU / 12.0
				var p2 = c + Vector2.from_angle(a4) * r * (0.56 + 0.34 * k)
				var p3 = c + Vector2.from_angle(a4) * r * (0.69 + 0.39 * k)
				draw_line(diorama.screen_of(p2, 0.08), diorama.screen_of(p3, 0.08),
					_alpha(D.GOLD if j % 2 == 0 else col, (1.0 - k) * 0.9), 2.1, true)
		"needle_fan":
			for j in range(9):
				var aa5 = ang + float(j - 4) * 0.135
				var dd5 = Vector2.from_angle(aa5)
				var len5 = r * (0.26 + 0.74 * k)
				var p4 = c + dd5 * len5
				draw_line(diorama.screen_of(c + dd5 * 15.0, 0.07), diorama.screen_of(p4, 0.07),
					_alpha(col, (1.0 - k) * 0.82), 2.4, true)
				draw_circle(diorama.screen_of(p4, 0.12), 3.6 * (1.0 - k) + 1.2, _alpha(D.CREAM, (1.0 - k) * 0.9))
		"curtain_cut":
			var fade5: float = 1.0 - k
			var top5: Vector2 = c + perp * 22.0
			var bot5: Vector2 = c - perp * 22.0
			var end5: Vector2 = c + dir * r
			draw_polyline(PackedVector2Array([diorama.screen_of(top5, 0.12), diorama.screen_of(end5 + perp * 6.0, 0.12)]), _alpha(col, fade5), 3.0, true)
			draw_polyline(PackedVector2Array([diorama.screen_of(bot5, 0.12), diorama.screen_of(end5 - perp * 6.0, 0.12)]), _alpha(D.CREAM, fade5 * 0.9), 2.0, true)
			for j in range(12):
				var tt5: float = float(j) / 11.0
				var mid5: Vector2 = c + dir * r * tt5
				var spread5: float = 24.0 * (1.0 - tt5 * 0.35)
				draw_line(diorama.screen_of(mid5 + perp * spread5, 0.13), diorama.screen_of(mid5 - perp * spread5, 0.13),
					_alpha(D.CREAM, fade5 * (0.8 - 0.45 * tt5)), 1.5, true)
			draw_circle(diorama.screen_of(end5, 0.13), 5.0 * fade5 + 1.5, _alpha(D.CREAM, fade5))
		"thunder_spark":
			var origin_s: Vector2 = diorama.screen_of(c, 0.2)
			for j in range(5):
				var ray: float = ang + float(j) * TAU / 5.0 + k * 0.6
				var tip: Vector2 = origin_s + Vector2.from_angle(ray) * r * (0.55 + 0.6 * k)
				_draw_screen_bolt(origin_s, tip, ang + float(j) * 2.11, col, (1.0 - k) * 0.86, 1.5)
			draw_circle(origin_s, 5.0 * (1.0 - k) + 2.0, _alpha(D.CREAM, (1.0 - k) * 0.9))
		"storm_mark":
			var mark_col: Color = D.GUILE_COLOR.lightened(0.18)
			var mark_a: float = (1.0 - k) * (1.0 - k)
			draw_polyline(_ring3(c, r * (0.55 + 0.45 * k), 26, 0.09), _alpha(mark_col, mark_a * 0.9), 2.2, true)
			for j in range(4):
				var ma: float = ang + k * 1.2 + float(j) * PI * 0.5
				var m0: Vector2 = diorama.screen_of(c + Vector2.from_angle(ma) * r * (0.55 + 0.45 * k), 0.09)
				var m1: Vector2 = diorama.screen_of(c + Vector2.from_angle(ma + 0.13) * r * (0.8 + 0.25 * k), 0.11)
				draw_line(m0, m1, _alpha(D.CREAM, mark_a), 1.8, true)
		"storm_trail":
			var tail_a: float = 1.0 - k
			var t0: Vector2 = diorama.screen_of(c, 0.19)
			var t1: Vector2 = diorama.screen_of(c + dir * r, 0.2)
			var bolt_seed: float = c.x * 0.017 + anim_time * 97.0
			_draw_screen_bolt(t0, t1, bolt_seed, col, tail_a * 0.92, 2.3)
			var branch_base: Vector2 = t0.lerp(t1, 0.46)
			_draw_screen_bolt(branch_base, branch_base + perp * 21.0 + dir * 16.0, bolt_seed + 4.7, D.GUILE_COLOR.lightened(0.24), tail_a * 0.68, 1.35)
		"storm_bolt":
			var fall_a: float = 1.0 - k
			var top: Vector2 = diorama.screen_of(c + Vector2(-22.0, 8.0), 2.15)
			var foot: Vector2 = diorama.screen_of(c, 0.11)
			var seed_a: float = ang * 4.3 + float(fl.life) * 83.0 + c.x * 0.031
			_draw_screen_bolt(top, foot, seed_a, col, fall_a, 2.8)
			_draw_screen_bolt(top + Vector2(8.0, 0.0), foot + Vector2(10.0, 2.0), seed_a + 2.9, D.GUILE_COLOR.lightened(0.35), fall_a * 0.65, 1.3)
			draw_circle(foot + Vector2(0.0, -7.0), 28.0 * (1.0 - k * 0.55), Color(0.46, 0.8, 1.0, 0.16 * fall_a))
			draw_polyline(_ring3(c, r * (0.55 + 0.55 * k), 30, 0.075), _alpha(D.CREAM, fall_a * 0.9), 2.2, true)
			draw_polyline(_ring3(c, r * (0.42 + 0.5 * k), 30, 0.07), _alpha(col, fall_a * 0.85), 1.7, true)
			for j in range(6):
				var sp: Vector2 = c + Vector2.from_angle(ang + float(j) * TAU / 6.0) * r * (0.72 + 0.55 * k)
				var spl: Vector2 = diorama.screen_of(sp, 0.16)
				draw_circle(spl, 2.5 * fall_a + 0.7, _alpha(D.CREAM, fall_a * 0.92))
		"thunder_burst":
			var burst_a: float = 1.0 - k
			var body: Vector2 = diorama.screen_of(c, 0.13)
			draw_circle(body, r * (0.12 + 0.22 * k), Color(0.25, 0.63, 1.0, 0.16 * burst_a))
			for j in range(7):
				var ba: float = ang + float(j) * TAU / 7.0
				var from_w: Vector2 = c + Vector2.from_angle(ba) * r * 0.1
				var to_w: Vector2 = c + Vector2.from_angle(ba + 0.06 * sin(float(j))) * r * (0.42 + 0.65 * k)
				_draw_screen_bolt(diorama.screen_of(from_w, 0.13), diorama.screen_of(to_w, 0.12), ba * 3.0 + float(fl.life) * 67.0, col if j % 2 == 0 else D.GUILE_COLOR.lightened(0.2), burst_a, 2.5)
			for j in range(12):
				var ex: Vector2 = c + Vector2.from_angle(ang + float(j) * TAU / 12.0 + k) * r * (0.45 + 0.86 * k)
				var exs: Vector2 = diorama.screen_of(ex, 0.16 + 0.04 * float(j % 3))
				draw_circle(exs, 2.8 * burst_a + 0.8, _alpha(D.CREAM, burst_a * 0.9))
			draw_polyline(_ring3(c, r * (0.28 + 0.76 * k), 44, 0.095), _alpha(D.CREAM, burst_a * 0.88), 2.8, true)
			draw_polyline(_ring3(c, r * (0.22 + 0.6 * k), 44, 0.08), _alpha(col, minf(1.0, burst_a * 2.0)), 1.6, true)
		"thunder_ring":
			var ring_a: float = 1.0 - k
			var rr2: float = r * (0.16 + 0.84 * k)
			draw_polyline(_ring3(c, rr2, 70, 0.08), _alpha(col, ring_a * 0.86), 3.0 + 1.6 * k, true)
			draw_polyline(_ring3(c, rr2 * 0.97, 70, 0.075), _alpha(D.CREAM, ring_a * 0.75), 1.3, true)
			for j in range(24):
				var ta: float = float(j) * TAU / 24.0 + ang + k * 0.25
				var pa: Vector2 = c + Vector2.from_angle(ta) * rr2
				var pb: Vector2 = c + Vector2.from_angle(ta + 0.07 * sin(float(j) * 2.3)) * (rr2 + (16.0 if j % 3 == 0 else 8.0))
				draw_line(diorama.screen_of(pa, 0.095), diorama.screen_of(pb, 0.11), _alpha(col if j % 3 == 0 else D.CREAM, ring_a * 0.75), 1.6, true)
		"petal_spark":
			# A tiny paper flower opening over the grateful first target.
			var ps_center: Vector2 = diorama.screen_of(c, 0.27)
			var ps_fade: float = 1.0 - k
			draw_circle(ps_center, r * (0.16 + 0.2 * k), Color(1.0, 0.64, 0.72, 0.11 * ps_fade))
			draw_arc(ps_center, r * (0.25 + 0.63 * k), ang + k * 1.7, ang + k * 1.7 + PI * 1.34, 18, _alpha(D.CREAM, ps_fade * 0.78), 1.8, true)
			for j in range(6):
				var ps_a: float = ang + float(j) * TAU / 6.0 + k * 1.6
				var ps_d: Vector2 = Vector2.from_angle(ps_a)
				var ps_v: Vector2 = Vector2(-ps_d.y, ps_d.x)
				var ps_r: float = r * (0.24 + 0.76 * k) * (1.0 - 0.14 * float(j % 2))
				var ps_tip: Vector2 = diorama.screen_of(c + ps_d * ps_r, 0.27 + 0.035 * float(j % 2))
				var ps_bloom := PackedVector2Array([
					ps_center.lerp(ps_tip, 0.12) + ps_v * 3.0,
					ps_center.lerp(ps_tip, 0.61) + ps_v * (4.7 + 1.7 * float(j % 2)),
					ps_tip,
					ps_center.lerp(ps_tip, 0.61) - ps_v * (4.7 + 1.7 * float(j % 2)),
					ps_center.lerp(ps_tip, 0.12) - ps_v * 3.0,
				])
				draw_colored_polygon(ps_bloom, _alpha(col.lightened(0.24) if j % 2 == 0 else col, ps_fade * 0.88))
				draw_polyline(ps_bloom, _alpha(D.CREAM, ps_fade * 0.86), 1.1, true)
				draw_circle(ps_tip, maxf(0.9, 2.2 * ps_fade), _alpha(D.CREAM, ps_fade))
			draw_circle(ps_center, 3.2 * ps_fade + 0.8, _alpha(D.CREAM, ps_fade * 0.95))
			draw_circle(ps_center, 1.6 * ps_fade + 0.6, _alpha(D.GOLD, ps_fade))


func _draw_cast_preview_3d(color: Color, reach: float, radius: float) -> void:
	var target = _clamped_cursor(reach, 60.0)
	var pulse = 0.65 + 0.22 * sin(anim_time * 4.0)
	draw_polyline(_ring3(target, radius, 36), _alpha(color, 0.55 * pulse), 1.8, true)
	draw_polyline(_ring3(target, radius * 0.55, 24, 0.05), _alpha(color, 0.38 * pulse), 1.4, true)
	draw_line(diorama.screen_of(player.pos, 0.06), diorama.screen_of(target, 0.05), _alpha(color, 0.22), 1.2, true)
	draw_circle(diorama.screen_of(target, 0.06), 3.0, _alpha(color, 0.7))


# ---------- cast art (drawn by the lobby, character select and fallback portraits) ----------
func _draw_character(pos: Vector2, ang: float, ci: int, walk_t: float, flash: float = 0.0, scale: float = 1.0) -> void:
	var c = D.CHARS[ci]
	_draw_shadow(pos, 27.0 * scale, 0.32)
	var bob = sin(walk_t * 2.0) * 1.4 * scale
	draw_set_transform(pos + Vector2(0.0, bob), ang, Vector2(scale, scale))
	match ci:
		0:
			_art_ati(walk_t)
		1:
			_art_white(walk_t)
		2:
			_art_xiang(walk_t)
		3:
			_art_jingzhe(walk_t)
		_:
			_art_feiling(walk_t)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, 26.0, Color(1.0, 0.96, 0.9, minf(0.6, flash * 3.8)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _art_ati(wt: float) -> void:
	var wave = sin(wt * 1.5) * 4.0
	# ribbon tails
	_poly([Vector2(-17, -13), Vector2(-36, -23 + wave), Vector2(-48, -15 + wave), Vector2(-21, -4)], Color("#a63549"))
	_poly([Vector2(-17, 5), Vector2(-38, 10 - wave), Vector2(-45, 23 - wave), Vector2(-20, 16)], Color("#772d43"))
	# arms and drumsticks
	draw_line(Vector2(0, -17), Vector2(15, -26), Color("#f0cba7"), 5.0, true)
	draw_line(Vector2(0, 17), Vector2(15, 26), Color("#f0cba7"), 5.0, true)
	draw_line(Vector2(15, -26), Vector2(22, -30), Color("#f4c574"), 3.2, true)
	draw_line(Vector2(15, 26), Vector2(22, 30), Color("#f4c574"), 3.2, true)
	draw_circle(Vector2(22, -30), 3.1, Color("#f6ca80"))
	draw_circle(Vector2(22, 30), 3.1, Color("#f6ca80"))
	# upright bass drum seen from above
	draw_circle(Vector2.ZERO, 23.0, Color("#36141f"))
	draw_circle(Vector2.ZERO, 21.0, Color("#b33e51"))
	draw_circle(Vector2.ZERO, 17.2, Color("#edd7b0"))
	draw_arc(Vector2.ZERO, 19.2, 0.0, TAU, 44, Color("#f1c17a"), 2.2, true)
	for k in range(8):
		var a = TAU * float(k) / 8.0 + 0.25
		draw_circle(Vector2.from_angle(a) * 20.0, 1.5, Color("#f8d596"))
	for k in range(4):
		var a1 = TAU * float(k) / 4.0 + 0.15
		var a2 = a1 + 0.36
		draw_line(Vector2.from_angle(a1) * 15.2, Vector2.from_angle(a2) * 9.5, Color("#9b6957"), 1.3, true)
		draw_line(Vector2.from_angle(a2) * 15.2, Vector2.from_angle(a1) * 9.5, Color("#9b6957"), 1.3, true)
	# brass metronome head, pointing forward
	draw_circle(Vector2(16, 0), 12.0, Color("#341520"))
	draw_circle(Vector2(16, 0), 10.5, Color("#e6af5f"))
	draw_arc(Vector2(16, 0), 7.6, PI * 0.62, PI * 1.38, 10, Color("#7a4b23"), 1.4, true)
	var pend = sin(wt * 5.0) * 5.0
	draw_line(Vector2(14.5, 0), Vector2(21.5, pend), Color("#4a2330"), 1.8, true)
	draw_circle(Vector2(21.5, pend), 2.2, Color("#fff0cf"))
	draw_circle(Vector2(24.0, -4.0), 2.0, Color("#28121e"))
	draw_circle(Vector2(24.0, 4.0), 2.0, Color("#28121e"))


func _art_white(wt: float) -> void:
	var wave = sin(wt * 1.4) * 3.5
	# sleeves and hands
	draw_line(Vector2(0, -15), Vector2(15, -23), Color("#48b3a1"), 5.0, true)
	draw_line(Vector2(0, 15), Vector2(15, 23), Color("#48b3a1"), 5.0, true)
	draw_circle(Vector2(16, -24), 3.2, Color("#f2d7bf"))
	draw_circle(Vector2(16, 24), 3.2, Color("#f2d7bf"))
	# trailing measuring-tape ribbon
	var tape = [Vector2(-12, 7), Vector2(-23, 16 + wave), Vector2(-37, 9 - wave), Vector2(-49, 17 + wave * 0.6)]
	draw_polyline(PackedVector2Array(tape), Color("#7e6548"), 6.0, true)
	draw_polyline(PackedVector2Array(tape), Color("#ecd59f"), 4.0, true)
	for j in range(1, tape.size()):
		var tp = tape[j]
		draw_line(tp + Vector2(-1.2, -2.0), tp + Vector2(-1.2, 2.0), Color("#8d6b44"), 1.2, true)
	# layered teal skirt
	_poly([Vector2(-10, -13), Vector2(-27, -23 - wave), Vector2(-30, -13), Vector2(-15, -4)], Color("#1e5a66"))
	_poly([Vector2(-10, 13), Vector2(-27, 25 + wave), Vector2(-32, 13), Vector2(-15, 4)], Color("#1e5a66"))
	_poly([Vector2(-12, -5), Vector2(-34, 0), Vector2(-12, 6)], Color("#1a4c5a"))
	_oval(Vector2(-2, 0), 19.0, 21.0, Color("#16505a"))
	_oval(Vector2(-1, -1), 16.5, 18.0, Color("#2a8a89"))
	_oval(Vector2(1, -2), 11.5, 13.0, Color("#4bbda9"))
	for k in range(5):
		var a = PI * 0.72 + float(k) * PI * 0.14
		draw_circle(Vector2(-2, 0) + Vector2.from_angle(a) * 17.0, 2.3, Color("#9be8d2"))
	# cream collar points
	_poly([Vector2(6, -8), Vector2(14, -3), Vector2(8, 0), Vector2(14, 3), Vector2(6, 8)], Color("#f0e1bd"))
	# tomato pincushion as a head (with pins at the back like a halo)
	var pin_angles = [-2.68, -2.18, -1.68, 1.68, 2.18, 2.68]
	for k in range(pin_angles.size()):
		var pa = float(pin_angles[k]) + sin(wt + k) * 0.035
		var p1 = Vector2(12, 0) + Vector2.from_angle(pa) * 11.0
		var p2 = Vector2(12, 0) + Vector2.from_angle(pa) * 20.5
		draw_line(p1, p2, Color("#ffe3a4"), 1.6, true)
		draw_circle(p2, 2.2, Color("#ffe9b7"))
	draw_circle(Vector2(12, 0), 15.0, Color("#321729"))
	draw_circle(Vector2(12, 0), 13.2, Color("#cf4e66"))
	draw_arc(Vector2(12, 0), 9.8, 0.0, TAU, 24, Color(1.0, 0.68, 0.74, 0.35), 1.2, true)
	draw_polyline(_oval_pts(Vector2(12, 0), 4.0, 12.0), _alpha(Color("#8f2e49"), 0.65), 1.2, true)
	draw_polyline(_oval_pts(Vector2(12, 0), 10.5, 4.8), _alpha(Color("#8f2e49"), 0.45), 1.1, true)
	draw_circle(Vector2(19.5, -4.2), 2.0, Color("#26131f"))
	draw_circle(Vector2(19.5, 4.2), 2.0, Color("#26131f"))
	draw_circle(Vector2(20.1, -4.8), 0.65, Color("#ffe4cf"))
	draw_circle(Vector2(20.1, 3.6), 0.65, Color("#ffe4cf"))


func _art_xiang(wt: float) -> void:
	var rattle = sin(wt * 1.1) * 2.0
	# wind-up key at the back
	draw_line(Vector2(-18, 0), Vector2(-31, 0), Color("#d1a263"), 3.5, true)
	draw_arc(Vector2(-33, 0), 5.0, 0.0, TAU, 16, Color("#efc27b"), 2.8, true)
	draw_arc(Vector2(-24, 0), 4.0, 0.0, TAU, 16, Color("#efc27b"), 2.4, true)
	# little feet behind the cabinet
	draw_circle(Vector2(-12, -16), 5.5, Color("#3a251b"))
	draw_circle(Vector2(-12, 16), 5.5, Color("#3a251b"))
	# arms carrying the day's folding stool
	draw_line(Vector2(2, -20), Vector2(21, -20 + rattle), Color("#b88050"), 5.5, true)
	draw_line(Vector2(2, 20), Vector2(21, 20 - rattle), Color("#b88050"), 5.5, true)
	draw_circle(Vector2(23, -20 + rattle), 4.2, Color("#efd0a8"))
	draw_circle(Vector2(23, 20 - rattle), 4.2, Color("#efd0a8"))
	# wooden cabinet body, top-down octagonal chest
	_poly([Vector2(-22, -18), Vector2(-13, -23), Vector2(12, -23), Vector2(21, -17), Vector2(21, 17), Vector2(12, 23), Vector2(-13, 23), Vector2(-22, 18)], Color("#2a1b15"))
	_poly([Vector2(-19, -16), Vector2(-11, -20), Vector2(10, -20), Vector2(17, -15), Vector2(17, 15), Vector2(10, 20), Vector2(-11, 20), Vector2(-19, 16)], Color("#996438"))
	draw_line(Vector2(-10, -12), Vector2(1, -12), Color("#b78454"), 1.1, true)
	draw_line(Vector2(-10, 10), Vector2(1, 12), Color("#b78454"), 1.1, true)
	draw_line(Vector2(-11, -2), Vector2(1, -1), Color("#b78454"), 1.0, true)
	# the old trapdoor panel at the front
	_poly([Vector2(4, -13), Vector2(18, -11), Vector2(18, 11), Vector2(4, 13)], Color("#aa7749"))
	_polyline([Vector2(4, -13), Vector2(18, -11), Vector2(18, 11), Vector2(4, 13)], Color("#5c3a28"), 2.2, true)
	draw_line(Vector2(8, -12), Vector2(8, 12), Color("#edc077"), 1.6, true)
	draw_line(Vector2(14, -11), Vector2(14, 11), Color("#edc077"), 1.6, true)
	for p in [Vector2(-14, -17), Vector2(13, -17), Vector2(-14, 17), Vector2(13, 17)]:
		draw_circle(p, 2.8, Color("#edbf78"))
		draw_circle(p, 1.1, Color("#6f4a2e"))
	# small stagehand peeking out at the front
	draw_circle(Vector2(22, 0), 10.0, Color("#2e1b16"))
	draw_circle(Vector2(22, 0), 8.6, Color("#e8c096"))
	_oval(Vector2(18.0, 0), 7.5, 9.0, Color("#493025"))
	draw_line(Vector2(22, -8), Vector2(27, -6), Color("#493025"), 2.4, true)
	draw_circle(Vector2(27, -3.3), 1.8, Color("#20141b"))
	draw_circle(Vector2(27, 3.3), 1.8, Color("#20141b"))


func _art_jingzhe(wt: float) -> void:
	var wave = sin(wt * 1.65) * 3.2
	var flicker = sin(wt * 4.4) * 1.4
	# Forks of the swallow-tail coat streaming behind the caller.
	_poly([Vector2(-8, -12), Vector2(-27, -25 + wave), Vector2(-49, -22 + wave * 1.4), Vector2(-34, -8), Vector2(-18, -3)], Color("#112243"))
	_poly([Vector2(-8, 12), Vector2(-25, 25 - wave), Vector2(-45, 25 + wave * 1.3), Vector2(-31, 10), Vector2(-17, 3)], Color("#172e57"))
	_poly([Vector2(-15, -14), Vector2(-36, -30 + wave), Vector2(-42, -25 + wave), Vector2(-20, -8)], Color("#27698b"))
	_poly([Vector2(-15, 14), Vector2(-33, 31 - wave), Vector2(-39, 26 - wave), Vector2(-20, 8)], Color("#1e547b"))
	for side in [-1.0, 1.0]:
		draw_line(Vector2(-18, side * 12), Vector2(-40, side * (22 + wave * 0.3)), Color("#f3c16c"), 1.3, true)
	# Sleeves and gloved hands: one holds a conductor's rod, the other a golden playbill.
	draw_line(Vector2(0, -15), Vector2(14, -25), Color("#274678"), 6.0, true)
	draw_circle(Vector2(15, -26), 3.5, Color("#edf3df"))
	draw_line(Vector2(18, -29), Vector2(38, -35), Color("#f3c16c"), 2.3, true)
	draw_circle(Vector2(38, -35), 2.8, Color("#f6df9d"))
	var star = Vector2(41, -36)
	for j in range(4):
		draw_line(star + Vector2.from_angle(float(j) * PI * 0.5 + anim_time * 1.4) * 3.0,
			star + Vector2.from_angle(float(j) * PI * 0.5 + anim_time * 1.4) * 8.0, Color("#9cecff"), 1.4, true)
	draw_line(Vector2(0, 15), Vector2(13, 23), Color("#274678"), 6.0, true)
	draw_line(Vector2(14, 24), Vector2(29, 28), Color("#f3c16c"), 2.1, true)
	_poly([Vector2(25, 20), Vector2(36, 22), Vector2(37, 35), Vector2(26, 32)], Color("#f5e3bb"))
	draw_line(Vector2(28, 25), Vector2(34, 26), Color("#ba8351"), 1.2, true)
	draw_line(Vector2(28, 29), Vector2(33, 30), Color("#d3a468"), 1.0, true)
	draw_circle(Vector2(33, 33), 1.8, Color("#db5b6d"))
	# Cascade of indigo cloth and its bright piping.
	_poly([Vector2(-19, -18), Vector2(-6, -24), Vector2(6, -20), Vector2(8, 18), Vector2(-4, 23), Vector2(-18, 18), Vector2(-23, 0)], Color("#10172e"))
	_oval(Vector2(-1, 0), 20.0, 25.0, Color("#17284d"))
	_oval(Vector2(2, 0), 15.0, 20.0, Color("#294c80"))
	for side in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(-16, side * 16), Vector2(0, side * 21), Vector2(13, side * 13)]), Color("#f0bd6e"), 1.8, true)
		draw_circle(Vector2(4, side * 13), 2.3, Color("#f4d899"))
		draw_circle(Vector2(0, side * 8), 1.5, Color("#a6e6f2"))
	# The lightning sigil in the middle of the coat.
	draw_polyline(PackedVector2Array([Vector2(-7 + flicker, -6), Vector2(0, -3), Vector2(-4, 2), Vector2(5 + flicker, 4)]), Color("#76e6ff"), 2.5, true)
	draw_polyline(PackedVector2Array([Vector2(-5, 7), Vector2(2, 5), Vector2(0, 11)]), Color("#f4c46f"), 1.6, true)
	# High collar points under the mask.
	_poly([Vector2(5, -14), Vector2(18, -20), Vector2(13, -9)], Color("#f4e5c7"))
	_poly([Vector2(5, 14), Vector2(18, 20), Vector2(13, 9)], Color("#f4e5c7"))
	# A wide, slightly tilted broadcast hat. Its cyan band and gold pin read from above.
	draw_circle(Vector2(6, 0), 21.5, Color("#080e1c"))
	draw_circle(Vector2(6, 0), 20.0, Color("#213b67"))
	draw_arc(Vector2(6, 0), 19.2, -1.1, 1.65, 24, Color("#f2c379"), 2.2, true)
	_oval(Vector2(7, 0), 14.5, 16.0, Color("#172b4d"))
	_oval(Vector2(7, 0), 13.5, 15.0, Color("#38b6d5"))
	draw_arc(Vector2(7, 0), 12.0, 0.1, 2.8, 16, Color("#b9f5ff"), 1.2, true)
	draw_polyline(PackedVector2Array([Vector2(3, -8), Vector2(10, -2), Vector2(5 + flicker * 0.3, 1), Vector2(13, 7)]), Color("#f9e5a6"), 2.8, true)
	# The porcelain face sits beneath the brim, with a little theatrical eye paint.
	_oval(Vector2(19, 0), 10.0, 8.4, Color("#f6edd6"))
	draw_arc(Vector2(19, 0), 9.7, 1.4, 4.9, 18, Color("#caa876"), 1.1, true)
	draw_polyline(PackedVector2Array([Vector2(20, -5.2), Vector2(26, -3.1)]), Color("#1f3656"), 1.6, true)
	draw_polyline(PackedVector2Array([Vector2(20, 5.2), Vector2(26, 3.1)]), Color("#1f3656"), 1.6, true)
	draw_line(Vector2(23, -1.3), Vector2(22, 1.5), Color("#d08c51"), 1.1, true)
	draw_arc(Vector2(23, 1.5), 3.2, 0.15, PI - 0.65, 8, Color("#7d3940"), 1.2, true)
	draw_circle(Vector2(17.5, -5.2), 1.4, Color("#f3bb70"))
	draw_circle(Vector2(17.5, 5.2), 1.4, Color("#f3bb70"))
	# Two crackling feather-plumes crown the costume without hiding the brim.
	for side in [-1.0, 1.0]:
		var pl = PackedVector2Array([Vector2(0, side * 6), Vector2(-11, side * (16 + wave)), Vector2(-25, side * (22 + wave * 0.7))])
		draw_polyline(pl, Color("#55c9e8"), 2.2, true)
		draw_circle(pl[2], 2.0, Color("#f7de9b"))
		draw_line(pl[1], pl[1] + Vector2(-3, side * 6), Color("#91eaff"), 1.1, true)


func _art_feiling(wt: float) -> void:
	var sway: float = sin(wt * 1.8) * 2.6
	var gleam: float = 0.5 + 0.5 * sin(anim_time * 3.6)
	# A fan of wine-red showgirl plumes and coat tails trails behind her.
	for side in [-1.0, 1.0]:
		_poly([Vector2(-2, side * 5), Vector2(-24, side * (15 + sway * 0.25)), Vector2(-50, side * (25 + sway)), Vector2(-31, side * 10), Vector2(-11, side * 2)], Color("#752541"))
		_poly([Vector2(-6, side * 3), Vector2(-26, side * (11 + sway * 0.25)), Vector2(-40, side * (20 + sway)), Vector2(-22, side * 5)], Color("#c74a6b"))
		draw_polyline(PackedVector2Array([Vector2(-8, side * 4), Vector2(-29, side * (14 + sway * 0.4)), Vector2(-45, side * (23 + sway))]), Color("#f2bb6f"), 1.6, true)
		for j in range(3):
			var pt: Vector2 = Vector2(-14 - float(j) * 8.0, side * (8.0 + float(j) * 4.6 + sway * 0.5))
			draw_line(pt, pt + Vector2(-2.0, side * 6.0), Color("#f5d391"), 1.3, true)
		# A pin-feather curling outward keeps the silhouette asymmetric and lively.
		draw_polyline(PackedVector2Array([Vector2(-5, side * 4), Vector2(-15, side * (24 + sway * 0.8)), Vector2(-29, side * (31 + sway))]), Color("#f5ce91"), 2.3, true)
		draw_line(Vector2(-29, side * (31 + sway)), Vector2(-35, side * (24 + sway)), Color("#ef6d8d"), 1.5, true)
	# Tiny heeled boots tucked behind the coat.
	for side in [-1.0, 1.0]:
		draw_line(Vector2(-8, side * 9), Vector2(-21, side * (14 + sway * 0.4)), Color("#2d182d"), 6.0, true)
		draw_circle(Vector2(-22, side * (14 + sway * 0.4)), 3.8, Color("#6c324f"))
	# Structured cabaret coat and its wine-glass peplum.
	_oval(Vector2(-4, 0), 23.5, 21.0, Color("#2c172a"))
	_oval(Vector2(-2, 0), 20.8, 18.4, Color("#8e2f50"))
	_oval(Vector2(0, 0), 15.4, 13.5, Color("#d45576"))
	for side in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(-15, side * 15), Vector2(-3, side * 19), Vector2(10, side * 12)]), Color("#f2c27a"), 2.0, true)
		draw_circle(Vector2(-8, side * 14), 2.1, Color("#f8dd9b"))
		draw_circle(Vector2(2, side * 12), 1.6, Color("#ffd7da"))
	# Tailored gold star waistcoat, high collar and ruffle.
	_poly([Vector2(4, -9), Vector2(13, -7), Vector2(14, 7), Vector2(4, 9), Vector2(0, 0)], Color("#f2c279"))
	_poly([Vector2(5, -5), Vector2(11, -4), Vector2(11, 4), Vector2(5, 5), Vector2(2, 0)], Color("#40243a"))
	draw_circle(Vector2(7.5, 0), 2.4, Color("#ffe2a1"))
	for side in [-1.0, 1.0]:
		_poly([Vector2(9, side * 5), Vector2(16, side * 12), Vector2(12, side * 3)], Color("#f8dfb3"))
		# Puffed sleeves with epaulettes.
		draw_line(Vector2(0, side * 17), Vector2(14, side * 24), Color("#63233e"), 7.0, true)
		draw_line(Vector2(1, side * 17), Vector2(14, side * 24), Color("#ba4261"), 4.6, true)
		draw_circle(Vector2(3, side * 20), 5.1, Color("#f0bb70"))
		draw_circle(Vector2(3, side * 20), 2.0, Color("#fff0c1"))
		draw_circle(Vector2(16, side * 25), 3.5, Color("#f5d9c1"))
		# Twin brass flare pistols in her hands: flared muzzles, filigree and a
		# tiny living spark at each barrel.
		draw_line(Vector2(16, side * 25), Vector2(30, side * 21), Color("#c18a4e"), 4.4, true)
		draw_line(Vector2(17, side * 25), Vector2(30, side * 21), Color("#f9d991"), 2.2, true)
		_poly([Vector2(26, side * 22), Vector2(35, side * 18), Vector2(42, side * 18), Vector2(42, side * 24), Vector2(34, side * 25)], Color("#e6b766"))
		draw_circle(Vector2(42, side * 21), 4.5, Color("#ffe3a0"))
		draw_circle(Vector2(42, side * 21), 2.4, Color("#6b2b37"))
		draw_arc(Vector2(42, side * 21), 5.1, 0.0, TAU, 12, Color("#fff2ca"), 1.0, true)
		for j in range(3):
			var fa: float = anim_time * 4.0 + float(j) * TAU / 3.0
			draw_line(Vector2(45, side * 21), Vector2(45, side * 21) + Vector2.from_angle(fa) * (3.2 + 2.2 * gleam), Color("#ffdb8a"), 1.2, true)
		draw_circle(Vector2(28, side * 22), 1.8, Color("#ffe6a4"))
	# A lock of copper-wine hair and a porcelain-painted chin under the hat.
	_oval(Vector2(17, 0), 9.3, 8.2, Color("#f2d2bc"))
	draw_circle(Vector2(14, -7), 5.3, Color("#a83a5f"))
	draw_circle(Vector2(14, 7), 5.3, Color("#a83a5f"))
	draw_circle(Vector2(22.8, -3.4), 1.8, Color("#3b1c2c"))
	draw_circle(Vector2(22.8, 3.4), 1.8, Color("#3b1c2c"))
	draw_circle(Vector2(23.3, -3.9), 0.65, Color("#fff2d4"))
	draw_circle(Vector2(23.3, 2.9), 0.65, Color("#fff2d4"))
	draw_line(Vector2(25, -1.0), Vector2(25, 1.0), Color("#d98572"), 1.0, true)
	draw_line(Vector2(22.8, -0.9), Vector2(24.3, -0.9), Color("#8c2f46"), 1.0, true)
	draw_line(Vector2(22.8, 0.9), Vector2(24.3, 0.9), Color("#8c2f46"), 1.0, true)
	# A little beauty mark beside the lip, as punctual as a full stop.
	draw_circle(Vector2(23.8, 3.9), 0.7, Color("#63283b"))
	# The grand cabaret hat: a wide, tilted brim with a scalloped gold edge,
	# burgundy crown, ruby band and a single flickering feather jewel.
	draw_circle(Vector2(1, 0), 24.0, Color("#1b1021"))
	draw_circle(Vector2(1, 0), 22.6, Color("#461b39"))
	draw_arc(Vector2(1, 0), 21.2, 0.0, TAU, 40, Color("#eabb73"), 2.4, true)
	for k in range(14):
		var ha: float = float(k) * TAU / 14.0 + 0.11
		var hp: Vector2 = Vector2(1, 0) + Vector2.from_angle(ha) * 22.9
		draw_circle(hp, 1.6, Color("#fbe2a4"))
	draw_circle(Vector2(1, 0), 18.3, Color("#59203e"))
	draw_arc(Vector2(1, 0), 16.9, 0.0, TAU, 34, Color("#a74161"), 3.0, true)
	_oval(Vector2(1, 0), 15.3, 14.0, Color("#30142e"))
	draw_arc(Vector2(1, 0), 14.2, 0.35, 2.78, 24, Color("#f3c578"), 2.5, true)
	draw_arc(Vector2(1, 0), 12.0, -2.8, -0.35, 20, Color("#dd6182"), 1.3, true)
	# Hat badge: a four-pointed star sewn with alternating rose and gold thread.
	for k in range(4):
		var ba: float = float(k) * PI * 0.5 + PI * 0.25
		draw_line(Vector2(1, 0), Vector2(1, 0) + Vector2.from_angle(ba) * (8.0 if k % 2 == 0 else 5.0), Color("#ffd98c"), 2.1, true)
	draw_circle(Vector2(1, 0), 3.0, Color("#fff0c0"))
	draw_circle(Vector2(1, 0), 1.4, Color("#c94368"))
	# The asymmetrical sweeping plumes sit behind the brim edge (drawn last so
	# their golden stems stay visible over the brim).
	for k in range(3):
		var pa: Vector2 = Vector2(-5.0 - float(k) * 3.0, -13.0 - float(k) * 5.3 + sway * 0.5)
		var pb: Vector2 = Vector2(-24.0 - float(k) * 4.0, -23.0 - float(k) * 4.0 + sway)
		var pc: Vector2 = Vector2(-41.0 - float(k) * 3.0, -15.0 - float(k) * 5.0 + sway * 1.3)
		draw_polyline(PackedVector2Array([pa, pb, pc]), Color("#e8b96e"), 1.8, true)
		draw_line(pb, pc + Vector2(4.0, 3.0), Color("#ffd8df"), 1.1, true)
		draw_circle(pc, 2.3, Color("#f7d38e") if k % 2 == 0 else Color("#ea6e90"))
	draw_circle(Vector2(-4, -13), 3.2, Color("#ffdca3"))
	draw_circle(Vector2(-4, -13), 1.4, Color("#ad3257"))


# ---------- in-battle overlays drawn over the 3D stage ----------
func _draw_hit_chain() -> void:
	if hit_chain < 3:
		return
	var hot: bool = hit_chain >= 12
	var col: Color = D.GOLD if hot else D.CREAM
	var x: float = 40.0
	var y: float = 121.0
	_txt(f_sans, Vector2(x, y), "全场喝彩" if hot else "连击", 11, _alpha(D.GOLD if hot else D.CREAM, 0.9))
	_txt(f_mono, Vector2(x, y + 38.0), "×%d" % hit_chain, 34, col.lerp(Color.WHITE, hit_chain_flash * 0.35))
	_txt(f_sans, Vector2(x, y + 68.0), "每 12 连击 · 技能冷却 -0.75 秒", 10, _alpha(D.CREAM, 0.72))
	draw_rect(Rect2(x, y + 79.0, 128.0, 2.0), _alpha(D.CREAM, 0.16), true)
	draw_rect(Rect2(x, y + 79.0, 128.0 * clampf(hit_chain_t / 2.2, 0.0, 1.0), 2.0), _alpha(col, 0.9), true)


func _draw_reticle() -> void:
	var m = _mouse()
	var c = D.CHARS[player.char]
	var inside = ARENA.has_point(m)
	var col = c.accent if inside else _alpha(D.MUTED, 0.55)
	var pulse = 0.5 + 0.08 * sin(sim_time * 6.0)
	draw_arc(m, 10.0, 0.0, TAU, 20, _alpha(col, pulse), 1.3, true)
	draw_line(m + Vector2(-17.0, 0.0), m + Vector2(-13.0, 0.0), _alpha(col, 0.78), 1.5, true)
	draw_line(m + Vector2(13.0, 0.0), m + Vector2(17.0, 0.0), _alpha(col, 0.78), 1.5, true)
	draw_line(m + Vector2(0.0, -17.0), m + Vector2(0.0, -13.0), _alpha(col, 0.78), 1.5, true)
	draw_line(m + Vector2(0.0, 13.0), m + Vector2(0.0, 17.0), _alpha(col, 0.78), 1.5, true)
	draw_circle(m, 1.4, _alpha(D.CREAM, 0.9))


# ── 三夜 · 十三种异化演员 ────────────────────────────────────────────────
# 攻击节奏与站位随角色变化；预警和命中区由同一个 enemy_fx 数据驱动，
# diorama.gd 只负责把它画成真正的 3D 几何体。

func _themed_approach(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float, preferred: float) -> void:
	if d > preferred + 20.0:
		e.pos += dir * sp * dt
	elif d < preferred - 55.0:
		e.pos -= dir * sp * 0.62 * dt


func _ai_themed_actor(e: Dictionary, dt: float, sp: float) -> void:
	var to: Vector2 = player.pos - e.pos
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	e.dir = dir
	match String(e.species):
		"heckler":
			_th_heckler(e, dir, d, sp, dt)
		"inverted_heckler":
			_th_inverted_heckler(e, dir, d, sp, dt)
		"bronze_heckler":
			_th_bronze_heckler(e, dir, d, sp, dt)
		"drowned_horn":
			_th_drowned_horn(e, dir, d, sp, dt)
		"falling_anchor":
			_th_falling_anchor(e, dir, d, sp, dt)
		"coral_lantern":
			_th_coral_lantern(e, dir, d, sp, dt)
		"mask_jester":
			_th_mask_jester(e, dir, d, sp, dt)
		"ribbon_dancer":
			_th_ribbon_dancer(e, dir, d, sp, dt)
		"mirror_waiter":
			_th_mirror_waiter(e, dir, d, sp, dt)
		"champagne_muse":
			_th_champagne_muse(e, dir, d, sp, dt)
		"briar_ravager":
			_th_briar_ravager(e, dir, d, sp, dt)
		"bellflower_watcher":
			_th_bellflower_watcher(e, dir, d, sp, dt)
		"wisteria_maid":
			_th_wisteria_maid(e, dir, d, sp, dt)
		"slag_runner", "rivet_sentry", "crucible_crab", "bellows_warden", "anvil_duelist":
			_th_forge_actor(e, dir, d, sp, dt)
		_:
			e.ai = "chase"
			e.attack_t = 0.8


# The foundry cast shares a wind-up state, with a different attack and spacing
# for each role. Ground marks stay at their original positions during wind-up.
func _th_forge_actor(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	var species: String = String(e.species)
	match String(e.ai):
		"chase":
			var spacing: float = {"slag_runner": 112.0, "rivet_sentry": 290.0, "crucible_crab": 245.0, "bellows_warden": 215.0, "anvil_duelist": 150.0}[species]
			_themed_approach(e, dir, d, sp, dt, spacing)
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			if float(e.attack_t) > 0.0 or d > 475.0:
				return
			e.ai = "forge_wind"
			e.ai_t = 0.72
			e.forge_ang = dir.angle()
			match species:
				"slag_runner":
					e.ai_t = 0.50
					_enemy_fx_add("sector", e.pos, 0.50, 0.22, 0.18, float(e.bullet_dmg), e.color,
						{"ang": dir.angle(), "half": 0.54, "r0": 24.0, "r1": 172.0, "follow_uid": int(e.uid)})
				"rivet_sentry":
					_enemy_fx_add("sector", e.pos, 0.72, 0.001, 0.12, 0.0, e.color,
					{"ang": dir.angle(), "half": 0.23, "r0": 20.0, "r1": 150.0, "follow_uid": int(e.uid)})
				"crucible_crab":
					var target: Vector2 = Vector2(player.pos)
					var side: Vector2 = Vector2(-dir.y, dir.x) * 73.0
					for p in [target - side, target + side]:
						_enemy_fx_add("circle", _arena_clamp(p, 28.0), 0.72, 0.18, 0.24, float(e.bullet_dmg), e.color,
							{"radius": 42.0, "look": "forge"})
				"bellows_warden":
					_enemy_fx_add("cross", e.pos, 0.72, 0.24, 0.18, float(e.bullet_dmg), e.color,
					{"ang": dir.angle() + PI * 0.5, "arms": 2, "length": 320.0, "halfwidth": 24.0, "follow_uid": int(e.uid)})
				"anvil_duelist":
					_enemy_fx_add("sector", e.pos, 0.72, 0.26, 0.18, float(e.bullet_dmg), e.color,
					{"ang": dir.angle(), "half": 0.32, "r0": 28.0, "r1": 220.0, "sweep": 1.35, "follow_uid": int(e.uid)})
			_play_sfx("warn", 0.88, -13.0)
		"forge_wind":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				if species == "rivet_sentry":
					_fire_fan(e.pos, float(e.forge_ang), 3, 0.14, 250.0, e.bullet_dmg, e.color, 7.0, true)
				e.ai = "forge_recover"
				e.ai_t = 0.45
		"forge_recover":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 1.85
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_heckler(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 225.0)
			if float(e.attack_t) <= 0.0 and d <= 450.0:
				e.ai = "heck_wind1"
				e.ai_t = 0.52
				e.lock_ang = dir.angle()
				_enemy_fx_add("sector", e.pos, 0.52, 0.12, 0.18, float(e.bullet_dmg), e.color,
					{"ang": float(e.lock_ang), "half": 0.56, "r0": 28.0, "r1": 250.0, "follow_uid": int(e.uid)})
				_play_sfx("warn", 0.95, -13.0)
		"heck_wind1":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "heck_gap"
				e.ai_t = 0.30
		"heck_gap":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "heck_wind2"
				# Stay planted through the twelve-frame active flash, just as
				# the first cone does while the short gap is counting down.
				e.ai_t = 0.48
				e.lock_ang = dir.angle()
				_enemy_fx_add("sector", e.pos, 0.36, 0.12, 0.18, float(e.bullet_dmg), e.color,
					{"ang": float(e.lock_ang), "half": 0.58, "r0": 28.0, "r1": 262.0, "follow_uid": int(e.uid)})
				_play_sfx("warn", 1.04, -13.0)
		"heck_wind2":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 1.55
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_inverted_heckler(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 235.0)
			if float(e.attack_t) <= 0.0 and d <= 540.0:
				e.ai = "dangle_aim"
				e.ai_t = 0.62
				e.mark_pos = _arena_clamp(player.pos, e.radius)
				e.air_h = 0.0
				_enemy_fx_add("drop", e.mark_pos, 0.86, 0.14, 0.22, float(e.dash_dmg), e.color,
					{"radius": 70.0, "look": "drop"})
				_play_sfx("warn", 0.78, -12.0)
		"dangle_aim":
			e.ai_t -= dt
			e.air_h = 0.95 * clampf(1.0 - float(e.ai_t) / 0.62, 0.0, 1.0)
			if e.ai_t <= 0.0:
				e.ai = "dangle_dive"
				e.ai_t = 0.24
				e.slam_from = e.pos
		"dangle_dive":
			e.ai_t -= dt
			var tt: float = clampf(1.0 - float(e.ai_t) / 0.24, 0.0, 1.0)
			e.pos = Vector2(e.slam_from).lerp(Vector2(e.mark_pos), tt)
			e.air_h = lerpf(0.95, 0.0, tt)
			if e.ai_t <= 0.0:
				e.pos = e.mark_pos
				e.air_h = 0.0
				e.attack_t = 1.6
				var land_reach: float = 70.0 + float(player.radius) * 0.65
				if player.pos.distance_to(e.mark_pos) > land_reach:
					e.ai = "dangle_stagger"
					e.ai_t = 0.92
				else:
					e.ai = "dangle_land"
					e.ai_t = 0.34
		"dangle_stagger", "dangle_land":
			e.ai_t -= dt
			e.air_h = 0.0
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = maxf(float(e.attack_t), 1.25)
		_:
			e.ai = "chase"
			e.air_h = 0.0
			e.attack_t = 0.8


func _th_bronze_heckler(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 275.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "gear_wind"
				e.ai_t = 0.38
				e.lock_ang = dir.angle()
		"gear_wind":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				var a0: float = float(e.lock_ang)
				for k in range(2):
					var sgn: float = -1.0 if k == 0 else 1.0
					var shot: Dictionary = _enemy_bullet(e.pos + Vector2.from_angle(a0 + sgn * 0.22) * (e.radius + 10.0),
						Vector2.from_angle(a0 + sgn * 0.22) * 270.0, float(e.bullet_dmg), 10.0, e.color, true, "gear")
					shot["boomerang"] = true
					shot["out_time"] = 0.56
					shot["curve"] = sgn * 2.55
					shot["return_speed"] = 440.0
					shot["origin"] = e.pos
					shot["owner_uid"] = e.uid
					shot["max_age"] = 2.35
					shot["life"] = 5.5
					shot["hit_player"] = false
				_play_sfx("swing", 0.92, -11.0)
				e.ai = "chase"
				e.attack_t = 1.85
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_drowned_horn(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 280.0)
			if float(e.attack_t) <= 0.0 and d <= 560.0:
				e.ai = "horn_song"
				e.ai_t = 0.55
		"horn_song":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				var side: Vector2 = dir.rotated(PI * 0.5)
				var targets: Array = [
					_arena_clamp(player.pos, 18.0),
					_arena_clamp(player.pos + side * 62.0, 18.0),
					_arena_clamp(player.pos - side * 62.0, 18.0),
				]
				for k in range(3):
					var dest: Vector2 = targets[k]
					var fly: Vector2 = dest - e.pos
					var fly_d: float = maxf(fly.length(), 0.001)
					var speed_b: float = 285.0
					var shot: Dictionary = _enemy_bullet(e.pos + fly / fly_d * (e.radius + 8.0),
						fly / fly_d * speed_b, float(e.bullet_dmg), 10.5, e.color, false, "bubble")
					shot["bubble_fly"] = true
					var air_d: float = dest.distance_to(e.pos + fly / fly_d * (e.radius + 8.0))
					shot["fly_time"] = air_d / speed_b
					shot["arrive_at"] = fly_d / speed_b + 0.16 + float(k) * 0.28
					shot["pop_pos"] = dest
					shot["life"] = 4.0
				_play_sfx("firework", 0.72, -13.0)
				e.ai = "chase"
				e.attack_t = 2.05
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_falling_anchor(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 250.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "anchor_sink"
				e.ai_t = 1.02
				var base_gap: float = dir.angle() + 0.72
				for k in range(2):
					var wd: float = 1.02 + float(k) * 0.46
					var gg: float = base_gap + float(k) * 1.05
					var spn: float = 1.55 if k == 0 else -1.55
					var opts: Dictionary = {"r0": 54.0 + float(k) * 16.0, "r1": 196.0 + float(k) * 12.0,
						"thick": 20.0, "gap": 1.02, "gap0": gg, "spin": spn}
					_enemy_fx_add("ring_gap", e.pos, wd, 0.62, 0.10, float(e.bullet_dmg), e.color, opts)
					var edge: Dictionary = opts.duplicate(true)
					edge["r0"] = float(edge["r1"])
					edge["thick"] = 5.0
					_enemy_fx_add("ring_gap", e.pos, wd, 0.001, 0.0, 0.0, e.color, edge)
				_play_sfx("warn", 0.70, -11.0)
		"anchor_sink", "anchor_rest":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				if String(e.ai) == "anchor_sink":
					e.ai = "anchor_rest"
					e.ai_t = 0.72
				else:
					e.ai = "chase"
					e.attack_t = 1.65
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_coral_lantern(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 255.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "lamp_charge"
				e.ai_t = 0.70
				e.lock_ang = dir.angle()
				_enemy_fx_add("sector", e.pos, 0.70, 0.001, 0.0, 0.0, e.color,
					{"ang": float(e.lock_ang), "half": 0.92, "r0": 40.0, "r1": 292.0, "follow_uid": int(e.uid)})
				_play_sfx("warn", 0.86, -11.0)
		"lamp_charge":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "lamp_sweep"
				e.ai_t = 0.50
				_enemy_fx_add("sector", e.pos, 0.001, 0.50, 0.14, float(e.bullet_dmg), e.color,
					{"ang": float(e.lock_ang), "half": 0.36, "r0": 40.0, "r1": 292.0, "sweep": 1.14, "follow_uid": int(e.uid)})
				_play_sfx("skill", 0.92, -9.0)
		"lamp_sweep":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.25
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_mask_jester(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 260.0)
			if float(e.attack_t) <= 0.0 and d <= 500.0:
				e.ai = "jester_toss"
				e.ai_t = 0.42
				e.lock_ang = dir.angle()
		"jester_toss":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				var shot: Dictionary = _enemy_bullet(e.pos + dir * (e.radius + 14.0), dir * 330.0,
					float(e.bullet_dmg), 11.5, e.color, true, "mask")
				shot["bounce_left"] = 2
				shot["spin"] = 3.6
				_play_sfx("tick", 0.9, -12.0)
				e.ai = "chase"
				e.attack_t = 2.05
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_ribbon_dancer(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 250.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "ribbon_warn"
				e.ai_t = 0.72
				var ang0: float = dir.angle() + PI * 0.25
				_enemy_fx_add("cross", Vector2(e.pos), 0.72, 0.16, 0.18, float(e.bullet_dmg), e.color,
					{"ang": ang0, "arms": 4, "length": 238.0, "halfwidth": 19.0, "follow_uid": int(e.uid)})
				_play_sfx("warn", 0.82, -12.0)
		"ribbon_warn":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "ribbon_lash"
				e.ai_t = 0.16
				_play_sfx("swing", 1.18, -10.0)
		"ribbon_lash":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.10
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_mirror_waiter(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 245.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "mirror_cast"
				e.ai_t = 0.52
				e.mirror_mark = e.pos
				# Swap with a reflection opposite the player. At a wall that
				# point may collapse onto the player, so compare both flanks and
				# keep the legal point with the most breathing room.
				var dest: Vector2 = Vector2(e.pos)
				var best_score: float = -1.0
				for turn_ang in [0.0, PI * 0.5, -PI * 0.5, PI]:
					var cand: Vector2 = _enemy_clamp(player.pos + dir.rotated(float(turn_ang)) * 182.0, e.radius)
					var score: float = minf(cand.distance_to(player.pos), 124.0) + minf(cand.distance_to(e.pos), 90.0) * 0.2
					if score > best_score:
						best_score = score
						dest = cand
				e.mirror_dest = dest
				_enemy_fx_add("circle", e.mirror_mark, 0.99, 0.16, 0.25, float(e.bullet_dmg), e.color,
					{"radius": 68.0, "look": "mirror"})
				_play_sfx("warn", 0.92, -12.0)
		"mirror_cast":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.pos = e.mirror_dest
				e.air_h = 0.0
				e.ai = "mirror_blink"
				e.ai_t = 0.47
				_enemy_fx_add("circle", e.pos, 0.001, 0.001, 0.28, 0.0, e.color,
					{"radius": 39.0, "look": "mirror_bloom"})
				_play_sfx("tick", 1.30, -12.0)
		"mirror_blink":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 1.75
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_champagne_muse(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 170.0)
			var reach: float = float(e.radius) + float(player.radius) - 2.0
			if float(e.attack_t) <= 0.0 and d <= 160.0 + reach:
				var start: Vector2 = Vector2(e.pos)
				var target: Vector2 = _enemy_clamp(start + dir * 160.0, e.radius)
				var travel: Vector2 = target - start
				var axis: Vector2 = travel.normalized() if travel.length_squared() > 0.01 else dir
				e.muse_target = target
				e.muse_axis = axis
				e.dir = axis
				e.ai = "muse_wind"
				e.ai_t = 0.42
				if travel.length_squared() > 0.01:
					# 用横扫整段突进胶囊的警戒带；单次，伤害仍由下方逐帧接触判定。
					_enemy_fx_add("cross", start - axis * reach, 0.42, 0.17, 0.17, 0.0,
						e.color.lightened(0.18), {"ang": axis.angle(), "arms": 1,
							"length": travel.length() + reach * 2.0, "halfwidth": reach})
				else:
					_enemy_fx_add("circle", start, 0.42, 0.17, 0.17, 0.0,
						e.color.lightened(0.18), {"radius": reach})
				_play_sfx("warn", 0.86, -13.0)
		"muse_wind":
			e.ai_t -= dt
			e.dir = e.muse_axis
			if e.ai_t <= 0.0:
				e.dash_from = e.pos
				e.ai = "muse_dash"
				e.ai_t = 0.17
				e.muse_dash_hit = false
				_play_sfx("swing", 1.12, -11.0)
		"muse_dash":
			e.ai_t -= dt
			var mt: float = clampf(1.0 - float(e.ai_t) / 0.17, 0.0, 1.0)
			e.dir = e.muse_axis
			e.pos = Vector2(e.dash_from).lerp(Vector2(e.muse_target), mt)
			e.air_h = sin(mt * PI) * 0.24
			if not bool(e.get("muse_dash_hit", false)) and e.pos.distance_to(player.pos) <= e.radius + player.radius - 2.0:
				if _damage_player(e.dash_dmg, e.pos):
					e.muse_dash_hit = true
			if e.ai_t <= 0.0:
				e.pos = e.muse_target
				e.air_h = 0.0
				e.ai = "muse_recover"
				e.ai_t = 0.52
		"muse_recover":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.20
		_:
			e.ai = "chase"
			e.air_h = 0.0
			e.attack_t = 0.8


func _th_briar_ravager(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 250.0)
			if float(e.attack_t) <= 0.0 and d <= 530.0:
				e.ai = "briar_sow"
				e.ai_t = 0.46
				e.lock_ang = dir.angle()
		"briar_sow":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				var center: Vector2 = Vector2(player.pos)
				var base_a: float = float(e.lock_ang) + 0.37
				for k in range(5):
					var pt: Vector2 = center if k == 0 else _arena_clamp(center + Vector2.from_angle(base_a + float(k - 1) * TAU / 4.0) * 84.0, 30.0)
					var wd: float = 0.58 + float(k) * 0.14
					_enemy_fx_add("spikes", pt, wd, 0.16, 0.24, float(e.bullet_dmg) * 0.9, e.color,
						{"points": PackedVector2Array([pt]), "radius": 31.0})
				_play_sfx("thread", 0.82, -12.0)
				e.ai = "briar_watch"
				e.ai_t = 1.42
		"briar_watch":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.00
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _bell_wave(e: Dictionary, k: int, windup: float) -> void:
	var gap0: float = float(e.phase) * TAU + float(k) * 0.78 + float(int(e.uid) % 7) * 0.11
	var spn: float = 1.6 if k % 2 == 0 else -1.6
	var edge: Dictionary = {"r0": 206.0, "r1": 206.0, "thick": 5.0, "gap": 1.10, "gap0": gap0, "spin": spn}
	_enemy_fx_add("ring_gap", e.pos, windup, 0.001, 0.0, 0.0, e.color, edge)
	var wave: Dictionary = {"r0": 44.0, "r1": 206.0, "thick": 20.0, "gap": 1.10, "gap0": gap0, "spin": spn}
	_enemy_fx_add("ring_gap", e.pos, windup, 0.58, 0.06, float(e.bullet_dmg) * 0.85, e.color, wave)


func _th_bellflower_watcher(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 235.0)
			if float(e.attack_t) <= 0.0 and d <= 480.0:
				e.ai = "bell_cast"
				e.ai_t = 2.88
				e.wave_i = 1
				e.wave_wait = 0.62
				_bell_wave(e, 0, 0.62)
				_play_sfx("bell", 0.85, -12.0)
		"bell_cast":
			e.ai_t -= dt
			e.wave_wait = float(e.wave_wait) - dt
			if float(e.wave_wait) <= 0.0 and int(e.wave_i) < 4:
				_bell_wave(e, int(e.wave_i), 0.52)
				e.wave_wait = float(e.wave_wait) + 0.52
				e.wave_i = int(e.wave_i) + 1
				_play_sfx("bell", 1.0 + 0.07 * float(e.wave_i), -13.0)
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.15
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_wisteria_maid(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 255.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "vine_warn"
				e.ai_t = 0.75
				e.lock_ang = dir.angle()
				e.vine_origin = e.pos
				_enemy_fx_add("sector", e.vine_origin, 0.75, 0.001, 0.20, 0.0, e.color,
					{"ang": float(e.lock_ang), "half": 0.72, "r0": 40.0, "r1": 286.0, "follow_uid": int(e.uid)})
				_play_sfx("warn", 0.78, -12.0)
		"vine_warn":
			e.vine_origin = e.pos
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "vine_strike"
				e.ai_t = 0.20
				e.vine_origin = e.pos
				# The broad wedge above is the promise. The live hitbox sweeps
				# a narrow vine from its left edge to its right edge.
				_enemy_fx_add("sector", e.vine_origin, 0.001, 0.20, 0.24, float(e.bullet_dmg), e.color,
					{"ang": float(e.lock_ang), "half": 0.24, "r0": 40.0, "r1": 286.0, "sweep": 0.96, "follow_uid": int(e.uid)})
				_play_sfx("swing", 0.90, -10.0)
		"vine_strike":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "vine_recover"
				e.ai_t = 1.05
				_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "落地 · 破绽", D.GOLD.lightened(0.2), 16, 0.8, 30.0)
		"vine_recover":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.0
		_:
			e.ai = "chase"
			e.attack_t = 0.8
