extends Node3D
## 3D stage for LAST ENCORE. Gameplay stays on the original 2D plane;
## this node builds and animates the physical miniature theatre in real space.

const D = preload("res://src/data.gd")
const NIGHT_ART = preload("res://src/night_artist.gd")
const SCALE := 0.016
const CENTER := Vector2(640.0, 374.0)
const LOBBY_MIRROR := Vector2(304.0, 326.0)
const LOBBY_WARDROBE := Vector2(968.0, 326.0)
const LOBBY_EXIT := Vector2(640.0, 238.0)

var game
var cam: Camera3D
var actors: Node3D
var stage: Node3D
var floor_root: Node3D
var hazard_root: Node3D
var hazard_room := -1
var hazard_spikes: Array = []
var hazard_pillars: Array = []
var built_layout := ""
var built_map_ref: Array = []
var follow_lights: Array = []
var built_floor := -1
var player_view: Node3D
var player_art := -1
var guard_orbit: Node3D
var guard_shields: Array = []
var guard_break_seen := 0
var guard_burst := false
var guard_burst_at := -100.0
var guard_shield_angles: Array = [0.0, TAU / 3.0, TAU * 2.0 / 3.0]
var guard_burst_angles: Array = [0.0, TAU / 3.0, TAU * 2.0 / 3.0]
var hk_shield_rig: Node3D
var hk_shield_mat: ShaderMaterial
var hk_shield_lattice: MeshInstance3D
var enemy_views: Dictionary = {}
var enemy_fx_root: Node3D
var enemy_fx_views: Dictionary = {}
var p_nodes: Array = []
var p_mats: Array = []
var e_nodes: Array = []
var e_mats: Array = []
var zone_pool: Array = []
var lobby_performers: Node3D
var lobby_views: Array = []
var lobby_marker: MeshInstance3D
var portal_root: Node3D
var portal_rings: Array = []
var portal_trim_mat: StandardMaterial3D
var portal_tip_mat: StandardMaterial3D
var portal_core_mat: StandardMaterial3D
## 后三夜的系统化舞台布景与 3D 弹幕零件（均由 floor_root / actors 持有，随重建清理）
var night_dressing: Node3D
var night_vista: Node3D
var night_vista_fi := -1
var night_vista_room := -2
var night_anim: Array = []
var night_theme_lights: Array = []
var night_theme_fi := -1
var e_fx_pools: Dictionary = {}
var e_fx_used: Dictionary = {}
var hk_still_seen := false
var hk_still_break_at := -100.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_environment()
	actors = Node3D.new()
	actors.name = "Performers"
	add_child(actors)
	stage = Node3D.new()
	stage.name = "Stage"
	add_child(stage)
	floor_root = Node3D.new()
	floor_root.name = "ConnectedFloor"
	add_child(floor_root)
	hazard_root = Node3D.new()
	hazard_root.name = "RoomProps"
	add_child(hazard_root)
	enemy_fx_root = Node3D.new()
	enemy_fx_root.name = "EnemyThreats"
	add_child(enemy_fx_root)
	_build_portal_visuals()
	lobby_performers = Node3D.new()
	lobby_performers.name = "BackstageLobby"
	lobby_performers.visible = false
	add_child(lobby_performers)
	_rebuild_stage(0)


func w3(p: Vector2, h: float = 0.0) -> Vector3:
	return Vector3((p.x - CENTER.x) * SCALE, h, (p.y - CENTER.y) * SCALE)


func screen_of(p: Vector2, h: float = 0.02) -> Vector2:
	return cam.unproject_position(w3(p, h))


func world_from_screen(sp: Vector2) -> Vector2:
	var origin: Vector3 = cam.project_ray_origin(sp)
	var direction: Vector3 = cam.project_ray_normal(sp)
	if absf(direction.y) < 0.00001:
		return Vector2(CENTER.x, CENTER.y)
	var hit: Vector3 = origin + direction * ((0.03 - origin.y) / direction.y)
	return Vector2(hit.x / SCALE + CENTER.x, hit.z / SCALE + CENTER.y)


# ---------- geometry helpers ----------
func _m(c: Color, rough: float = 0.6, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _sph(r: float, seg: int = 16) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	# Dense enough for smooth highlights at this camera distance, without
	# tessellating every stud like a hero close-up. The previous ×2 / ×1.05
	# multipliers made the performers four times heavier than needed.
	m.radial_segments = clampi(seg, 12, 28)
	m.rings = clampi(int(round(float(seg) * 0.7)), 8, 16)
	return m


func _cyl(rt: float, rb: float, h: float, seg: int = 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg if seg <= 4 else clampi(seg, 12, 22)
	m.rings = 2
	return m


func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


func _tor(inner: float, outer: float, seg: int = 24) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = clampi(seg, 20, 36)
	m.ring_segments = clampi(int(round(float(seg) * 0.27)), 10, 14)
	return m


func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	var bounds: Vector3 = mesh.get_aabb().size
	if maxf(bounds.x, maxf(bounds.y, bounds.z)) < 0.34:
		# Tiny studs, beads and trim do not need their own shadow draw call.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var dir := b - a
	var mi := MeshInstance3D.new()
	mi.mesh = _cyl(r, r, dir.length(), 20)
	mi.material_override = mat
	mi.position = (a + b) * 0.5
	mi.quaternion = Quaternion(Vector3.UP, dir.normalized())
	if r < 0.052 or dir.length() < 0.34:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _rig(root: Node3D) -> Node3D:
	var r := Node3D.new()
	r.name = "Rig"
	root.add_child(r)
	return r


func _studs_ring(parent: Node3D, center: Vector3, radius: float, count: int, mat: Material,
		size: float = 0.035, upright: bool = true, phase: float = 0.0) -> void:
	for i in range(count):
		var a := phase + TAU * float(i) / float(count)
		var p := center + (Vector3(cos(a) * radius, 0.0, sin(a) * radius) if upright
			else Vector3(cos(a) * radius, sin(a) * radius, 0.0))
		_mi(parent, _sph(size, 10), mat, p)


func _tile_batch(mesh: Mesh, mat: Material, transforms: Array) -> void:
	if transforms.is_empty():
		return
	# A whole board of alternating floor tiles in one draw call. This replaces
	# hundreds of individual MeshInstance3D nodes without changing a pixel of
	# the board's gap-lined checker pattern.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(mmi)


func _drop_floor_shadows() -> void:
	# The stage is one flat board seen from above: its own slabs and brass lips
	# do not add readable shadows, but they doubled the floor's draw calls.
	for c in floor_root.get_children():
		if c is GeometryInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------- real stage props: gilded columns and clockwork floor traps ----------
func _clear_stage_hazards() -> void:
	for c in hazard_root.get_children():
		hazard_root.remove_child(c)
		c.queue_free()
	hazard_spikes.clear()
	hazard_pillars.clear()
	hazard_room = -1


func _build_stage_hazards() -> void:
	_clear_stage_hazards()
	hazard_room = int(game.room_i)
	if game.floor_map.is_empty() or hazard_room < 0 or hazard_room >= game.floor_map.size():
		return
	var accent: Color = D.FLOORS[clampi(int(game.night_i), 0, D.FLOORS.size() - 1)].accent2
	for i in range(game.room_pillars.get(hazard_room, []).size()):
		_build_stage_pillar(game.room_pillars[hazard_room][i], i, accent)
	for i in range(game.room_spikes.get(hazard_room, []).size()):
		hazard_spikes.append(_build_stage_spike(game.room_spikes[hazard_room][i], i))
	if hazard_room == 0:
		_build_rest_corner(accent)


func _build_rest_corner(accent: Color) -> void:
	# Room zero's small backstage tea cart. It is scenery, not a collider: the
	# player can walk straight past it to any open door.
	var root := Node3D.new()
	root.name = "BackstageTeaCart"
	root.position = w3(game._rest_pos(), 0.0)
	hazard_root.add_child(root)
	var wood := _m(Color("#492a25"), 0.50, 0.12)
	var wood_hi := _m(Color("#855138"), 0.44, 0.16)
	var brass := _m(Color("#b58242"), 0.30, 0.64)
	var gold := _m(Color("#f0c575"), 0.27, 0.54, 0.045)
	var porcelain := _m(Color("#f2e3c9"), 0.28, 0.08, 0.025)
	var tea := _m(Color("#a94d32"), 0.26, 0.12, 0.06)
	var halo := _m(Color("#f0c474"), 0.35, 0.25, 0.5)
	var steam := _m(Color("#ffe7ba"), 0.75, 0.0, 0.35)
	# Warm ground halo, drawn as geometry so the cart belongs to the board.
	_mi(root, _tor(0.64, 0.675, 44), halo, Vector3(0.0, 0.02, 0.0),
		Vector3.ZERO, Vector3(1.0, 0.08, 1.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Two lacquered shelves on brass legs with four little wheels.
	_mi(root, _box(Vector3(1.58, 0.105, 0.84)), wood_hi, Vector3(0.0, 0.485, 0.0))
	_mi(root, _box(Vector3(1.46, 0.06, 0.72)), wood, Vector3(0.0, 0.175, 0.0))
	_mi(root, _box(Vector3(1.60, 0.045, 0.86)), gold, Vector3(0.0, 0.555, 0.0))
	for sx in [-0.68, 0.68]:
		for sz in [-0.32, 0.32]:
			_rod(root, Vector3(sx, 0.11, sz), Vector3(sx, 0.48, sz), 0.033, brass)
			_mi(root, _tor(0.067, 0.105, 24), gold, Vector3(sx, 0.115, sz),
				Vector3(PI * 0.5, 0.0, 0.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Copper samovar: foot, belly, neck, domed lid, knob and curved spout.
	_mi(root, _cyl(0.205, 0.255, 0.13, 20), brass, Vector3(-0.20, 0.645, 0.0))
	_mi(root, _sph(0.285, 20), brass, Vector3(-0.20, 0.885, 0.0),
		Vector3.ZERO, Vector3(1.0, 1.14, 1.0))
	_mi(root, _cyl(0.105, 0.135, 0.30, 18), brass, Vector3(-0.20, 1.205, 0.0))
	_mi(root, _tor(0.115, 0.145, 28), gold, Vector3(-0.20, 1.105, 0.0),
		Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
	_mi(root, _sph(0.165, 18), gold, Vector3(-0.20, 1.385, 0.0),
		Vector3.ZERO, Vector3(1.0, 0.63, 1.0))
	_mi(root, _sph(0.048, 12), porcelain, Vector3(-0.20, 1.49, 0.0))
	_rod(root, Vector3(0.015, 0.95, 0.035), Vector3(0.245, 1.125, 0.035), 0.043, brass)
	_rod(root, Vector3(0.245, 1.125, 0.035), Vector3(0.36, 1.105, 0.035), 0.035, brass)
	_mi(root, _sph(0.057, 14), gold, Vector3(0.365, 1.10, 0.035))
	_mi(root, _tor(0.168, 0.198, 28), gold, Vector3(-0.20, 0.92, -0.015),
		Vector3(PI * 0.5, 0.0, 0.0))
	# Three porcelain cups, saucers and tiny warm tea surfaces.
	var cup_spots := [Vector3(0.34, 0.625, -0.185), Vector3(0.52, 0.625, -0.03), Vector3(0.38, 0.625, 0.19)]
	for cp in cup_spots:
		_mi(root, _cyl(0.118, 0.124, 0.022, 18), porcelain, Vector3(cp.x, 0.585, cp.z))
		_mi(root, _cyl(0.078, 0.054, 0.115, 18), porcelain, cp)
		_mi(root, _cyl(0.064, 0.064, 0.009, 18), tea, Vector3(cp.x, 0.686, cp.z))
	# Stylised curls of steam; tiny unshadowed spheres avoid extra light passes.
	for puff in [
		[Vector3(-0.22, 1.59, 0.0), Vector3(1.0, 1.25, 1.0)],
		[Vector3(-0.30, 1.71, 0.0), Vector3(0.78, 1.2, 0.78)],
		[Vector3(-0.15, 1.81, 0.0), Vector3(0.55, 1.1, 0.55)],
	]:
		_mi(root, _sph(0.052, 14), steam, puff[0], Vector3.ZERO, puff[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _blade_mesh(base_radius: float, length: float, sides: int = 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = base_radius
	m.height = length
	m.radial_segments = sides
	m.rings = 1
	return m


func _build_stage_pillar(item: Dictionary, index: int, accent: Color) -> void:
	# A lacquered, fluted theatre column with a brass crown and a warm running
	# lamp. Everything is actual geometry so the key light, specular ridges and
	# long cast shadow agree with the 3D performers around it.
	var root := Node3D.new()
	root.name = "GildedStageColumn%d" % index
	root.position = w3(item.pos, 0.0)
	hazard_root.add_child(root)
	var R: float = maxf(0.54, float(item.radius) * SCALE)
	var obsidian := _m(Color("#1b1524"), 0.30, 0.42, 0.025)
	var lacquer := _m(Color("#4d1c30"), 0.25, 0.36, 0.03)
	var lacquer_hi := _m(Color("#81334a"), 0.23, 0.32, 0.04)
	var lacquer_dark := _m(Color("#251322"), 0.32, 0.40, 0.015)
	var bronze := _m(Color("#8e5d30"), 0.32, 0.60, 0.035)
	var gold := _m(Color("#e6b35f"), 0.27, 0.56, 0.075)
	var gold_hi := _m(Color("#f8d087"), 0.24, 0.46, 0.095)
	var lamp_mat := _m(accent.lerp(Color("#ffc36a"), 0.70), 0.26, 0.12, 0.68)

	# Low, weighty plinth with a glint of bronze on each step.
	_mi(root, _cyl(R * 1.05, R * 1.10, 0.085, 28), obsidian, Vector3(0.0, 0.0425, 0.0))
	_mi(root, _tor(R * 0.94, R * 1.045, 32), bronze, Vector3(0.0, 0.098, 0.0))
	_mi(root, _cyl(R * 0.92, R * 1.01, 0.075, 28), lacquer_dark, Vector3(0.0, 0.138, 0.0))
	_mi(root, _tor(R * 0.79, R * 0.895, 32), gold, Vector3(0.0, 0.187, 0.0))
	_mi(root, _cyl(R * 0.74, R * 0.82, 0.095, 28), lacquer, Vector3(0.0, 0.235, 0.0))
	_mi(root, _tor(R * 0.715, R * 0.80, 30), gold, Vector3(0.0, 0.286, 0.0))
	_studs_ring(root, Vector3(0.0, 0.201, 0.0), R * 0.845, 16, gold_hi, R * 0.028, true, PI / 16.0)

	# The lacquer drum: a real tapered cylinder with sixteen rounded reeds.
	var shaft_bottom := 0.30
	var shaft_top := 1.46
	_mi(root, _cyl(R * 0.66, R * 0.76, shaft_top - shaft_bottom, 28), lacquer,
		Vector3(0.0, (shaft_bottom + shaft_top) * 0.5, 0.0))
	for i in range(16):
		var a := TAU * float(i) / 16.0
		var bottom := Vector3(cos(a) * R * 0.745, shaft_bottom + 0.018, sin(a) * R * 0.745)
		var top := Vector3(cos(a) * R * 0.655, shaft_top - 0.018, sin(a) * R * 0.655)
		_rod(root, bottom, top, R * 0.052, lacquer_hi if i % 2 == 0 else lacquer_dark)

	# Brass collars bind the reeded drum; the medallion faces the viewer.
	_mi(root, _cyl(R * 0.775, R * 0.79, 0.09, 28), bronze, Vector3(0.0, 0.327, 0.0))
	_mi(root, _tor(R * 0.755, R * 0.82, 30), gold, Vector3(0.0, 0.375, 0.0))
	_mi(root, _cyl(R * 0.695, R * 0.73, 0.08, 28), bronze, Vector3(0.0, 1.455, 0.0))
	_mi(root, _tor(R * 0.685, R * 0.755, 30), gold, Vector3(0.0, 1.505, 0.0))
	_mi(root, _cyl(R * 0.205, R * 0.205, 0.052, 20), bronze,
		Vector3(0.0, 1.04, R * 0.705), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(root, _tor(R * 0.132, R * 0.182, 24), gold_hi,
		Vector3(0.0, 1.04, R * 0.73), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(root, _sph(R * 0.086, 12), gold_hi, Vector3(0.0, 1.04, R * 0.755))

	# Layered capital: a flared bell, a lacquer dish, gold lip and recessed ring.
	_mi(root, _cyl(R * 0.82, R * 0.70, 0.105, 28), bronze, Vector3(0.0, 1.59, 0.0))
	_mi(root, _tor(R * 0.81, R * 0.90, 32), gold_hi, Vector3(0.0, 1.65, 0.0))
	_mi(root, _cyl(R * 0.95, R * 0.88, 0.085, 32), lacquer_dark, Vector3(0.0, 1.70, 0.0))
	_mi(root, _tor(R * 0.90, R * 0.995, 32), bronze, Vector3(0.0, 1.743, 0.0))
	_mi(root, _tor(R * 0.575, R * 0.63, 30), gold_hi, Vector3(0.0, 1.748, 0.0))
	_studs_ring(root, Vector3(0.0, 1.752, 0.0), R * 0.77, 12, gold, R * 0.038, true, PI / 12.0)

	# The top lantern: a glowing pearl held in a brass crown, with a gyroscope
	# halo that slowly turns. A small real light spills onto the crown and floor.
	_mi(root, _cyl(R * 0.225, R * 0.36, 0.11, 20), bronze, Vector3(0.0, 1.795, 0.0))
	_mi(root, _tor(R * 0.235, R * 0.33, 26), gold_hi, Vector3(0.0, 1.845, 0.0))
	_mi(root, _sph(R * 0.228, 20), lamp_mat, Vector3(0.0, 2.012, 0.0))
	_mi(root, _tor(R * 0.285, R * 0.33, 26), gold_hi, Vector3(0.0, 2.01, 0.0),
		Vector3.ZERO, Vector3(1.0, 0.72, 1.0))
	var gimbal := Node3D.new()
	gimbal.position = Vector3(0.0, 2.012, 0.0)
	gimbal.rotation = Vector3(0.62, 0.0, 0.34)
	root.add_child(gimbal)
	var rotor := Node3D.new()
	gimbal.add_child(rotor)
	_mi(rotor, _tor(R * 0.325, R * 0.358, 26), gold_hi)
	_mi(rotor, _sph(R * 0.043, 10), gold_hi, Vector3(R * 0.342, 0.0, 0.0))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 2.0, 0.0)
	lamp.light_color = accent.lerp(Color("#ffd38a"), 0.58)
	lamp.light_energy = 0.52
	lamp.omni_range = 2.25
	lamp.omni_attenuation = 1.5
	root.add_child(lamp)
	hazard_pillars.append({"root": root, "rotor": rotor, "lamp_mat": lamp_mat, "lamp": lamp, "index": index})


func _build_stage_spike(item: Dictionary, index: int) -> Dictionary:
	# A recessed brass mechanism plate plus a rose of polished blades that rises
	# out of it. The whole fan is a real mesh, so its shadow moves with it.
	var root := Node3D.new()
	root.name = "ClockworkFloorTrap%d" % index
	root.position = w3(item.pos, 0.0)
	hazard_root.add_child(root)
	var S: float = maxf(0.55, float(item.radius) * SCALE)
	var iron := _m(Color("#191925"), 0.34, 0.56, 0.015)
	var iron_hi := _m(Color("#34303e"), 0.28, 0.58, 0.03)
	var bronze := _m(Color("#8d5e30"), 0.31, 0.62, 0.04)
	var brass := _m(Color("#dfaa58"), 0.27, 0.58, 0.08)
	var glow_col := Color("#d99e51")
	var glow_mat := _m(glow_col, 0.27, 0.38, 0.50)

	# Stepped collision plate with a beveled bronze lip and real bolt heads.
	_mi(root, _cyl(S * 0.985, S * 1.04, 0.055, 36), iron, Vector3(0.0, 0.0275, 0.0))
	_mi(root, _cyl(S * 0.875, S * 0.92, 0.036, 32), iron_hi, Vector3(0.0, 0.069, 0.0))
	_mi(root, _tor(S * 0.93, S * 1.015, 36), bronze, Vector3(0.0, 0.066, 0.0))
	_mi(root, _tor(S * 0.71, S * 0.765, 32), brass, Vector3(0.0, 0.085, 0.0),
		Vector3.ZERO, Vector3(1.0, 0.68, 1.0))
	_mi(root, _tor(S * 0.61, S * 0.665, 32), glow_mat, Vector3(0.0, 0.085, 0.0),
		Vector3.ZERO, Vector3(1.0, 0.62, 1.0))
	# Eight raised radial vanes around the well.
	for i in range(8):
		var a := TAU * float(i) / 8.0
		_mi(root, _box(Vector3(S * 0.035, 0.020, S * 0.195)), bronze,
			Vector3(cos(a) * S * 0.855, 0.078, sin(a) * S * 0.855),
			Vector3(0.0, -a + PI * 0.5, 0.0))
		_mi(root, _sph(S * 0.032, 10), brass,
			Vector3(cos(a + PI * 0.25) * S * 0.855, 0.092, sin(a + PI * 0.25) * S * 0.855))
	_mi(root, _cyl(S * 0.27, S * 0.31, 0.064, 22), bronze, Vector3(0.0, 0.086, 0.0))
	_mi(root, _tor(S * 0.235, S * 0.305, 26), brass, Vector3(0.0, 0.118, 0.0))
	_mi(root, _sph(S * 0.095, 14), glow_mat, Vector3(0.0, 0.115, 0.0), Vector3.ZERO,
		Vector3(1.0, 0.52, 1.0))

	# The rose: one tall centre lance and eight outward-swept facets.
	var riser := Node3D.new()
	riser.name = "RisingBladeRose"
	riser.position.y = -1.08
	riser.visible = false
	root.add_child(riser)
	var blade := _m(Color("#efb964"), 0.24, 0.52, 0.05)
	var blade_edge := _m(Color("#ffdc99"), 0.21, 0.40, 0.085)
	var centre_len: float = S * 1.34
	var centre := _mi(riser, _blade_mesh(S * 0.188, centre_len, 8), blade,
		Vector3(0.0, 0.065 + centre_len * 0.5, 0.0))
	centre.rotation.y = PI / 8.0
	_mi(riser, _tor(S * 0.145, S * 0.215, 24), blade_edge, Vector3(0.0, 0.075, 0.0),
		Vector3.ZERO, Vector3(1.0, 0.66, 1.0))
	for i in range(8):
		var a2 := TAU * float(i) / 8.0 + PI / 8.0
		var dir := Vector3(cos(a2) * sin(0.56), cos(0.56), sin(a2) * sin(0.56))
		var base := Vector3(cos(a2) * S * 0.30, 0.06, sin(a2) * S * 0.30)
		var length: float = S * (1.18 if i % 2 == 0 else 1.06)
		var side := _mi(riser, _blade_mesh(S * 0.118, length, 6), blade if i % 2 == 0 else blade_edge,
			base + dir * length * 0.5)
		side.quaternion = Quaternion(Vector3.UP, dir.normalized())
	return {"root": root, "riser": riser, "glow_mat": glow_mat, "spike": item}


func _animate_stage_hazards() -> void:
	var at: float = float(game.anim_time)
	for p in hazard_pillars:
		var rotor := p.rotor as Node3D
		if is_instance_valid(rotor):
			rotor.rotation.y = at * 0.42 + float(p.index) * 1.7
		var lamp_mat := p.lamp_mat as StandardMaterial3D
		lamp_mat.emission_energy_multiplier = 0.64 + 0.14 * sin(at * 2.25 + float(p.index) * 1.4)
	for h in hazard_spikes:
		var sp: Dictionary = h.spike
		var cyc: float = fposmod(float(game.sim_time) + float(sp.phase), 3.4)
		var active: bool = cyc < 0.68
		var warning: bool = cyc > 2.25 and cyc < 3.08
		var rise: float = 0.0
		if active:
			rise = 1.0 - pow(1.0 - clampf(cyc / 0.075, 0.0, 1.0), 3.0)
			if cyc > 0.56:
				rise = minf(rise, clampf((0.68 - cyc) / 0.12, 0.0, 1.0))
		var riser := h.riser as Node3D
		riser.visible = rise > 0.002
		riser.position.y = -1.08 * (1.0 - rise)
		var gm := h.glow_mat as StandardMaterial3D
		var gc := Color("#d99e51")
		var energy: float = 0.38
		if warning:
			var pulse: float = 0.5 + 0.5 * sin((cyc - 2.25) * 18.0)
			gc = Color("#ffb650").lerp(Color("#ffe19a"), pulse * 0.55)
			energy = 0.95 + pulse * 1.35
		elif active:
			gc = Color("#ffd486")
			energy = 2.05
		gm.albedo_color = gc
		gm.emission = gc
		gm.emission_energy_multiplier = energy


# ---------- world, camera, stage ----------
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070812")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8adc9")
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.2
	cam.far = 90.0
	add_child(cam)
	var target := Vector3(0.0, 0.25, -0.2)
	cam.look_at_from_position(target + Vector3(0.0, 15.25, 13.25), target, Vector3.UP)
	cam.current = true
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-54.0, -28.0, 0.0)
	key.light_color = Color("#ffe2bd")
	key.light_energy = 1.02
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 40.0
	add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-8.0, 4.5, 5.5)
	fill.light_color = Color("#ffbf8d")
	fill.light_energy = 2.2
	fill.omni_range = 16.0
	add_child(fill)
	follow_lights.append({"node": fill, "offset": Vector3(-8.0, 4.5, 5.5)})
	var cool := OmniLight3D.new()
	cool.position = Vector3(8.0, 4.0, 3.0)
	cool.light_color = Color("#83b9ff")
	cool.light_energy = 1.7
	cool.omni_range = 14.0
	add_child(cool)
	follow_lights.append({"node": cool, "offset": Vector3(8.0, 4.0, 3.0)})
	var front := SpotLight3D.new()
	front.position = Vector3(0.0, 8.5, 10.0)
	front.rotation_degrees = Vector3(-44.0, 0.0, 0.0)
	front.light_color = Color("#fff1d6")
	front.light_energy = 2.2
	front.spot_range = 24.0
	front.spot_angle = 34.0
	add_child(front)
	follow_lights.append({"node": front, "offset": Vector3(0.0, 8.5, 10.0)})


func _build_solo_room(fi: int) -> void:
	if fi == built_floor:
		return
	built_floor = fi
	for c in stage.get_children():
		c.queue_free()
	var f = D.FLOORS[fi]
	var ac: Color = f.accent
	var ac2: Color = f.accent2
	var floor_base: Color = f.floor_a
	var floor_b: Color = f.floor_b
	# Heavy wooden deck under the tiles.
	_mi(stage, _box(Vector3(20.0, 0.36, 9.9)), _m(Color("#171320"), 0.62, 0.15), Vector3(0.0, -0.33, 0.0))
	# Checkerboard dance floor: real tiles with tiny gaps for the grid to read in perspective.
	var cols := 8
	var rows := 12
	var tile_w := 19.39 / float(cols)
	var tile_d := 9.28 / float(rows)
	var light_col := floor_base.lerp(floor_b, 0.22).lightened(0.035)
	var dark_col := floor_base.lerp(floor_b, 0.52).darkened(0.06)
	var mat_a := _m(light_col, 0.56, 0.15)
	var mat_b := _m(dark_col, 0.56, 0.15)
	for r in range(rows):
		for c in range(cols):
			var cx := -9.695 + (float(c) + 0.5) * tile_w
			var cz := -4.64 + (float(r) + 0.5) * tile_d
			var mi := _mi(stage, _box(Vector3(tile_w - 0.025, 0.035, tile_d - 0.025)),
				mat_a if (r + c) % 2 == 0 else mat_b, Vector3(cx, -0.0175, cz))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Brass rim, like the lip of a proscenium model.
	var rim := _m(ac2.lerp(Color("#e9bd74"), 0.55), 0.33, 0.65)
	for sx in [-1.0, 1.0]:
		_mi(stage, _box(Vector3(0.11, 0.16, 9.46)), rim, Vector3(sx * 9.755, -0.015, 0.0))
	for sz in [-1.0, 1.0]:
		_mi(stage, _box(Vector3(19.62, 0.16, 0.11)), rim, Vector3(0.0, -0.015, sz * 4.725))
	# Every act gets its own architecture behind the dance floor.
	var wall_col: Color = f.bg.lightened(0.045).lerp(ac, 0.1)
	_mi(stage, _box(Vector3(20.2, 3.5, 0.24)), _m(wall_col, 0.82), Vector3(0.0, 1.25, -5.45))
	if fi == 0:
		_backdrop_backstage(ac, ac2, rim)
	elif fi == 1:
		_backdrop_inverted(ac, ac2, rim)
	else:
		_backdrop_clocktower(ac, ac2, rim)
	_mi(stage, _box(Vector3(20.1, 0.14, 0.5)), _m(rim.albedo_color, 0.4, 0.55), Vector3(0.0, 3.13, -4.92))
	# Footlights along the front lip.
	var bulb_col: Color = Color("#ffd58e") if fi == 0 else (Color("#d9caff") if fi == 1 else Color("#9ceada"))
	var bulb := _m(bulb_col, 0.3, 0.1, 2.6)
	for i in range(11):
		var lx := -8.8 + float(i) * 1.76
		_mi(stage, _sph(0.075), bulb, Vector3(lx, 0.105, 4.95))
		_mi(stage, _cyl(0.11, 0.14, 0.13), _m(Color("#3a2a22"), 0.5, 0.4), Vector3(lx, 0.055, 5.06))
	# Floor diagram for each act.
	# 地板上的节目单暗纹：嵌在木地板里的哑光漆，不能抢演员。
	var pattern_mat := _m(ac.darkened(0.18).lerp(Color("#d9b784"), 0.30), 0.66, 0.08)
	var pattern_soft := _m(ac2.darkened(0.22).lerp(ac, 0.28), 0.68, 0.06)
	if fi == 0:
		_mi(stage, _tor(2.79, 2.855, 56), pattern_mat, Vector3(0.0, 0.012, 0.0), Vector3.ZERO, Vector3(1.0, 0.08, 1.0))
		_mi(stage, _tor(1.52, 1.56, 44), pattern_soft, Vector3(0.0, 0.012, 0.0), Vector3.ZERO, Vector3(1.0, 0.08, 1.0))
	elif fi == 1:
		for i in range(3):
			var rr := 3.0 - float(i) * 0.72
			_mi(stage, _tor(rr, rr + 0.04, 48), pattern_mat if i != 1 else pattern_soft,
				Vector3(0.0, 0.012, 0.0), Vector3.ZERO, Vector3(1.0, 0.08, 0.62))
	else:
		_mi(stage, _tor(3.17, 3.225, 56), pattern_mat, Vector3(0.0, 0.012, 0.0), Vector3.ZERO, Vector3(1.0, 0.08, 1.0))
		_mi(stage, _tor(2.07, 2.105, 44), pattern_soft, Vector3(0.0, 0.012, 0.0), Vector3.ZERO, Vector3(1.0, 0.08, 1.0))
		for i in range(12):
			var a := TAU * float(i) / 12.0
			var tick := _mi(stage, _box(Vector3(0.095 if i % 3 == 0 else 0.045, 0.018, 0.34)), pattern_mat,
				Vector3(sin(a) * 2.78, 0.013, cos(a) * 2.78), Vector3(0.0, a, 0.0))
			tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------- one proscenium for each night ----------
func _backdrop_backstage(ac: Color, ac2: Color, rim: Material) -> void:
	# Act I — a working backstage: velvet wings, brass tie-backs and hanging lamps.
	var drapes := [Color("#261426"), Color("#361931"), Color("#24132a"), Color("#3d1d37"), Color("#281528")]
	for i in range(7):
		var dx := -9.0 + float(i) * 3.0
		var col: Color = drapes[i % drapes.size()].lerp(ac, 0.055)
		var cloth := _m(col, 0.9)
		var lining := _m(col.lightened(0.08), 0.86)
		_mi(stage, _cyl(0.42, 0.52, 3.2, 32), cloth, Vector3(dx, 1.35, -5.08))
		_mi(stage, _sph(0.46, 32), lining, Vector3(dx, 2.95, -5.08), Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
		# Folded velvet ribs and a tasselled tie-back ring on every wing.
		for k in range(4):
			var a := TAU * float(k) / 4.0 + 0.62
			_rod(stage, Vector3(dx + cos(a) * 0.38, 0.02, -5.08 + sin(a) * 0.38),
				Vector3(dx + cos(a) * 0.43, 2.72, -5.08 + sin(a) * 0.43), 0.032, lining)
		_mi(stage, _tor(0.418, 0.475, 32), rim, Vector3(dx, 2.12, -5.08), Vector3.ZERO, Vector3(1.0, 0.34, 1.0))
		_mi(stage, _sph(0.072, 20), rim, Vector3(dx + 0.46, 2.09, -4.78))
		_mi(stage, _cyl(0.0, 0.052, 0.25, 16), lining, Vector3(dx + 0.46, 1.92, -4.78))
	# Garlands of brass beads and flying ropes across the fly loft.
	var rope := _m(Color("#8a6a52"), 0.78, 0.08)
	for i in range(33):
		var t := float(i) / 32.0
		_mi(stage, _sph(0.036, 14), rim, Vector3(-9.4 + t * 18.8, 3.03 - absf(sin(t * PI * 5.0)) * 0.16, -4.84))
	for i in range(5):
		var rx := -7.8 + float(i) * 3.9
		_mi(stage, _tor(0.12, 0.18, 28), rim, Vector3(rx, 2.94, -4.84), Vector3(0.0, 0.0, PI * 0.5))
		for k in range(3):
			_rod(stage, Vector3(rx + float(k - 1) * 0.29, 2.8, -4.84),
				Vector3(rx + float(k - 1) * 0.45, 2.04 + 0.11 * float(k % 2), -4.84), 0.021, rope)
	# Warm barn-door lamps suspended over the wings.
	var brass := _m(Color("#8f6a44"), 0.38, 0.56)
	var lens := _m(Color("#ffd593"), 0.28, 0.12, 2.2)
	for lx in [-6.5, -2.15, 2.15, 6.5]:
		_rod(stage, Vector3(lx, 3.09, -4.87), Vector3(lx, 2.84, -4.78), 0.024, rope)
		_mi(stage, _cyl(0.13, 0.225, 0.31, 32), brass, Vector3(lx, 2.69, -4.72), Vector3(0.33, 0.0, 0.0))
		_mi(stage, _tor(0.152, 0.205, 28), rim, Vector3(lx, 2.545, -4.673), Vector3(PI * 0.5 + 0.33, 0.0, 0.0))
		_mi(stage, _sph(0.153, 28), lens, Vector3(lx, 2.525, -4.668))
		for f in range(4):
			var fa := float(f) * PI * 0.5 + PI * 0.25
			_mi(stage, _sph(0.042, 16), rim, Vector3(lx + cos(fa) * 0.16, 2.58, -4.68 + sin(fa) * 0.16))


func _backdrop_inverted(ac: Color, ac2: Color, rim: Material) -> void:
	# Act II — the auditorium has fallen upside down around hanging mirrors.
	var violet_iron := _m(Color("#665ca0"), 0.4, 0.4)
	var deep_glass := _m(Color("#574d8c").lerp(ac, 0.22), 0.2, 0.32, 0.32)
	var curtain_blue := _m(Color("#211e45"), 0.72, 0.06)
	for cx in [-6.15, 0.0, 6.15]:
		_mi(stage, _cyl(1.03, 1.03, 0.08, 64), deep_glass, Vector3(cx, 2.03, -5.19),
			Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.0, 1.0, 1.26))
		_mi(stage, _tor(0.995, 1.13, 64), rim, Vector3(cx, 2.03, -5.09), Vector3(PI * 0.5, 0.0, 0.0),
			Vector3(1.0, 1.0, 1.26))
		_mi(stage, _tor(0.76, 0.795, 56), violet_iron, Vector3(cx, 2.03, -5.08), Vector3(PI * 0.5, 0.0, 0.0),
			Vector3(1.0, 1.0, 1.26))
		_mi(stage, _box(Vector3(0.052, 1.95, 0.05)), violet_iron, Vector3(cx, 2.03, -5.095))
		_mi(stage, _box(Vector3(1.95, 0.052, 0.05)), violet_iron, Vector3(cx, 2.03, -5.09))
		for i in range(12):
			var a := TAU * float(i) / 12.0
			_mi(stage, _sph(0.036, 16), rim, Vector3(cx + cos(a) * 1.06, 2.03 + sin(a) * 1.34, -5.03))
		for a in [0.3, 1.05, 2.1, 2.75]:
			_mi(stage, _sph(0.034 + 0.021 * float(int(a * 10.0) % 2), 16), rim,
				Vector3(cx + cos(a) * 0.55, 2.03 + sin(a) * 0.93, -5.055))
	# Hanging chandeliers in the gaps between the mirrors.
	var candle := _m(Color("#dcd0ff"), 0.28, 0.08, 1.7)
	for sx in [-4.28, 4.28]:
		_rod(stage, Vector3(sx, 3.12, -4.83), Vector3(sx, 2.81, -4.61), 0.022, rim)
		_mi(stage, _tor(0.34, 0.425, 40), rim, Vector3(sx, 2.77, -4.6), Vector3.ZERO, Vector3(1.0, 0.42, 1.0))
		_mi(stage, _tor(0.17, 0.205, 32), violet_iron, Vector3(sx, 2.64, -4.6))
		for i in range(6):
			var ca := TAU * float(i) / 6.0 + 0.26
			_mi(stage, _sph(0.073, 24), candle, Vector3(sx + cos(ca) * 0.38, 2.75, -4.6 + sin(ca) * 0.38))
			_mi(stage, _cyl(0.0, 0.038, 0.18, 16), candle, Vector3(sx + cos(ca) * 0.38, 2.63, -4.6 + sin(ca) * 0.38))
		_mi(stage, _sph(0.11, 24), rim, Vector3(sx, 2.57, -4.6))
	# Audience chairs dangling from their feet on both sides.
	var chair := _m(Color("#433b79"), 0.58, 0.18)
	var chair_soft := _m(Color("#695c9f"), 0.7, 0.08)
	for i in range(4):
		var sx: float = [-8.55, -3.33, 3.33, 8.55][i]
		var cc := cx_form(sx)
		var tilt: float = -0.17 if i % 2 == 0 else 0.155
		_rod(stage, Vector3(sx, 3.11, -4.85), cc, 0.035, violet_iron)
		_mi(stage, _sph(0.31, 32), chair, cc + Vector3(0.0, -0.46, -0.025), Vector3(0.0, 0.0, PI + tilt), Vector3(0.94, 1.06, 0.25))
		_mi(stage, _tor(0.14, 0.198, 32), rim, cc + Vector3(0.0, -0.46, 0.055), Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.0, 1.16, 0.25))
		_mi(stage, _sph(0.295, 32), chair_soft, cc + Vector3(0.0, -0.18, 0.035), Vector3(0.0, 0.0, PI + tilt), Vector3(1.08, 0.32, 0.62))
		for side in [-1.0, 1.0]:
			_rod(stage, cc + Vector3(side * 0.235, -0.09, -0.15), Vector3(sx + side * 0.29 + tilt * 0.26, 2.17, -4.70), 0.035, chair)
			_rod(stage, cc + Vector3(side * 0.235, -0.09, 0.15), Vector3(sx + side * 0.29 + tilt * 0.26, 2.17, -4.53), 0.035, chair)
		var rail := _m(Color("#986246"), 0.5, 0.25)
		_mi(stage, _cyl(0.42, 0.5, 0.22, 32), rail, Vector3(sx, 1.82, -4.8), Vector3(0.0, 0.0, tilt))
		_mi(stage, _tor(0.29, 0.35, 32), rim, Vector3(sx, 1.82, -4.81), Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.0, 0.5, 1.0))
	# A pair of tattered side curtains, kept in indigo so the act reads cool.
	for sx in [-1.0, 1.0]:
		_mi(stage, _cyl(0.52, 1.1, 3.6, 32), curtain_blue, Vector3(sx * 10.2, 1.24, -4.58),
			Vector3(0.0, 0.0, sx * 0.12), Vector3(1.0, 1.0, 0.45))
		_rod(stage, Vector3(sx * 9.4, 0.03, -4.48), Vector3(sx * 9.33, 2.78, -4.48), 0.025, rim)


func cx_form(sx: float) -> Vector3:
	return Vector3(sx, 2.73, -4.75)


func _backdrop_clocktower(ac: Color, ac2: Color, rim: Material) -> void:
	# Act III — the last clock tower: a silent dial between two huge works.
	var bronze := _m(Color("#b88c52"), 0.36, 0.68)
	var bronze_dark := _m(Color("#66553d"), 0.5, 0.48)
	var teal := _m(Color("#286460").lerp(ac, 0.18), 0.46, 0.34)
	var glow := _m(Color("#79caba"), 0.3, 0.22, 0.38)
	var dial := _m(Color("#cbbd98").lerp(Color("#0a1419"), 0.2), 0.58, 0.12)
	var cy := 2.08
	_mi(stage, _cyl(1.48, 1.48, 0.15, 64), bronze_dark, Vector3(0.0, cy, -5.15), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(stage, _cyl(1.28, 1.28, 0.1, 64), dial, Vector3(0.0, cy, -5.055), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(stage, _tor(1.275, 1.44, 64), bronze, Vector3(0.0, cy, -4.99), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(stage, _tor(0.86, 0.90, 56), glow, Vector3(0.0, cy, -4.96), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(stage, _tor(0.56, 0.59, 48), bronze_dark, Vector3(0.0, cy, -4.955), Vector3(PI * 0.5, 0.0, 0.0))
	for i in range(12):
		var a := TAU * float(i) / 12.0
		var major := i % 3 == 0
		_mi(stage, _box(Vector3(0.07 if major else 0.04, 0.24 if major else 0.12, 0.035)), bronze_dark,
			Vector3(sin(a) * 1.01, cy + cos(a) * 1.01, -4.93), Vector3(0.0, 0.0, -a))
	for i in range(16):
		var a := TAU * float(i) / 16.0 + 0.1
		_mi(stage, _sph(0.029, 14), rim, Vector3(cos(a) * 1.385, cy + sin(a) * 1.385, -4.965))
	# Hands set a few minutes before midnight.
	_mi(stage, _box(Vector3(0.072, 0.88, 0.052)), bronze_dark, Vector3(0.19, cy + 0.27, -4.90), Vector3(0.0, 0.0, -0.48))
	_mi(stage, _sph(0.12, 28), bronze, Vector3(0.0, cy, -4.865))
	_mi(stage, _sph(0.07, 20), glow, Vector3(0.0, cy, -4.79))
	for si in [-1.0, 1.0]:
		_clockwork_gear(si * 6.45, 2.06, 1.42, 16, teal if si < 0 else bronze_dark, bronze if si < 0 else teal)
		_mi(stage, _sph(0.2, 28), bronze if si < 0 else bronze_dark, Vector3(si * 6.45, 2.06, -4.97))
		_mi(stage, _sph(0.095, 20), glow, Vector3(si * 6.45, 2.06, -4.85))
	# A pendulum caught mid-swing.
	_rod(stage, Vector3(3.24, 3.1, -4.78), Vector3(2.92, 1.56, -4.78), 0.055, bronze)
	_mi(stage, _tor(0.24, 0.34, 40), bronze, Vector3(2.92, 1.37, -4.74), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(stage, _sph(0.20, 32), teal, Vector3(2.92, 1.37, -4.73), Vector3.ZERO, Vector3(1.0, 1.0, 0.35))
	_mi(stage, _sph(0.085, 20), glow, Vector3(2.89, 1.41, -4.665))
	_mi(stage, _cyl(0.08, 0.12, 0.22, 24), bronze, Vector3(3.24, 3.1, -4.78), Vector3(0.0, 0.0, 0.14))


func _clockwork_gear(cx: float, cy: float, radius: float, teeth: int, metal: Material, trim: Material) -> void:
	_mi(stage, _tor(radius * 0.76, radius * 0.92, 64), metal, Vector3(cx, cy, -5.1), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(stage, _tor(radius * 0.42, radius * 0.48, 48), trim, Vector3(cx, cy, -5.07), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(stage, _cyl(radius * 0.22, radius * 0.22, 0.12, 32), trim, Vector3(cx, cy, -5.09), Vector3(PI * 0.5, 0.0, 0.0))
	for k in range(teeth):
		var a := TAU * float(k) / float(teeth)
		_mi(stage, _box(Vector3(radius * 0.18, radius * 0.21, 0.13)), metal,
			Vector3(cx + sin(a) * radius * 0.99, cy + cos(a) * radius * 0.99, -5.09), Vector3(0.0, 0.0, -a))
	for k in range(8):
		var a := TAU * float(k) / 8.0
		_rod(stage, Vector3(cx, cy, -5.12), Vector3(cx + sin(a) * radius * 0.82, cy + cos(a) * radius * 0.82, -5.12), 0.045, trim)


# ---------- miniature performers ----------
func _build_player(ci: int) -> Node3D:
	var root := Node3D.new()
	var r := _rig(root)
	match ci:
		0:
			_populate_ati(r)
		1:
			_populate_white(r)
		2:
			_populate_xiang(r)
		3:
			_populate_jingzhe(r)
		4:
			_populate_feiling(r)
		_:
			_populate_huike(r)
	return root


func _populate_ati(r: Node3D) -> void:
	# Sleepless drummer: a real little person in a crimson tailcoat, hugging a
	# brass-rimmed parade drum. His restless rose-coloured hair is tied with
	# the old ribbon tails; two crossed drumsticks serve as a hair ornament.
	var crimson := _m(Color("#b53048"), 0.38, 0.08, 0.03)
	var red_dark := _m(Color("#641d31"), 0.44, 0.08, 0.02)
	var rose := _m(Color("#e86574"), 0.34, 0.1, 0.08)
	var cream := _m(Color("#f2dfb8"), 0.5, 0.03, 0.05)
	var skin := _m(Color("#f3c9aa"), 0.5, 0.0, 0.16)
	var blush := _m(Color("#dc777b"), 0.55, 0.02, 0.05)
	var gold := _m(Color("#f0bd6c"), 0.28, 0.62, 0.02)
	var pale_gold := _m(Color("#ffe2a4"), 0.32, 0.42, 0.15)
	var ink := _m(Color("#2a1421"), 0.36)
	var hair := _m(Color("#4d1f32"), 0.42, 0.07)
	var hair_hi := _m(Color("#a5304f"), 0.36, 0.08, 0.07)
	var boot := _m(Color("#231722"), 0.4, 0.12)

	# Little buckled boots and narrow trousers.
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.10, 24), boot, Vector3(side * 0.15, 0.064, 0.075), Vector3.ZERO, Vector3(1.0, 0.74, 1.48))
		_mi(r, _box(Vector3(0.105, 0.034, 0.04)), gold, Vector3(side * 0.15, 0.075, 0.192))
		_mi(r, _sph(0.031, 16), rose, Vector3(side * 0.15, 0.111, 0.162))
		_rod(r, Vector3(side * 0.145, 0.13, -0.005), Vector3(side * 0.155, 0.30, 0.0), 0.071, crimson)
		_mi(r, _tor(0.066, 0.087, 22), cream, Vector3(side * 0.153, 0.175, 0.0), Vector3.ZERO, Vector3(1.0, 0.42, 1.0))
		_rod(r, Vector3(side * 0.155, 0.295, 0.0), Vector3(side * 0.15, 0.49, -0.005), 0.083, red_dark)
		_mi(r, _sph(0.087, 23), red_dark, Vector3(side * 0.151, 0.35, 0.04), Vector3.ZERO, Vector3(1.0, 0.86, 1.0))

	# The split tails of the conductor's coat.
	for i in range(3):
		var f: float = float(i) - 1.0
		var tail := Vector3(f * 0.175, 0.21 - absf(f) * 0.028, -0.305 - absf(f) * 0.018)
		_mi(r, _box(Vector3(0.22, 0.048, 0.5)), crimson if i == 1 else red_dark, tail, Vector3(-0.15, -f * 0.3, 0.0))
		_mi(r, _box(Vector3(0.036, 0.052, 0.455)), gold if i == 1 else rose, tail + Vector3(0.0, 0.012, -0.018), Vector3(-0.15, -f * 0.3, 0.0))
		_mi(r, _sph(0.033, 16), pale_gold, tail + Vector3(f * 0.075, -0.036, -0.255))

	# Coat skirt, brass hem and the velvet waistcoat.
	_mi(r, _cyl(0.224, 0.355, 0.30, 42), crimson, Vector3(0.0, 0.485, 0.0))
	_mi(r, _tor(0.307, 0.363, 44), gold, Vector3(0.0, 0.33, 0.0), Vector3.ZERO, Vector3(1.0, 0.27, 0.95))
	_mi(r, _tor(0.214, 0.25, 38), pale_gold, Vector3(0.0, 0.638, 0.0), Vector3.ZERO, Vector3(1.0, 0.42, 0.96))
	_studs_ring(r, Vector3(0.0, 0.363, 0.0), 0.337, 15, cream, 0.017)
	_mi(r, _sph(0.305, 32), crimson, Vector3(0.0, 0.765, -0.006), Vector3.ZERO, Vector3(1.03, 0.93, 0.72))
	_mi(r, _sph(0.205, 28), rose, Vector3(0.0, 0.795, 0.174), Vector3.ZERO, Vector3(0.9, 0.94, 0.36))
	for side in [-1.0, 1.0]:
		_rod(r, Vector3(side * 0.09, 0.894, 0.214), Vector3(side * 0.22, 0.674, 0.203), 0.015, gold)
		_rod(r, Vector3(side * 0.164, 0.875, 0.216), Vector3(side * 0.245, 0.704, 0.19), 0.011, pale_gold)
		for k in range(3):
			_mi(r, _sph(0.024, 18), gold, Vector3(side * 0.077, 0.795 - float(k) * 0.066, 0.219 - float(k) * 0.015))

	# Cream ruff, a tiny rose bow tie, and precious shoulder epaulettes.
	for i in range(9):
		var ca: float = -1.14 + float(i) * 0.285
		_mi(r, _sph(0.065, 20), cream, Vector3(sin(ca) * 0.185, 0.998 - absf(ca) * 0.004, cos(ca) * 0.184 + 0.02),
			Vector3(0.0, 0.0, -ca * 0.3), Vector3(0.86, 0.62, 1.2))
	_mi(r, _tor(0.168, 0.214, 32), gold, Vector3(0.0, 1.026, 0.01), Vector3.ZERO, Vector3(1.0, 0.3, 1.0))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.077, 22), rose, Vector3(side * 0.074, 1.015, 0.236), Vector3(0.0, 0.0, side * 0.26), Vector3(1.0, 0.66, 0.5))
	_mi(r, _sph(0.035, 20), pale_gold, Vector3(0.0, 1.015, 0.264), Vector3.ZERO, Vector3(1.0, 1.0, 0.55))

	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.13, 26), crimson, Vector3(side * 0.302, 0.855, 0.01), Vector3.ZERO, Vector3(1.0, 0.95, 0.95))
		_mi(r, _sph(0.121, 24), gold, Vector3(side * 0.304, 0.93, 0.01), Vector3.ZERO, Vector3(1.0, 0.36, 1.0))
		_studs_ring(r, Vector3(side * 0.304, 0.922, 0.01), 0.1, 8, pale_gold, 0.016, false)
		for k in range(3):
			_mi(r, _sph(0.021, 16), gold if k != 1 else rose, Vector3(side * (0.385 + float(k) * 0.018), 0.88 - float(k) * 0.016, 0.032))
		var shoulder := Vector3(side * 0.315, 0.855, 0.025)
		var elbow := Vector3(side * 0.42, 0.7, 0.105)
		var hand := Vector3(side * 0.252, 0.683, 0.292)
		_rod(r, shoulder, elbow, 0.078, crimson)
		_mi(r, _sph(0.083, 24), crimson, elbow, Vector3.ZERO, Vector3(1.0, 0.95, 1.0))
		_rod(r, elbow, hand, 0.064, rose)
		_mi(r, _tor(0.054, 0.079, 22), gold, elbow.lerp(hand, 0.32), Vector3(0.58, 0.0, side * 0.68))
		_mi(r, _sph(0.076, 24), cream, hand, Vector3.ZERO, Vector3(0.98, 0.88, 1.05))
		# A white drumstick held in each gloved hand.
		var stick_tip := Vector3(side * 0.08, 0.91, 0.36)
		_rod(r, hand + Vector3(side * 0.026, 0.045, 0.018), stick_tip, 0.015, cream)
		_mi(r, _sph(0.04, 20), pale_gold, stick_tip)
		_mi(r, _sph(0.031, 18), gold, hand + Vector3(side * 0.018, 0.032, 0.01))

	# The parade drum he hugs against his belly.
	var drum_c := Vector3(0.0, 0.62, 0.292)
	_mi(r, _cyl(0.224, 0.224, 0.15, 48), crimson, drum_c + Vector3(0.0, 0.058, 0.0))
	_mi(r, _cyl(0.209, 0.209, 0.022, 48), cream, drum_c + Vector3(0.0, 0.139, 0.0))
	_mi(r, _tor(0.199, 0.236, 44), gold, drum_c + Vector3(0.0, 0.148, 0.0), Vector3.ZERO, Vector3(1.0, 0.36, 1.0))
	_mi(r, _tor(0.2, 0.236, 44), gold, drum_c + Vector3(0.0, -0.025, 0.0), Vector3.ZERO, Vector3(1.0, 0.34, 1.0))
	_mi(r, _cyl(0.204, 0.204, 0.02, 44), red_dark, drum_c + Vector3(0.0, -0.032, 0.0))
	_studs_ring(r, drum_c + Vector3(0.0, 0.044, 0.0), 0.225, 18, pale_gold, 0.017)
	for i in range(12):
		var la: float = TAU * float(i) / 12.0 + 0.2
		_rod(r, drum_c + Vector3(cos(la) * 0.217, 0.128, sin(la) * 0.217),
			drum_c + Vector3(cos(la + 0.2) * 0.218, 0.01, sin(la + 0.2) * 0.218), 0.009, pale_gold)
	# A little golden music note on the shell.
	for k in range(2):
		var nx: float = -0.066 + float(k) * 0.125
		_mi(r, _sph(0.035, 18), gold, Vector3(nx, 0.648 - float(k) * 0.011, 0.514), Vector3.ZERO, Vector3(1.2, 0.82, 0.34))
		_mi(r, _box(Vector3(0.015, 0.112, 0.016)), gold, Vector3(nx + 0.036, 0.69 - float(k) * 0.011, 0.513))
	_rod(r, Vector3(-0.03, 0.746, 0.513), Vector3(0.095, 0.711, 0.511), 0.02, gold)
	# Leather sling over both shoulders.
	for side in [-1.0, 1.0]:
		_rod(r, Vector3(side * 0.255, 0.952, 0.128), Vector3(side * 0.188, 0.742, 0.284), 0.022, red_dark)
		_mi(r, _sph(0.028, 16), gold, Vector3(side * 0.209, 0.81, 0.229))

	# Head and unruly, rose-streaked hair.
	_mi(r, _cyl(0.104, 0.127, 0.12, 28), skin, Vector3(0.0, 1.005, 0.02))
	_mi(r, _sph(0.25, 36), skin, Vector3(0.0, 1.165, 0.037), Vector3.ZERO, Vector3(0.96, 1.0, 0.9))
	_mi(r, _sph(0.27, 32), hair, Vector3(0.0, 1.228, -0.038), Vector3.ZERO, Vector3(1.02, 0.97, 0.94))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.055, 22), skin, Vector3(side * 0.228, 1.147, 0.028), Vector3.ZERO, Vector3(0.66, 1.0, 0.78))
		_mi(r, _tor(0.03, 0.048, 22), gold, Vector3(side * 0.247, 1.084, 0.036), Vector3(0.0, 0.0, PI * 0.5))
	_mi(r, _sph(0.151, 26), hair, Vector3(0.0, 1.348, 0.14), Vector3(-0.12, 0.0, 0.17), Vector3(1.16, 0.67, 0.83))
	_mi(r, _sph(0.12, 24), hair_hi, Vector3(-0.153, 1.316, 0.164), Vector3(0.0, 0.25, 0.32), Vector3(0.94, 0.66, 0.84))
	_mi(r, _sph(0.135, 24), hair, Vector3(0.164, 1.318, 0.154), Vector3(0.0, -0.22, -0.31), Vector3(0.92, 0.66, 0.8))
	_mi(r, _sph(0.112, 24), hair_hi, Vector3(-0.052, 1.42, -0.014), Vector3(0.0, 0.0, 0.28), Vector3(1.12, 0.66, 0.84))
	_mi(r, _sph(0.088, 22), hair, Vector3(0.098, 1.386, 0.008), Vector3(0.0, 0.0, -0.36), Vector3(0.94, 0.66, 0.82))
	_mi(r, _sph(0.042, 20), hair_hi, Vector3(0.082, 1.372, 0.197), Vector3(0.0, 0.0, -0.35), Vector3(1.4, 0.55, 0.52))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.074, 22), hair, Vector3(side * 0.198, 1.242, 0.103), Vector3(0.0, 0.0, side * 0.34), Vector3(0.76, 1.25, 0.82))
	# Two crossed drumsticks caught in the hair like a crown.
	_rod(r, Vector3(-0.186, 1.37, -0.09), Vector3(0.222, 1.55, -0.079), 0.015, gold)
	_rod(r, Vector3(0.186, 1.37, -0.108), Vector3(-0.222, 1.55, -0.079), 0.015, gold)
	_mi(r, _sph(0.034, 18), pale_gold, Vector3(0.222, 1.55, -0.079))
	_mi(r, _sph(0.034, 18), pale_gold, Vector3(-0.222, 1.55, -0.079))

	# Porcelain face: sleepy dark eyes, gold catchlights, freckles and a small
	# lopsided smile. Everything is placed on the front (+z) hemisphere.
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.048, 26), ink, Vector3(side * 0.095, 1.166, 0.245), Vector3(0.0, 0.0, side * 0.08), Vector3(1.28, 0.72, 0.32))
		_mi(r, _sph(0.016, 16), pale_gold, Vector3(side * 0.079, 1.183, 0.261), Vector3.ZERO, Vector3(1.0, 0.8, 0.3))
		_mi(r, _box(Vector3(0.098, 0.016, 0.022)), hair, Vector3(side * 0.098, 1.236, 0.238), Vector3(0.0, 0.0, side * 0.16))
		_mi(r, _sph(0.054, 22), blush, Vector3(side * 0.163, 1.109, 0.218), Vector3.ZERO, Vector3(1.0, 0.52, 0.24))
		for k in range(2):
			_mi(r, _sph(0.011, 14), gold, Vector3(side * (0.075 + float(k) * 0.035), 1.113, 0.260 - float(k) * 0.004))
	_mi(r, _sph(0.026, 20), skin, Vector3(0.0, 1.125, 0.266), Vector3.ZERO, Vector3(0.9, 0.84, 0.75))
	_mi(r, _sph(0.034, 22), ink, Vector3(0.016, 1.072, 0.245), Vector3(0.0, 0.0, -0.15), Vector3(1.36, 0.42, 0.3))
	_mi(r, _sph(0.022, 18), rose, Vector3(0.015, 1.061, 0.252), Vector3.ZERO, Vector3(1.1, 0.34, 0.28))

	# The old ribbon tails are now tied into a bow at the back of his hair.
	_mi(r, _sph(0.087, 22), rose, Vector3(0.0, 1.255, -0.269), Vector3.ZERO, Vector3(1.25, 0.72, 0.62))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.125, 24), rose if side < 0.0 else hair_hi, Vector3(side * 0.153, 1.276, -0.257), Vector3(0.0, 0.0, side * 0.36), Vector3(1.42, 0.61, 0.36))
		_mi(r, _box(Vector3(0.076, 0.031, 0.58)), rose if side < 0.0 else crimson, Vector3(side * 0.19, 0.83, -0.392), Vector3(-0.22, side * 0.21, side * 0.18))
		_mi(r, _box(Vector3(0.025, 0.034, 0.532)), pale_gold, Vector3(side * 0.204, 0.846, -0.394), Vector3(-0.22, side * 0.21, side * 0.18))
		_mi(r, _sph(0.034, 16), pale_gold, Vector3(side * 0.249, 0.584, -0.431))


func _populate_white(r: Node3D) -> void:
	# The understudy seamstress: a personable, bespectacled seamstress in
	# sea-green silk. Twin pin-buns, pearl-tipped braids, a ruffled apron,
	# an oversized silver needle and a rose-thread spool replace the old
	# pincushion body. Her pink pincushion survives as a hip charm.
	var deep := _m(Color("#103e43"), 0.44, 0.07)
	var teal := _m(Color("#1d8f8c"), 0.36, 0.13, 0.03)
	var aqua := _m(Color("#48c1b2"), 0.33, 0.1, 0.07)
	var mint := _m(Color("#9ce1d1"), 0.4, 0.06, 0.07)
	var ivory := _m(Color("#fff0d7"), 0.44, 0.02, 0.08)
	var rose := _m(Color("#ed8b9d"), 0.36, 0.05, 0.1)
	var thread_rose := _m(Color("#ff9aab"), 0.33, 0.04, 0.2)
	var gold := _m(Color("#edc174"), 0.29, 0.56, 0.02)
	var pearl := _m(Color("#fff2d9"), 0.25, 0.15, 0.12)
	var steel := _m(Color("#d6e7e5"), 0.22, 0.84, 0.06)
	var skin := _m(Color("#f8ddca"), 0.5, 0.0, 0.15)
	var blush := _m(Color("#e5858c"), 0.5, 0.0, 0.04)
	var ink := _m(Color("#17323a"), 0.34)
	var hair := _m(Color("#258785"), 0.39, 0.1, 0.04)
	var hair_hi := _m(Color("#71d4c4"), 0.34, 0.12, 0.09)

	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.098, 24), deep, Vector3(side * 0.144, 0.064, 0.07), Vector3.ZERO, Vector3(1.0, 0.74, 1.48))
		_mi(r, _box(Vector3(0.10, 0.03, 0.036)), gold, Vector3(side * 0.144, 0.077, 0.183))
		_mi(r, _sph(0.03, 16), pearl, Vector3(side * 0.144, 0.11, 0.161))
		_rod(r, Vector3(side * 0.136, 0.15, -0.004), Vector3(side * 0.148, 0.38, -0.005), 0.063, ivory)
		_mi(r, _tor(0.055, 0.078, 22), teal, Vector3(side * 0.145, 0.185, 0.0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))
		_mi(r, _sph(0.066, 22), deep, Vector3(side * 0.146, 0.285, 0.028), Vector3.ZERO, Vector3(1.0, 0.86, 0.94))
		_rod(r, Vector3(side * 0.147, 0.28, 0.0), Vector3(side * 0.145, 0.45, 0.0), 0.071, teal)

	# Tiered petticoat with sixteen hand-cut ruffle petals.
	_mi(r, _cyl(0.205, 0.375, 0.38, 48), deep, Vector3(0.0, 0.405, 0.0))
	for i in range(16):
		var pa: float = TAU * float(i) / 16.0 + 0.11
		var pdir: Vector2 = Vector2.from_angle(pa)
		var petal := _mi(r, _sph(0.102, 22), teal if i % 2 == 0 else aqua,
			Vector3(pdir.x * 0.294, 0.292 + 0.018 * sin(float(i) * 2.2), pdir.y * 0.286),
			Vector3.ZERO, Vector3(0.78, 1.1, 0.46))
		petal.rotation = Vector3(-0.38, -pa + PI * 0.5, 0.0)
		_mi(r, _sph(0.026, 16), pearl if i % 4 == 0 else gold, Vector3(pdir.x * 0.382, 0.225, pdir.y * 0.342))
	_mi(r, _tor(0.318, 0.385, 48), aqua, Vector3(0.0, 0.263, 0.0), Vector3.ZERO, Vector3(1.0, 0.3, 0.95))
	_mi(r, _tor(0.363, 0.392, 48), gold, Vector3(0.0, 0.226, 0.0), Vector3.ZERO, Vector3(1.0, 0.25, 0.95))
	_mi(r, _tor(0.273, 0.336, 44), mint, Vector3(0.0, 0.338, 0.0), Vector3.ZERO, Vector3(1.0, 0.24, 0.95))
	_studs_ring(r, Vector3(0.0, 0.39, 0.0), 0.322, 24, pearl, 0.017)
	# Second, shorter overskirt with a scalloped gilded edge.
	_mi(r, _cyl(0.19, 0.285, 0.27, 44), teal, Vector3(0.0, 0.507, 0.0))
	_mi(r, _tor(0.252, 0.298, 42), gold, Vector3(0.0, 0.379, 0.0), Vector3.ZERO, Vector3(1.0, 0.25, 0.97))
	for i in range(10):
		var oa: float = -1.26 + float(i) * 0.28
		_mi(r, _sph(0.059, 20), aqua if i % 2 == 0 else mint, Vector3(sin(oa) * 0.247, 0.454, cos(oa) * 0.227), Vector3.ZERO, Vector3(0.82, 0.92, 0.45))

	# Ivory apron and ruffled hem down the front.
	_mi(r, _sph(0.205, 28), ivory, Vector3(0.0, 0.505, 0.213), Vector3.ZERO, Vector3(0.76, 1.0, 0.2))
	for i in range(6):
		var aa: float = -0.62 + float(i) * 0.248
		_mi(r, _sph(0.061, 20), ivory, Vector3(sin(aa) * 0.156, 0.326, 0.24 + cos(aa) * 0.03), Vector3.ZERO, Vector3(0.88, 1.11, 0.36))
	# Gold measuring ribbon with dark stitched ticks across the waist.
	_mi(r, _box(Vector3(0.395, 0.035, 0.022)), gold, Vector3(0.0, 0.628, 0.227), Vector3(0.0, 0.0, 0.075))
	for k in range(9):
		_mi(r, _box(Vector3(0.007, 0.022 if k % 2 == 0 else 0.014, 0.012)), deep, Vector3(-0.166 + float(k) * 0.041, 0.628 + float(k) * 0.003 - 0.008, 0.239), Vector3(0.0, 0.0, 0.075))

	# Bodice, ivory bib and ribbon lacing.
	_mi(r, _cyl(0.195, 0.19, 0.25, 44), deep, Vector3(0.0, 0.767, 0.0))
	_mi(r, _sph(0.255, 30), teal, Vector3(0.0, 0.853, -0.008), Vector3.ZERO, Vector3(1.03, 0.82, 0.72))
	_mi(r, _sph(0.18, 26), ivory, Vector3(0.0, 0.838, 0.148), Vector3.ZERO, Vector3(0.78, 0.84, 0.28))
	_mi(r, _tor(0.178, 0.22, 36), gold, Vector3(0.0, 0.658, 0.0), Vector3.ZERO, Vector3(1.0, 0.32, 0.93))
	for k in range(5):
		var ly: float = 0.806 + float(k) * 0.04
		_rod(r, Vector3(-0.071, ly + 0.022, 0.207), Vector3(0.071, ly, 0.212), 0.011, rose)
		_rod(r, Vector3(0.071, ly + 0.022, 0.207), Vector3(-0.071, ly, 0.212), 0.011, rose)
		_mi(r, _sph(0.015, 14), gold, Vector3(0.0, ly + 0.011, 0.214))
	_mi(r, _sph(0.04, 20), gold, Vector3(0.0, 0.872, 0.211), Vector3.ZERO, Vector3(1.0, 1.0, 0.45))
	_mi(r, _sph(0.024, 18), thread_rose, Vector3(0.0, 0.872, 0.232), Vector3.ZERO, Vector3(1.0, 1.0, 0.45))

	# Pleated ivory ruff, a high aqua collar and tiny rose piping.
	for i in range(9):
		var ca: float = -1.15 + float(i) * 0.287
		_mi(r, _sph(0.07, 21), ivory, Vector3(sin(ca) * 0.181, 0.999 + 0.007 * cos(float(i)), cos(ca) * 0.181 + 0.017),
			Vector3.ZERO, Vector3(0.86, 0.64, 1.22))
	_mi(r, _tor(0.162, 0.207, 34), aqua, Vector3(0.0, 1.034, 0.012), Vector3.ZERO, Vector3(1.0, 0.34, 1.0))
	_mi(r, _tor(0.15, 0.173, 32), rose, Vector3(0.0, 1.054, 0.012), Vector3.ZERO, Vector3(1.0, 0.27, 1.0))

	# Sleeve puffs, gold arm-bands, gloved hands with needle and thread spool.
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.14, 28), mint, Vector3(side * 0.297, 0.876, 0.015), Vector3.ZERO, Vector3(1.0, 0.95, 0.94))
		_mi(r, _tor(0.061, 0.093, 26), gold, Vector3(side * 0.323, 0.943, 0.028), Vector3(0.12, 0.0, side * 0.53), Vector3(1.0, 0.45, 1.0))
		for k in range(4):
			_mi(r, _sph(0.023, 16), pearl if k % 2 == 0 else gold, Vector3(side * (0.308 + float(k) * 0.022), 0.83 - float(k) * 0.011, 0.128))
		var shoulder := Vector3(side * 0.31, 0.86, 0.028)
		var elbow := Vector3(side * 0.416, 0.722, 0.102)
		var hand := Vector3(side * 0.318, 0.753, 0.314)
		_rod(r, shoulder, elbow, 0.077, aqua)
		_mi(r, _sph(0.086, 24), aqua, elbow)
		_rod(r, elbow, hand, 0.061, mint)
		_mi(r, _tor(0.057, 0.082, 24), gold, elbow.lerp(hand, 0.62), Vector3(0.58, 0.0, side * 0.8))
		_mi(r, _sph(0.072, 24), ivory, hand, Vector3.ZERO, Vector3(0.98, 0.9, 1.05))
		_mi(r, _sph(0.034, 18), rose, hand + Vector3(side * -0.036, 0.027, 0.026))

	# The giant silver needle: its eye, long shank and sharp gilded point.
	var needle_base := Vector3(0.285, 0.672, 0.31)
	var needle_tip := Vector3(0.566, 1.064, 0.401)
	_rod(r, needle_base, needle_tip, 0.013, steel)
	_mi(r, _cyl(0.0, 0.021, 0.065, 18), steel, needle_tip.lerp(needle_base, 0.018), Vector3(0.0, 0.0, 0.47))
	_mi(r, _tor(0.024, 0.046, 24), steel, needle_base.lerp(needle_tip, 0.07), Vector3(1.16, 0.0, 0.53))
	_mi(r, _sph(0.03, 18), pearl, needle_tip.lerp(needle_base, 0.055))
	# A rose thread spirals from the eye down the sleeve.
	_rod(r, Vector3(0.309, 0.718, 0.34), Vector3(0.255, 0.67, 0.295), 0.011, thread_rose)
	_rod(r, Vector3(0.255, 0.67, 0.295), Vector3(0.17, 0.724, 0.25), 0.011, thread_rose)
	_mi(r, _sph(0.024, 16), thread_rose, Vector3(0.17, 0.724, 0.25))
	# Spool of luminous rose thread in her left hand.
	var spool_c := Vector3(-0.327, 0.796, 0.337)
	_mi(r, _cyl(0.078, 0.078, 0.108, 30), thread_rose, spool_c)
	_mi(r, _tor(0.058, 0.081, 24), rose, spool_c + Vector3(0.0, 0.025, 0.0), Vector3.ZERO, Vector3(1.0, 0.25, 1.0))
	_mi(r, _tor(0.058, 0.081, 24), rose, spool_c + Vector3(0.0, -0.028, 0.0), Vector3.ZERO, Vector3(1.0, 0.25, 1.0))
	for k in range(2):
		_mi(r, _cyl(0.095, 0.095, 0.022, 30), gold, spool_c + Vector3(0.0, (0.07 if k == 0 else -0.07), 0.0))
	_mi(r, _tor(0.022, 0.046, 20), gold, spool_c + Vector3(0.0, 0.086, 0.0), Vector3.ZERO, Vector3(1.0, 0.45, 1.0))
	# Loose thread trailing from the spool to the needle.
	_rod(r, spool_c + Vector3(0.06, 0.045, 0.02), Vector3(-0.15, 0.8, 0.27), 0.009, thread_rose)
	_rod(r, Vector3(-0.15, 0.8, 0.27), Vector3(0.09, 0.75, 0.29), 0.009, thread_rose)

	# The seamstress' head: porcelain skin, small teal-rimmed spectacles.
	_mi(r, _cyl(0.093, 0.119, 0.14, 28), skin, Vector3(0.0, 1.005, 0.018))
	_mi(r, _sph(0.24, 36), skin, Vector3(0.0, 1.177, 0.04), Vector3.ZERO, Vector3(0.96, 1.0, 0.9))
	_mi(r, _sph(0.27, 32), deep, Vector3(0.0, 1.226, -0.03), Vector3.ZERO, Vector3(1.0, 0.97, 0.96))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.053, 22), skin, Vector3(side * 0.223, 1.158, 0.035), Vector3.ZERO, Vector3(0.66, 1.0, 0.76))
		_mi(r, _sph(0.033, 18), pearl, Vector3(side * 0.239, 1.089, 0.058))
		_mi(r, _sph(0.024, 16), gold, Vector3(side * 0.239, 1.113, 0.049))
	# Sidelocks framing the face, curled at the ends.
	for side in [-1.0, 1.0]:
		for k in range(4):
			_mi(r, _sph(0.069 - float(k) * 0.008, 22), hair if k % 2 == 0 else hair_hi,
				Vector3(side * (0.212 + float(k) * 0.012), 1.238 - float(k) * 0.077, 0.095 + float(k) * 0.008),
				Vector3.ZERO, Vector3(0.82, 1.05, 0.78))
		_mi(r, _sph(0.026, 16), pearl, Vector3(side * 0.257, 0.953, 0.1))
	# Side-parted fringe with a bright teal streak.
	for k in range(6):
		var fx: float = -0.162 + float(k) * 0.065
		_mi(r, _sph(0.078, 22), hair if k % 2 == 0 else hair_hi, Vector3(fx, 1.326 - absf(float(k) - 2.3) * 0.018, 0.172 - absf(float(k) - 2.3) * 0.011),
			Vector3(0.0, 0.0, (float(k) - 2.5) * 0.085), Vector3(0.88, 0.82, 0.64))
	# Twin high pin-buns held with gold rings.
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.132, 28), hair, Vector3(side * 0.183, 1.375, -0.012), Vector3.ZERO, Vector3(1.0, 0.94, 0.96))
		_mi(r, _tor(0.076, 0.11, 26), gold, Vector3(side * 0.183, 1.481, -0.012), Vector3.ZERO, Vector3(1.0, 0.38, 1.0))
		_mi(r, _sph(0.087, 24), hair_hi, Vector3(side * 0.183, 1.414, 0.04), Vector3.ZERO, Vector3(0.92, 0.55, 0.76))
		for k in range(3):
			_mi(r, _sph(0.018, 14), pearl, Vector3(side * (0.113 + float(k) * 0.066), 1.325, 0.106))
	# Two silver hairpins crossed behind the buns.
	_rod(r, Vector3(-0.228, 1.412, -0.068), Vector3(0.189, 1.544, -0.076), 0.013, steel)
	_rod(r, Vector3(0.228, 1.412, -0.08), Vector3(-0.189, 1.544, -0.076), 0.013, steel)
	_mi(r, _sph(0.04, 20), pearl, Vector3(0.189, 1.544, -0.076))
	_mi(r, _sph(0.034, 18), gold, Vector3(-0.189, 1.544, -0.076))
	# A cloth rose pinned beside the left bun.
	for k in range(5):
		var fa: float = float(k) * TAU / 5.0
		_mi(r, _sph(0.042, 20), rose if k % 2 == 0 else thread_rose, Vector3(-0.18 + cos(fa) * 0.035, 1.38 + sin(fa) * 0.035, 0.101), Vector3.ZERO, Vector3(1.0, 0.65, 0.42))
	_mi(r, _sph(0.027, 16), pearl, Vector3(-0.18, 1.38, 0.119))

	# Fine gold spectacles, teal eyes, lashes and a rosy smile.
	for side in [-1.0, 1.0]:
		_mi(r, _tor(0.048, 0.063, 28), gold, Vector3(side * 0.092, 1.176, 0.259), Vector3(PI * 0.5, 0.0, 0.0))
		_mi(r, _sph(0.039, 24), ink, Vector3(side * 0.092, 1.176, 0.251), Vector3.ZERO, Vector3(1.15, 0.82, 0.32))
		_mi(r, _sph(0.019, 18), aqua, Vector3(side * 0.092, 1.169, 0.261), Vector3.ZERO, Vector3(1.0, 0.88, 0.3))
		_mi(r, _sph(0.012, 16), ivory, Vector3(side * 0.078, 1.19, 0.265), Vector3.ZERO, Vector3(1.0, 0.85, 0.3))
		_mi(r, _box(Vector3(0.091, 0.013, 0.02)), hair, Vector3(side * 0.097, 1.239, 0.233), Vector3(0.0, 0.0, side * 0.14))
		_rod(r, Vector3(side * 0.145, 1.193, 0.253), Vector3(side * 0.184, 1.212, 0.235), 0.009, ink)
		_mi(r, _sph(0.052, 22), blush, Vector3(side * 0.158, 1.112, 0.219), Vector3.ZERO, Vector3(1.0, 0.5, 0.25))
		_mi(r, _sph(0.012, 14), gold, Vector3(side * 0.113, 1.112, 0.251))
	_mi(r, _box(Vector3(0.062, 0.012, 0.017)), gold, Vector3(0.0, 1.181, 0.263))
	_rod(r, Vector3(-0.152, 1.18, 0.248), Vector3(-0.222, 1.158, 0.08), 0.008, gold)
	_rod(r, Vector3(0.152, 1.18, 0.248), Vector3(0.222, 1.158, 0.08), 0.008, gold)
	_mi(r, _sph(0.024, 20), skin, Vector3(0.0, 1.13, 0.265), Vector3.ZERO, Vector3(0.88, 0.85, 0.72))
	_mi(r, _sph(0.034, 22), rose, Vector3(0.0, 1.083, 0.252), Vector3.ZERO, Vector3(1.24, 0.49, 0.34))
	_mi(r, _sph(0.023, 18), _m(Color("#ffc3c1"), 0.35, 0.02, 0.1), Vector3(0.0, 1.091, 0.264), Vector3.ZERO, Vector3(0.88, 0.28, 0.3))

	# The old pincushion is reduced to a rose-velvet hip charm with pins.
	var cushion_c := Vector3(-0.337, 0.61, 0.0)
	_mi(r, _sph(0.111, 26), rose, cushion_c, Vector3.ZERO, Vector3(0.95, 1.0, 0.86))
	_mi(r, _tor(0.103, 0.129, 30), gold, cushion_c, Vector3.ZERO, Vector3(1.0, 0.38, 0.9))
	_studs_ring(r, cushion_c, 0.113, 9, pearl, 0.017, false)
	for k in range(5):
		var pa2: float = -1.0 + float(k) * 0.5
		_rod(r, cushion_c + Vector3(cos(pa2) * 0.085, sin(pa2) * 0.085, 0.02), cushion_c + Vector3(cos(pa2) * 0.171, sin(pa2) * 0.171 + 0.026, 0.04), 0.01, gold)
		_mi(r, _sph(0.026, 16), pearl if k % 2 == 0 else thread_rose, cushion_c + Vector3(cos(pa2) * 0.171, sin(pa2) * 0.171 + 0.026, 0.04))
	# A big sea-green bow at the back with long pearl-ended ribbons.
	_mi(r, _sph(0.084, 22), aqua, Vector3(0.0, 0.737, -0.237), Vector3.ZERO, Vector3(1.1, 0.86, 0.58))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.17, 26), teal if side < 0.0 else aqua, Vector3(side * 0.238, 0.752, -0.233), Vector3(-0.14, side * 0.35, side * 0.24), Vector3(1.12, 0.54, 0.44))
		_mi(r, _tor(0.094, 0.143, 28), gold, Vector3(side * 0.238, 0.752, -0.234), Vector3(PI * 0.5 - 0.14, side * 0.35, side * 0.33), Vector3(1.0, 0.47, 1.0))
		_mi(r, _box(Vector3(0.11, 0.038, 0.575)), teal if side < 0.0 else aqua, Vector3(side * 0.198, 0.568, -0.402), Vector3(-0.39, side * 0.34, side * -0.13))
		_mi(r, _box(Vector3(0.028, 0.042, 0.54)), gold, Vector3(side * 0.198, 0.592, -0.404), Vector3(-0.39, side * 0.34, side * -0.13))
		_mi(r, _sph(0.031, 16), pearl, Vector3(side * 0.19, 0.305, -0.545))


func _populate_xiang(r: Node3D) -> void:
	# The old stagehand: a broad, moustached master carpenter in an ochre
	# waistcoat and forest-green tails. His prop trunk is now a brass-bound
	# backpack; a small gilded block waits in his hand, and a ring of
	# trapdoor keys hangs from his tool belt.
	var coat := _m(Color("#285247"), 0.46, 0.08, 0.02)
	var coat_dark := _m(Color("#173a34"), 0.49, 0.08)
	var waistcoat := _m(Color("#b97937"), 0.52, 0.08, 0.02)
	var waist_hi := _m(Color("#e0a959"), 0.43, 0.15, 0.04)
	var shirt := _m(Color("#ecd8af"), 0.6, 0.0, 0.04)
	var leather := _m(Color("#583621"), 0.46, 0.08)
	var leather_hi := _m(Color("#9a6a40"), 0.44, 0.06)
	var pant := _m(Color("#2e3e3a"), 0.56, 0.04)
	var skin := _m(Color("#e7b38f"), 0.49, 0.0, 0.12)
	var skin_dark := _m(Color("#d18e6e"), 0.52, 0.0, 0.08)
	var blush := _m(Color("#c67563"), 0.54, 0.0, 0.04)
	var hair := _m(Color("#50352c"), 0.45, 0.07)
	var hair_hi := _m(Color("#b39272"), 0.48, 0.05, 0.04)
	var ink := _m(Color("#26181c"), 0.36)
	var gold := _m(Color("#efbf6d"), 0.28, 0.62, 0.03)
	var pale_gold := _m(Color("#ffe0a0"), 0.33, 0.43, 0.15)
	var trunk := _m(Color("#743d25"), 0.45, 0.07)
	var trunk_hi := _m(Color("#a66536"), 0.43, 0.08)

	# Heavy work boots with gold cap plates and green stockings.
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.119, 24), leather, Vector3(side * 0.177, 0.071, 0.083), Vector3.ZERO, Vector3(1.03, 0.74, 1.45))
		_mi(r, _box(Vector3(0.135, 0.04, 0.052)), gold, Vector3(side * 0.177, 0.079, 0.222))
		for k in range(2):
			_mi(r, _sph(0.022, 16), pale_gold, Vector3(side * 0.137, 0.107 + float(k) * 0.038, 0.152))
		_rod(r, Vector3(side * 0.173, 0.13, -0.004), Vector3(side * 0.185, 0.28, 0.0), 0.092, leather)
		_rod(r, Vector3(side * 0.185, 0.28, 0.0), Vector3(side * 0.168, 0.51, -0.01), 0.103, pant)
		_mi(r, _sph(0.111, 24), pant, Vector3(side * 0.18, 0.322, 0.035), Vector3.ZERO, Vector3(1.0, 0.8, 1.0))
		_mi(r, _tor(0.086, 0.111, 24), leather_hi, Vector3(side * 0.18, 0.33, 0.012), Vector3(0.0, 0.0, side * 0.1), Vector3(1.0, 0.52, 1.0))
		_mi(r, _sph(0.034, 18), gold, Vector3(side * 0.18, 0.334, 0.115))

	# Split forest-green tails with ochre linings and a weighted gilded tip.
	for i in range(3):
		var f: float = float(i) - 1.0
		var tail := Vector3(f * 0.19, 0.245 - absf(f) * 0.026, -0.334 - absf(f) * 0.012)
		_mi(r, _box(Vector3(0.24, 0.052, 0.5)), coat if i == 1 else coat_dark, tail, Vector3(-0.13, -f * 0.28, 0.0))
		_mi(r, _box(Vector3(0.038, 0.058, 0.466)), waist_hi if i == 1 else leather_hi, tail + Vector3(0.0, 0.012, -0.015), Vector3(-0.13, -f * 0.28, 0.0))
		_mi(r, _sph(0.038, 18), gold, tail + Vector3(f * 0.08, -0.035, -0.25))
	# Coat skirt, leather belt, and the big brass buckle.
	_mi(r, _cyl(0.27, 0.397, 0.31, 44), coat, Vector3(0.0, 0.47, 0.0))
	_mi(r, _tor(0.342, 0.403, 46), gold, Vector3(0.0, 0.318, 0.0), Vector3.ZERO, Vector3(1.0, 0.27, 0.94))
	_studs_ring(r, Vector3(0.0, 0.364, 0.0), 0.369, 20, waist_hi, 0.019)
	_mi(r, _tor(0.268, 0.303, 42), leather, Vector3(0.0, 0.632, 0.0), Vector3.ZERO, Vector3(1.0, 0.43, 0.94))
	_mi(r, _box(Vector3(0.147, 0.092, 0.042)), gold, Vector3(0.0, 0.628, 0.282))
	_mi(r, _box(Vector3(0.092, 0.052, 0.024)), leather, Vector3(0.0, 0.628, 0.306))
	_mi(r, _sph(0.026, 18), pale_gold, Vector3(0.0, 0.628, 0.32))

	# Broad trunk: linen shirt, leather waistcoat panels, gold buttons.
	_mi(r, _sph(0.335, 32), coat, Vector3(0.0, 0.77, -0.008), Vector3.ZERO, Vector3(1.08, 0.96, 0.76))
	_mi(r, _sph(0.183, 28), shirt, Vector3(0.0, 0.806, 0.164), Vector3.ZERO, Vector3(0.78, 0.92, 0.31))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.153, 26), waistcoat, Vector3(side * 0.138, 0.785, 0.197), Vector3(0.0, 0.0, side * 0.14), Vector3(0.89, 1.13, 0.36))
		for k in range(3):
			_mi(r, _sph(0.026, 18), gold, Vector3(side * 0.094, 0.88 - float(k) * 0.072, 0.235 - float(k) * 0.016))
		_mi(r, _box(Vector3(0.045, 0.33, 0.025)), leather_hi, Vector3(side * 0.193, 0.812, 0.192), Vector3(0.08, 0.0, side * 0.17))
		_mi(r, _sph(0.027, 16), gold, Vector3(side * 0.204, 0.676, 0.231))
	# Small gold stars stitched into the waistcoat points.
	for side in [-1.0, 1.0]:
		_mi(r, _box(Vector3(0.052, 0.013, 0.018)), pale_gold, Vector3(side * 0.125, 0.66, 0.242), Vector3(0.0, 0.0, side * 0.4))
		_mi(r, _box(Vector3(0.013, 0.052, 0.018)), pale_gold, Vector3(side * 0.125, 0.66, 0.242), Vector3(0.0, 0.0, side * 0.4))
	# Shirt collar and a golden-brown neckerchief.
	_mi(r, _cyl(0.165, 0.218, 0.105, 32), shirt, Vector3(0.0, 0.997, 0.01))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.08, 22), waistcoat, Vector3(side * 0.066, 1.02, 0.223), Vector3(0.0, 0.0, side * 0.27), Vector3(1.0, 0.64, 0.5))
	_mi(r, _sph(0.043, 20), gold, Vector3(0.0, 1.019, 0.245))
	_mi(r, _sph(0.026, 18), pale_gold, Vector3(0.0, 1.019, 0.266))

	# Rolled sleeves, heavy forearms and strong hands.
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.148, 28), shirt, Vector3(side * 0.333, 0.857, 0.01), Vector3.ZERO, Vector3(1.03, 0.95, 0.94))
		_mi(r, _sph(0.132, 24), coat, Vector3(side * 0.345, 0.915, -0.012), Vector3.ZERO, Vector3(1.0, 0.41, 1.0))
		_studs_ring(r, Vector3(side * 0.345, 0.916, -0.012), 0.105, 7, waist_hi, 0.018, false)
		var shoulder := Vector3(side * 0.333, 0.846, 0.028)
		var elbow := Vector3(side * 0.438, 0.713, 0.092)
		var hand := Vector3(side * 0.318, 0.735, 0.305)
		_rod(r, shoulder, elbow, 0.092, shirt)
		_mi(r, _sph(0.096, 24), shirt, elbow)
		_mi(r, _tor(0.076, 0.104, 24), leather, Vector3(side * 0.424, 0.731, 0.096), Vector3(0.98, 0.0, side * 0.65), Vector3(1.0, 0.36, 1.0))
		_rod(r, elbow, hand, 0.075, skin)
		_mi(r, _tor(0.056, 0.083, 24), leather_hi, elbow.lerp(hand, 0.44), Vector3(0.52, 0.0, side * 0.83))
		_mi(r, _sph(0.085, 24), skin, hand, Vector3.ZERO, Vector3(1.0, 0.9, 1.02))
		_mi(r, _sph(0.045, 18), skin_dark, hand + Vector3(side * -0.056, 0.032, 0.032), Vector3.ZERO, Vector3(1.2, 0.74, 0.85))

	# A gilded wooden block in his right hand.
	var block_root := Node3D.new()
	r.add_child(block_root)
	block_root.position = Vector3(0.325, 0.807, 0.385)
	block_root.rotation = Vector3(0.11, 0.36, -0.16)
	_mi(block_root, _box(Vector3(0.162, 0.162, 0.162)), trunk_hi, Vector3.ZERO)
	for side in [-1.0, 1.0]:
		_mi(block_root, _box(Vector3(0.177, 0.031, 0.177)), gold, Vector3(0.0, side * 0.065, 0.0))
		_mi(block_root, _box(Vector3(0.035, 0.181, 0.181)), gold, Vector3(side * 0.065, 0.0, 0.0))
	_mi(block_root, _sph(0.034, 18), pale_gold, Vector3(0.0, 0.0, 0.085), Vector3.ZERO, Vector3(1.0, 1.0, 0.36))

	# The namesake trunk, strapped across his back: lacquered wood, brass
	# corner plates, bands, a lock rosette and a side carrying handle.
	var pack_root := Node3D.new()
	pack_root.name = "PropTrunkBackpack"
	r.add_child(pack_root)
	pack_root.position = Vector3(0.0, 0.725, -0.278)
	pack_root.rotation = Vector3(-0.1, 0.0, 0.0)
	_mi(pack_root, _box(Vector3(0.67, 0.5, 0.28)), trunk_hi, Vector3.ZERO)
	_mi(pack_root, _box(Vector3(0.706, 0.08, 0.326)), trunk, Vector3(0.0, 0.248, 0.0))
	_mi(pack_root, _box(Vector3(0.69, 0.038, 0.306)), leather, Vector3(0.0, 0.193, 0.0))
	_mi(pack_root, _box(Vector3(0.61, 0.25, 0.017)), trunk, Vector3(0.0, -0.016, -0.15))
	for side in [-1.0, 1.0]:
		_mi(pack_root, _box(Vector3(0.048, 0.565, 0.022)), gold, Vector3(side * 0.238, 0.006, -0.158))
		_mi(pack_root, _box(Vector3(0.048, 0.024, 0.34)), gold, Vector3(side * 0.238, 0.252, 0.0))
		_mi(pack_root, _box(Vector3(0.058, 0.07, 0.332)), gold, Vector3(side * 0.326, 0.245, 0.0))
		_mi(pack_root, _box(Vector3(0.058, 0.07, 0.332)), gold, Vector3(side * 0.326, -0.235, 0.0))
		for k in range(3):
			_mi(pack_root, _sph(0.023, 16), pale_gold, Vector3(side * 0.238, 0.164 - float(k) * 0.16, -0.174))
		_mi(pack_root, _box(Vector3(0.075, 0.078, 0.032)), pale_gold, Vector3(side * 0.286, 0.205, -0.163))
		_mi(pack_root, _box(Vector3(0.075, 0.078, 0.032)), pale_gold, Vector3(side * 0.286, -0.196, -0.163))
	# A star-shaped brass lock plate on the trunk's back.
	_mi(pack_root, _tor(0.067, 0.105, 28), gold, Vector3(0.0, 0.025, -0.169), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(pack_root, _sph(0.074, 24), pale_gold, Vector3(0.0, 0.025, -0.17), Vector3.ZERO, Vector3(1.0, 1.0, 0.35))
	_mi(pack_root, _sph(0.04, 18), leather, Vector3(0.0, 0.025, -0.198), Vector3.ZERO, Vector3(0.76, 1.05, 0.38))
	_mi(pack_root, _box(Vector3(0.022, 0.052, 0.018)), gold, Vector3(0.0, -0.003, -0.207))
	for k in range(2):
		_mi(pack_root, _tor(0.052, 0.078, 22), gold, Vector3(-0.354, 0.077 - float(k) * 0.016, -0.02), Vector3(0.0, 0.0, PI * 0.5))
	# Crossed chest straps holding the trunk.
	for side in [-1.0, 1.0]:
		_rod(r, Vector3(side * 0.275, 0.967, 0.105), Vector3(side * 0.178, 0.678, 0.237), 0.025, leather)
		_mi(r, _sph(0.035, 18), gold, Vector3(side * 0.224, 0.808, 0.196))

	# Trapdoor keys on a brass ring at his hip.
	var key_y: float = 0.563
	_mi(r, _tor(0.047, 0.063, 22), gold, Vector3(0.293, 0.562, 0.157), Vector3(PI * 0.5, 0.0, 0.2))
	for k in range(2):
		var kx: float = 0.281 + float(k) * 0.037
		_rod(r, Vector3(kx, 0.534, 0.175), Vector3(kx + 0.014, 0.437 - float(k) * 0.012, 0.211), 0.01, gold)
		_mi(r, _tor(0.021, 0.036, 18), gold, Vector3(kx + 0.017, 0.422 - float(k) * 0.012, 0.214), Vector3(PI * 0.5, 0.0, 0.25))
		_mi(r, _box(Vector3(0.036, 0.014, 0.015)), gold, Vector3(kx + 0.033, 0.454 - float(k) * 0.012, 0.203), Vector3(0.0, 0.35, 0.0))

	# Head: warm tan skin, square jaw, generous cheeks and a big warm heart.
	_mi(r, _cyl(0.125, 0.16, 0.13, 28), skin, Vector3(0.0, 1.004, 0.016))
	_mi(r, _sph(0.252, 36), skin, Vector3(0.0, 1.177, 0.052), Vector3.ZERO, Vector3(1.0, 0.98, 0.92))
	_mi(r, _sph(0.165, 26), skin, Vector3(0.0, 1.074, 0.083), Vector3.ZERO, Vector3(1.08, 0.64, 0.88))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.054, 22), skin_dark, Vector3(side * 0.227, 1.159, 0.035), Vector3.ZERO, Vector3(0.67, 1.0, 0.8))
		_mi(r, _sph(0.025, 18), gold, Vector3(side * 0.248, 1.141, 0.04), Vector3.ZERO, Vector3(0.76, 1.0, 0.8))
	# Swept-back chestnut hair with two silver temples.
	_mi(r, _sph(0.273, 32), hair, Vector3(0.0, 1.234, -0.03), Vector3.ZERO, Vector3(1.02, 0.97, 0.95))
	_mi(r, _sph(0.155, 26), hair, Vector3(-0.062, 1.351, 0.105), Vector3(0.08, 0.0, 0.25), Vector3(1.33, 0.7, 0.87))
	_mi(r, _sph(0.116, 24), hair_hi, Vector3(-0.144, 1.375, 0.062), Vector3(0.0, 0.1, 0.45), Vector3(1.0, 0.55, 0.82))
	_mi(r, _sph(0.126, 24), hair, Vector3(0.112, 1.34, 0.102), Vector3(0.0, -0.1, -0.37), Vector3(0.96, 0.7, 0.84))
	_mi(r, _sph(0.088, 22), hair_hi, Vector3(0.186, 1.263, 0.05), Vector3(0.0, 0.1, -0.21), Vector3(0.76, 1.16, 0.85))
	_mi(r, _sph(0.085, 22), hair_hi, Vector3(-0.204, 1.239, 0.03), Vector3.ZERO, Vector3(0.66, 1.2, 0.8))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.075, 22), hair, Vector3(side * 0.21, 1.13, 0.06), Vector3.ZERO, Vector3(0.64, 1.22, 0.78))
	_mi(r, _sph(0.06, 20), hair, Vector3(0.012, 1.426, -0.02), Vector3.ZERO, Vector3(1.2, 0.47, 0.82))

	# Face: heavy brows, crinkled small eyes, round nose, blush and freckles.
	for side in [-1.0, 1.0]:
		_mi(r, _box(Vector3(0.116, 0.029, 0.025)), hair, Vector3(side * 0.1, 1.242, 0.238), Vector3(0.0, 0.0, side * 0.2))
		_mi(r, _sph(0.035, 24), ink, Vector3(side * 0.094, 1.174, 0.253), Vector3(0.0, 0.0, side * 0.08), Vector3(1.19, 0.78, 0.34))
		_mi(r, _sph(0.012, 16), pale_gold, Vector3(side * 0.082, 1.188, 0.268), Vector3.ZERO, Vector3(1.0, 0.85, 0.3))
		_rod(r, Vector3(side * 0.122, 1.203, 0.253), Vector3(side * 0.154, 1.222, 0.237), 0.008, ink)
		_mi(r, _sph(0.11, 24), skin, Vector3(side * 0.163, 1.107, 0.206), Vector3.ZERO, Vector3(0.56, 0.5, 0.28))
		_mi(r, _sph(0.045, 20), blush, Vector3(side * 0.164, 1.104, 0.224), Vector3.ZERO, Vector3(1.0, 0.44, 0.2))
		for k in range(2):
			_mi(r, _sph(0.011, 14), leather_hi, Vector3(side * (0.076 + float(k) * 0.04), 1.137 - float(k) * 0.01, 0.263))
	_mi(r, _sph(0.051, 24), skin_dark, Vector3(0.0, 1.134, 0.272), Vector3.ZERO, Vector3(1.02, 0.9, 0.86))
	_mi(r, _sph(0.021, 16), blush, Vector3(-0.02, 1.121, 0.302), Vector3.ZERO, Vector3(0.76, 0.5, 0.32))
	_mi(r, _sph(0.032, 22), leather, Vector3(0.0, 1.062, 0.249), Vector3.ZERO, Vector3(1.2, 0.42, 0.3))
	_mi(r, _sph(0.022, 18), _m(Color("#b75f58"), 0.46, 0.0, 0.03), Vector3(0.0, 1.052, 0.258), Vector3.ZERO, Vector3(1.0, 0.34, 0.3))

	# The grand handlebar moustache: tapered rods swept outward and curled up.
	for side in [-1.0, 1.0]:
		var m0 := Vector3(side * 0.004, 1.087, 0.273)
		var m1 := Vector3(side * 0.068, 1.078, 0.276)
		var m2 := Vector3(side * 0.137, 1.073, 0.259)
		var m3 := Vector3(side * 0.195, 1.091, 0.234)
		var m4 := Vector3(side * 0.219, 1.132, 0.212)
		_rod(r, m0, m1, 0.025, hair)
		_rod(r, m1, m2, 0.023, hair)
		_rod(r, m2, m3, 0.018, hair)
		_rod(r, m3, m4, 0.013, hair_hi)
		_mi(r, _sph(0.023, 18), hair, m1)
		_mi(r, _sph(0.019, 18), hair_hi, m3)
		_mi(r, _sph(0.014, 16), hair_hi, m4)


func _populate_jingzhe(r: Node3D) -> void:
	# The fourth act: a thunder caller dressed as a porcelain-masked conductor.
	# Indigo swallow-tails, brass piping and a wide raised hat keep a distinct
	# silhouette beside the drum, pincushion and old prop trunk.
	var navy := _m(Color("#142847"), 0.43, 0.12)
	var navy_dark := _m(Color("#09152e"), 0.48, 0.14)
	var cobalt := _m(Color("#275781"), 0.4, 0.16)
	var teal := _m(Color("#2cabbd"), 0.34, 0.18, 0.26)
	var glow := _m(Color("#85ebff"), 0.28, 0.12, 1.05)
	var gold := _m(Color("#edbf6b"), 0.28, 0.68)
	var pale_gold := _m(Color("#ffe1a1"), 0.36, 0.48, 0.18)
	var cream := _m(Color("#f3e7cd"), 0.56)
	var porcelain := _m(Color("#f6eedc"), 0.32, 0.04)
	var blush := _m(Color("#d98f88"), 0.58)
	var ink := _m(Color("#171626"), 0.38)
	var boot := _m(Color("#17243c"), 0.38, 0.16)

	# Tapered boots peeking out under the frock coat.
	for side in [-1.0, 1.0]:
		_rod(r, Vector3(side * 0.155, 0.15, -0.01), Vector3(side * 0.175, 0.46, -0.01), 0.074, navy_dark)
		_mi(r, _sph(0.104, 22), boot, Vector3(side * 0.175, 0.072, 0.07), Vector3.ZERO, Vector3(1.0, 0.72, 1.35))
		_mi(r, _box(Vector3(0.118, 0.035, 0.055)), gold, Vector3(side * 0.175, 0.076, 0.191))
		_mi(r, _sph(0.038, 16), teal, Vector3(side * 0.175, 0.102, 0.157))

	# A fan of five pointed swallow-tail panels behind the coat.
	for i in range(5):
		var f := float(i) - 2.0
		var spread := f * 0.235
		var panel := navy if i % 2 == 0 else cobalt
		var tap := Vector3(sin(spread) * 0.27, 0.155 + absf(f) * 0.012, -0.24 - cos(spread) * 0.25)
		_mi(r, _box(Vector3(0.17, 0.045, 0.6)), panel, tap, Vector3(-0.14, -spread, 0.0))
		_mi(r, _box(Vector3(0.028, 0.05, 0.55)), gold if i == 2 else teal,
			tap + Vector3(0.0, 0.012, -0.012), Vector3(-0.14, -spread, 0.0))
		_mi(r, _sph(0.033, 16), gold, tap + Vector3(sin(spread) * 0.05, -0.04, -0.285))

	# Bell-shaped coat skirt, brass hem and rows of tiny studs.
	_mi(r, _cyl(0.24, 0.428, 0.41, 36), navy, Vector3(0.0, 0.375, 0.0))
	_mi(r, _tor(0.374, 0.433, 40), gold, Vector3(0.0, 0.182, 0.0), Vector3.ZERO, Vector3(1.0, 0.3, 0.93))
	_mi(r, _tor(0.278, 0.323, 36), teal, Vector3(0.0, 0.45, 0.0), Vector3.ZERO, Vector3(1.0, 0.33, 0.88))
	_studs_ring(r, Vector3(0.0, 0.215, 0.0), 0.401, 16, gold, 0.02)
	for side in [-1.0, 1.0]:
		_rod(r, Vector3(side * 0.24, 0.45, 0.18), Vector3(side * 0.11, 0.235, 0.345), 0.014, pale_gold)
		_mi(r, _sph(0.027, 14), glow, Vector3(side * 0.11, 0.235, 0.358))

	# The fitted cobalt waistcoat, lapels, braid and double row of brass buttons.
	_mi(r, _sph(0.32, 28), navy, Vector3(0.0, 0.67, -0.006), Vector3.ZERO, Vector3(1.05, 1.0, 0.72))
	_mi(r, _sph(0.22, 26), cobalt, Vector3(0.0, 0.686, 0.207), Vector3.ZERO, Vector3(0.76, 1.06, 0.28))
	for side in [-1.0, 1.0]:
		_mi(r, _box(Vector3(0.064, 0.3, 0.03)), pale_gold,
			Vector3(side * 0.125, 0.79, 0.233), Vector3(0.02, 0.0, side * 0.39))
		for k in range(3):
			_mi(r, _sph(0.026, 18), gold,
				Vector3(side * 0.095, 0.845 - float(k) * 0.075, 0.257 - float(k) * 0.014))
		_mi(r, _tor(0.046, 0.072, 24), gold, Vector3(side * 0.321, 0.9, 0.015),
			Vector3.ZERO, Vector3(1.0, 0.35, 0.96))
		_mi(r, _sph(0.032, 18), pale_gold, Vector3(side * 0.352, 0.88, 0.08))
		_rod(r, Vector3(side * 0.319, 0.85, 0.015), Vector3(side * 0.354, 0.72, 0.015), 0.014, gold)
		_mi(r, _sph(0.034, 16), gold, Vector3(side * 0.354, 0.708, 0.015))
		_mi(r, _sph(0.059, 20), pale_gold, Vector3(side * 0.315, 0.94, -0.005), Vector3.ZERO, Vector3(1.0, 0.65, 1.0))
	# Lightning sigil stitched across the waistcoat in brass and glowing thread.
	_rod(r, Vector3(-0.053, 0.765, 0.28), Vector3(0.012, 0.725, 0.284), 0.015, gold)
	_rod(r, Vector3(0.012, 0.725, 0.284), Vector3(-0.024, 0.68, 0.282), 0.015, glow)
	_rod(r, Vector3(-0.024, 0.68, 0.282), Vector3(0.038, 0.646, 0.273), 0.015, gold)
	_mi(r, _sph(0.041, 20), glow, Vector3(0.0, 0.8, 0.288), Vector3.ZERO, Vector3(1.0, 1.0, 0.38))

	# High padded collar under the mask.
	_mi(r, _cyl(0.172, 0.229, 0.13, 34), navy_dark, Vector3(0.0, 0.992, 0.012))
	_mi(r, _tor(0.168, 0.213, 32), gold, Vector3(0.0, 1.045, 0.012), Vector3.ZERO, Vector3(1.0, 0.36, 1.0))
	for side in [-1.0, 1.0]:
		_mi(r, _cyl(0.015, 0.105, 0.17, 4), pale_gold, Vector3(side * 0.124, 1.043, 0.105),
			Vector3(-0.24, side * 0.38, side * -0.54))

	# Left arm thrust out with the conductor's baton.
	_rod(r, Vector3(-0.3, 0.86, 0.0), Vector3(-0.45, 0.745, 0.115), 0.083, navy)
	_mi(r, _sph(0.112, 24), cobalt, Vector3(-0.325, 0.865, 0.0), Vector3.ZERO, Vector3(1.02, 0.94, 0.96))
	_rod(r, Vector3(-0.45, 0.745, 0.115), Vector3(-0.545, 0.705, 0.245), 0.063, cobalt)
	_mi(r, _tor(0.061, 0.087, 24), gold, Vector3(-0.531, 0.71, 0.222), Vector3(PI * 0.5 - 0.35, 0.0, -0.38))
	_mi(r, _sph(0.069, 24), porcelain, Vector3(-0.553, 0.701, 0.259))
	_rod(r, Vector3(-0.563, 0.717, 0.272), Vector3(-0.716, 1.057, 0.425), 0.018, pale_gold)
	_mi(r, _sph(0.035, 20), glow, Vector3(-0.716, 1.057, 0.425))
	_mi(r, _tor(0.026, 0.053, 20), glow, Vector3(-0.668, 0.948, 0.376),
		Vector3(-0.75, -0.15, -0.43), Vector3(1.0, 0.55, 1.0))

	# Right arm folded in, presenting a small gilded playbill.
	_rod(r, Vector3(0.3, 0.86, 0.0), Vector3(0.45, 0.755, 0.11), 0.083, navy)
	_mi(r, _sph(0.112, 24), cobalt, Vector3(0.325, 0.865, 0.0), Vector3.ZERO, Vector3(1.02, 0.94, 0.96))
	_rod(r, Vector3(0.45, 0.755, 0.11), Vector3(0.365, 0.865, 0.32), 0.061, cobalt)
	_mi(r, _tor(0.058, 0.083, 24), gold, Vector3(0.38, 0.845, 0.294), Vector3(PI * 0.5, 0.0, 0.55))
	_mi(r, _sph(0.069, 24), porcelain, Vector3(0.358, 0.88, 0.345))
	var playbill := Node3D.new()
	r.add_child(playbill)
	playbill.position = Vector3(0.34, 0.985, 0.397)
	playbill.rotation = Vector3(-0.16, -0.19, -0.2)
	_mi(playbill, _box(Vector3(0.225, 0.29, 0.025)), gold, Vector3.ZERO)
	_mi(playbill, _box(Vector3(0.185, 0.25, 0.017)), cream, Vector3(0.0, 0.0, 0.017))
	for k in range(3):
		_mi(playbill, _box(Vector3(0.115 - float(k) * 0.022, 0.012, 0.008)), navy_dark,
			Vector3(-0.012 * float(k), 0.065 - float(k) * 0.045, 0.03))
	_mi(playbill, _sph(0.04, 18), teal, Vector3(0.027, -0.057, 0.033), Vector3.ZERO, Vector3(0.65, 1.0, 0.25))
	_rod(playbill, Vector3(-0.031, 0.108, 0.033), Vector3(0.012, 0.097, 0.035), 0.01, gold)
	_rod(playbill, Vector3(0.012, 0.097, 0.035), Vector3(-0.018, 0.078, 0.034), 0.01, teal)
	_rod(r, Vector3(0.105, 0.792, 0.125), Vector3(0.08, 0.69, 0.07), 0.015, gold)
	_mi(r, _sph(0.038, 18), gold, Vector3(0.08, 0.684, 0.07))

	# The porcelain mask. Slanted ink eyes, golden lids and stitched little smile.
	_mi(r, _sph(0.236, 32), porcelain, Vector3(0.0, 1.145, 0.065), Vector3.ZERO, Vector3(0.96, 1.0, 0.92))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.041, 24), ink, Vector3(side * 0.089, 1.173, 0.258),
			Vector3(0.0, 0.0, side * -0.22), Vector3(1.42, 0.66, 0.4))
		_mi(r, _box(Vector3(0.108, 0.014, 0.018)), pale_gold,
			Vector3(side * 0.092, 1.202, 0.268), Vector3(0.0, side * 0.15, side * 0.23))
		_mi(r, _sph(0.034, 18), blush, Vector3(side * 0.158, 1.105, 0.243),
			Vector3.ZERO, Vector3(1.0, 0.55, 0.25))
		_mi(r, _sph(0.015, 16), pale_gold, Vector3(side * 0.089, 1.187, 0.279))
		_mi(r, _box(Vector3(0.058, 0.013, 0.014)), pale_gold,
			Vector3(side * 0.12, 1.294, 0.215), Vector3(0.0, 0.0, side * -0.22))
	_rod(r, Vector3(-0.047, 1.093, 0.268), Vector3(-0.015, 1.079, 0.284), 0.009, ink)
	_rod(r, Vector3(-0.015, 1.079, 0.284), Vector3(0.015, 1.079, 0.284), 0.009, ink)
	_rod(r, Vector3(0.015, 1.079, 0.284), Vector3(0.047, 1.093, 0.268), 0.009, ink)
	_mi(r, _sph(0.021, 16), porcelain, Vector3(0.0, 1.136, 0.289), Vector3.ZERO, Vector3(0.78, 1.0, 0.45))
	_mi(r, _sph(0.018, 16), gold, Vector3(0.0, 1.26, 0.244), Vector3.ZERO, Vector3(0.8, 1.0, 0.35))
	_rod(r, Vector3(-0.019, 1.257, 0.257), Vector3(0.007, 1.245, 0.268), 0.008, glow)
	_rod(r, Vector3(0.007, 1.245, 0.268), Vector3(-0.011, 1.237, 0.272), 0.008, glow)
	_rod(r, Vector3(-0.011, 1.237, 0.272), Vector3(0.014, 1.227, 0.275), 0.008, gold)

	# A deliberately broad stage hat, lifted at the front so the mask reads.
	var hat := Node3D.new()
	hat.name = "BroadcastHat"
	r.add_child(hat)
	hat.position = Vector3(0.0, 1.316, 0.035)
	hat.rotation = Vector3(-0.33, 0.0, -0.035)
	_mi(hat, _cyl(0.466, 0.466, 0.042, 64), navy_dark, Vector3.ZERO)
	_mi(hat, _tor(0.415, 0.468, 56), gold, Vector3(0.0, 0.025, 0.0), Vector3.ZERO, Vector3(1.0, 0.38, 1.0))
	_mi(hat, _tor(0.345, 0.367, 48), cobalt, Vector3(0.0, 0.026, 0.0), Vector3.ZERO, Vector3(1.0, 0.2, 1.0))
	_mi(hat, _cyl(0.208, 0.294, 0.2, 48), navy, Vector3(0.0, 0.113, 0.0))
	_mi(hat, _sph(0.235, 32), navy, Vector3(0.0, 0.215, 0.0), Vector3.ZERO, Vector3(1.0, 0.42, 1.0))
	_mi(hat, _tor(0.246, 0.302, 48), teal, Vector3(0.0, 0.047, 0.0), Vector3.ZERO, Vector3(1.0, 0.56, 1.0))
	_mi(hat, _tor(0.215, 0.234, 40), gold, Vector3(0.0, 0.069, 0.0), Vector3.ZERO, Vector3(1.0, 0.38, 1.0))
	for k in range(9):
		var ha := (float(k) - 4.0) * 0.22
		_mi(hat, _sph(0.026 if k % 2 == 0 else 0.018, 16), glow if k % 2 == 0 else gold,
			Vector3(sin(ha) * 0.36, 0.036, cos(ha) * 0.36), Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
	_mi(hat, _tor(0.067, 0.102, 28), gold, Vector3(0.0, 0.115, 0.281), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(hat, _cyl(0.061, 0.061, 0.022, 28), navy_dark, Vector3(0.0, 0.115, 0.283), Vector3(PI * 0.5, 0.0, 0.0))
	_rod(hat, Vector3(-0.034, 0.144, 0.299), Vector3(0.015, 0.132, 0.301), 0.013, glow)
	_rod(hat, Vector3(0.015, 0.132, 0.301), Vector3(-0.015, 0.111, 0.303), 0.013, glow)
	_rod(hat, Vector3(-0.015, 0.111, 0.303), Vector3(0.035, 0.096, 0.292), 0.013, gold)
	_mi(hat, _sph(0.046, 20), gold, Vector3(0.0, 0.247, 0.0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))

	# Two swept-back plumes crackling with static.
	for side in [-1.0, 1.0]:
		var a0 := Vector3(side * 0.092, 1.53, -0.031)
		var a1 := Vector3(side * 0.188, 1.679 + side * 0.016, -0.157)
		var a2 := Vector3(side * 0.292, 1.702 - side * 0.024, -0.322)
		var a3 := Vector3(side * 0.36, 1.626 - side * 0.03, -0.479)
		_rod(r, a0, a1, 0.021, teal)
		_rod(r, a1, a2, 0.026, teal)
		_rod(r, a2, a3, 0.017, cobalt)
		_mi(r, _sph(0.047, 20), teal, a1, Vector3.ZERO, Vector3(1.0, 0.85, 1.1))
		_mi(r, _sph(0.052, 20), teal, a2, Vector3.ZERO, Vector3(1.0, 0.8, 1.25))
		_mi(r, _sph(0.036, 18), glow, a3, Vector3.ZERO, Vector3(1.0, 0.84, 1.4))
		_mi(r, _sph(0.047, 18), gold, a1, Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
		for k in range(3):
			var aa := float(k) * 0.4 - 0.4
			_mi(r, _sph(0.018 - 0.003 * float(k), 14), glow,
				a2 + Vector3(side * (0.065 + 0.03 * float(k)), 0.036 + 0.015 * float(k), -0.075 - 0.045 * float(k)),
				Vector3(0.0, side * 0.5, -side * aa))


func _populate_feiling(r: Node3D) -> void:
	# The fifth act: a cabaret gun-slinging master of ceremonies. Deep wine
	# velvet, rose silk, brass embroidery and a blazing, tilted hat plume.
	var wine := _m(Color("#6f1e43"), 0.4, 0.08)
	var wine_dark := _m(Color("#321126"), 0.42, 0.1)
	var rose := _m(Color("#cb4b72"), 0.34, 0.12)
	var pink := _m(Color("#f58ca8"), 0.3, 0.12, 0.22)
	var gold := _m(Color("#f0c36f"), 0.27, 0.68)
	var brass := _m(Color("#a9763e"), 0.36, 0.62)
	var cream := _m(Color("#ffefd2"), 0.38, 0.05, 0.08)
	var skin := _m(Color("#f7d3bd"), 0.55, 0.0, 0.17)
	var blush := _m(Color("#d66b77"), 0.45, 0.02)
	var ink := _m(Color("#261426"), 0.36, 0.08)
	var ruby := _m(Color("#ff577b"), 0.24, 0.18, 0.45)
	var coal := _m(Color("#1a1020"), 0.46, 0.1)
	var steel := _m(Color("#49384c"), 0.3, 0.55)

	# Wine leather boots with three tiny brass buckles on each heel.
	for side in [-1.0, 1.0]:
		_rod(r, Vector3(side * 0.135, 0.14, -0.03), Vector3(side * 0.165, 0.43, -0.015), 0.064, wine_dark)
		_mi(r, _sph(0.085, 24), wine_dark, Vector3(side * 0.168, 0.065, 0.075), Vector3.ZERO, Vector3(1.0, 0.76, 1.56))
		_mi(r, _cyl(0.033, 0.039, 0.14, 16), gold, Vector3(side * 0.168, 0.03, -0.083), Vector3.ZERO, Vector3(1.0, 1.0, 1.0))
		for k in range(2):
			_mi(r, _box(Vector3(0.113, 0.028, 0.03)), gold, Vector3(side * 0.168, 0.105 + float(k) * 0.105, 0.135 - float(k) * 0.02))
		_mi(r, _sph(0.031, 16), ruby, Vector3(side * 0.168, 0.112, 0.157))

	# Bustle petticoat: alternating silk petals fan behind the knees and are
	# edged with tiny seeded pearls rather than just one flat skirt cone.
	for i in range(11):
		var pa: float = -2.16 + float(i) * 0.432
		var pdir: Vector2 = Vector2.from_angle(pa)
		var petal := _mi(r, _sph(0.17, 24), rose if i % 2 == 0 else wine,
			Vector3(pdir.x * 0.34, 0.36, pdir.y * 0.28 - 0.03), Vector3.ZERO, Vector3(0.78, 1.24, 0.48))
		petal.rotation = Vector3(-0.48, -pa + PI * 0.5, 0.0)
		_mi(r, _sph(0.032, 18), gold if i % 2 == 0 else pink,
			Vector3(pdir.x * 0.46, 0.255, pdir.y * 0.345 - 0.06))
	_mi(r, _cyl(0.25, 0.455, 0.44, 48), wine, Vector3(0.0, 0.42, 0.0))
	_mi(r, _tor(0.404, 0.458, 52), rose, Vector3(0.0, 0.257, 0.0), Vector3.ZERO, Vector3(1.0, 0.34, 1.0))
	_mi(r, _tor(0.39, 0.416, 48), gold, Vector3(0.0, 0.211, 0.0), Vector3.ZERO, Vector3(1.0, 0.3, 1.0))
	_studs_ring(r, Vector3(0.0, 0.296, 0.0), 0.43, 22, cream, 0.019)
	for i in range(8):
		var wa: float = float(i) * TAU / 8.0 + 0.13
		var wdir: Vector2 = Vector2.from_angle(wa)
		_rod(r, Vector3(wdir.x * 0.24, 0.57, wdir.y * 0.205), Vector3(wdir.x * 0.37, 0.33, wdir.y * 0.32), 0.017, pink if i % 2 == 0 else gold)
		_mi(r, _sph(0.026, 16), cream, Vector3(wdir.x * 0.37, 0.33, wdir.y * 0.32))
	# Two big bow loops and long ribbon tails at the back of the waist.
	for side in [-1.0, 1.0]:
		var loop := _mi(r, _sph(0.19, 24), rose, Vector3(side * 0.275, 0.75, -0.245), Vector3(-0.2, side * 0.37, side * 0.22), Vector3(1.0, 0.47, 0.42))
		_mi(r, _tor(0.12, 0.168, 28), gold, Vector3(side * 0.275, 0.75, -0.245), Vector3(PI * 0.5 - 0.2, side * 0.37, side * 0.4), Vector3(1.0, 0.45, 1.0))
		_mi(r, _box(Vector3(0.14, 0.05, 0.64)), rose, Vector3(side * 0.19, 0.58, -0.43), Vector3(-0.43, side * 0.33, side * -0.12))
		_mi(r, _box(Vector3(0.03, 0.055, 0.6)), gold, Vector3(side * 0.19, 0.603, -0.43), Vector3(-0.43, side * 0.33, side * -0.12))
	_mi(r, _sph(0.1, 24), gold, Vector3(0.0, 0.755, -0.31), Vector3.ZERO, Vector3(1.0, 0.85, 0.45))
	_mi(r, _sph(0.06, 20), ruby, Vector3(0.0, 0.755, -0.342), Vector3.ZERO, Vector3(1.0, 0.88, 0.4))

	# Fitted jewel-house bodice with sweetheart neckline, double button rows
	# and a pointed gold waistcoat with a little star at its centre.
	_mi(r, _cyl(0.265, 0.22, 0.36, 44), wine, Vector3(0.0, 0.61, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.77))
	_mi(r, _sph(0.305, 32), rose, Vector3(0.0, 0.825, 0.025), Vector3.ZERO, Vector3(1.0, 0.95, 0.70))
	_mi(r, _sph(0.24, 28), wine, Vector3(0.0, 0.89, 0.118), Vector3.ZERO, Vector3(1.0, 0.86, 0.42))
	_mi(r, _tor(0.217, 0.254, 42), gold, Vector3(0.0, 0.64, 0.0), Vector3.ZERO, Vector3(1.0, 0.31, 0.79))
	_mi(r, _sph(0.051, 24), gold, Vector3(0.0, 0.655, 0.208), Vector3.ZERO, Vector3(1.06, 1.02, 0.4))
	for side in [-1.0, 1.0]:
		_mi(r, _box(Vector3(0.045, 0.24, 0.03)), gold, Vector3(side * 0.115, 0.744, 0.186), Vector3(0.1, 0.0, side * 0.3))
		_mi(r, _sph(0.039, 22), wine, Vector3(side * 0.176, 0.854, 0.20), Vector3(0.0, 0.0, side * 0.38), Vector3(1.0, 1.24, 0.6))
		for k in range(3):
			_mi(r, _sph(0.022, 18), cream, Vector3(side * 0.064, 0.788 - float(k) * 0.062, 0.213 - float(k) * 0.008))
		for k in range(2):
			_mi(r, _sph(0.018, 16), gold, Vector3(side * 0.198, 0.781 - float(k) * 0.075, 0.164 - float(k) * 0.012))
	# The little four-point star on the belt is quietly luminous.
	var brooch := Node3D.new()
	r.add_child(brooch)
	brooch.position = Vector3(0.0, 0.72, 0.207)
	brooch.rotation = Vector3(0.0, 0.0, PI * 0.25)
	for k in range(2):
		_mi(brooch, _box(Vector3(0.118 if k == 0 else 0.034, 0.034 if k == 0 else 0.118, 0.033)), cream, Vector3.ZERO)
	_mi(brooch, _sph(0.034, 20), ruby, Vector3(0.0, 0.0, 0.025), Vector3.ZERO, Vector3(1.0, 1.0, 0.5))

	# A vaudeville collar of ivory pleats and a high rose ruffle.
	_mi(r, _cyl(0.152, 0.225, 0.115, 32), cream, Vector3(0.0, 0.991, 0.0))
	for i in range(7):
		var ca: float = -1.05 + float(i) * 0.35
		_mi(r, _sph(0.073, 20), cream, Vector3(sin(ca) * 0.192, 1.014, cos(ca) * 0.192), Vector3.ZERO, Vector3(0.85, 0.62, 1.24))
	_mi(r, _tor(0.152, 0.198, 32), gold, Vector3(0.0, 1.045, 0.0), Vector3.ZERO, Vector3(1.0, 0.26, 1.0))

	# Long copper-wine hair, with a sculpted curl at either shoulder.
	_mi(r, _sph(0.265, 32), wine_dark, Vector3(0.0, 1.18, -0.045), Vector3.ZERO, Vector3(1.04, 1.0, 0.96))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.155, 26), wine_dark, Vector3(side * 0.195, 1.09, -0.035), Vector3.ZERO, Vector3(1.0, 1.24, 0.9))
		for k in range(4):
			_mi(r, _sph(0.062 - float(k) * 0.008, 22), rose if k % 2 == 0 else wine_dark,
				Vector3(side * (0.235 + float(k) * 0.043), 0.99 - float(k) * 0.103, 0.02 + 0.022 * float(k)),
				Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
		_mi(r, _sph(0.039, 18), gold, Vector3(side * 0.264, 1.196, 0.084), Vector3.ZERO, Vector3(1.0, 1.0, 0.42))
		_mi(r, _sph(0.034, 18), ruby, Vector3(side * 0.273, 1.196, 0.105), Vector3.ZERO, Vector3(1.0, 1.22, 0.52))

	# The un-masked porcelain face: dark almond eyes, painted rose lips, a
	# beauty mark and a pair of gold teardrop earrings under the short curls.
	_mi(r, _sph(0.242, 36), skin, Vector3(0.0, 1.185, 0.068), Vector3.ZERO, Vector3(0.95, 1.0, 0.88))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.042, 24), coal, Vector3(side * 0.088, 1.225, 0.266), Vector3(0.0, 0.0, side * -0.2), Vector3(1.38, 0.67, 0.32))
		_mi(r, _sph(0.014, 16), cream, Vector3(side * 0.075, 1.240, 0.277), Vector3.ZERO, Vector3(1.1, 0.8, 0.4))
		_mi(r, _sph(0.062, 22), blush, Vector3(side * 0.162, 1.14, 0.222), Vector3.ZERO, Vector3(1.0, 0.5, 0.28))
		_mi(r, _box(Vector3(0.106, 0.014, 0.018)), coal, Vector3(side * 0.091, 1.264, 0.246), Vector3(0.0, side * 0.1, side * 0.2))
		_mi(r, _sph(0.034, 22), gold, Vector3(side * 0.235, 1.12, 0.085), Vector3.ZERO, Vector3(0.74, 1.0, 0.75))
		_mi(r, _sph(0.029, 18), ruby, Vector3(side * 0.235, 1.063, 0.088), Vector3.ZERO, Vector3(0.85, 1.15, 0.85))
	_mi(r, _sph(0.037, 24), rose, Vector3(0.0, 1.09, 0.272), Vector3.ZERO, Vector3(1.28, 0.53, 0.41))
	_mi(r, _sph(0.026, 20), _m(Color("#e17492"), 0.28, 0.08, 0.12), Vector3(0.0, 1.103, 0.285), Vector3.ZERO, Vector3(1.0, 0.42, 0.3))
	_mi(r, _sph(0.022, 18), _m(Color("#ffe6d4"), 0.46, 0.0, 0.08), Vector3(0.0, 1.174, 0.302), Vector3.ZERO, Vector3(0.78, 1.0, 0.45))
	_mi(r, _sph(0.014, 16), coal, Vector3(0.117, 1.115, 0.255), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))

	# Shoulders: puffed sleeves, gold epaulettes with bead tassels, and arms
	# reaching forward to the two flare pistols.
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.135, 26), rose, Vector3(side * 0.305, 0.885, 0.02), Vector3.ZERO, Vector3(1.0, 0.95, 0.92))
		_mi(r, _sph(0.122, 22), gold, Vector3(side * 0.31, 0.972, 0.0), Vector3.ZERO, Vector3(0.96, 0.43, 0.96))
		_studs_ring(r, Vector3(side * 0.31, 0.986, 0.0), 0.102, 7, cream, 0.016)
		for k in range(3):
			_rod(r, Vector3(side * (0.374 + float(k) * 0.014), 0.962, 0.04), Vector3(side * (0.39 + float(k) * 0.018), 0.878 - float(k) * 0.012, 0.06), 0.012, gold)
			_mi(r, _sph(0.022, 18), ruby if k % 2 == 0 else gold, Vector3(side * (0.39 + float(k) * 0.018), 0.868 - float(k) * 0.012, 0.06))
		_rod(r, Vector3(side * 0.315, 0.86, 0.04), Vector3(side * 0.49, 0.81, 0.18), 0.076, wine)
		_mi(r, _sph(0.094, 24), rose, Vector3(side * 0.317, 0.864, 0.04), Vector3.ZERO, Vector3(1.0, 0.95, 0.95))
		_mi(r, _tor(0.072, 0.105, 26), gold, Vector3(side * 0.455, 0.818, 0.16), Vector3(PI * 0.5, 0.0, side * 0.35))
		# Opera-length glove: flared cuff and a gloved hand wrapped around the grip.
		_rod(r, Vector3(side * 0.49, 0.81, 0.18), Vector3(side * 0.51, 0.86, 0.36), 0.058, rose)
		_mi(r, _tor(0.069, 0.096, 24), gold, Vector3(side * 0.493, 0.817, 0.215), Vector3(0.68, 0.0, side * 0.34))
		_mi(r, _sph(0.072, 24), cream, Vector3(side * 0.51, 0.862, 0.373), Vector3.ZERO, Vector3(1.0, 0.92, 1.06))

	# Two invitation-sealing brass flare pistols. Each has a ribbed grip, a
	# flared bell muzzle, a ruby sight and a glowing confetti charge inside.
	for side in [-1.0, 1.0]:
		var gun := Node3D.new()
		r.add_child(gun)
		gun.position = Vector3(side * 0.52, 0.89, 0.385)
		gun.rotation = Vector3(-0.13, side * 0.03, side * -0.19)
		_mi(gun, _cyl(0.035, 0.046, 0.18, 24), wine_dark, Vector3(0.0, -0.075, -0.01), Vector3(0.35, 0.0, 0.0))
		for k in range(3):
			_mi(gun, _tor(0.037, 0.052, 22), gold, Vector3(0.0, -0.03 - float(k) * 0.05, 0.0 - float(k) * 0.03), Vector3(PI * 0.5 + 0.35, 0.0, 0.0))
		_mi(gun, _box(Vector3(0.12, 0.075, 0.16)), brass, Vector3(0.0, 0.015, 0.09))
		_mi(gun, _box(Vector3(0.094, 0.07, 0.07)), gold, Vector3(0.0, 0.04, 0.028))
		_mi(gun, _tor(0.043, 0.062, 24), gold, Vector3(0.0, -0.004, 0.095), Vector3(PI * 0.5, 0.0, 0.0))
		_mi(gun, _cyl(0.066, 0.047, 0.24, 28), gold, Vector3(0.0, 0.01, 0.2), Vector3(PI * 0.5, 0.0, 0.0))
		_mi(gun, _tor(0.064, 0.084, 28), brass, Vector3(0.0, 0.01, 0.24), Vector3(PI * 0.5, 0.0, 0.0))
		_mi(gun, _tor(0.085, 0.123, 36), _m(Color("#ffd58d"), 0.24, 0.72, 0.16), Vector3(0.0, 0.01, 0.322), Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.0, 1.0, 0.85))
		_mi(gun, _cyl(0.08, 0.066, 0.08, 32), wine, Vector3(0.0, 0.01, 0.314), Vector3(PI * 0.5, 0.0, 0.0))
		_mi(gun, _sph(0.058, 26), ruby, Vector3(0.0, 0.01, 0.343), Vector3.ZERO, Vector3(1.0, 1.0, 0.45))
		_mi(gun, _sph(0.036, 22), cream, Vector3(0.0, 0.01, 0.36), Vector3.ZERO, Vector3(1.0, 1.0, 0.45))
		for k in range(5):
			var gg: float = float(k) * TAU / 5.0 + PI * 0.1
			_mi(gun, _sph(0.016, 16), ruby, Vector3(cos(gg) * 0.066, 0.01 + sin(gg) * 0.066, 0.346))
		_mi(gun, _sph(0.022, 18), gold, Vector3(0.0, 0.067, 0.286))
		_mi(gun, _sph(0.012, 16), ruby, Vector3(0.0, 0.083, 0.286))
		_mi(gun, _tor(0.027, 0.041, 20), brass, Vector3(0.0, -0.043, 0.157), Vector3(PI * 0.5, 0.0, 0.0))

	# Backstage-plume asymmetry: five long ostrich-coloured feathers sweep
	# from the hatband toward the back and left, each with a separate quill.
	# [root, tip, width, feather, accent]
	var plumes: Array = [
		[Vector3(-0.085, 1.49, -0.165), Vector3(-0.53, 2.065, -0.59), 0.108, rose, gold],
		[Vector3(-0.035, 1.50, -0.19), Vector3(-0.31, 2.24, -0.675), 0.119, wine, cream],
		[Vector3(0.03, 1.52, -0.195), Vector3(-0.06, 2.34, -0.63), 0.105, rose, gold],
		[Vector3(0.085, 1.51, -0.18), Vector3(0.31, 2.20, -0.68), 0.102, pink, gold],
		[Vector3(0.115, 1.49, -0.16), Vector3(0.486, 2.01, -0.525), 0.084, wine, cream],
	]
	for pl in plumes:
		var ra: Vector3 = pl[0]
		var rb: Vector3 = pl[1]
		var pw: float = float(pl[2])
		var pm: Material = pl[3]
		var acm: Material = pl[4]
		_rod(r, ra, rb, 0.018, gold)
		var feather := _mi(r, _sph(pw, 26), pm, ra.lerp(rb, 0.62))
		feather.quaternion = Quaternion(Vector3.UP, (rb - ra).normalized())
		feather.scale = Vector3(0.72, (rb - ra).length() / (pw * 2.0) * 0.62, 0.33)
		_mi(r, _sph(0.033, 20), acm, rb)
		_mi(r, _sph(0.026, 20), gold, ra.lerp(rb, 0.36))
		for side2 in [-1.0, 1.0]:
			var pr: Vector3 = ra.lerp(rb, 0.69) + Vector3(side2 * pw * 0.55, 0.012, 0.25 * pw)
			_rod(r, ra.lerp(rb, 0.52), pr, 0.011, gold if side2 > 0.0 else pink)
			_mi(r, _sph(0.022, 16), acm, pr)
	_mi(r, _sph(0.082, 24), gold, Vector3(-0.04, 1.525, -0.21), Vector3.ZERO, Vector3(1.0, 0.68, 0.88))
	_mi(r, _sph(0.058, 20), ruby, Vector3(-0.04, 1.543, -0.26), Vector3.ZERO, Vector3(1.0, 0.72, 0.62))

	# The tilted cabaret hat: a broad velvet brim, scalloped gold edge,
	# burgundy crown, brass band and a ruby-and-four-point-star badge.
	var hat := Node3D.new()
	hat.name = "CabaretHat"
	r.add_child(hat)
	hat.position = Vector3(0.0, 1.405, 0.042)
	hat.rotation = Vector3(-0.225, 0.015, 0.075)
	_mi(hat, _cyl(0.497, 0.515, 0.049, 64), wine_dark, Vector3.ZERO)
	_mi(hat, _tor(0.458, 0.512, 56), gold, Vector3(0.0, 0.02, 0.0), Vector3.ZERO, Vector3(1.0, 0.33, 1.0))
	_mi(hat, _tor(0.414, 0.449, 56), rose, Vector3(0.0, 0.027, 0.0), Vector3.ZERO, Vector3(1.0, 0.22, 1.0))
	for k in range(16):
		var ha2: float = float(k) * TAU / 16.0 + 0.1
		_mi(hat, _sph(0.026 if k % 2 == 0 else 0.018, 16), gold if k % 2 == 0 else cream,
			Vector3(sin(ha2) * 0.479, 0.037, cos(ha2) * 0.479), Vector3.ZERO, Vector3(1.0, 0.58, 1.0))
	_mi(hat, _cyl(0.225, 0.294, 0.205, 48), wine, Vector3(0.0, 0.116, 0.0))
	_mi(hat, _sph(0.252, 36), wine, Vector3(0.0, 0.222, 0.0), Vector3.ZERO, Vector3(1.0, 0.42, 1.0))
	_mi(hat, _tor(0.236, 0.292, 48), rose, Vector3(0.0, 0.061, 0.0), Vector3.ZERO, Vector3(1.0, 0.62, 1.0))
	_mi(hat, _tor(0.222, 0.246, 42), gold, Vector3(0.0, 0.083, 0.0), Vector3.ZERO, Vector3(1.0, 0.35, 1.0))
	for k in range(2):
		_mi(hat, _box(Vector3(0.165 if k == 0 else 0.046, 0.046 if k == 0 else 0.165, 0.03)), gold, Vector3(0.0, 0.116, 0.275), Vector3(0.0, 0.0, PI * 0.25))
	_mi(hat, _tor(0.063, 0.086, 28), gold, Vector3(0.0, 0.116, 0.29), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(hat, _sph(0.052, 24), ruby, Vector3(0.0, 0.116, 0.292), Vector3.ZERO, Vector3(1.0, 1.0, 0.42))
	_mi(hat, _sph(0.055, 22), gold, Vector3(0.0, 0.263, 0.0), Vector3.ZERO, Vector3(1.0, 0.52, 1.0))
	_mi(hat, _sph(0.032, 18), cream, Vector3(0.0, 0.285, 0.0), Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
	for k in range(5):
		var hc: float = -0.58 + float(k) * 0.29
		_mi(hat, _sph(0.025, 16), gold, Vector3(sin(hc) * 0.44, 0.035, cos(hc) * 0.44), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))
	# A single curled feather tucked into the band on the opposite side.
	var curl_a := Vector3(0.24, 0.09, 0.03)
	var curl_b := Vector3(0.31, 0.29, -0.05)
	var curl_c := Vector3(0.23, 0.42, -0.17)
	_rod(hat, curl_a, curl_b, 0.016, gold)
	_rod(hat, curl_b, curl_c, 0.014, rose)
	_mi(hat, _sph(0.067, 22), pink, (curl_b + curl_c) * 0.5, Vector3(0.36, -0.2, -0.53), Vector3(0.62, 1.5, 0.35))
	_mi(hat, _sph(0.038, 18), cream, curl_c)


func _populate_huike(r: Node3D) -> void:
	# 第六位主角「回刻」：时间术战者 / 钟楼刺客。高马尾、收腰青绿战袍、
	# 黄铜肩甲、臂载时针圆盾，以及一柄以时钟指针铸成的长剑「回拨时刃」。
	# 不再使用法杖、悬浮光环或长裙轮廓——从剪影就要像一个近身战士。
	var teal := _m(Color("#104c57"), 0.38, 0.18)
	var teal_dark := _m(Color("#082c38"), 0.43, 0.14)
	var leather := _m(Color("#10222c"), 0.5, 0.08)
	var jade := _m(Color("#1a8c84"), 0.36, 0.22, 0.015)
	var jade_dark := _m(Color("#0e5c66"), 0.39, 0.2, 0.0)
	var mint := _m(Color("#4fc3b4"), 0.36, 0.12, 0.12)
	var glow := _m(Color("#83eadb"), 0.28, 0.08, 0.8)
	var gold := _m(Color("#e8b75e"), 0.27, 0.66)
	var pale_gold := _m(Color("#ffe4a3"), 0.34, 0.42, 0.11)
	var bronze := _m(Color("#9c6736"), 0.35, 0.58)
	var cream := _m(Color("#e4d2ad"), 0.5, 0.02, 0.015)
	var skin := _m(Color("#d8b097"), 0.5, 0.01, 0.025)
	var blush := _m(Color("#c97879"), 0.52, 0.02, 0.015)
	var rose := _m(Color("#b94f62"), 0.38, 0.05, 0.06)
	var ink := _m(Color("#10232d"), 0.42, 0.06)
	var silver := _m(Color("#7fa6a3"), 0.42, 0.12, 0.005)
	var silver_dark := _m(Color("#486873"), 0.45, 0.12, 0.0)
	var silver_hi := _m(Color("#abc9c3"), 0.38, 0.1, 0.018)
	var boot := _m(Color("#0c202a"), 0.4, 0.16)
	var glove := _m(Color("#192b31"), 0.48, 0.06)
	var blade_steel := _m(Color("#7fa9a6"), 0.28, 0.56, 0.015)
	var blade_edge := _m(Color("#effff7"), 0.2, 0.5, 0.1)

	# Fitted trousers and real greaves: the old floor-length bell coat is gone.
	for side in [-1.0, 1.0]:
		_rod(r, Vector3(side * 0.124, 0.498, -0.012), Vector3(side * 0.14, 0.303, 0.018), 0.079, ink)
		_rod(r, Vector3(side * 0.14, 0.297, 0.018), Vector3(side * 0.158, 0.14, 0.033), 0.064, boot)
		# Enamel knee cap, brass rim and a small time-gem glint.
		_mi(r, _sph(0.079, 22), jade_dark, Vector3(side * 0.14, 0.286, 0.063), Vector3.ZERO, Vector3(0.96, 0.94, 0.66))
		_mi(r, _tor(0.046, 0.061, 22), gold, Vector3(side * 0.14, 0.289, 0.105), Vector3(PI * 0.5, 0.0, 0.0))
		_mi(r, _sph(0.019, 16), glow, Vector3(side * 0.14, 0.289, 0.118), Vector3.ZERO, Vector3(1.0, 1.0, 0.48))
		# Pointed greave, two brass clasps along the shin.
		_mi(r, _box(Vector3(0.101, 0.166, 0.055)), jade_dark, Vector3(side * 0.149, 0.184, 0.072),
			Vector3(-0.08, 0.0, side * 0.03))
		for k in range(2):
			_mi(r, _box(Vector3(0.108, 0.024, 0.063)), gold, Vector3(side * 0.147, 0.15 + float(k) * 0.073, 0.084 - float(k) * 0.007),
				Vector3(-0.08, 0.0, side * 0.03))
		# Narrow armoured boot with a split brass-capped toe.
		_mi(r, _sph(0.088, 24), boot, Vector3(side * 0.158, 0.064, 0.071), Vector3.ZERO, Vector3(1.0, 0.69, 1.5))
		_mi(r, _tor(0.065, 0.086, 22), gold, Vector3(side * 0.153, 0.119, 0.019), Vector3.ZERO, Vector3(1.0, 0.42, 1.0))
		_mi(r, _box(Vector3(0.119, 0.03, 0.055)), gold, Vector3(side * 0.158, 0.058, 0.187))
		_mi(r, _sph(0.031, 16), mint, Vector3(side * 0.158, 0.072, 0.157), Vector3.ZERO, Vector3(1.0, 0.8, 0.56))
	# A thigh band with a cartridge-like pair of tiny brass time-vials: light assassin gear.
	_mi(r, _tor(0.079, 0.098, 24), leather, Vector3(0.142, 0.385, 0.022), Vector3.ZERO, Vector3(1.0, 0.62, 1.0))
	_mi(r, _box(Vector3(0.045, 0.06, 0.032)), gold, Vector3(0.206, 0.386, 0.052))
	for j in range(2):
		_mi(r, _cyl(0.011, 0.014, 0.088, 12), glow if j == 0 else mint,
			Vector3(-0.158 - float(j) * 0.032, 0.374 - float(j) * 0.01, 0.075), Vector3(0.08, 0.0, 0.2))

	# Fitted tassets front and two split swallowtail panels behind — narrow,
	# pointed and wind-swept, not a hoop skirt.
	for side in [-1.0, 1.0]:
		_mi(r, _box(Vector3(0.155, 0.231, 0.062)), jade, Vector3(side * 0.127, 0.415, 0.104),
			Vector3(-0.12, 0.0, side * 0.19))
		_mi(r, _box(Vector3(0.153, 0.027, 0.071)), pale_gold, Vector3(side * 0.151, 0.311, 0.118),
			Vector3(-0.12, 0.0, side * 0.19))
		_rod(r, Vector3(side * 0.088, 0.512, 0.137), Vector3(side * 0.055, 0.33, 0.162), 0.011, gold)
	_mi(r, _box(Vector3(0.158, 0.375, 0.06)), teal, Vector3(-0.195, 0.319, -0.09), Vector3(-0.15, 0.0, -0.18))
	_mi(r, _box(Vector3(0.032, 0.337, 0.066)), jade, Vector3(-0.249, 0.32, -0.102), Vector3(-0.15, 0.0, -0.18))
	_mi(r, _box(Vector3(0.174, 0.457, 0.058)), teal_dark, Vector3(0.218, 0.29, -0.084), Vector3(-0.18, 0.0, 0.205))
	_mi(r, _box(Vector3(0.037, 0.413, 0.065)), mint, Vector3(0.286, 0.291, -0.101), Vector3(-0.18, 0.0, 0.205))
	_mi(r, _sph(0.029, 16), pale_gold, Vector3(-0.29, 0.15, -0.094))
	_mi(r, _sph(0.03, 16), pale_gold, Vector3(0.326, 0.076, -0.083))

	# Athletic fitted cuirass, dark undersuit, enamel breastplate and bright
	# clockwork filigree. Much narrower than the old bell silhouette.
	_mi(r, _cyl(0.183, 0.218, 0.25, 28), teal_dark, Vector3(0.0, 0.58, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.68))
	_mi(r, _sph(0.258, 30), teal, Vector3(0.0, 0.707, 0.0), Vector3.ZERO, Vector3(0.98, 1.02, 0.68))
	_mi(r, _sph(0.21, 26), jade_dark, Vector3(0.0, 0.724, 0.108), Vector3.ZERO, Vector3(0.98, 0.9, 0.5))
	_mi(r, _sph(0.115, 26), teal_dark, Vector3(0.0, 0.553, 0.02), Vector3.ZERO, Vector3(1.4, 0.58, 1.13))
	for side in [-1.0, 1.0]:
		# V-shaped couture gilding over the breastplate.
		_rod(r, Vector3(side * 0.178, 0.86, 0.18), Vector3(side * 0.018, 0.704, 0.256), 0.012, gold)
		_rod(r, Vector3(side * 0.191, 0.856, 0.165), Vector3(side * 0.06, 0.611, 0.229), 0.009, pale_gold)
		# Slim raised teal lapels pinned with brass.
		_mi(r, _box(Vector3(0.064, 0.263, 0.034)), teal_dark, Vector3(side * 0.125, 0.773, 0.201),
			Vector3(0.05, 0.0, side * 0.34))
		for k in range(3):
			_mi(r, _sph(0.024, 16), gold, Vector3(side * 0.075, 0.84 - float(k) * 0.066, 0.242 - float(k) * 0.006))
		# The short asymmetric waist cape flows back from the right shoulder.
		_mi(r, _sph(0.087, 22), jade_dark, Vector3(side * 0.309, 0.932, 0.0), Vector3.ZERO, Vector3(1.08, 0.82, 1.0))
		_mi(r, _sph(0.091, 24), jade, Vector3(side * 0.342, 0.957, 0.0), Vector3(0.0, 0.0, -side * 0.28), Vector3(1.02, 0.48, 0.94))
		_mi(r, _tor(0.052, 0.072, 22), gold, Vector3(side * 0.344, 0.956, 0.0), Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.0, 1.0, 0.33))
		_mi(r, _sph(0.029, 16), pale_gold, Vector3(side * 0.39, 0.968, 0.062))
		# Twin blade-like steel-gold pauldron fins give a soldier's V silhouette.
		_mi(r, _cyl(0.003, 0.036, 0.235, 6), bronze, Vector3(side * 0.449, 0.997, 0.0), Vector3(0.0, 0.0, -side * 1.14))
		_mi(r, _sph(0.023, 16), pale_gold, Vector3(side * 0.548, 1.048, 0.0))
		_mi(r, _cyl(0.002, 0.027, 0.155, 6), jade_dark, Vector3(side * 0.398, 1.015, -0.075), Vector3(-0.28, 0.0, -side * 1.0))
	_mi(r, _box(Vector3(0.212, 0.43, 0.04)), teal, Vector3(0.245, 0.69, -0.135), Vector3(-0.16, 0.0, -0.22))
	_mi(r, _box(Vector3(0.031, 0.39, 0.045)), jade, Vector3(0.344, 0.687, -0.146), Vector3(-0.16, 0.0, -0.22))
	# Belt and the small gear-watch buckle at the waist.
	_mi(r, _tor(0.219, 0.264, 32), leather, Vector3(0.0, 0.548, 0.0), Vector3.ZERO, Vector3(1.0, 0.36, 0.79))
	for k in range(8):
		var tooth: float = TAU * float(k) / 8.0
		_mi(r, _box(Vector3(0.029, 0.029, 0.04)), gold, Vector3(cos(tooth) * 0.099, 0.55 + sin(tooth) * 0.099, 0.233),
			Vector3(0.0, 0.0, tooth))
	_mi(r, _tor(0.075, 0.099, 26), gold, Vector3(0.0, 0.55, 0.232), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _tor(0.037, 0.054, 22), bronze, Vector3(0.0, 0.55, 0.251), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _sph(0.033, 18), glow, Vector3(0.0, 0.55, 0.255), Vector3.ZERO, Vector3(1.0, 1.0, 0.45))
	# A small time-core in the breastplate, ringed with antique gold.
	_mi(r, _tor(0.043, 0.059, 22), gold, Vector3(0.0, 0.752, 0.249), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _sph(0.034, 18), glow, Vector3(0.0, 0.752, 0.236), Vector3.ZERO, Vector3(0.82, 1.15, 0.42))

	# High collar, gold-edged lapels and one small ivory cravat (not a dress ruff).
	_mi(r, _cyl(0.151, 0.203, 0.124, 30), teal_dark, Vector3(0.0, 1.0, 0.012))
	_mi(r, _tor(0.146, 0.19, 30), gold, Vector3(0.0, 1.047, 0.012), Vector3.ZERO, Vector3(1.0, 0.34, 1.0))
	for side in [-1.0, 1.0]:
		_mi(r, _cyl(0.014, 0.086, 0.15, 4), pale_gold, Vector3(side * 0.114, 1.044, 0.105),
			Vector3(-0.24, side * 0.37, side * -0.55))
	_mi(r, _sph(0.072, 22), cream, Vector3(0.0, 0.996, 0.188), Vector3.ZERO, Vector3(0.92, 0.76, 0.55))
	_mi(r, _sph(0.058, 22), cream, Vector3(0.0, 0.951, 0.205), Vector3.ZERO, Vector3(0.94, 0.68, 0.52))
	_mi(r, _sph(0.039, 20), glow, Vector3(0.0, 1.004, 0.226), Vector3.ZERO, Vector3(0.9, 1.0, 0.5))
	_mi(r, _tor(0.041, 0.057, 22), gold, Vector3(0.0, 1.004, 0.218), Vector3(PI * 0.5, 0.0, 0.0))

	# Right arm: sword hand extended out and down, wrapped in an enamel bracer.
	var right_elbow := Vector3(0.422, 0.779, 0.09)
	var right_wrist := Vector3(0.469, 0.662, 0.253)
	_rod(r, Vector3(0.286, 0.892, 0.004), right_elbow, 0.074, teal)
	_mi(r, _sph(0.09, 22), bronze, right_elbow, Vector3.ZERO, Vector3(0.95, 0.93, 0.96))
	_mi(r, _sph(0.043, 18), pale_gold, Vector3(0.452, 0.779, 0.114), Vector3.ZERO, Vector3(0.82, 0.92, 0.6))
	_rod(r, right_elbow, right_wrist, 0.06, teal_dark)
	_rod(r, right_elbow.lerp(right_wrist, 0.3), right_wrist, 0.073, jade_dark)
	_rod(r, right_elbow.lerp(right_wrist, 0.79), right_wrist, 0.08, gold)
	_mi(r, _sph(0.067, 22), glove, right_wrist + Vector3(0.0, -0.004, 0.005), Vector3.ZERO, Vector3(0.96, 1.0, 0.9))
	for k in range(3):
		_mi(r, _sph(0.016, 14), pale_gold, Vector3(0.502 + float(k) * 0.004, 0.678 - float(k) * 0.026, 0.277))
	# Right shoulder armour is drawn after the sleeve so it sits on top.
	_mi(r, _sph(0.108, 24), jade_dark, Vector3(0.316, 0.928, 0.0), Vector3.ZERO, Vector3(1.03, 0.84, 1.0))
	_mi(r, _box(Vector3(0.071, 0.115, 0.054)), jade, Vector3(0.366, 0.879, 0.103), Vector3(0.13, 0.0, -0.42))
	_mi(r, _box(Vector3(0.028, 0.108, 0.059)), pale_gold, Vector3(0.374, 0.878, 0.119), Vector3(0.13, 0.0, -0.42))

	# Left arm bears a round clockface buckler on the forearm instead of a pocket watch.
	var left_elbow := Vector3(-0.421, 0.781, 0.087)
	var left_wrist := Vector3(-0.361, 0.703, 0.252)
	_rod(r, Vector3(-0.286, 0.892, 0.004), left_elbow, 0.074, teal)
	_mi(r, _sph(0.09, 22), bronze, left_elbow, Vector3.ZERO, Vector3(0.95, 0.93, 0.96))
	_mi(r, _sph(0.043, 18), pale_gold, Vector3(-0.452, 0.78, 0.113), Vector3.ZERO, Vector3(0.82, 0.92, 0.6))
	_rod(r, left_elbow, left_wrist, 0.061, teal_dark)
	_rod(r, left_elbow.lerp(left_wrist, 0.28), left_wrist, 0.073, jade_dark)
	_rod(r, left_elbow.lerp(left_wrist, 0.78), left_wrist, 0.079, gold)
	_mi(r, _sph(0.065, 22), glove, left_wrist, Vector3.ZERO, Vector3(0.97, 0.97, 0.88))
	_mi(r, _sph(0.108, 24), jade_dark, Vector3(-0.314, 0.928, 0.0), Vector3.ZERO, Vector3(1.03, 0.84, 1.0))
	var buckler := Node3D.new()
	buckler.name = "ClockworkBuckler"
	r.add_child(buckler)
	buckler.position = Vector3(-0.373, 0.713, 0.319)
	buckler.rotation = Vector3(-0.07, -0.25, 0.07)
	_mi(buckler, _cyl(0.136, 0.145, 0.05, 28), teal_dark, Vector3(0.0, 0.0, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(buckler, _tor(0.119, 0.155, 32), gold, Vector3(0.0, 0.0, 0.008), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(buckler, _tor(0.089, 0.103, 26), bronze, Vector3(0.0, 0.0, 0.031), Vector3(PI * 0.5, 0.0, 0.0))
	for k in range(8):
		var ring_a: float = TAU * float(k) / 8.0
		_mi(buckler, _box(Vector3(0.037, 0.033, 0.058)), gold,
			Vector3(cos(ring_a) * 0.169, sin(ring_a) * 0.169, 0.0), Vector3(0.0, 0.0, ring_a))
	_mi(buckler, _sph(0.037, 20), bronze, Vector3(0.0, 0.0, 0.048), Vector3.ZERO, Vector3(1.0, 1.0, 0.46))
	_mi(buckler, _tor(0.043, 0.058, 22), pale_gold, Vector3(0.0, 0.0, 0.044), Vector3(PI * 0.5, 0.0, 0.0))
	_rod(buckler, Vector3(0.0, 0.0, 0.061), Vector3(0.004, 0.083, 0.061), 0.012, pale_gold)
	_rod(buckler, Vector3(0.0, 0.0, 0.061), Vector3(0.056, -0.029, 0.061), 0.010, glow)
	for k in range(4):
		var stud_a: float = TAU * float(k) / 4.0 + PI * 0.25
		_mi(buckler, _sph(0.021, 16), pale_gold, Vector3(cos(stud_a) * 0.1, sin(stud_a) * 0.1, 0.036))

	# 回拨时刃: a real long sword, carried low and angled like a duellist's blade.
	# Its huge guard is a toothed brass clock bezel, and the long diamond-section
	# steel is a living clock hand with an aqua inlay running up the fuller.
	var blade := Node3D.new()
	blade.name = "ClockhandBlade"
	r.add_child(blade)
	blade.position = Vector3(0.469, 0.655, 0.26)
	blade.rotation = Vector3(0.055, -0.08, -0.55)
	_mi(blade, _cyl(0.033, 0.037, 0.255, 16), glove, Vector3(0.0, 0.0, 0.0))
	for k in range(4):
		_mi(blade, _tor(0.034, 0.042, 20), gold, Vector3(0.0, -0.086 + float(k) * 0.058, 0.0),
			Vector3.ZERO, Vector3(1.0, 0.25, 1.0))
	_mi(blade, _sph(0.051, 20), gold, Vector3(0.0, -0.145, 0.0), Vector3.ZERO, Vector3(1.0, 0.75, 1.0))
	_mi(blade, _tor(0.021, 0.036, 20), bronze, Vector3(0.0, -0.185, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(blade, _tor(0.104, 0.142, 32), gold, Vector3(0.0, 0.146, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(blade, _tor(0.076, 0.091, 26), bronze, Vector3(0.0, 0.146, 0.014), Vector3(PI * 0.5, 0.0, 0.0))
	for k in range(8):
		var guard_a: float = TAU * float(k) / 8.0
		_mi(blade, _box(Vector3(0.046, 0.035, 0.056)), gold,
			Vector3(cos(guard_a) * 0.172, 0.146 + sin(guard_a) * 0.172, 0.0), Vector3(0.0, 0.0, guard_a))
	_mi(blade, _sph(0.042, 20), glow, Vector3(0.0, 0.146, 0.015), Vector3.ZERO, Vector3(1.0, 1.0, 0.5))
	# Horizontal guard quillons, pointed like blades of a clock-hand bow.
	for side in [-1.0, 1.0]:
		_mi(blade, _cyl(0.002, 0.034, 0.238, 6), pale_gold, Vector3(side * 0.247, 0.146, 0.002),
			Vector3(0.0, 0.0, -side * PI * 0.5))
		_mi(blade, _sph(0.018, 14), glow, Vector3(side * 0.365, 0.146, 0.002))
	# Long leaf-diamond blade. The edge is brighter along the left flank.
	_mi(blade, _cyl(0.0025, 0.073, 1.09, 4), blade_steel, Vector3(0.0, 0.71, 0.0),
		Vector3(0.0, PI * 0.25, 0.0), Vector3(1.0, 1.0, 0.6))
	_mi(blade, _box(Vector3(0.016, 0.76, 0.025)), glow, Vector3(0.0, 0.59, 0.044))
	_rod(blade, Vector3(-0.047, 0.24, 0.03), Vector3(-0.014, 1.18, 0.016), 0.009, blade_edge)
	# Clock-hand piercing / counterweight near the tip.
	_mi(blade, _tor(0.024, 0.037, 20), gold, Vector3(0.0, 1.0, 0.036), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(blade, _sph(0.017, 16), glow, Vector3(0.0, 1.0, 0.041), Vector3.ZERO, Vector3(1.0, 1.0, 0.42))

	# Long silver-white hair with a high tied tail. Sharp crests, cool turquoise
	# underlight and porcelain-warm skin: recognisably 回刻, never a wizard hat.
	_mi(r, _sph(0.268, 32), silver_dark, Vector3(0.0, 1.257, -0.058), Vector3.ZERO, Vector3(1.04, 1.0, 0.98))
	_mi(r, _sph(0.24, 32), skin, Vector3(0.0, 1.193, 0.064), Vector3.ZERO, Vector3(0.94, 1.0, 0.88))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.066, 22), skin, Vector3(side * 0.225, 1.184, 0.038), Vector3.ZERO, Vector3(0.74, 1.0, 0.82))
		_mi(r, _sph(0.027, 16), rose, Vector3(side * 0.244, 1.164, 0.049), Vector3.ZERO, Vector3(0.72, 1.2, 0.68))
		_mi(r, _sph(0.056, 22), silver, Vector3(side * 0.236, 1.269, -0.006), Vector3.ZERO, Vector3(0.7, 1.24, 0.95))
		_mi(r, _sph(0.041, 22), silver_dark, Vector3(side * 0.239, 1.111, 0.075), Vector3.ZERO, Vector3(0.78, 1.34, 0.88))
		_mi(r, _sph(0.039, 22), silver_hi, Vector3(side * 0.229, 1.32, 0.018), Vector3.ZERO, Vector3(0.9, 0.56, 0.96))
	# High ponytail: five tapered locks sweep back over the right shoulder.
	for j in range(5):
		_mi(r, _sph(0.117 - float(j) * 0.013, 24), silver if j % 2 == 0 else silver_hi,
			Vector3(0.242 + float(j) * 0.04, 1.33 - float(j) * 0.102, -0.205 - float(j) * 0.027),
			Vector3(0.28, 0.2, -0.4), Vector3(0.68, 1.17, 0.65))
	_mi(r, _tor(0.043, 0.071, 22), gold, Vector3(0.252, 1.352, -0.185), Vector3(0.52, 0.2, 0.2), Vector3(1.0, 0.44, 1.0))
	_mi(r, _sph(0.038, 20), glow, Vector3(0.286, 1.355, -0.156), Vector3.ZERO, Vector3(1.0, 0.7, 0.7))
	# Two short sharp ribbon tails from the high ponytail: assassin silhouette cues.
	_mi(r, _box(Vector3(0.044, 0.29, 0.023)), teal_dark, Vector3(0.365, 1.22, -0.245), Vector3(-0.15, 0.1, -0.43))
	_mi(r, _box(Vector3(0.029, 0.225, 0.022)), jade, Vector3(0.407, 1.226, -0.234), Vector3(-0.1, 0.12, -0.62))
	for j in range(5):
		var f: float = float(j) - 2.0
		var lock_len: float = 0.135 + (0.025 if j % 2 == 0 else 0.0)
		_mi(r, _sph(0.095, 22), silver_hi if j % 2 == 0 else silver,
			Vector3(f * 0.076 + 0.018, 1.337 - absf(f) * 0.01, 0.159 - absf(f) * 0.018),
			Vector3(0.15, 0.0, -0.55 + f * 0.28), Vector3(0.78, 1.1, 0.5 + lock_len))
	_mi(r, _sph(0.072, 22), silver, Vector3(-0.182, 1.298, 0.139), Vector3(0.1, 0.0, 0.75), Vector3(0.72, 1.18, 0.69))
	_mi(r, _sph(0.065, 22), silver_hi, Vector3(0.194, 1.31, 0.14), Vector3(0.0, 0.0, -0.74), Vector3(0.72, 1.1, 0.64))

	# Face: sharper fighting brows, half-lidded jade eyes, one brass monocle,
	# a sober small smirk and a beauty mark under the left eye.
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.041, 24), ink, Vector3(side * 0.088, 1.216, 0.263), Vector3(0.0, 0.0, side * -0.14), Vector3(1.38, 0.67, 0.35))
		_mi(r, _sph(0.027, 20), mint, Vector3(side * 0.083, 1.213, 0.28), Vector3.ZERO, Vector3(0.83, 0.83, 0.42))
		_mi(r, _sph(0.011, 16), glow, Vector3(side * 0.079, 1.216, 0.293))
		_mi(r, _sph(0.013, 16), cream, Vector3(side * 0.093, 1.225, 0.292))
		_mi(r, _box(Vector3(0.119, 0.016, 0.024)), silver_dark, Vector3(side * 0.091, 1.253, 0.249), Vector3(0.0, side * 0.08, -side * 0.2))
		_mi(r, _sph(0.05, 22), blush, Vector3(side * 0.159, 1.14, 0.214), Vector3.ZERO, Vector3(1.0, 0.38, 0.24))
	_mi(r, _sph(0.025, 18), skin, Vector3(0.0, 1.177, 0.291), Vector3.ZERO, Vector3(0.7, 1.0, 0.55))
	_mi(r, _tor(0.011, 0.025, 16), rose, Vector3(0.0, 1.105, 0.268), Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.1, 0.38, 0.32))
	_mi(r, _sph(0.014, 16), ink, Vector3(0.108, 1.105, 0.252), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))
	# The monocle rims the eye on his left (viewer's right) and hangs a fine chain.
	_mi(r, _tor(0.045, 0.061, 24), gold, Vector3(0.087, 1.215, 0.289), Vector3(PI * 0.5, 0.0, 0.0))
	for j in range(3):
		_mi(r, _sph(0.013, 14), pale_gold, Vector3(0.145 + float(j) * 0.031, 1.194 - float(j) * 0.056, 0.24 - float(j) * 0.011))
		_rod(r, Vector3(0.145 + float(j) * 0.031, 1.194 - float(j) * 0.056, 0.241 - float(j) * 0.011),
			Vector3(0.158 + float(j) * 0.031, 1.157 - float(j) * 0.056, 0.236 - float(j) * 0.011), 0.007, gold)


# ---------- the supporting cast (unit radius; root is scaled to each enemy) ----------
func _build_enemy(e: Dictionary) -> Node3D:
	var root := Node3D.new()
	var r := _rig(root)
	var col: Color = e.color
	if e.is_boss:
		# `model` is the cosmetic key; `pattern` stays the old AI template.
		match String(e.get("model", e.pattern)):
			"blind_piper":
				NIGHT_ART.pop_blind_piper(self, r, col)
			"drowned_diva":
				NIGHT_ART.pop_drowned_diva(self, r, col)
			"twin_mask_host":
				NIGHT_ART.pop_twin_mask_host(self, r, col)
			"thousand_face_queen":
				NIGHT_ART.pop_thousand_face_queen(self, r, col)
			"nightingale_gardener":
				NIGHT_ART.pop_nightingale_gardener(self, r, col)
			"paper_moon_sovereign":
				NIGHT_ART.pop_paper_moon_sovereign(self, r, col)
			"bell":
				_pop_bell(r)
			"curtain":
				_pop_curtain(r)
			"lantern":
				_pop_lantern(r)
			"choir":
				_pop_choir(r)
			"referee":
				_pop_referee(r)
			_:
				_pop_finale(r)
	else:
		# Old nights now also carry species, so dispatch cosmetics on species
		# first and use the behavior template only as a backwards-compatible fallback.
		match String(e.get("species", e.kind)):
			"heckler":
				_pop_heckler(r, col)
			"puppet":
				_pop_puppet(r, col)
			"usher":
				_pop_usher(r, col)
			"sandbag":
				_pop_sandbag(r, col)
			"prompter":
				_pop_prompter(r, col)
			"mirrorservant":
				_pop_mirrorservant(r, col)
			"silkpull":
				_pop_silkpull(r, col)
			"alarm":
				_pop_alarm(r, col)
			"dancer":
				_pop_dancer(r, col)
			"inverted_heckler":
				_pop_inverted_heckler(r, col)
			"hollow_puppet":
				_pop_hollow_puppet(r, col)
			"box_usher":
				_pop_box_usher(r, col)
			"bronze_heckler":
				_pop_bronze_heckler(r, col)
			"clockwork_puppet":
				_pop_clockwork_puppet(r, col)
			"chorus_singer":
				_pop_chorus_singer(r, col)
			"drowned_horn":
				_pop_drowned_horn(r, col)
			"sunken_cello":
				_pop_sunken_cello(r, col)
			"jelly_harp":
				_pop_jelly_harp(r, col)
			"falling_anchor":
				_pop_falling_anchor(r, col)
			"coral_lantern":
				_pop_coral_lantern(r, col)
			"mask_jester":
				NIGHT_ART.pop_mask_jester(self, r, col)
			"ribbon_dancer":
				NIGHT_ART.pop_ribbon_dancer(self, r, col)
			"fan_duchess":
				NIGHT_ART.pop_fan_duchess(self, r, col)
			"mirror_waiter":
				NIGHT_ART.pop_mirror_waiter(self, r, col)
			"champagne_muse":
				NIGHT_ART.pop_champagne_muse(self, r, col)
			"briar_ravager":
				NIGHT_ART.pop_briar_ravager(self, r, col)
			"moth_puppet":
				NIGHT_ART.pop_moth_puppet(self, r, col)
			"dew_archer":
				NIGHT_ART.pop_dew_archer(self, r, col)
			"bellflower_watcher":
				NIGHT_ART.pop_bellflower_watcher(self, r, col)
			"wisteria_maid":
				NIGHT_ART.pop_wisteria_maid(self, r, col)
			_:
				match String(e.kind):
					"heckler":
						_pop_heckler(r, col)
					"puppet":
						_pop_puppet(r, col)
					"sandbag":
						_pop_sandbag(r, col)
					"prompter":
						_pop_prompter(r, col)
					"mirrorservant":
						_pop_mirrorservant(r, col)
					"silkpull":
						_pop_silkpull(r, col)
					"alarm":
						_pop_alarm(r, col)
					"dancer":
						_pop_dancer(r, col)
					_:
						_pop_usher(r, col)
	return root


func _pop_heckler(r: Node3D, col: Color) -> void:
	var body := _m(col.lerp(Color("#5b1f38"), 0.45), 0.52, 0.05)
	var trim := _m(col.lightened(0.22), 0.42, 0.08)
	var ink := _m(Color("#1b1220"), 0.4)
	var white := _m(Color("#fff2db"), 0.5)
	var gold := _m(Color("#f3c36c"), 0.33, 0.45)
	_mi(r, _cyl(0.34, 1.0, 1.05, 18), body, Vector3(0.0, 0.52, 0.0))
	_mi(r, _tor(0.78, 0.94, 20), trim, Vector3(0.0, 0.55, 0.0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))
	_mi(r, _sph(0.93, 20), trim, Vector3(0.0, 1.55, 0.0))
	_mi(r, _sph(0.765, 20), _m(col, 0.45), Vector3(0.0, 1.55, 0.24))
	for i in range(14):
		var ruff_a := TAU * float(i) / 14.0
		_mi(r, _sph(0.19, 18), trim if i % 2 == 0 else body,
			Vector3(cos(ruff_a) * 0.69, 0.86, sin(ruff_a) * 0.61), Vector3(0.32 * sin(ruff_a), ruff_a, 0.32 * cos(ruff_a)),
			Vector3(1.15, 0.55, 0.8))
	_mi(r, _tor(0.48, 0.58, 36), trim, Vector3(0.0, 1.1, 0.0), Vector3.ZERO, Vector3(1.0, 0.36, 0.92))
	_mi(r, _tor(0.86, 0.95, 40), ink, Vector3(0.0, 1.13, 0.0), Vector3.ZERO, Vector3(1.0, 0.42, 1.0))
	for i in range(5):
		var aa4 := (float(i) - 2.0) * 0.32
		_mi(r, _sph(0.045, 14), gold, Vector3(sin(aa4) * 0.53, 1.2, cos(aa4) * 0.42 + 0.34))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.225, 28), white, Vector3(side * 0.35, 1.67, 0.78), Vector3(0.0, 0.0, side * -0.18), Vector3(1.22, 0.55, 0.42))
		_mi(r, _sph(0.083, 18), ink, Vector3(side * 0.31, 1.667, 0.903), Vector3.ZERO, Vector3(1.0, 0.9, 0.45))
		_mi(r, _sph(0.026, 12), white, Vector3(side * 0.292, 1.698, 0.94))
		_mi(r, _box(Vector3(0.28, 0.045, 0.05)), trim, Vector3(side * 0.35, 1.825, 0.83), Vector3(0.0, 0.0, side * -0.24))
		_mi(r, _tor(0.18, 0.238, 28), trim, Vector3(side * 0.35, 1.67, 0.842), Vector3(0.0, -side * 0.34, 0.0), Vector3(1.24, 0.64, 0.28))
		_mi(r, _sph(0.16, 10), trim, Vector3(side * 0.86, 1.1, 0.15), Vector3.ZERO, Vector3(1.0, 0.8, 0.8))
	_mi(r, _cyl(0.24, 0.29, 0.11, 16), ink, Vector3(0.0, 1.25, 0.83), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _sph(0.13, 24), gold, Vector3(0.0, 1.115, 0.866), Vector3.ZERO, Vector3(1.0, 0.24, 0.45))
	_mi(r, _sph(0.095, 22), _m(Color("#8e2c3f"), 0.5, 0.05), Vector3(0.0, 1.55, 0.74), Vector3.ZERO, Vector3(1.0, 0.28, 0.2))
	for i in range(5):
		var a := (float(i) - 2.0) * 0.38
		_mi(r, _cyl(0.0, 0.19, 0.42, 8), _m(Color("#f3c36c"), 0.33, 0.45),
			Vector3(sin(a) * 0.55, 2.48 - absf(a) * 0.16, cos(a) * 0.4 - 0.1), Vector3(-0.15, 0.0, -a * 0.7))


func _pop_puppet(r: Node3D, col: Color) -> void:
	var wood := _m(Color("#c18d59"), 0.6)
	var dark := _m(Color("#70503a"), 0.66)
	var light := _m(Color("#f6dcb2"), 0.58)
	var ink := _m(Color("#1b1520"), 0.4)
	var string := _m(col.lerp(Color("#ffe7b5"), 0.5), 0.35, 0.5)
	_mi(r, _cyl(0.38, 0.27, 1.1, 14), wood, Vector3(0.0, 1.05, 0.0))
	_mi(r, _cyl(0.4, 0.33, 0.2, 14), dark, Vector3(0.0, 0.52, 0.0))
	_mi(r, _sph(0.45, 16), light, Vector3(0.0, 1.88, 0.03))
	_mi(r, _sph(0.47, 16), dark, Vector3(0.0, 1.96, -0.06), Vector3.ZERO, Vector3(1.0, 0.65, 1.0))
	_mi(r, _box(Vector3(0.51, 0.075, 0.09)), _m(col, 0.52, 0.05), Vector3(0.0, 1.86, 0.39))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.105, 10), ink, Vector3(side * 0.17, 1.91, 0.37))
		_mi(r, _sph(0.035, 6), light, Vector3(side * 0.155, 1.93, 0.455))
		_rod(r, Vector3(side * 0.36, 1.35, 0.0), Vector3(side * 0.83, 1.02, 0.24), 0.105, wood)
		_mi(r, _sph(0.13, 12), light, Vector3(side * 0.88, 0.98, 0.27))
		_rod(r, Vector3(side * 0.18, 0.46, 0.0), Vector3(side * 0.23, 0.08, 0.23), 0.12, dark)
		_mi(r, _sph(0.16, 12), light, Vector3(side * 0.24, 0.05, 0.28), Vector3.ZERO, Vector3(1.0, 0.72, 1.4))
		_rod(r, Vector3(side * 0.25, 2.1, 0.0), Vector3(side * 0.91, 3.25, 0.15), 0.022, string)
		_rod(r, Vector3(side * 0.85, 1.03, 0.26), Vector3(side * 0.82, 2.25, 0.3), 0.018, string)
	_mi(r, _sph(0.085, 8), _m(col, 0.52, 0.05), Vector3(0.0, 1.32, 0.38))


func _pop_usher(r: Node3D, col: Color) -> void:
	var red := _m(col.lerp(Color("#852c44"), 0.52), 0.52, 0.08)
	var gold := _m(Color("#e7b35e"), 0.3, 0.66)
	var glow := _m(Color("#ffe2a6"), 0.45, 0.05, 1.1)
	var ink := _m(Color("#21161e"), 0.4)
	_mi(r, _cyl(0.56, 0.72, 1.2, 16), red, Vector3(0.0, 0.98, 0.0))
	_mi(r, _tor(0.6, 0.73, 20), gold, Vector3(0.0, 0.46, 0.0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))
	_mi(r, _tor(0.52, 0.63, 20), gold, Vector3(0.0, 1.47, 0.0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))
	_mi(r, _sph(0.42, 16), glow, Vector3(0.0, 1.1, 0.53), Vector3.ZERO, Vector3(1.0, 1.1, 0.45))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.07, 8), ink, Vector3(side * 0.15, 1.17, 0.72))
		_rod(r, Vector3(side * 0.52, 1.02, 0.0), Vector3(side * 0.95, 0.74, 0.22), 0.075, red)
		_mi(r, _sph(0.085, 8), gold, Vector3(side * 0.98, 0.72, 0.24))
	_mi(r, _cyl(0.07, 0.64, 0.45, 16), red, Vector3(0.0, 1.83, 0.0))
	_mi(r, _tor(0.22, 0.31, 20), gold, Vector3(0.0, 2.24, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _cyl(0.02, 0.26, 0.64, 12), red, Vector3(0.0, 0.4, 0.0))
	_mi(r, _sph(0.075, 8), gold, Vector3(0.0, 0.04, 0.0))


func _pop_bell(r: Node3D) -> void:
	var gold := _m(Color("#e9b45a"), 0.28, 0.76)
	var light := _m(Color("#ffe0a0"), 0.35, 0.45, 0.55)
	var dark := _m(Color("#2a1c20"), 0.4)
	var white := _m(Color("#fff6e4"), 0.5)
	_mi(r, _cyl(0.42, 0.98, 1.32, 24), gold, Vector3(0.0, 1.03, 0.0))
	_mi(r, _sph(0.44, 18), gold, Vector3(0.0, 1.66, 0.0), Vector3.ZERO, Vector3(1.0, 0.72, 1.0))
	_mi(r, _tor(0.86, 1.08, 28), light, Vector3(0.0, 0.42, 0.0), Vector3.ZERO, Vector3(1.0, 0.58, 1.0))
	_mi(r, _tor(0.68, 0.72, 44), _m(Color("#a77938"), 0.32, 0.72), Vector3(0.0, 0.69, 0.0), Vector3.ZERO, Vector3(1.0, 0.45, 1.0))
	_mi(r, _tor(0.49, 0.525, 40), _m(Color("#a77938"), 0.32, 0.72), Vector3(0.0, 1.45, 0.0), Vector3.ZERO, Vector3(1.0, 0.4, 1.0))
	_studs_ring(r, Vector3(0.0, 1.28, 0.0), 0.58, 18, light, 0.032)
	_studs_ring(r, Vector3(0.0, 0.46, 0.0), 1.01, 22, light, 0.04)
	_mi(r, _tor(0.245, 0.295, 36), _m(Color("#8f622e"), 0.3, 0.66), Vector3(0.0, 1.13, 0.627), Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.06, 1.0, 0.45))
	_mi(r, _sph(0.235, 32), white, Vector3(0.0, 1.13, 0.595), Vector3.ZERO, Vector3(1.09, 1.0, 0.43))
	_mi(r, _sph(0.118, 28), dark, Vector3(0.0, 1.13, 0.705), Vector3.ZERO, Vector3(0.92, 1.04, 0.4))
	_mi(r, _sph(0.027, 16), white, Vector3(-0.03, 1.164, 0.752), Vector3.ZERO, Vector3(0.8, 1.0, 0.4))
	for i in range(8):
		var ta: float = (float(i) - 3.5) * 0.17
		_mi(r, _sph(0.018 + 0.008 * sin(float(i)), 14), light, Vector3(sin(ta) * 0.34, 0.955 - absf(ta) * 0.22, 0.67), Vector3(0.0, 0.0, ta))
	for i in range(7):
		var a := TAU * float(i) / 7.0
		var mesh := _cyl(0.0, 0.105, 0.4, 8)
		_mi(r, mesh, light, Vector3(cos(a) * 0.45, 2.0 + sin(a) * 0.04, sin(a) * 0.45), Vector3(sin(a) * -0.95, 0.0, cos(a) * 0.95))
		var a2 := TAU * (float(i) + 0.5) / 7.0
		_rod(r, Vector3(cos(a2) * 0.64, 1.86, sin(a2) * 0.64), Vector3(cos(a2) * 0.86, 2.2, sin(a2) * 0.86), 0.036, gold)
		_mi(r, _sph(0.048, 18), light, Vector3(cos(a2) * 0.86, 2.2, sin(a2) * 0.86))
	_mi(r, _sph(0.16, 10), gold, Vector3(0.0, 0.17, 0.0))


func _pop_curtain(r: Node3D) -> void:
	var red := _m(Color("#b33856"), 0.82)
	var red_dark := _m(Color("#6a2142"), 0.86)
	var red_light := _m(Color("#dd6a7e"), 0.75)
	var gold := _m(Color("#f0c473"), 0.3, 0.65)
	var face := _m(Color("#e8d3ac"), 0.45, 0.08)
	var ink := _m(Color("#2b1724"), 0.4)
	_mi(r, _sph(1.15, 24), red_dark, Vector3(0.0, 1.23, 0.0), Vector3.ZERO, Vector3(1.14, 1.1, 0.6))
	for i in range(9):
		var x := (float(i) - 4.0) * 0.238
		var hem := 0.42 - absf(x) * 0.2
		_mi(r, _cyl(0.125, 0.235, 1.95, 28), red if i % 2 == 0 else red_dark,
			Vector3(x, 0.98, hem), Vector3(0.0, 0.0, x * 0.13), Vector3(0.74, 1.0, 0.9))
		_mi(r, _tor(0.155, 0.255, 28), red_dark if i % 2 == 0 else red_light,
			Vector3(x, 0.055, hem), Vector3.ZERO, Vector3(0.74, 0.35, 0.9))
		_mi(r, _tor(0.125, 0.16, 24), gold if i % 3 == 0 else red_light,
			Vector3(x, 0.28 + 0.05 * sin(float(i)), hem), Vector3.ZERO, Vector3(0.74, 0.25, 0.9))
	for side in [-1.0, 1.0]:
		for k in range(5):
			_mi(r, _sph(0.055, 18), gold, Vector3(side * (0.34 + float(k) * 0.22), 0.5 - float(k) * 0.07, 0.44 - float(k) * 0.04))
	_mi(r, _cyl(0.12, 0.12, 2.95, 16), gold, Vector3(0.0, 2.42, -0.04), Vector3(0.0, 0.0, PI * 0.5))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.22, 12), gold, Vector3(side * 1.44, 2.42, -0.04))
		_mi(r, _tor(0.07, 0.15, 14), gold, Vector3(side * 1.32, 1.79, 0.21), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
		_mi(r, _cyl(0.08, 0.23, 0.62, 12), gold, Vector3(side * 1.32, 1.42, 0.21))
	_mi(r, _sph(0.66, 32), face, Vector3(0.0, 1.27, 0.62), Vector3.ZERO, Vector3(0.72, 0.94, 0.3))
	_mi(r, _tor(0.71, 0.745, 40), gold, Vector3(0.0, 1.27, 0.675), Vector3(PI * 0.5, 0.0, 0.0), Vector3(0.72, 0.94, 0.35))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.084, 26), ink, Vector3(side * 0.205, 1.355, 0.80), Vector3(0.0, 0.0, side * -0.22), Vector3(1.55, 0.55, 0.34))
		_mi(r, _box(Vector3(0.23, 0.018, 0.025)), gold, Vector3(side * 0.21, 1.435, 0.793), Vector3(0.0, 0.0, side * -0.24))
		_mi(r, _sph(0.032, 18), gold, Vector3(side * 0.28, 1.2, 0.782), Vector3(0.0, 0.0, side * 0.2), Vector3(0.75, 1.4, 0.35))
		_mi(r, _box(Vector3(0.018, 0.15, 0.02)), gold, Vector3(side * 0.395, 1.32, 0.70), Vector3(0.0, side * 0.4, side * 0.3))
	_mi(r, _sph(0.075, 26), ink, Vector3(0.0, 1.085, 0.809), Vector3(0.0, 0.0, 0.0), Vector3(1.45, 0.56, 0.3))
	_mi(r, _sph(0.024, 16), gold, Vector3(0.0, 1.48, 0.778), Vector3.ZERO, Vector3(0.7, 1.2, 0.4))
	for i in range(7):
		_mi(r, _sph(0.042, 8), gold, Vector3((float(i) - 3.0) * 0.38, 2.38 - absf(float(i) - 3.0) * 0.035, 0.14))


func _pop_lantern(r: Node3D) -> void:
	var gold := _m(Color("#e5b259"), 0.28, 0.76)
	var pale := _m(Color("#ffe5a4"), 0.35, 0.4, 0.75)
	var glass := _m(Color("#fff1cf"), 0.4, 0.05, 0.55)
	var ink := _m(Color("#241820"), 0.35)
	_mi(r, _tor(0.88, 1.06, 28), gold, Vector3(0.0, 1.2, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _tor(1.055, 1.12, 44), _m(Color("#98703c"), 0.34, 0.68), Vector3(0.0, 1.2, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _tor(0.53, 0.61, 24), pale, Vector3(0.0, 1.2, 0.03), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _sph(0.56, 18), glass, Vector3(0.0, 1.2, 0.04), Vector3.ZERO, Vector3(1.0, 1.0, 0.35))
	_mi(r, _sph(0.225, 32), ink, Vector3(0.0, 1.21, 0.245), Vector3(0.0, 0.0, 0.12), Vector3(0.64, 1.25, 0.4))
	_mi(r, _sph(0.03, 16), pale, Vector3(-0.039, 1.275, 0.319))
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var tip := Vector3(cos(a) * 0.89, 1.2 + sin(a) * 0.89, 0.015)
		var base := Vector3(cos(a) * 0.72, 1.2 + sin(a) * 0.72, 0.015)
		_rod(r, base, tip, 0.026 if i % 2 else 0.036, gold)
		_mi(r, _sph(0.06 if i % 2 else 0.095, 18), pale if i % 2 == 0 else gold, Vector3(cos(a) * (1.04 if i % 2 == 0 else 1.0), 1.2 + sin(a) * (1.04 if i % 2 == 0 else 1.0), 0.015))
	_mi(r, _cyl(0.07, 0.17, 0.3, 12), gold, Vector3(0.0, 2.24, 0.0))
	_mi(r, _cyl(0.04, 0.17, 0.34, 12), gold, Vector3(0.0, 0.26, 0.0))
	for i in range(8):
		_mi(r, _tor(0.07, 0.125, 14), gold, Vector3(0.0, 2.55 + float(i) * 0.28, 0.0),
			Vector3(PI * 0.5 if i % 2 == 0 else 0.0, PI * 0.5, 0.0))
		_mi(r, _sph(0.03, 14), pale, Vector3(0.0, 2.55 + float(i) * 0.28, 0.12 if i % 2 == 0 else -0.12))


func _pop_choir(r: Node3D) -> void:
	var violet_dark := _m(Color("#3c2a62"), 0.44, 0.2)
	var violet := _m(Color("#9b8ae0"), 0.32, 0.35, 0.45)
	var plum := _m(Color("#231b3a"), 0.52)
	_mi(r, _tor(0.82, 1.04, 30), violet, Vector3(0.0, 1.32, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _cyl(0.87, 0.87, 0.24, 24), violet_dark, Vector3(0.0, 1.32, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _cyl(0.73, 0.73, 0.05, 24), plum, Vector3(0.0, 1.32, 0.14), Vector3(PI * 0.5, 0.0, 0.0))
	for i in range(12):
		var a := TAU * float(i) / 12.0
		_mi(r, _sph(0.036, 8), violet, Vector3(cos(a) * 0.91, 1.32 + sin(a) * 0.91, 0.15))
	var masks := [
		{"p": Vector3(-0.36, 1.62, 0.2), "c": Color("#d9c7a6"), "r": 0.255},
		{"p": Vector3(0.0, 1.12, 0.23), "c": Color("#c48c9f"), "r": 0.27},
		{"p": Vector3(0.4, 1.42, 0.2), "c": Color("#88afb5"), "r": 0.235},
	]
	for mdata in masks:
		var col: Color = mdata.c
		var p: Vector3 = mdata.p
		var rr: float = mdata.r
		_mi(r, _tor(rr * 1.02, rr * 1.17, 32), _m(Color("#d9ae61"), 0.32, 0.6), p + Vector3(0.0, 0.0, 0.012), Vector3(PI * 0.5, 0.0, 0.0), Vector3(0.88, 1.33, 0.4))
		_mi(r, _sph(rr, 32), _m(col, 0.42, 0.06, 0.12), p, Vector3.ZERO, Vector3(0.88, 1.33, 0.45))
		var ink := _m(Color("#23192b"), 0.4)
		for side in [-1.0, 1.0]:
			_mi(r, _sph(rr * 0.105, 22), ink, p + Vector3(side * rr * 0.3, rr * 0.2, rr * 0.39), Vector3(0.0, 0.0, side * -0.2), Vector3(1.4, 0.42, 0.32))
			_mi(r, _box(Vector3(rr * 0.48, rr * 0.036, rr * 0.04)), _m(Color("#d9ae61"), 0.32, 0.6),
				p + Vector3(side * rr * 0.31, rr * 0.41, rr * 0.385), Vector3(0.0, 0.0, side * -0.24))
			_mi(r, _sph(rr * 0.045, 16), _m(Color("#7a3152"), 0.45, 0.06), p + Vector3(side * rr * 0.54, -rr * 0.12, rr * 0.33), Vector3.ZERO, Vector3(0.8, 1.4, 0.4))
		_mi(r, _sph(rr * 0.105, 24), ink, p + Vector3(0.0, -rr * 0.47, rr * 0.4), Vector3.ZERO, Vector3(0.7, 1.4, 0.3))
	for side in [-1.0, 1.0]:
		_mi(r, _tor(0.08, 0.19, 16), _m(Color("#e0b35f"), 0.34, 0.62), Vector3(side * 1.15, 1.3, 0.0), Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.0, 0.8, 1.0))
		_mi(r, _box(Vector3(0.42, 0.065, 0.08)), violet_dark, Vector3(side * 1.0, 0.38, 0.05), Vector3(0.0, 0.0, side * -0.42))


func _pop_referee(r: Node3D) -> void:
	var gold := _m(Color("#e7b257"), 0.28, 0.78)
	var pale := _m(Color("#f9e8c3"), 0.45, 0.15)
	var ink := _m(Color("#322023"), 0.4)
	var red := _m(Color("#d44f65"), 0.42, 0.25)
	_mi(r, _cyl(1.0, 1.0, 0.3, 30), gold, Vector3(0.0, 1.25, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _cyl(0.85, 0.85, 0.05, 30), pale, Vector3(0.0, 1.25, 0.165), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _tor(0.82, 0.91, 30), _m(Color("#b98a4c"), 0.35, 0.64), Vector3(0.0, 1.25, 0.19), Vector3(PI * 0.5, 0.0, 0.0))
	for i in range(12):
		var a := TAU * float(i) / 12.0
		_mi(r, _box(Vector3(0.065 if i % 3 == 0 else 0.035, 0.16 if i % 3 == 0 else 0.09, 0.035)), ink,
			Vector3(sin(a) * 0.72, 1.25 + cos(a) * 0.72, 0.198), Vector3(0.0, 0.0, -a))
	_mi(r, _box(Vector3(0.085, 0.56, 0.05)), ink, Vector3(0.08, 1.39, 0.205), Vector3(0.0, 0.0, -0.52))
	_mi(r, _box(Vector3(0.075, 0.74, 0.055)), ink, Vector3(-0.15, 1.32, 0.21), Vector3(0.0, 0.0, 0.88))
	_mi(r, _box(Vector3(0.035, 0.86, 0.065)), red, Vector3(0.0, 1.25, 0.22), Vector3(0.0, 0.0, 2.1))
	_mi(r, _sph(0.1, 12), gold, Vector3(0.0, 1.25, 0.24))
	_mi(r, _cyl(0.17, 0.24, 0.26, 14), gold, Vector3(0.0, 2.36, 0.0))
	_mi(r, _tor(0.17, 0.28, 22), gold, Vector3(0.0, 2.68, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.13, 10), gold, Vector3(side * 0.48, 2.09, 0.05))


func _pop_finale(r: Node3D) -> void:
	var gold := _m(Color("#e9b257"), 0.27, 0.78)
	var pale := _m(Color("#ffe4a8"), 0.36, 0.42, 0.38)
	var dark := _m(Color("#2b1b20"), 0.36)
	var teal := _m(Color("#8bc9b4"), 0.4, 0.3, 0.22)
	_mi(r, _sph(0.86, 28), gold, Vector3(0.0, 1.22, 0.0))
	_mi(r, _tor(0.86, 1.07, 32), gold, Vector3(0.0, 1.22, 0.02), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _tor(1.11, 1.165, 44), _m(Color("#a77a3b"), 0.33, 0.7), Vector3(0.0, 1.22, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_studs_ring(r, Vector3(0.0, 1.22, 0.145), 1.07, 24, pale, 0.038, false)
	_mi(r, _tor(0.54, 0.62, 28), teal, Vector3(0.0, 1.22, 0.59), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _tor(0.72, 0.765, 40), _m(Color("#8e6534"), 0.33, 0.68), Vector3(0.0, 1.22, 0.48), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _sph(0.48, 32), pale, Vector3(0.0, 1.24, 0.62), Vector3.ZERO, Vector3(1.0, 1.0, 0.36))
	_mi(r, _sph(0.255, 32), dark, Vector3(0.0, 1.24, 0.79), Vector3(0.0, 0.0, 0.12), Vector3(0.6, 1.28, 0.38))
	_mi(r, _sph(0.03, 16), pale, Vector3(-0.038, 1.32, 0.853), Vector3.ZERO, Vector3(0.75, 1.1, 0.35))
	for i in range(12):
		var a := TAU * float(i) / 12.0
		var rad := 0.98 if i % 2 == 0 else 0.9
		var base := Vector3(cos(a) * 0.68, 1.22 + sin(a) * 0.68, 0.0)
		var tip := Vector3(cos(a) * (rad + 0.27), 1.22 + sin(a) * (rad + 0.27), 0.0)
		_rod(r, base, tip, 0.07, gold)
		_mi(r, _sph(0.105, 8), pale, tip)
	for j in range(12):
		var a2 := TAU * (float(j) + 0.5) / 12.0
		_rod(r, Vector3(cos(a2) * 0.79, 1.22 + sin(a2) * 0.79, -0.01),
			Vector3(cos(a2) * 1.08, 1.22 + sin(a2) * 1.08, -0.015), 0.042, gold)
		_mi(r, _sph(0.062, 18), teal, Vector3(cos(a2) * 1.08, 1.22 + sin(a2) * 1.08, -0.015))
	for side in [-1.0, 1.0]:
		_mi(r, _cyl(0.04, 0.1, 0.75, 10), gold, Vector3(side * 0.32, 2.09, 0.0), Vector3(0.0, 0.0, side * 0.5))
		_mi(r, _sph(0.13, 12), pale, Vector3(side * 0.52, 2.41, 0.0))
	_mi(r, _sph(0.15, 12), teal, Vector3(0.0, 0.2, 0.0))


# ---------- per-frame staging ----------
func _process(_delta: float) -> void:
	if not is_instance_valid(game) or cam == null:
		return
	if int(game.state) == 8:
		if built_layout != "lobby":
			_rebuild_lobby()
		var lobby_target: Vector3 = w3(Vector2(640.0, 390.0), 0.25) + Vector3(0.0, 0.0, -0.2)
		cam.look_at_from_position(lobby_target + Vector3(0.0, 15.25, 13.25), lobby_target, Vector3.UP)
		stage.position = Vector3.ZERO
		if is_instance_valid(portal_root):
			portal_root.visible = false
		for entry in follow_lights:
			(entry.node as Node3D).position = lobby_target + entry.offset
		enemy_fx_root.visible = false
		_sync_lobby()
		return
	# A reference check is enough: entering a new floor replaces the whole map.
	# Avoid stringifying the entire room graph sixty times a second.
	if built_layout == "lobby" or built_floor != int(game.night_i) or not is_same(built_map_ref, game.floor_map):
		_rebuild_stage(int(game.night_i))
	if hazard_room != int(game.room_i):
		_build_stage_hazards()
	_animate_stage_hazards()
	_sync_night_dressing()
	# One unbroken tabletop: rooms and their real connecting corridors are all
	# fixed in the same world. No backdrop is attached to the camera.
	var target: Vector3 = w3(game.camera_center, 0.25) + Vector3(0.0, 0.0, -0.2)
	var shake_amt: float = float(game.camera_shake) if bool(game.profile.settings.get("screen_shake", true)) else 0.0
	var shake_t: float = float(game.anim_time)
	var cam_jitter := Vector3(
		sin(shake_t * 38.0) * shake_amt * 0.55,
		0.0,
		sin(shake_t * 31.0 + 1.7) * shake_amt * 0.40,
	)
	cam.look_at_from_position(target + Vector3(0.0, 15.25, 13.25) + cam_jitter, target + cam_jitter * 0.3, Vector3.UP)
	stage.position = Vector3.ZERO
	for entry in follow_lights:
		(entry.node as Node3D).position = target + entry.offset
	_sync_player()
	_sync_enemies()
	_sync_bullets()
	_sync_enemy_fx()
	_sync_zones()
	_sync_portal()


# ---------- three-dimensional finale portal ----------
func _build_portal_visuals() -> void:
	portal_root = Node3D.new()
	portal_root.name = "CurtainPortal"
	portal_root.visible = false
	add_child(portal_root)
	portal_rings.clear()
	var gunmetal := _m(Color("#526986"), 0.27, 0.66, 0.22)
	var dark_steel := _m(Color("#222e47"), 0.32, 0.6, 0.06)
	portal_trim_mat = _m(Color("#d9aa58"), 0.26, 0.58, 0.9)
	portal_tip_mat = _m(Color("#ffd993"), 0.26, 0.3, 1.7)
	portal_core_mat = _m(Color("#e8be76"), 0.3, 0.1, 1.0)
	# A low round dais: the spikes are its crown, like a jaw of stage teeth.
	_mi(portal_root, _cyl(0.92, 1.04, 0.12, 32), dark_steel, Vector3(0.0, 0.065, 0.0))
	_mi(portal_root, _tor(0.84, 0.94, 40), portal_trim_mat, Vector3(0.0, 0.125, 0.0), Vector3.ZERO, Vector3(1.0, 0.28, 1.0))
	_mi(portal_root, _cyl(0.67, 0.67, 0.035, 32), dark_steel, Vector3(0.0, 0.135, 0.0))
	_mi(portal_root, _tor(0.56, 0.61, 40), portal_core_mat, Vector3(0.0, 0.158, 0.0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))
	for i in 16:
		var a: float = TAU * float(i) / 16.0
		_mi(portal_root, _sph(0.042, 10), portal_tip_mat,
			Vector3(cos(a) * 0.785, 0.165, sin(a) * 0.785))
	# Two staggered rings of real tapered blades. The tall outer teeth fan out,
	# the inner teeth curl back toward the light.
	for i in 12:
		var a: float = TAU * float(i) / 12.0 + 0.15
		var spread: float = 0.78 if i % 2 == 0 else 0.83
		var hi: float = 0.69 if i % 2 == 0 else 0.52
		var base := Vector3(cos(a) * 0.64, 0.12, sin(a) * 0.64)
		var tip := Vector3(cos(a) * (spread + 0.10), 0.12 + hi, sin(a) * (spread + 0.10))
		_portal_blade(base, tip, 0.088 if i % 2 == 0 else 0.066, gunmetal, portal_tip_mat)
	for i in 8:
		var a: float = TAU * float(i) / 8.0 + 0.32
		var base := Vector3(cos(a) * 0.48, 0.12, sin(a) * 0.48)
		var tip := Vector3(cos(a) * 0.50, 0.50, sin(a) * 0.50)
		_portal_blade(base, tip, 0.057, gunmetal, portal_tip_mat)
	# Concentric light rings: each one is a 3D torus travelling up the dais.
	for i in 6:
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = Color(1.0, 0.86, 0.58, 0.8)
		var torus := MeshInstance3D.new()
		torus.mesh = _tor(0.90, 1.0, 42)
		torus.material_override = rm
		torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		portal_root.add_child(torus)
		portal_rings.append({"node": torus, "mat": rm, "phase": float(i) / 6.0})


func _portal_blade(base: Vector3, tip: Vector3, radius: float, mat: Material, tip_mat: Material) -> void:
	var direction: Vector3 = tip - base
	var blade := MeshInstance3D.new()
	blade.mesh = _cyl(0.0, radius, direction.length(), 8)
	blade.material_override = mat
	blade.position = (base + tip) * 0.5
	blade.quaternion = Quaternion(Vector3.UP, direction.normalized())
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	portal_root.add_child(blade)
	var glint := _mi(portal_root, _sph(radius * 0.48, 10), tip_mat, tip)
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _sync_portal() -> void:
	if not is_instance_valid(portal_root):
		return
	var show: bool = bool(game.portal_active) and int(game.state) == 1
	portal_root.visible = show
	if not show:
		return
	portal_root.position = w3(game.portal_pos, 0.0)
	var at: float = float(game.anim_time)
	var done: bool = bool(game.portal_done)
	var glow: Color = Color("#7ed9ff") if done else Color("#ffd48a")
	var bright: Color = Color("#d7f6ff") if done else Color("#fff1c1")
	portal_trim_mat.albedo_color = glow.darkened(0.20)
	portal_trim_mat.emission = glow
	portal_trim_mat.emission_energy_multiplier = 0.72 + 0.24 * sin(at * 2.6)
	portal_tip_mat.albedo_color = bright
	portal_tip_mat.emission = glow
	portal_tip_mat.emission_energy_multiplier = 1.45 + 0.42 * sin(at * 3.3)
	portal_core_mat.albedo_color = glow
	portal_core_mat.emission = glow
	portal_core_mat.emission_energy_multiplier = 1.05 + 0.3 * sin(at * 3.8)
	for i in range(portal_rings.size()):
		var item: Dictionary = portal_rings[i]
		var u: float = fposmod(at * 0.36 + float(item.phase), 1.0)
		var node := item.node as MeshInstance3D
		var radius: float = lerpf(0.55, 0.88, u)
		node.position = Vector3(0.0, 0.17 + u * 1.42, 0.0)
		node.scale = Vector3(radius, 0.80 + u * 0.45, radius)
		node.rotation.y = at * (0.55 + float(i) * 0.08) + float(i) * 0.68
		var fade: float = pow(maxf(0.0, sin(u * PI)), 0.62)
		var rm := item.mat as StandardMaterial3D
		rm.albedo_color = Color(glow.r, glow.g, glow.b, 0.14 + 0.76 * fade)


func _sync_player() -> void:
	var p: Dictionary = game.player
	if p.is_empty():
		if is_instance_valid(player_view):
			player_view.queue_free()
			player_view = null
			player_art = -1
		guard_orbit = null
		guard_shields.clear()
		guard_burst = false
		hk_shield_rig = null
		hk_shield_mat = null
		hk_shield_lattice = null
		return
	var ci := int(p.char)
	if player_view == null or player_art != ci:
		if is_instance_valid(player_view):
			player_view.queue_free()
		player_art = ci
		player_view = _build_player(ci)
		actors.add_child(player_view)
		guard_orbit = null
		guard_shields.clear()
		guard_burst = false
		hk_shield_rig = null
		hk_shield_mat = null
		hk_shield_lattice = null
		guard_break_seen = int(p.get("guard_break_seq", 0))
		if ci == 2:
			_build_guard_shields()
		elif ci == 5:
			_build_huike_shield()
	var facing: Vector2 = p.facing
	if facing.length_squared() < 0.0001:
		facing = Vector2(0.0, 1.0)
	player_view.position = w3(p.pos)
	player_view.rotation.y = PI * 0.5 - facing.angle()
	var walk := float(p.get("walk_t", 0.0))
	var rig := player_view.get_node("Rig") as Node3D
	# Pose stays perfectly still while standing; the step bob only runs while
	# the actor is actually moving (the log walk clock stops at rest).
	var stepping := bool(p.get("moving", false)) and float(p.get("dash_t", 0.0)) <= 0.0
	# A slow two-beat gait reads as weight. The old ~17 Hz oscillation made the
	# skinned silhouette visibly pixie-step every frame while moving.
	rig.position.y = absf(sin(walk * 1.55)) * 0.012 if stepping else 0.0
	rig.rotation.z = sin(walk * 1.55) * 0.012 if stepping else 0.0
	var fl := clampf(float(p.get("flash", 0.0)) * 10.0, 0.0, 1.0)
	player_view.scale = Vector3.ONE * (1.22 * (1.0 + fl * 0.09))
	_sync_guard_shields(p, ci)
	_sync_huike_shield(p, ci)


func _build_guard_shields() -> void:
	# 老箱「垫箱」护台：三面浅金小盾绕着他悬停，始终略微向外仰起。
	# 它们挂在角色根节点而不跟着步伐起伏，碎盾时也随角色位置一起走。
	guard_orbit = Node3D.new()
	guard_orbit.name = "GuardShieldOrbit"
	player_view.add_child(guard_orbit)
	guard_shields.clear()
	var outline := PackedVector2Array([
		Vector2(0.0, 0.245), Vector2(0.125, 0.245), Vector2(0.200, 0.215),
		Vector2(0.225, 0.160), Vector2(0.218, 0.035), Vector2(0.184, -0.075),
		Vector2(0.122, -0.175), Vector2(0.058, -0.245), Vector2(0.0, -0.285),
		Vector2(-0.058, -0.245), Vector2(-0.122, -0.175), Vector2(-0.184, -0.075),
		Vector2(-0.218, 0.035), Vector2(-0.225, 0.160), Vector2(-0.200, 0.215),
		Vector2(-0.125, 0.245),
	])
	for i in range(outline.size()):
		outline[i] *= 1.18
	# Rim is an actual hollow ring so it never z-fights with the painted face.
	var rim_mesh := _guard_shield_rim(outline, 1.145, 0.992, 0.0)
	var face_mesh := _guard_shield_plate(outline, 0.996, 0.012)
	var rim_mat := _m(Color("#c58a34"))
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var face_mat := _m(Color("#ffdf84"))
	face_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var pale_mat := _m(Color("#fff1b5"))
	pale_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var boss_mat := _m(Color("#d5a040"))
	boss_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(3):
		var pivot := Node3D.new()
		pivot.name = "ShieldPivot%d" % i
		guard_orbit.add_child(pivot)
		var tilt := Node3D.new()
		tilt.name = "ShieldTilt"
		pivot.add_child(tilt)
		_mi(tilt, rim_mesh, rim_mat)
		# 双面浅金漆面，盾钉正反两面都有。
		_mi(tilt, face_mesh, face_mat)
		for side in [-1.0, 1.0]:
			_mi(tilt, _sph(0.059, 16), boss_mat, Vector3(0.0, 0.014, 0.049 * side), Vector3.ZERO, Vector3(1.0, 1.0, 0.45))
			_mi(tilt, _sph(0.029, 12), pale_mat, Vector3(0.0, 0.014, 0.076 * side), Vector3.ZERO, Vector3(1.0, 1.0, 0.5))
			for sx in [-0.156, 0.156]:
				_mi(tilt, _sph(0.019, 10), pale_mat, Vector3(sx, 0.238, 0.032 * side), Vector3.ZERO, Vector3(1.0, 1.0, 0.55))
		guard_shields.append({"pivot": pivot, "tilt": tilt})
	for s in guard_shields:
		for mi in (s.tilt as Node3D).get_children():
			if mi is MeshInstance3D:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guard_orbit.visible = false


func _guard_shield_plate(outline: PackedVector2Array, grow: float, z: float) -> ArrayMesh:
	var poly := PackedVector2Array()
	for p in outline:
		poly.append(p * grow)
	var tris := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tris.size(), 3):
		var a: Vector2 = poly[tris[i]]
		var b: Vector2 = poly[tris[i + 1]]
		var c: Vector2 = poly[tris[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			var tmp := b
			b = c
			c = tmp
		for point in [a, b, c]:
			st.set_normal(Vector3(0.0, 0.0, 1.0))
			st.add_vertex(Vector3(point.x, point.y, z))
	return st.commit()


func _guard_shield_rim(outline: PackedVector2Array, outer: float, inner: float, z: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(outline.size()):
		var j := (i + 1) % outline.size()
		var a: Vector2 = outline[i] * inner
		var b: Vector2 = outline[j] * inner
		var c: Vector2 = outline[j] * outer
		var d: Vector2 = outline[i] * outer
		for tri in [[a, b, c], [a, c, d]]:
			for point in tri:
				st.set_normal(Vector3(0.0, 0.0, 1.0))
				st.add_vertex(Vector3(point.x, point.y, z))
	return st.commit()


func _sync_guard_shields(p: Dictionary, ci: int) -> void:
	if guard_orbit == null or not is_instance_valid(guard_orbit):
		return
	var seq := int(p.get("guard_break_seq", 0))
	if seq < guard_break_seen:
		guard_break_seen = seq
		guard_burst = false
	elif seq > guard_break_seen:
		guard_break_seen = seq
		guard_burst = true
		guard_burst_at = float(game.anim_time)
		guard_burst_angles = guard_shield_angles.duplicate()
	var ready_now: bool = ci == 2 and bool(p.get("guard_ready", false))
	var at: float = float(game.anim_time)
	if ready_now:
		guard_burst = false
		guard_orbit.visible = true
		var orbit_at: float = at * 0.95 + 0.35
		for i in range(guard_shields.size()):
			var a: float = orbit_at + TAU * float(i) / 3.0
			guard_shield_angles[i] = a
			var pivot: Node3D = guard_shields[i].pivot
			var tilt: Node3D = guard_shields[i].tilt
			pivot.visible = true
			pivot.scale = Vector3.ONE
			pivot.position = Vector3(
				sin(a) * 1.055,
				0.935 + sin(at * 2.15 + float(i) * 2.1) * 0.045,
				cos(a) * 1.055,
			)
			# 盾面保持朝向镜头，仅轻轻左右摇摆；落点仍绕着角色转。
			pivot.rotation = Vector3(0.0, -player_view.rotation.y + sin(at * 1.25 + float(i) * 1.9) * 0.22, 0.0)
			# 上缘略微外倾；每面稍微歪一点，避免像机械转盘。
			var tilt_x: float = deg_to_rad(14.0 if i != 1 else 10.0)
			var bank: float = deg_to_rad([-7.0, 6.0, -3.0][i])
			tilt.rotation = Vector3(tilt_x, 0.0, bank + sin(at * 1.65 + float(i) * 2.1) * 0.045)
		return
	if guard_burst:
		var age: float = at - guard_burst_at
		var k: float = clampf(age / 0.46, 0.0, 1.0)
		if age >= 0.0 and k < 1.0:
			guard_orbit.visible = true
			for i in range(guard_shields.size()):
				var a: float = float(guard_burst_angles[i])
				var dir := Vector3(sin(a), 0.0, cos(a))
				var pivot: Node3D = guard_shields[i].pivot
				var tilt: Node3D = guard_shields[i].tilt
				pivot.visible = true
				# 三面盾朝各自外侧翻飞、逐渐缩小；小而清楚，不铺满屏幕。
				var travel: float = k * 0.62 + k * k * 0.18
				pivot.position = Vector3(dir.x * (1.055 + travel), 0.935 + sin(k * PI) * 0.07 - k * k * 0.25, dir.z * (1.055 + travel))
				var side: float = 1.0 if i % 2 == 0 else -1.0
				pivot.rotation = Vector3(-k * 0.65, a + side * k * 1.22, side * k * 0.72)
				pivot.scale = Vector3.ONE * maxf(0.01, 1.0 - k * k * 0.88)
				tilt.rotation = Vector3(deg_to_rad(14.0), 0.0, 0.0)
			return
		guard_burst = false
	guard_orbit.visible = false


func _sync_enemy_pose(e: Dictionary, rig: Node3D, base: float, sim: float, uid: int) -> void:
	var kind := String(e.kind)
	var ai := String(e.ai)
	if bool(e.is_boss):
		return
	if kind == "silkpull":
		# 提线时收拢身体，牵线时绷紧，空钩后委顿。
		if ai == "aim":
			var pull: float = 1.0 - clampf(float(e.ai_t) / 0.70, 0.0, 1.0)
			rig.rotation.z = sin(sim * (19.0 + 9.0 * pull) + float(uid)) * (0.025 + 0.035 * pull)
			rig.rotation.x = 0.055 - 0.115 * pull
		elif ai == "hook":
			rig.rotation.z = sin(sim * 26.0 + float(uid)) * 0.055
			rig.rotation.x = -0.075
		elif ai == "rest":
			rig.rotation.z = sin(sim * 2.8 + float(uid)) * 0.085
			rig.rotation.x = 0.15
	elif kind == "dancer":
		if String(e.get("species", "")) == "champagne_muse":
			if ai == "muse_wind":
				var muse_wind: float = 1.0 - clampf(float(e.ai_t) / 0.42, 0.0, 1.0)
				rig.rotation.x = 0.16 * muse_wind
				rig.rotation.z = sin(sim * (15.0 + 25.0 * muse_wind) + float(uid)) * 0.04 * muse_wind
			elif ai == "muse_dash":
				rig.rotation.x = 0.29
				rig.rotation.z = sin(sim * 24.0 + float(uid)) * 0.035
			elif ai == "muse_recover":
				rig.rotation.x = 0.23
				rig.rotation.z = sin(sim * 3.4 + float(uid)) * 0.115
		elif ai == "warning":
			rig.rotation.y = sin(sim * 15.0 + float(uid)) * 0.065
			rig.rotation.z = sin(sim * 23.0 + float(uid)) * 0.048
		elif ai == "whirl":
			rig.rotation.y = fposmod(sim * 19.0 + float(uid), TAU)
			rig.rotation.z = sin(sim * 29.0 + float(uid)) * 0.07
		elif ai == "recover":
			rig.rotation.z = sin(sim * 3.4 + float(uid)) * 0.115
			rig.rotation.y = sin(sim * 7.0 + float(uid)) * 0.09
		else:
			rig.rotation.y = sin(sim * 8.0 + float(uid)) * 0.10
	elif kind == "alarm":
		var warn: float = clampf(1.0 - float(e.ai_t) / 1.60, 0.0, 1.0) if ai == "fuse" else 0.0
		if ai == "broken":
			rig.rotation.z = sin(sim * 4.0 + float(uid)) * 0.12
			rig.rotation.x = 0.11
		else:
			rig.rotation.z = sin(sim * (8.0 + warn * 32.0) + float(uid)) * (0.02 + warn * 0.095)
			rig.rotation.x = sin(sim * (7.0 + warn * 24.0) + float(uid)) * (warn * 0.055)
	elif kind == "mirrorservant":
		if ai == "guard":
			rig.rotation.y = sin(sim * 1.9 + float(uid)) * 0.035
			rig.rotation.z = sin(sim * 2.3 + float(uid)) * 0.012
		elif ai == "lowered":
			# 收镜时身形发虚、动作急促；正面减伤已暂时失效。
			rig.rotation.y = sin(sim * 12.0 + float(uid)) * 0.13
			rig.rotation.z = sin(sim * 16.0 + float(uid)) * 0.075
		else:
			rig.rotation.z = sin(sim * 4.6 + float(uid)) * 0.025
	elif kind == "prompter":
		if ai == "focus":
			rig.rotation.z = sin(sim * 18.0 + float(uid)) * 0.055
		elif ai == "paper":
			rig.rotation.z = sin(sim * 12.0 + float(uid)) * 0.04
		else:
			rig.rotation.z = sin(sim * 2.7 + float(uid)) * 0.035
	elif kind == "sandbag":
		if ai == "lift":
			rig.rotation.z = sin(sim * 12.0 + float(uid)) * 0.11
			rig.rotation.x = -0.055
		elif ai == "mark" or ai == "slam":
			rig.rotation.z = sin(sim * 18.0 + float(uid)) * 0.038
			rig.rotation.x = 0.03
		else:
			rig.rotation.z = sin(sim * 2.2 + float(uid)) * 0.025


func _make_aura(parent: Node3D, inner: float, outer: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _tor(inner, outer, 48)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.85, 0.6, 0.65)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	parent.add_child(mi)
	return mi


func _make_shield_orb(parent: Node3D) -> Node3D:
	# 纸盾不是一个脚底光环，而是一只真正套住角色的透明纸丝球：
	# 宣纸薄壳透出里面的人，外面有发丝般细的经纬线。
	var pivot := Node3D.new()
	pivot.visible = false
	parent.add_child(pivot)
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = _sph(1.0, 20)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.cull_mode = BaseMaterial3D.CULL_BACK
	sm.albedo_color = Color(1.0, 0.92, 0.76, 0.20)
	shell.material_override = sm
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.scale = Vector3(1.0, 1.06, 1.0)
	pivot.add_child(shell)
	var net := MeshInstance3D.new()
	net.name = "PaperNet"
	net.mesh = _make_paper_lattice()
	var nm := StandardMaterial3D.new()
	nm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	nm.albedo_color = Color(1.0, 0.93, 0.77, 0.22)
	net.material_override = nm
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net.scale = Vector3(1.012, 1.075, 1.012)
	pivot.add_child(net)
	return pivot


func _make_paper_lattice() -> ImmediateMesh:
	# 真正的经纬线网格：比 wireframe 三角面更干净，也更像纸丝球。
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for lat_deg in [-48.0, -24.0, 0.0, 24.0, 48.0]:
		var lat := deg_to_rad(lat_deg)
		var ring_segments := 36
		for i in range(ring_segments):
			var a0 := TAU * float(i) / float(ring_segments)
			var a1 := TAU * float(i + 1) / float(ring_segments)
			mesh.surface_add_vertex(Vector3(cos(lat) * cos(a0), sin(lat), cos(lat) * sin(a0)))
			mesh.surface_add_vertex(Vector3(cos(lat) * cos(a1), sin(lat), cos(lat) * sin(a1)))
	for lon_deg in [0.0, 30.0, 60.0, 90.0, 120.0, 150.0]:
		var lon := deg_to_rad(lon_deg)
		var meridian_segments := 24
		for i in range(meridian_segments):
			var lat0 := lerpf(-PI * 0.5, PI * 0.5, float(i) / float(meridian_segments))
			var lat1 := lerpf(-PI * 0.5, PI * 0.5, float(i + 1) / float(meridian_segments))
			mesh.surface_add_vertex(Vector3(cos(lat0) * cos(lon), sin(lat0), cos(lat0) * sin(lon)))
			mesh.surface_add_vertex(Vector3(cos(lat1) * cos(lon), sin(lat1), cos(lat1) * sin(lon)))
	mesh.surface_end()
	return mesh


func _sync_shield_orb(orb: Node3D, e: Dictionary, sim: float, uid: int) -> void:
	var active: bool = not bool(e.dead) and float(e.get("spawn_t", 0.0)) <= 0.0 and float(e.get("paper_shield", 0.0)) > 0.0
	orb.visible = active
	if not active:
		return
	var sw := (float(e.radius) + 11.5) * SCALE
	orb.position = w3(e.pos, sw * 1.08)
	orb.scale = Vector3(sw, sw * 1.04, sw)
	orb.rotation = Vector3(0.13 + 0.07 * sin(sim * 0.7 + float(uid)), sim * 0.58 + float(uid) * 1.37, 0.06 * sin(sim * 0.43 + float(uid)))
	var breath := 0.5 + 0.5 * sin(sim * 2.8 + float(uid))
	var shell := orb.get_node("Shell") as MeshInstance3D
	var net := orb.get_node("PaperNet") as MeshInstance3D
	(shell.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.90, 0.73, 0.15 + 0.07 * breath)
	(net.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.93, 0.77, 0.20 + 0.09 * breath)
	net.rotation = Vector3(0.12 * sin(sim * 0.6), -sim * 0.37, 0.10 * sin(sim * 0.5 + 0.8))
	net.scale = Vector3.ONE * (1.012 + 0.008 * sin(sim * 3.1 + float(uid)))
	net.scale.y *= 1.06


func _sync_enemies() -> void:
	if not is_instance_valid(actors):
		return
	var alive := {}
	var sim := float(game.anim_time)
	for e in game.enemies:
		var uid := int(e.uid)
		alive[uid] = true
		var v = enemy_views.get(uid)
		var art_key := ("boss:" + String(e.get("model", e.pattern))) if bool(e.is_boss) else ("mob:" + String(e.get("species", e.kind)))
		if v == null or String(v.get("art", "")) != art_key:
			if v != null:
				v.root.queue_free()
				v.aura.queue_free()
				v.shield.queue_free()
			var root := _build_enemy(e)
			actors.add_child(root)
			v = {
				"root": root,
				"base": float(e.radius) * SCALE,
				"kind": String(e.kind),
				"pattern": String(e.pattern),
				"art": art_key,
				"aura": _make_aura(actors, 0.92, 1.03),
				"shield": _make_shield_orb(actors),
			}
			enemy_views[uid] = v
		var root: Node3D = v.root
		var air_h := float(e.get("air_h", 0.0))
		root.position = w3(e.pos, air_h)
		var dir: Vector2 = e.dir
		if dir.length_squared() < 0.01:
			dir = Vector2(0.0, 1.0)
		root.rotation.y = PI * 0.5 - dir.angle()
		var flash := clampf(float(e.get("flash", 0.0)) * 9.0, 0.0, 1.0)
		var pulse := 1.0 + flash * 0.085
		if not e.is_boss:
			pulse *= 1.1
		var bob_world := 0.0
		var rig := root.get_node("Rig") as Node3D
		rig.rotation = Vector3.ZERO
		rig.position = Vector3.ZERO
		var st := float(e.get("spawn_t", 0.0))
		var spawning := 1.0
		if st > 0.0:
			spawning = lerpf(0.42, 1.0, clampf(1.0 - st / 0.35, 0.0, 1.0))
		if e.is_boss:
			bob_world = sin(sim * 1.8 + float(uid) * 0.4) * 0.035 + 0.06
			pulse *= 1.0 + 0.022 * sin(sim * 2.6 + float(uid))
			if String(e.pattern) == "lantern":
				rig.rotation.z = sin(sim * 1.75) * 0.055
			elif String(e.pattern) == "choir":
				rig.rotation.y = sin(sim * 1.3) * 0.24
			elif String(e.pattern) == "curtain":
				pulse *= 1.0 + 0.03 * sin(sim * 3.4)
			elif String(e.pattern) == "finale":
				rig.rotation.y = sin(sim * 0.9) * 0.12
		else:
			bob_world = absf(sin(sim * 5.0 + float(uid) * 1.9)) * 0.028
			rig.rotation.z = sin(sim * 5.0 + float(uid) * 1.9) * 0.045
			_sync_enemy_pose(e, rig, float(v.base), sim, uid)
		_animate_enemy_art(rig, sim, uid)
		root.scale = Vector3.ONE * float(v.base) * pulse * spawning
		if String(e.kind) == "sandbag" and air_h > 0.01:
			# 纵跃时身体收成起跳蓄力的拉长形，落地后回弹。
			var airborne: float = clampf(air_h / 0.62, 0.0, 1.0)
			rig.scale = Vector3(1.0 - 0.10 * airborne, 1.0 + 0.10 * airborne, 1.0 - 0.06 * airborne)
		elif String(e.kind) == "silkpull" and String(e.ai) == "aim" and not e.dead:
			# 准备牵丝：把重心下沉、双臂根部收拢，蓄势的动作本身成为预警。
			var winding: float = 1.0 - clampf(float(e.ai_t) / 0.70, 0.0, 1.0)
			rig.scale = Vector3(1.0 + 0.055 * winding, 1.0 - 0.065 * winding, 1.0 + 0.085 * winding)
		elif String(e.kind) == "silkpull" and String(e.ai) == "rest" and not e.dead:
			# 空钩后的委顿不是头顶光环：整个人像泄了气的丝团一样塌下去。
			rig.scale = Vector3(1.04, 0.91 + 0.025 * sin(sim * 4.0 + float(uid)), 1.02)
		elif String(e.get("species", "")) == "champagne_muse" and String(e.ai) in ["muse_wind", "muse_dash", "muse_recover"] and not e.dead:
			# 香槟缪斯只突进一次：下蹲蓄势，前倾收身冲出，再塌肩喘息。
			if String(e.ai) == "muse_wind":
				var muse_wind: float = 1.0 - clampf(float(e.ai_t) / 0.42, 0.0, 1.0)
				rig.scale = Vector3(1.0 + 0.06 * muse_wind, 1.0 - 0.12 * muse_wind, 1.0 + 0.06 * muse_wind)
			elif String(e.ai) == "muse_dash":
				rig.scale = Vector3(0.88, 1.12, 0.88)
			else:
				rig.scale = Vector3(1.04, 0.90 + 0.025 * sin(sim * 4.0 + float(uid)), 1.02)
		else:
			rig.scale = Vector3.ONE
		rig.position.y = bob_world / maxf(float(v.base), 0.01)
		# 贴在地面上的危险圈：告诉玩家"现在不能站这里"。
		var aura: MeshInstance3D = v.aura
		aura.visible = false
		_sync_shield_orb(v.shield, e, sim, uid)
		if not e.dead and st <= 0.0:
			var kind_s := String(e.kind)
			var ai_s := String(e.ai)
			var warn_r := 0.0
			var warn_col: Color = D.GOLD
			var warn_alpha := 0.65
			var warn_pos: Vector2 = e.pos
			if kind_s == "sandbag" and ai_s in ["mark", "slam"]:
				warn_r = 75.0
				warn_col = D.ROSE.lightened(0.22)
				warn_alpha = 0.62 + 0.18 * sin(sim * 16.0)
				var mp = e.get("mark_pos", e.pos)
				warn_pos = mp
			elif kind_s == "dancer" and ai_s in ["warning", "whirl"]:
				warn_r = 110.0
				warn_col = D.ROSE.lightened(0.22)
				warn_alpha = 0.58 + 0.20 * sin(sim * 17.0 + float(uid))
			elif kind_s == "alarm" and ai_s == "fuse":
				warn_r = 90.0
				# 闹铃的金圈越转越快；由暗铜 -> 亮金 -> 接近爆时的暖白。
				var fuse_p: float = 1.0 - clampf(float(e.ai_t) / 1.6, 0.0, 1.0)
				warn_col = Color("#f3a33f").lerp(Color("#ffecac"), fuse_p)
				warn_alpha = 0.78 + 0.16 * sin(sim * (12.0 + 24.0 * fuse_p))
			elif kind_s == "mirrorservant" and ai_s == "guard":
				# 冷青色亮圈 = 正举着镜子；从正面打会被偏折。
				warn_r = float(e.radius) + 21.0
				warn_col = Color("#4fd7ff").lightened(0.12)
				warn_alpha = 0.84 + 0.12 * sin(sim * 4.4 + float(uid))
			elif (kind_s in ["sandbag", "dancer", "mirrorservant"] and ai_s in ["lift", "recover", "lowered"]) or (kind_s == "dancer" and ai_s == "muse_recover"):
				# 地面金圈只留给需要主动抢身位的破绽；吊伶空钩用垂头垂丝的动作表达。
				var weak_radii := {"sandbag": 22.0, "dancer": 25.0, "mirrorservant": 21.0}
				warn_r = float(e.radius) + float(weak_radii[kind_s])
				warn_col = Color("#ffe19a")
				warn_alpha = 0.80 + 0.12 * sin(sim * 7.0 + float(uid))
			if warn_r > 0.0:
				aura.visible = true
				aura.position = w3(warn_pos, 0.045)
				var aw := warn_r * SCALE
				aura.scale = Vector3(aw, 0.22, aw)
				(aura.material_override as StandardMaterial3D).albedo_color = Color(warn_col.r, warn_col.g, warn_col.b, clampf(warn_alpha, 0.28, 0.94))
	for uid in enemy_views.keys():
		if not alive.has(uid):
			var old = enemy_views[uid]
			old.root.queue_free()
			old.aura.queue_free()
			old.shield.queue_free()
			enemy_views.erase(uid)


var p_mesh: SphereMesh
var e_mesh: SphereMesh
var chrono_wheel_views: Array = []
var wand_beam_views: Array = []
var jz_strike_views: Array = []
const WAND_TIP_HEIGHT := 1.057 * 1.22


func _make_chrono_wheel() -> Dictionary:
	# v1.11 回环刻轮：真正带厚度的 3D 黄铜齿轮。根节点只负责位置与自转。
	var rig := Node3D.new()
	rig.name = "ChronoWheel"
	actors.add_child(rig)
	rig.visible = false
	var ring_mat := _m(Color("#e9bd6e"), 0.28, 0.62, 0.18)
	var bright_mat := _m(Color("#fff0bb"), 0.25, 0.34, 0.46)
	var hub_mat := _m(Color("#77e6ff"), 0.24, 0.15, 1.05)
	_mi(rig, _tor(0.246, 0.292, 36), ring_mat, Vector3(0.0, 0.036, 0.0))
	for j in range(10):
		var a: float = TAU * float(j) / 10.0
		var tooth := _mi(rig, _box(Vector3(0.078, 0.042, 0.09)), ring_mat,
			Vector3(cos(a) * 0.312, 0.036, sin(a) * 0.312))
		tooth.rotation.y = PI * 0.5 - a
		tooth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var stud := _mi(rig, _sph(0.021, 10), bright_mat, Vector3(cos(a) * 0.216, 0.066, sin(a) * 0.216))
		stud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi(rig, _tor(0.150, 0.183, 28), bright_mat, Vector3(0.0, 0.058, 0.0))
	_mi(rig, _box(Vector3(0.05, 0.032, 0.182)), bright_mat, Vector3(0.0, 0.064, 0.09))
	_mi(rig, _box(Vector3(0.034, 0.028, 0.126)), hub_mat, Vector3(0.0, 0.086, 0.055))
	_mi(rig, _sph(0.052, 16), hub_mat, Vector3(0.0, 0.084, 0.0), Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
	return {"root": rig, "ring_mat": ring_mat, "bright_mat": bright_mat, "hub_mat": hub_mat}


func _make_wand_beam() -> Dictionary:
	# v1.15 惊蛰: one continuous, camera-readable plasma ribbon with forks and
	# a hot core. The old rows of boxes made a blocky column at beam length.
	var root := Node3D.new()
	root.name = "WandLightning"
	actors.add_child(root)
	root.visible = false
	var parts: Dictionary = _make_lightning_mesh(root, true)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.no_depth_test = true
	glow_mat.albedo_color = Color(0.30, 0.82, 1.0, 0.70)
	var tip_mat := StandardMaterial3D.new()
	tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip_mat.albedo_color = Color("#f4feff")
	var head := _mi(root, _sph(0.10, 14), glow_mat)
	var tip := _mi(root, _sph(0.058, 15), tip_mat)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"root": root, "mesh": parts.mesh, "light": parts.light,
		"head": head, "tip": tip, "glow_mat": glow_mat}


func _make_lightning_mesh(root: Node3D, has_light: bool) -> Dictionary:
	# ImmediateMesh is rebuilt every frame: the held beam and every sky strike
	# are polylines with real 3D vertices, not a stack of box primitives. Additive
	# vertex-alpha ribbons give a white-hot core, a soft outer aura and tapered
	# ends. Only the tiny spark nodes below use ordinary meshes.
	var mesh := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.name = "LightningRibbons"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mi.material_override = mat
	root.add_child(mi)
	var light: OmniLight3D = null
	if has_light:
		light = OmniLight3D.new()
		light.name = "LightningLight"
		light.light_color = Color("#7bd8ff")
		light.omni_range = 2.8
		light.light_energy = 0.0
		light.shadow_enabled = false
		root.add_child(light)
	return {"mesh": mesh, "mi": mi, "mat": mat, "light": light}


func _append_lightning_ribbon(mesh: ImmediateMesh, pts: PackedVector3Array, side: Vector3,
		half_width: float, core: Color, edge: Color, fade: float) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	for i in range(n - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var seg: Vector3 = b - a
		if seg.length_squared() < 0.00001:
			continue
		var dir: Vector3 = seg.normalized()
		var right: Vector3 = side - dir * side.dot(dir)
		if right.length_squared() < 0.0001:
			right = dir.cross(Vector3.UP)
		if right.length_squared() < 0.0001:
			continue
		right = right.normalized()
		var wa: float = half_width * (0.26 + 0.74 * sin(PI * float(i) / float(n - 1)))
		var wb: float = half_width * (0.26 + 0.74 * sin(PI * float(i + 1) / float(n - 1)))
		for band in range(2):
			var ca: Color = (edge if band == 0 else core)
			var cb: Color = (core if band == 0 else edge)
			ca.a *= fade
			cb.a *= fade
			var u0: float = -1.0 if band == 0 else 0.0
			var u1: float = 0.0 if band == 0 else 1.0
			var va0: Vector3 = a + right * wa * u0
			var va1: Vector3 = a + right * wa * u1
			var vb0: Vector3 = b + right * wb * u0
			var vb1: Vector3 = b + right * wb * u1
			mesh.surface_set_color(ca)
			mesh.surface_add_vertex(va0)
			mesh.surface_set_color(cb)
			mesh.surface_add_vertex(va1)
			mesh.surface_add_vertex(vb1)
			mesh.surface_set_color(ca)
			mesh.surface_add_vertex(va0)
			mesh.surface_add_vertex(vb1)
			mesh.surface_set_color(cb)
			mesh.surface_add_vertex(vb0)


func _draw_wand_lightning(v: Dictionary, length: float, wc: Color,
		rng: RandomNumberGenerator, fade: float) -> void:
	var mesh: ImmediateMesh = v["mesh"]
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 16
	var trunk := PackedVector3Array()
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var env: float = sin(PI * t)
		var jitter := Vector3(rng.randf_range(-0.16, 0.16) * env,
			rng.randf_range(-0.065, 0.065) * env, 0.0)
		if i == 0 or i == segs:
			jitter = Vector3.ZERO
		trunk.append(Vector3(0.0, 0.0, length * t) + jitter)
	var halo_center := Color(wc.r, wc.g, wc.b, 0.28)
	var halo_edge := Color(wc.r, wc.g, wc.b, 0.0)
	var core_center := Color(0.94, 0.995, 1.0, 1.0)
	var core_edge := Color(wc.r, wc.g, wc.b, 0.22)
	for side in [Vector3.RIGHT, Vector3.UP]:
		_append_lightning_ribbon(mesh, trunk, side, 0.19, halo_center, halo_edge, fade)
		_append_lightning_ribbon(mesh, trunk, side, 0.054, core_center, core_edge, fade)
	for k in range(3):
		var idx: int = int(rng.randf_range(3.0, float(segs - 4)))
		var base: Vector3 = trunk[idx]
		var branch_len: float = minf(length * 0.28, 2.2)
		if branch_len < 0.25:
			continue
		var sign_x: float = 1.0 if rng.randf() < 0.5 else -1.0
		var branch := PackedVector3Array()
		branch.append(base)
		for j in range(1, 4):
			var bf: float = float(j) / 3.0
			branch.append(base + Vector3(sign_x * rng.randf_range(0.25, 0.52) * branch_len * bf,
				rng.randf_range(-0.18, 0.18) * branch_len * bf,
				rng.randf_range(0.60, 0.92) * branch_len * bf)
				+ Vector3(rng.randf_range(-0.025, 0.025), rng.randf_range(-0.025, 0.025), 0.0))
		for side in [Vector3.RIGHT, Vector3.UP]:
			_append_lightning_ribbon(mesh, branch, side, 0.082, halo_center, halo_edge, fade * 0.75)
			_append_lightning_ribbon(mesh, branch, side, 0.026, core_center, core_edge, fade * 0.92)
	mesh.surface_end()


func _sync_wand_beams() -> void:
	var count := 0
	for b in game.p_bullets:
		if String(b.get("vis", "")) != "wand_laser":
			continue
		while wand_beam_views.size() <= count:
			wand_beam_views.append(_make_wand_beam())
		var v: Dictionary = wand_beam_views[count]
		count += 1
		var root: Node3D = v["root"]
		var origin: Vector2 = b.get("origin", b.pos)
		var endpoint: Vector2 = b.get("end", origin)
		var delta: Vector2 = endpoint - origin
		if delta.length_squared() < 0.0001:
			root.visible = false
			continue
		var length: float = delta.length() * SCALE
		root.visible = true
		root.position = w3(origin, WAND_TIP_HEIGHT)
		root.rotation = Vector3(0.0, PI * 0.5 - delta.angle(), 0.0)
		var rem: float = clampf(float(b.get("life", 0.0)) / maxf(float(b.get("max_life", 0.20)), 0.01), 0.0, 1.0)
		var pulse: float = 0.88 + 0.12 * sin(float(game.anim_time) * 55.0 + float(b.get("rot", 0.0)) * 3.0)
		var wc: Color = b.get("color", Color("#55d7ee"))
		var gm: StandardMaterial3D = v["glow_mat"]
		gm.albedo_color = Color(wc.r, wc.g, wc.b, (0.52 + 0.24 * rem) * pulse)
		(v["head"] as MeshInstance3D).position = Vector3(0.0, 0.0, length)
		(v["head"] as MeshInstance3D).scale = Vector3.ONE * (0.85 + 0.28 * rem)
		(v["tip"] as MeshInstance3D).position = Vector3.ZERO
		(v["tip"] as MeshInstance3D).scale = Vector3.ONE * pulse
		var rng := RandomNumberGenerator.new()
		rng.seed = int(b.get("seed", 0)) + int(float(b.get("age", 0.0)) * 72.0) * 977
		var fade: float = clampf(rem * 1.35, 0.0, 1.0) * (0.86 + 0.14 * pulse)
		_draw_wand_lightning(v, length, wc, rng, fade)
		var light: OmniLight3D = v["light"]
		light.position = Vector3(0.0, 0.08, length * 0.46)
		light.light_energy = 1.5 * fade
	for i in range(count, wand_beam_views.size()):
		(wand_beam_views[i]["root"] as Node3D).visible = false
		(wand_beam_views[i]["light"] as OmniLight3D).light_energy = 0.0


func _make_jz_strike_view() -> Dictionary:
	var root := Node3D.new()
	root.name = "JzSkyStrike"
	actors.add_child(root)
	root.visible = false
	var parts: Dictionary = _make_lightning_mesh(root, true)
	var light: OmniLight3D = parts.light
	light.omni_range = 3.2
	return {"root": root, "mesh": parts.mesh, "light": light}


func _sync_jz_strikes() -> void:
	var count: int = 0
	var sim: float = float(game.anim_time)
	for z in game.zones:
		if String(z.get("kind", "")) != "jz_strike":
			continue
		var t: float = float(z.get("age", 0.0)) - float(z.get("delay", 0.0))
		if t < 0.0 or t > 0.30:
			continue
		while jz_strike_views.size() <= count:
			jz_strike_views.append(_make_jz_strike_view())
		var v: Dictionary = jz_strike_views[count]
		count += 1
		var root: Node3D = v["root"]
		var mesh: ImmediateMesh = v["mesh"]
		root.visible = true
		root.position = w3(z.pos)
		root.rotation = Vector3.ZERO
		var rng := RandomNumberGenerator.new()
		rng.seed = int(z.get("seed", 0)) + int(t * 88.0) * 1931
		var wc: Color = z.get("color", Color("#7fc3f0"))
		var fade: float = clampf(1.0 - t / 0.30, 0.0, 1.0)
		fade = sqrt(fade) * (0.78 + 0.22 * sin(sim * 52.0 + float(z.get("spin", 0.0))))
		var segs: int = 17
		var top: float = 3.15
		var trunk := PackedVector3Array()
		for i in range(segs + 1):
			var u: float = float(i) / float(segs)
			var env: float = sin(PI * u)
			var jitter := Vector3(rng.randf_range(-0.20, 0.20) * env,
				0.0, rng.randf_range(-0.20, 0.20) * env)
			if i == 0:
				jitter = Vector3(rng.randf_range(-0.16, 0.16), 0.0, rng.randf_range(-0.16, 0.16))
			if i == segs:
				jitter = Vector3.ZERO
			trunk.append(Vector3(0.0, lerpf(top, 0.045, u), 0.0) + jitter)
		mesh.clear_surfaces()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var halo_center := Color(wc.r, wc.g, wc.b, 0.32)
		var halo_edge := Color(wc.r, wc.g, wc.b, 0.0)
		var core_center := Color(0.94, 0.995, 1.0, 1.0)
		var core_edge := Color(wc.r, wc.g, wc.b, 0.22)
		for side in [Vector3.RIGHT, Vector3.FORWARD]:
			_append_lightning_ribbon(mesh, trunk, side, 0.24, halo_center, halo_edge, fade)
			_append_lightning_ribbon(mesh, trunk, side, 0.074, core_center, core_edge, fade)
		for k in range(4):
			var idx: int = int(rng.randf_range(3.0, float(segs - 4)))
			var base: Vector3 = trunk[idx]
			var branch_len: float = rng.randf_range(0.45, 0.9)
			var sign_x: float = 1.0 if rng.randf() < 0.5 else -1.0
			var branch := PackedVector3Array()
			branch.append(base)
			for j in range(1, 4):
				var bf: float = float(j) / 3.0
				branch.append(base + Vector3(sign_x * rng.randf_range(0.25, 0.52) * branch_len * bf,
					rng.randf_range(0.16, 0.35) * branch_len * bf,
					rng.randf_range(-0.30, 0.30) * branch_len * bf)
					+ Vector3(rng.randf_range(-0.02, 0.02), 0.0, rng.randf_range(-0.02, 0.02)))
			for side in [Vector3.RIGHT, Vector3.FORWARD]:
				_append_lightning_ribbon(mesh, branch, side, 0.105, halo_center, halo_edge, fade * 0.72)
				_append_lightning_ribbon(mesh, branch, side, 0.030, core_center, core_edge, fade * 0.90)
		mesh.surface_end()
		var light: OmniLight3D = v["light"]
		light.position = Vector3(0.0, 0.55, 0.0)
		light.light_energy = 3.2 * fade
		light.light_color = wc.lightened(0.2)
	for i in range(count, jz_strike_views.size()):
		(jz_strike_views[i]["root"] as Node3D).visible = false
		(jz_strike_views[i]["light"] as OmniLight3D).light_energy = 0.0


func _ensure_bullet_pool(nodes: Array, mats: Array, count: int, enemy: bool) -> void:
	while nodes.size() < count:
		var mi := MeshInstance3D.new()
		if enemy:
			if e_mesh == null:
				e_mesh = _sph(1.0, 14)
			mi.mesh = e_mesh
		else:
			if p_mesh == null:
				p_mesh = _sph(1.0, 12)
			mi.mesh = p_mesh
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("#fff0cf")
		m.emission_enabled = true
		m.emission = Color("#ffe6a6")
		m.emission_energy_multiplier = 1.1
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actors.add_child(mi)
		nodes.append(mi)
		mats.append(m)


func _sync_bullets() -> void:
	var pb: Array = game.p_bullets
	e_fx_used.clear()
	_ensure_bullet_pool(p_nodes, p_mats, mini(pb.size(), 240), false)
	var wheel_count := 0
	for i in range(mini(pb.size(), 240)):
		var b: Dictionary = pb[i]
		var node: MeshInstance3D = p_nodes[i]
		var pvis := String(b.get("vis", ""))
		if pvis == "wave" or pvis == "silkline" or pvis == "cubebolt" or pvis == "note" or pvis == "wand_laser":
			# These three signature instruments and split notes are drawn as
			# crisp projected shapes by game._draw_weapon_fx_3d().
			node.visible = false
			continue
		if pvis == "chrono":
			# The returning time wheel is modeled in 3D; the generic glow pellet is hidden.
			node.visible = false
			while chrono_wheel_views.size() <= wheel_count:
				chrono_wheel_views.append(_make_chrono_wheel())
			var cw: Dictionary = chrono_wheel_views[wheel_count]
			wheel_count += 1
			var wroot: Node3D = cw.root
			wroot.visible = true
			wroot.position = w3(b.pos, 0.25)
			wroot.rotation = Vector3(0.0, -float(b.get("rot", 0.0)), 0.0)
			var ws: float = maxf(float(b.get("radius", 16.0)) / 16.0, 0.5)
			if bool(b.get("dwelling", false)):
				ws *= 1.0 + 0.065 * sin(float(game.anim_time) * 24.0)
			wroot.scale = Vector3.ONE * ws
			var wc: Color = b.get("color", Color("#ffd983"))
			var wm: StandardMaterial3D = cw.ring_mat
			wm.albedo_color = wc.lightened(0.04)
			wm.emission = wc
			wm.emission_energy_multiplier = 0.22 if bool(b.get("dwelling", false)) or bool(b.get("returning", false)) else 0.16
			continue
		node.visible = true
		var rad := maxf(3.0, float(b.get("radius", 6.0))) * SCALE * 1.06
		node.position = w3(b.pos, 0.17)
		if String(b.get("vis", "")) == "needle":
			node.rotation = Vector3(0.08, PI * 0.5 - float(b.get("rot", 0.0)), 0.0)
			node.scale = Vector3(rad * 0.46, rad * 0.46, rad * 4.4)
		else:
			node.rotation = Vector3.ZERO
			node.scale = Vector3(rad * 1.25, rad * 0.9, rad * 1.25)
		var pm := p_mats[i] as StandardMaterial3D
		var pc: Color = b.get("color", Color("#ffe7a6"))
		pm.albedo_color = pc.lightened(0.22)
		pm.emission = pc
		pm.emission_energy_multiplier = 1.4
	for i in range(mini(pb.size(), 240), p_nodes.size()):
		p_nodes[i].visible = false
	for i in range(wheel_count, chrono_wheel_views.size()):
		(chrono_wheel_views[i] as Dictionary).root.visible = false
	var eb: Array = game.e_bullets
	_ensure_bullet_pool(e_nodes, e_mats, mini(eb.size(), 240), true)
	for i in range(mini(eb.size(), 240)):
		var b: Dictionary = eb[i]
		var node: MeshInstance3D = e_nodes[i]
		node.visible = true
		var rad := maxf(3.0, float(b.get("radius", 5.0))) * SCALE * 1.12
		var shape := String(b.get("shape", "note"))
		if shape == "bubble" or shape == "mask" or shape == "petal":
			node.visible = false
			_sync_special_bullet(shape, b)
			continue
		node.position = w3(b.pos, 0.3 if shape != "gear" else 0.12)
		if shape == "moon":
			node.scale = Vector3(rad * 1.65, rad * 0.48, rad * 0.92)
			node.rotation = Vector3(0.0, -float(b.get("rot", 0.0)) * PI / 180.0, 0.0)
		elif shape == "gear":
			node.scale = Vector3(rad * 1.05, rad * 0.66, rad * 1.05)
			node.rotation = Vector3(0.0, float(b.get("rot", 0.0)) * PI / 180.0, 0.0)
		else:
			node.scale = Vector3(rad * 1.02, rad * 0.82, rad * 1.72)
			node.rotation = Vector3(-0.3, PI * 0.5 - float(b.get("rot", 0.0)) * 0.2, 0.0)
		var em := e_mats[i] as StandardMaterial3D
		var ec: Color = b.get("color", Color("#ff9aaa"))
		em.albedo_color = ec.lightened(0.16)
		em.emission = ec
		em.emission_energy_multiplier = 1.25
	for i in range(mini(eb.size(), 240), e_nodes.size()):
		e_nodes[i].visible = false
	_sync_wand_beams()
	_sync_jz_strikes()
	_hide_unused_special_bullets()


func _make_zone_visual() -> Dictionary:
	var root := Node3D.new()
	var disc := MeshInstance3D.new()
	disc.mesh = _cyl(1.0, 1.0, 0.015, 40)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(1.0, 0.8, 0.45, 0.15)
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var ring := MeshInstance3D.new()
	ring.mesh = _tor(0.94, 1.035, 48)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1.0, 0.8, 0.45, 0.8)
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.06
	root.add_child(ring)
	root.visible = false
	actors.add_child(root)
	return {"root": root, "disc": disc, "ring": ring, "dm": dm, "rm": rm, "trap": _make_trapdoor_visual(root), "hk_rig": null}


func _make_trapdoor_visual(root: Node3D) -> Dictionary:
	# 抽板是真实放在地板上的三块木板 + 黄铜包边，不再画一层会盖住敌人的屏幕贴图。
	var rig := Node3D.new()
	rig.name = "TrapdoorRig"
	rig.rotation.y = PI * 0.25
	rig.visible = false
	root.add_child(rig)
	var slab_mat := _m(Color("#23141a"), 0.68, 0.34, 0.06)
	var dark_wood := _m(Color("#75432c"), 0.58, 0.12, 0.07)
	var light_wood := _m(Color("#98613c"), 0.52, 0.14, 0.09)
	var brass := _m(Color("#cb9948"), 0.36, 0.58, 0.35)
	var bright := _m(Color("#ffe3a5"), 0.28, 0.5, 0.7)
	var glow_mat := _m(Color("#ffc85d"), 0.28, 0.24, 2.4)
	var lip := _mi(rig, _box(Vector3(1.57, 0.018, 1.57)), slab_mat, Vector3(0.0, 0.014, 0.0))
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var slab := _mi(rig, _box(Vector3(1.49, 0.036, 1.49)), slab_mat, Vector3(0.0, 0.023, 0.0))
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0, 1.0]:
		_mi(rig, _box(Vector3(1.57, 0.032, 0.068)), brass, Vector3(0.0, 0.091, side * 0.748))
		_mi(rig, _box(Vector3(0.068, 0.032, 1.57)), brass, Vector3(side * 0.748, 0.091, 0.0))
		for edge_sign in [-1.0, 1.0]:
			_mi(rig, _sph(0.045, 12), bright, Vector3(side * 0.695, 0.102, edge_sign * 0.695))
	for edge_sign in [-1.0, 1.0]:
		for hinge_x in [-0.39, 0.39]:
			var barrel := _cyl(0.047, 0.047, 0.19, 14)
			_mi(rig, barrel, brass, Vector3(hinge_x, 0.115, edge_sign * 0.704), Vector3(0.0, 0.0, PI * 0.5))
	var bases: Array = [Vector3(0.0, 0.062, -0.475), Vector3(0.0, 0.068, 0.0), Vector3(0.0, 0.062, 0.475)]
	var planks: Array = []
	for j in range(3):
		var pivot := Node3D.new()
		pivot.name = "Board%d" % j
		rig.add_child(pivot)
		pivot.position = bases[j]
		var board_mat := light_wood if j == 1 else dark_wood
		_mi(pivot, _box(Vector3(1.345, 0.055, 0.424)), board_mat, Vector3.ZERO)
		# 木板两端的铜钉和内侧嵌条也跟着木板一起翻飞。
		for sx in [-1.0, 1.0]:
			_mi(pivot, _sph(0.05, 12), brass, Vector3(sx * 0.575, 0.038, 0.0))
			_mi(pivot, _box(Vector3(0.19, 0.014, 0.034)), glow_mat, Vector3(sx * 0.34, 0.033, 0.0))
		if j == 1:
			_mi(pivot, _tor(0.078, 0.112, 20), glow_mat, Vector3(0.0, 0.035, 0.0))
			_mi(pivot, _sph(0.031, 10), bright, Vector3(0.0, 0.044, 0.0))
		planks.append(pivot)
	return {"rig": rig, "planks": planks, "bases": bases, "glow": glow_mat}


func _sync_trapdoor_visual(v: Dictionary, z: Dictionary, sim: float, slot: int) -> void:
	var rig_view: Dictionary = v.trap
	var rig: Node3D = rig_view.rig
	var planks: Array = rig_view.planks
	var bases: Array = rig_view.bases
	var triggered := bool(z.get("triggered", false))
	var fade := clampf(float(z.life) / maxf(float(z.max_life), 0.01), 0.0, 1.0)
	var k := 1.0 - fade
	var glow: StandardMaterial3D = rig_view.glow
	var u := clampf(float(z.get("burst_age", 0.0)) / 0.34, 0.0, 1.0) if triggered else 0.0
	glow.emission_energy_multiplier = (1.2 + 3.2 * k) if not triggered else (3.2 * (1.0 - u) + 0.35)
	for j in range(3):
		var pivot: Node3D = planks[j]
		var home: Vector3 = bases[j]
		var shake := sin(sim * 34.0 + float(slot) * 1.9 + float(j) * 2.2) * 0.014 * k
		pivot.position = home + Vector3(shake, 0.0, shake * 0.45)
		pivot.rotation = Vector3(0.0, 0.0, sin(sim * 23.0 + float(j) * 1.7) * 0.012 * k)
		pivot.scale = Vector3.ONE
		if triggered:
			# 三块板各朝不同方向低低地弹开，像被猛地抽走；不往镜头前翻，
			# 所以短暂爆开后敌人仍然完整可见，不会被一块“贴脸”的板盖住。
			var out := Vector3([-0.56, 0.42, 0.08][j], 0.0, [-0.30, 0.34, 0.58][j])
			var reach := 1.0 - pow(1.0 - u, 2.0)
			pivot.position = home + out * reach + Vector3(0.0, 0.42 * sin(u * PI) * (0.94 + 0.04 * float(j)), 0.0)
			pivot.rotation = Vector3(out.z * 2.8 * u, out.x * 1.15 * u, -out.x * 2.7 * u + (float(j) - 1.0) * 0.38 * u)
			pivot.scale = Vector3.ONE * (1.0 - 0.30 * u)


func _sync_zones() -> void:
	var zs: Array = game.zones
	while zone_pool.size() < mini(zs.size(), 24):
		zone_pool.append(_make_zone_visual())
	var sim := float(game.anim_time)
	for i in range(mini(zs.size(), 24)):
		var z: Dictionary = zs[i]
		var v: Dictionary = zone_pool[i]
		var root: Node3D = v.root
		if String(z.get("kind", "")) == "jz_strike":
			# The real lightning ribbons are synced separately below the actors.
			root.visible = false
			continue
		root.visible = true
		root.position = w3(z.pos, 0.025)
		var r := float(z.radius) * SCALE
		root.scale = Vector3(r, 1.0, r)
		var col: Color = z.color
		var fade := clampf(float(z.life) / maxf(float(z.max_life), 0.01), 0.0, 1.0)
		var spin := float(z.get("spin", 0.0))
		var is_trap := String(z.get("kind", "")) == "trap"
		var is_hk := String(z.get("kind", "")) == "hk_field"
		var trap_view: Dictionary = v.trap
		var trap_rig: Node3D = trap_view.rig
		(v.disc as MeshInstance3D).visible = not is_trap and not is_hk
		(v.ring as MeshInstance3D).visible = not is_hk
		trap_rig.visible = is_trap
		(v.ring as MeshInstance3D).rotation.y = spin
		(v.ring as MeshInstance3D).scale = Vector3.ONE * (1.0 + 0.025 * sin(sim * 5.0 + float(i)))
		var alpha := 0.82
		if bool(z.get("triggered", false)):
			alpha = 0.45
		if fade < 0.25:
			alpha *= clampf(fade / 0.25, 0.0, 1.0)
		if is_hk:
			_sync_huike_clock(v, z, sim, i)
		elif is_trap:
			_sync_trapdoor_visual(v, z, sim, i)
			# 黄铜盘边的贴地脉冲圈只留这个真 3D 圆环；触发时短暂外扩，不遮住角色。
			(v.rm as StandardMaterial3D).albedo_color = Color(1.0, 0.80, 0.42, 0.25 + 0.48 * clampf(1.0 - fade, 0.0, 1.0))
			(v.ring as MeshInstance3D).rotation.y = PI * 0.25 + sin(sim * 2.6 + float(i)) * 0.12
			(v.ring as MeshInstance3D).scale = Vector3.ONE * (1.0 + 0.035 * sin(sim * 7.5 + float(i)) + (0.24 if bool(z.get("triggered", false)) else 0.0))
		else:
			(v.rm as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, alpha)
			(v.dm as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.13 + 0.04 * sin(sim * 4.0 + float(i)))
	for i in range(zs.size(), zone_pool.size()):
		var unused_root: Node3D = zone_pool[i].root
		unused_root.visible = false
		(zone_pool[i].trap.rig as Node3D).visible = false


# ---------- one continuous playhouse floor ----------
# A floor is a real connected world: every room keeps the same board coordinates
# as the gameplay collider, and the passage between two rooms is dressed as a
# short brass-edged corridor. The four rooms above/below the camera follow the
# actor through a smooth tracking shot.
func _rebuild_stage(fi: int) -> void:
	built_floor = fi
	built_layout = "floor"
	built_map_ref = game.floor_map
	_clear_stage_hazards()
	actors.visible = true
	lobby_performers.visible = false
	for c in stage.get_children():
		c.queue_free()
	for c in floor_root.get_children():
		c.queue_free()
	_clear_enemy_fx()
	enemy_fx_root.visible = true
	_forget_night_dressing()
	if game.floor_map.is_empty():
		return
	var f = D.FLOORS[fi]
	var ac: Color = f.accent
	var ac2: Color = f.accent2
	var rim := _m(ac2.lerp(Color("#e9bd74"), 0.55), 0.33, 0.65)

	# Connected floor: one slab and one brass lip per room, real corridors between.
	var cols := 7
	var rows := 7
	var rw := D.ARENA.size.x * SCALE
	var rh := D.ARENA.size.y * SCALE
	var tile_w := rw / float(cols)
	var tile_d := rh / float(rows)
	var light_col: Color = f.floor_a.lerp(f.floor_b, 0.22).lightened(0.035)
	var dark_col: Color = f.floor_a.lerp(f.floor_b, 0.52).darkened(0.06)
	var mat_a := _m(light_col, 0.58, 0.14)
	var mat_b := _m(dark_col, 0.58, 0.14)
	var tile_a := _box(Vector3(tile_w - 0.024, 0.035, tile_d - 0.024))
	var tile_b := _box(Vector3(tile_w - 0.024, 0.035, tile_d - 0.024))
	var deck_mat := _m(Color("#171320").lerp(f.shadow, 0.25), 0.62, 0.15)
	var base_mesh := _box(Vector3(rw + 0.1, 0.13, rh + 0.1))
	var seal_mat := _m(ac.lerp(ac2, 0.45).darkened(0.23), 0.54, 0.28)
	var tiles_a: Array = []
	var tiles_b: Array = []
	var basis := Basis.IDENTITY
	for idx in range(game.floor_map.size()):
		var rr: Rect2 = game._room_rect(idx)
		var cc: Vector3 = w3(rr.get_center(), 0.0)
		_mi(floor_root, base_mesh, deck_mat, Vector3(cc.x, -0.105, cc.z))
		for r in range(rows):
			for c in range(cols):
				var cx: float = cc.x - rw * 0.5 + (float(c) + 0.5) * tile_w
				var cz: float = cc.z - rh * 0.5 + (float(r) + 0.5) * tile_d
				var at := Transform3D(basis, Vector3(cx, -0.0175, cz))
				if (r + c) % 2 == 0:
					tiles_a.append(at)
				else:
					tiles_b.append(at)
		for sx in [-1.0, 1.0]:
			_mi(floor_root, _box(Vector3(0.11, 0.16, rh + 0.12)), rim,
				Vector3(cc.x + sx * (rw * 0.5 + 0.035), -0.015, cc.z))
		for sz in [-1.0, 1.0]:
			_mi(floor_root, _box(Vector3(rw + 0.12, 0.16, 0.11)), rim,
				Vector3(cc.x, -0.015, cc.z + sz * (rh * 0.5 + 0.035)))
		var seal := _mi(floor_root, _tor(0.56, 0.592, 44), seal_mat, Vector3(cc.x, 0.012, cc.z),
			Vector3.ZERO, Vector3(1.0, 0.08, 1.0))
		seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tile_batch(tile_a, mat_a, tiles_a)
	_tile_batch(tile_b, mat_b, tiles_b)

	# Short enclosed passages. A corridor is the same width on every edge, laid
	# over the brass lip so walking between rooms never cuts to another render.
	var corridor_mat := _m(f.floor_b.darkened(0.2).lerp(ac, 0.12), 0.7, 0.08)
	var corridor_edge := _m(rim.albedo_color.darkened(0.12), 0.42, 0.55)
	var corridor_runner := _m(ac2.darkened(0.37).lerp(ac, 0.2), 0.7, 0.1)
	for co in game.floor_corridors:
		var cr: Rect2 = co.rect
		var cw: float = cr.size.x * SCALE
		var cd: float = cr.size.y * SCALE
		var c3: Vector3 = w3(cr.get_center(), 0.0)
		_mi(floor_root, _box(Vector3(cw + 0.012, 0.052, cd + 0.012)), corridor_mat, Vector3(c3.x, -0.018, c3.z))
		if cr.size.x >= cr.size.y:
			for sz in [-1.0, 1.0]:
				_mi(floor_root, _box(Vector3(cw, 0.058, 0.07)), corridor_edge,
					Vector3(c3.x, 0.008, c3.z + sz * (cd * 0.5 - 0.055)))
			_mi(floor_root, _box(Vector3(cw, 0.06, 0.22)), corridor_runner, Vector3(c3.x, 0.006, c3.z))
		else:
			for sx in [-1.0, 1.0]:
				_mi(floor_root, _box(Vector3(0.07, 0.058, cd)), corridor_edge,
					Vector3(c3.x + sx * (cw * 0.5 - 0.055), 0.008, c3.z))
			_mi(floor_root, _box(Vector3(0.22, 0.06, cd)), corridor_runner, Vector3(c3.x, 0.006, c3.z))
	_drop_floor_shadows()


# ---------- the backstage lobby: a real, walkable rehearsal hall ----------
func _rebuild_lobby() -> void:
	built_floor = -1
	built_layout = "lobby"
	_clear_stage_hazards()
	_forget_night_dressing()
	actors.visible = false
	lobby_performers.visible = true
	for c in stage.get_children():
		c.queue_free()
	for c in floor_root.get_children():
		c.queue_free()
	for c in lobby_performers.get_children():
		c.visible = false
		c.queue_free()
	lobby_views.clear()
	lobby_marker = null
	for ci in range(D.CHARS.size()):
		var view := _build_player(ci)
		lobby_performers.add_child(view)
		lobby_views.append(view)
	lobby_marker = _mi(lobby_performers, _tor(0.46, 0.53, 36),
		_m(Color("#f3d287"), 0.3, 0.35, 1.5))
	lobby_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_lobby_room()
	_drop_floor_shadows()


func _build_lobby_room() -> void:
	var rose := Color("#df8b96")
	var wine := Color("#652c43")
	var violet := Color("#7363a5")
	var teal := Color("#65b9ad")
	var gold := _m(Color("#e6b56a"), 0.32, 0.55, 0.08)
	var brass := _m(Color("#b7874b"), 0.4, 0.5)
	var wood := _m(Color("#895449"), 0.58, 0.12)
	var wood_dark := _m(Color("#482c3a"), 0.68, 0.08)
	var floor_a := _m(Color("#493540"), 0.6, 0.12)
	var floor_b := _m(Color("#3b2d3a"), 0.62, 0.12)
	var ink := _m(Color("#0c0a15"), 0.68, 0.06)

	# One continuous polished dance floor. Same scale as the stage rooms so
	# walking in the lobby actually moves a performer through this room.
	var rw := 13.2
	var rd := 6.46
	var cz := 0.52
	_mi(floor_root, _box(Vector3(rw + 0.16, 0.16, rd + 0.16)), _m(Color("#201522"), 0.65, 0.1), Vector3(0, -0.09, cz))
	var cols := 10
	var rows := 5
	var lobby_tiles_a: Array = []
	var lobby_tiles_b: Array = []
	var tile_basis := Basis.IDENTITY
	var tile_a_size := Vector3((rw - 0.08) / float(cols) - 0.028, 0.035, (rd - 0.08) / float(rows) - 0.028)
	var lobby_tile_mesh := _box(tile_a_size)
	for r in range(rows):
		for c in range(cols):
			var tw := (rw - 0.08) / float(cols)
			var td := (rd - 0.08) / float(rows)
			var px: float = -rw * 0.5 + 0.04 + (float(c) + 0.5) * tw
			var pz: float = cz - rd * 0.5 + 0.04 + (float(r) + 0.5) * td
			var at := Transform3D(tile_basis, Vector3(px, -0.018, pz))
			if (r + c) % 2 == 0:
				lobby_tiles_a.append(at)
			else:
				lobby_tiles_b.append(at)
	for sx in [-1.0, 1.0]:
		_mi(floor_root, _box(Vector3(0.085, 0.07, rd)), gold, Vector3(sx * (rw * 0.5 + 0.055), 0.01, cz))
	for sz in [-1.0, 1.0]:
		_mi(floor_root, _box(Vector3(rw + 0.12, 0.07, 0.085)), gold, Vector3(0, 0.01, cz + sz * (rd * 0.5 + 0.055)))
	_tile_batch(lobby_tile_mesh, floor_a, lobby_tiles_a)
	_tile_batch(lobby_tile_mesh, floor_b, lobby_tiles_b)

	# A round rehearsal rug marks the middle of the room.
	_mi(floor_root, _cyl(2.34, 2.34, 0.026, 48), _m(Color("#51293c"), 0.95, 0.0),
		Vector3(0.0, 0.017, 0.58), Vector3.ZERO, Vector3(1.0, 1.0, 0.52))
	_mi(floor_root, _tor(2.25, 2.36, 48), _m(Color("#c29a68"), 0.54, 0.25),
		Vector3(0.0, 0.037, 0.58), Vector3.ZERO, Vector3(1.0, 0.34, 0.52))
	_mi(floor_root, _tor(1.37, 1.42, 40), _m(Color("#80546b"), 0.72, 0.1),
		Vector3(0.0, 0.039, 0.58), Vector3.ZERO, Vector3(1.0, 0.34, 0.52))

	# Tall back wall with timber wainscot, panels, and a rail.
	var wall_z := -2.95
	_mi(stage, _box(Vector3(14.3, 4.65, 0.26)), _m(Color("#261b32"), 0.86, 0.03), Vector3(0, 1.58, wall_z - 0.14))
	for i in range(10):
		var bx: float = -6.0 + float(i) * 1.3333
		_mi(stage, _box(Vector3(1.24, 0.8, 0.09)), wood if i % 2 == 0 else wood_dark, Vector3(bx, 0.43, wall_z + 0.035))
	_mi(stage, _box(Vector3(13.5, 0.075, 0.13)), brass, Vector3(0, 0.866, wall_z + 0.075))
	_mi(stage, _box(Vector3(13.5, 0.13, 0.13)), _m(Color("#1f1527"), 0.7, 0.12), Vector3(0, 0.07, wall_z + 0.075))
	for px in [-4.7, 4.7]:
		_mi(stage, _box(Vector3(0.16, 4.05, 0.12)), brass, Vector3(px, 1.93, wall_z + 0.03))
		_mi(stage, _sph(0.12, 14), gold, Vector3(px, 2.4, wall_z + 0.11))
	_mi(stage, _box(Vector3(14.3, 0.07, 0.1)), gold, Vector3(0, 3.23, wall_z + 0.035))
	# Two framed painted panels flank the door; they echo the three acts.
	for side in [-1.0, 1.0]:
		var fx: float = side * 3.3
		_mi(stage, _box(Vector3(2.25, 1.35, 0.06)), _m(Color("#2a1c35"), 0.7, 0.1), Vector3(fx, 2.0, wall_z + 0.04))
		_mi(stage, _box(Vector3(2.25, 0.085, 0.1)), brass, Vector3(fx, 2.72, wall_z + 0.075))
		_mi(stage, _box(Vector3(2.25, 0.085, 0.1)), brass, Vector3(fx, 1.28, wall_z + 0.075))
		for sx2 in [-1.0, 1.0]:
			_mi(stage, _box(Vector3(0.085, 1.52, 0.1)), brass, Vector3(fx + sx2 * 1.08, 2.0, wall_z + 0.075))
		_mi(stage, _cyl(0.43, 0.43, 0.035, 32), _m(rose.darkened(0.3) if side < 0 else violet.darkened(0.30), 0.64, 0.1),
			Vector3(fx, 2.03, wall_z + 0.085), Vector3(PI * 0.5, 0, 0))
		_mi(stage, _tor(0.39, 0.44, 32), gold, Vector3(fx, 2.03, wall_z + 0.11), Vector3(PI * 0.5, 0, 0))

	# The upstage door. It is the visual anchor of "go out and perform".
	for sx in [-1.0, 1.0]:
		_mi(stage, _box(Vector3(0.15, 2.27, 0.2)), gold, Vector3(sx * 1.08, 1.13, wall_z + 0.12))
		_mi(stage, _box(Vector3(1.96, 2.16, 0.07)), ink, Vector3(sx * 0.15, 1.07, wall_z + 0.105))
		_mi(stage, _box(Vector3(0.055, 1.82, 0.045)), _m(Color("#f4c37e"), 0.35, 0.05, 1.0), Vector3(sx * 0.82, 1.04, wall_z + 0.16))
	_mi(stage, _box(Vector3(2.52, 0.17, 0.22)), gold, Vector3(0.0, 2.285, wall_z + 0.13))
	_mi(stage, _box(Vector3(1.96, 2.16, 0.07)), ink, Vector3(0.0, 1.07, wall_z + 0.105))
	_mi(stage, _box(Vector3(1.96, 2.16, 0.07)), _m(Color("#13101d"), 0.5, 0.1), Vector3(0.0, 1.07, wall_z + 0.108))
	for sx in [-1.0, 1.0]:
		_mi(stage, _box(Vector3(0.055, 1.82, 0.045)), _m(Color("#f4c37e"), 0.35, 0.05, 1.0), Vector3(sx * 0.82, 1.04, wall_z + 0.16))
		_mi(stage, _cyl(0.21, 0.31, 2.18, 20), _m(wine, 0.9, 0.02),
			Vector3(sx * 1.48, 1.14, wall_z + 0.29), Vector3.ZERO, Vector3(1.0, 1.0, 0.52))
		_mi(stage, _sph(0.105, 14), gold, Vector3(sx * 1.48, 1.25, wall_z + 0.43))
		_rod(stage, Vector3(sx * 1.48, 1.7, wall_z + 0.31), Vector3(sx * 1.83, 1.56, wall_z + 0.29), 0.025, gold)
	for dx in [-0.74, 0.0, 0.74]:
		_mi(stage, _sph(0.36, 18), _m(Color("#8c3e59"), 0.86, 0.02),
			Vector3(dx, 2.25, wall_z + 0.21), Vector3.ZERO, Vector3(1.17, 0.57, 0.5))
	_mi(stage, _sph(0.11, 14), _m(Color("#ffd893"), 0.25, 0.05, 1.8), Vector3(0.0, 2.46, wall_z + 0.22))

	# Dressing mirror on the left. It glows a little so the station reads at a glance.
	var m := w3(LOBBY_MIRROR, 0.0)
	var mz := m.z - 0.56
	var mx := m.x
	for sx in [-1.16, 1.16]:
		for sz in [-0.3, 0.3]:
			_rod(stage, Vector3(mx + sx, 0.02, mz + sz), Vector3(mx + sx, 0.66, mz + sz), 0.06, wood_dark)
	_mi(stage, _box(Vector3(2.9, 0.14, 0.95)), wood, Vector3(mx, 0.72, mz))
	_mi(stage, _box(Vector3(2.38, 0.19, 0.68)), wood_dark, Vector3(mx, 0.6, mz + 0.02))
	for hx in [-0.52, 0.52]:
		_mi(stage, _sph(0.055, 12), gold, Vector3(mx + hx, 0.6, mz + 0.38))
	_mi(stage, _cyl(0.7, 0.7, 0.085, 44), _m(Color("#b1d9d9"), 0.18, 0.45, 0.42), Vector3(mx, 1.51, mz - 0.1), Vector3(PI * 0.5, 0, 0))
	_mi(stage, _tor(0.7, 0.79, 44), gold, Vector3(mx, 1.51, mz - 0.12), Vector3(PI * 0.5, 0, 0))
	_mi(stage, _sph(0.13, 16), gold, Vector3(mx, 2.35, mz - 0.11), Vector3.ZERO, Vector3(1.2, 0.9, 0.65))
	var bulb := _m(Color("#ffe0a0"), 0.25, 0.05, 2.3)
	for i in range(7):
		var a: float = deg_to_rad(23.0 + float(i) * 22.3)
		_mi(stage, _sph(0.064, 12), bulb, Vector3(mx + cos(a) * 0.84, 1.51 + sin(a) * 0.84, mz - 0.17))
	for bx in [-0.66, 0.0, 0.66]:
		_mi(stage, _cyl(0.12, 0.09, 0.19, 16), _m(Color("#e8c7ab"), 0.42, 0.12), Vector3(mx + bx, 0.87, mz + 0.12))
		_mi(stage, _sph(0.085, 12), gold, Vector3(mx + bx, 0.99, mz + 0.12))
	var ml := OmniLight3D.new()
	ml.light_color = Color("#ffd79c")
	ml.light_energy = 1.35
	ml.omni_range = 3.2
	ml.position = Vector3(mx, 1.8, mz + 0.42)
	stage.add_child(ml)

	# Costume rack on the right: three silhouettes in the colours of the three scrolls.
	var w := w3(LOBBY_WARDROBE, 0.0)
	var wx := w.x
	var wz := w.z - 0.56
	for sx in [-1.1, 1.1]:
		_rod(stage, Vector3(wx + sx, 0.035, wz), Vector3(wx + sx, 1.96, wz), 0.06, gold)
		_rod(stage, Vector3(wx + sx, 0.035, wz - 0.36), Vector3(wx + sx, 0.035, wz + 0.36), 0.055, gold)
	_rod(stage, Vector3(wx - 1.16, 1.96, wz), Vector3(wx + 1.16, 1.96, wz), 0.055, gold)
	for dx in [-0.66, 0.0, 0.66]:
		_mi(stage, _tor(0.046, 0.078, 18), gold, Vector3(wx + dx, 1.89, wz), Vector3(PI * 0.5, 0, 0))
		_rod(stage, Vector3(wx + dx, 1.92, wz + 0.01), Vector3(wx + dx, 1.76, wz + 0.04), 0.022, brass)
	# left: rose light robe
	_mi(stage, _cyl(0.22, 0.37, 0.92, 26), _m(rose, 0.76, 0.02), Vector3(wx - 0.66, 1.22, wz + 0.04), Vector3.ZERO, Vector3(1.0, 1.0, 0.62))
	_mi(stage, _tor(0.13, 0.24, 26), _m(Color("#f3c59b"), 0.55, 0.12), Vector3(wx - 0.66, 1.68, wz + 0.04), Vector3.ZERO, Vector3(1.0, 0.5, 0.62))
	_mi(stage, _box(Vector3(0.09, 0.58, 0.05)), _m(Color("#f1d1b6"), 0.6, 0.02), Vector3(wx - 0.66, 1.41, wz + 0.20), Vector3(0, 0, 0.46))
	_mi(stage, _sph(0.13, 14), _m(Color("#f6d1b2"), 0.58, 0.02), Vector3(wx - 0.66, 1.72, wz + 0.04), Vector3.ZERO, Vector3(1.2, 0.9, 0.7))
	# centre: guile-blue dress with flared ends
	_mi(stage, _cyl(0.2, 0.34, 0.94, 26), _m(teal, 0.72, 0.03), Vector3(wx, 1.22, wz + 0.04), Vector3.ZERO, Vector3(1.0, 1.0, 0.62))
	for sx in [-1.0, 1.0]:
		_mi(stage, _sph(0.19, 16), _m(teal.lightened(0.08), 0.74, 0.02), Vector3(wx + sx * 0.24, 1.57, wz + 0.06), Vector3.ZERO, Vector3(1.12, 0.8, 0.62))
		_mi(stage, _cyl(0.035, 0.035, 0.72, 14), _m(Color("#9dd9d0"), 0.42, 0.18), Vector3(wx + sx * 0.08, 1.35, wz + 0.28), Vector3(0, 0, sx * 0.22))
	_mi(stage, _tor(0.18, 0.24, 24), _m(Color("#c8f0e6"), 0.58, 0.05), Vector3(wx, 1.17, wz + 0.04), Vector3.ZERO, Vector3(1.0, 0.35, 0.62))
	# right: poise-gold folded coat + hat
	_mi(stage, _box(Vector3(0.5, 0.88, 0.32)), _m(Color("#d4a258"), 0.65, 0.07), Vector3(wx + 0.66, 1.24, wz + 0.04))
	for sx in [-1.0, 1.0]:
		_mi(stage, _box(Vector3(0.16, 0.65, 0.24)), _m(Color("#be873f"), 0.64, 0.07),
			Vector3(wx + 0.66 + sx * 0.32, 1.27, wz + 0.04), Vector3(0, 0, sx * 0.22))
	_mi(stage, _box(Vector3(0.19, 0.085, 0.08)), _m(Color("#9a6338"), 0.6, 0.12), Vector3(wx + 0.66, 1.27, wz + 0.22))
	_mi(stage, _cyl(0.2, 0.2, 0.055, 24), _m(Color("#3f2636"), 0.5, 0.15), Vector3(wx + 0.66, 1.71, wz + 0.04))
	_mi(stage, _cyl(0.125, 0.15, 0.24, 24), _m(Color("#4e2b43"), 0.55, 0.1), Vector3(wx + 0.66, 1.84, wz + 0.04))
	_mi(stage, _tor(0.14, 0.19, 24), _m(Color("#e5b469"), 0.5, 0.22), Vector3(wx + 0.66, 1.73, wz + 0.04), Vector3.ZERO, Vector3(1.0, 0.22, 1.0))
	var wl := OmniLight3D.new()
	wl.light_color = Color("#b6c8ff")
	wl.light_energy = 1.2
	wl.omni_range = 3.0
	wl.position = Vector3(wx, 1.8, wz + 0.5)
	stage.add_child(wl)

	# A quiet spotlight pool in the middle of the room.
	var floor_glow := OmniLight3D.new()
	floor_glow.light_color = Color("#ffd4a3")
	floor_glow.light_energy = 0.65
	floor_glow.omni_range = 4.2
	floor_glow.position = Vector3(0.0, 2.1, 0.5)
	stage.add_child(floor_glow)


func _sync_lobby() -> void:
	if lobby_views.size() != D.CHARS.size() or game.lobby_actors.size() != D.CHARS.size():
		return
	var active_i: int = int(game.selected_char)
	for i in range(D.CHARS.size()):
		var a: Dictionary = game.lobby_actors[i]
		var v: Node3D = lobby_views[i]
		# Casting call: every actor is on stage while the player chooses.
		# After the choice only the lead stays on stage in the rehearsal room.
		v.visible = bool(game.lobby_selecting) or i == active_i
		var facing: Vector2 = a.facing
		if facing.length_squared() < 0.0001:
			facing = Vector2(0.0, 1.0)
		v.position = w3(a.pos)
		v.rotation.y = PI * 0.5 - facing.angle()
		v.scale = Vector3.ONE * (1.26 if i == active_i else 1.1)
		var rig := v.get_node("Rig") as Node3D
		var stepping: bool = i == active_i and bool(a.get("moving", false))
		rig.position.y = absf(sin(float(a.walk_t) * 1.55)) * 0.012 if stepping else 0.0
		rig.rotation.z = sin(float(a.walk_t) * 1.55) * 0.012 if stepping else 0.0
	if is_instance_valid(lobby_marker):
		var active: Dictionary = game.lobby_actors[active_i]
		lobby_marker.position = w3(active.pos, 0.028)
		var pulse: float = 1.0 + 0.07 * sin(float(game.anim_time) * 3.2)
		lobby_marker.scale = Vector3(pulse, 1.0, pulse)

func _pop_sandbag(r: Node3D, col: Color) -> void:
	# 沙包检票员：弹簧底座上的皮面人形靶，被打会整个晃。
	var leather := _m(col.lerp(Color("#c58b54"), 0.4), 0.78)
	var dark := _m(Color("#382539"), 0.55, 0.22)
	var gold := _m(Color("#f2c36d"), 0.30, 0.55)
	var ink := _m(Color("#211625"), 0.45)
	var cream := _m(Color("#fff0cf"), 0.62)
	_mi(r, _cyl(0.62, 0.76, 0.18, 20), dark, Vector3(0.0, 0.15, 0.0))
	for k in range(4):
		_mi(r, _tor(0.42 + 0.075 * float(k), 0.47 + 0.075 * float(k), 24), gold, Vector3(0.0, 0.31 + 0.065 * float(k), 0.0), Vector3.ZERO, Vector3(1.0, 0.38, 1.0))
	_mi(r, _cyl(0.19, 0.24, 0.28, 16), _m(Color("#b99468"), 0.4, 0.5), Vector3(0.0, 0.48, 0.0))
	_mi(r, _sph(0.86, 24), leather, Vector3(0.0, 1.38, 0.0), Vector3.ZERO, Vector3(0.95, 1.30, 0.76))
	_mi(r, _sph(0.52, 20), leather, Vector3(0.0, 2.24, 0.0), Vector3.ZERO, Vector3(0.95, 0.86, 0.82))
	_mi(r, _cyl(0.24, 0.38, 0.24, 18), dark, Vector3(0.0, 2.64, -0.03))
	_mi(r, _tor(0.26, 0.36, 24), gold, Vector3(0.0, 2.54, 0.0), Vector3.ZERO, Vector3(1.0, 0.36, 1.0))
	for k in range(4):
		_mi(r, _sph(0.095, 14), gold, Vector3(-0.24 + float(k) * 0.16, 1.68 - (0.12 if k % 2 == 1 else 0.0), 0.59), Vector3.ZERO, Vector3(1.0, 0.56, 0.65))
	_mi(r, _sph(0.39, 22), cream, Vector3(0.0, 2.25, 0.37), Vector3.ZERO, Vector3(1.20, 0.96, 0.26))
	for side in [-1.0, 1.0]:
		_mi(r, _tor(0.11, 0.160, 28), dark, Vector3(side * 0.185, 2.29, 0.49), Vector3(0.0, 0.0, side * -0.22), Vector3(1.12, 0.86, 0.28))
		_mi(r, _sph(0.065, 18), gold, Vector3(side * 0.18, 2.30, 0.505), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))
		_rod(r, Vector3(side * 0.74, 1.74, 0.0), Vector3(side * 1.13, 1.22, 0.12), 0.025, gold)
		_mi(r, _sph(0.125, 16), dark, Vector3(side * 1.15, 1.19, 0.12), Vector3.ZERO, Vector3(1.0, 0.82, 1.0))
		for k in range(2):
			_mi(r, _sph(0.105, 14), gold, Vector3(side * (0.26 + 0.19 * float(k)), 1.50 - 0.11 * float(k), 0.60), Vector3.ZERO, Vector3(1.0, 0.8, 0.5))
	_mi(r, _box(Vector3(0.25, 0.065, 0.055)), ink, Vector3(0.0, 2.07, 0.50))
	for k in range(3):
		_mi(r, _box(Vector3(0.07, 0.17, 0.04)), ink, Vector3(-0.13 + 0.13 * float(k), 0.63 + 0.05 * float(k % 2), 0.605))


func _pop_prompter(r: Node3D, col: Color) -> void:
	# 提词员：抱着会发光的台词纸，急着提醒你它藏在哪儿。
	var robe := _m(col.lerp(Color("#45335d"), 0.64), 0.82)
	var trim := _m(Color("#e6b675"), 0.35, 0.45)
	var paper := _m(Color("#fff0d0"), 0.82, 0.0, 0.12)
	var ink := _m(Color("#251a2a"), 0.55)
	var teal := _m(Color("#74c9c1"), 0.38, 0.3)
	var rose := _m(Color("#ea8ba5"), 0.44, 0.14)
	_mi(r, _cyl(0.73, 0.88, 0.25, 20), _m(Color("#2f2541"), 0.65), Vector3(0.0, 0.14, 0.0))
	_mi(r, _tor(0.67, 0.80, 24), trim, Vector3(0.0, 0.24, 0.0), Vector3.ZERO, Vector3(1.0, 0.32, 1.0))
	_mi(r, _cyl(0.39, 0.70, 1.05, 18), robe, Vector3(0.0, 0.80, 0.0))
	for k in range(7):
		var aa := TAU * float(k) / 7.0
		_mi(r, _sph(0.17, 14), robe if k % 2 == 0 else _m(col.lightened(0.14), 0.7), Vector3(cos(aa) * 0.61, 0.27, sin(aa) * 0.56), Vector3.ZERO, Vector3(1.0, 0.5, 0.85))
	_mi(r, _tor(0.42, 0.49, 28), trim, Vector3(0.0, 1.23, 0.0), Vector3.ZERO, Vector3(1.0, 0.34, 1.0))
	_mi(r, _sph(0.56, 24), _m(Color("#4e3d68"), 0.56), Vector3(0.0, 1.69, 0.0), Vector3.ZERO, Vector3(1.0, 0.95, 0.95))
	_mi(r, _sph(0.43, 22), paper, Vector3(0.0, 1.64, 0.27), Vector3.ZERO, Vector3(1.05, 0.96, 0.58))
	for side in [-1.0, 1.0]:
		_mi(r, _tor(0.16, 0.212, 30), trim, Vector3(side * 0.21, 1.70, 0.57), Vector3.ZERO, Vector3(1.0, 0.86, 0.28))
		_mi(r, _tor(0.095, 0.130, 28), teal, Vector3(side * 0.21, 1.70, 0.59), Vector3.ZERO, Vector3(1.0, 0.86, 0.3))
		_mi(r, _sph(0.068, 16), ink, Vector3(side * 0.21, 1.70, 0.605), Vector3.ZERO, Vector3(1.0, 0.92, 0.4))
		_mi(r, _sph(0.18, 18), robe, Vector3(side * 0.56, 1.12, 0.12))
		_rod(r, Vector3(side * 0.56, 1.15, 0.22), Vector3(side * 0.34, 1.16, 0.76), 0.11, _m(col.lightened(0.1), 0.75))
		_mi(r, _sph(0.14, 16), paper, Vector3(side * 0.33, 1.17, 0.79), Vector3.ZERO, Vector3(1.1, 0.8, 0.85))
	# A tall rolled prompt on the back and pinned notes across the front.
	_rod(r, Vector3(0.25, 0.95, -0.43), Vector3(0.65, 2.30, -0.32), 0.10, paper)
	_mi(r, _tor(0.085, 0.125, 22), trim, Vector3(0.25, 0.96, -0.43), Vector3(PI * 0.5, 0.2, 0.0))
	_mi(r, _tor(0.085, 0.125, 22), trim, Vector3(0.65, 2.30, -0.32), Vector3(PI * 0.5, 0.2, 0.0))
	for k in range(4):
		var yy := 1.38 + 0.18 * float(k)
		_mi(r, _box(Vector3(0.58 - 0.075 * float(k), 0.025, 0.022)), ink, Vector3(0.02 - 0.025 * float(k), yy, 0.545 - 0.020 * float(k)), Vector3(0.0, 0.0, -0.13 - 0.04 * float(k)))
	for k in range(3):
		_mi(r, _sph(0.085, 12), rose if k == 1 else trim, Vector3(0.0, 2.20 + 0.11 * float(k), -0.02), Vector3.ZERO, Vector3(0.9, 0.9 - 0.15 * float(k), 0.9))


func _pop_mirrorservant(r: Node3D, col: Color) -> void:
	# 镜仆：银丝镜面舞者；本体不可伤，只打有裂痕的倒影。
	var silver := _m(Color("#dce9f4"), 0.16, 0.68, 0.12)
	var icy := _m(col.lerp(Color("#a9d5e8"), 0.45), 0.22, 0.54, 0.18)
	var dark := _m(Color("#222545"), 0.34, 0.5)
	var gold := _m(Color("#f1c77b"), 0.3, 0.55)
	var glow := _m(Color("#c9f6ff"), 0.22, 0.12, 1.45)
	_mi(r, _cyl(0.53, 0.66, 0.17, 24), dark, Vector3(0.0, 0.12, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.85))
	_mi(r, _tor(0.51, 0.62, 30), silver, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, Vector3(1.0, 0.32, 0.85))
	_mi(r, _cyl(0.26, 0.60, 1.50, 12), icy, Vector3(0.0, 0.95, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.52))
	_mi(r, _cyl(0.58, 0.26, 0.55, 10), silver, Vector3(0.0, 1.34, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.52))
	_mi(r, _sph(0.46, 22), silver, Vector3(0.0, 1.98, 0.0), Vector3.ZERO, Vector3(0.82, 1.12, 0.70))
	_mi(r, _sph(0.31, 22), dark, Vector3(0.0, 2.03, 0.18), Vector3.ZERO, Vector3(0.9, 1.1, 0.56))
	for side in [-1.0, 1.0]:
		_mi(r, _sph(0.105, 16), glow, Vector3(side * 0.12, 2.06, 0.35), Vector3.ZERO, Vector3(1.15, 0.44, 0.35))
		_mi(r, _tor(0.35, 0.42, 30), silver, Vector3(side * 0.56, 1.30, 0.0), Vector3(0.2, 0.0, side * 0.6), Vector3(0.74, 1.0, 1.0))
		_mi(r, _sph(0.19, 16), icy, Vector3(side * 0.91, 0.78, 0.1), Vector3.ZERO, Vector3(0.88, 1.15, 0.58))
		_mi(r, _tor(0.075, 0.13, 20), gold, Vector3(side * 0.91, 0.61, 0.1), Vector3(PI * 0.5, 0.0, 0.0))
		_mi(r, _cyl(0.025, 0.055, 0.72, 10), glow, Vector3(side * 0.91, 0.33, 0.1))
		_mi(r, _sph(0.085, 12), silver, Vector3(side * 0.20, 2.57, 0.02))
		_mi(r, _cyl(0.0, 0.12, 0.30, 6), silver, Vector3(side * 0.20, 2.74, 0.02))
	_mi(r, _tor(0.35, 0.46, 32), dark, Vector3(0.0, 2.05, -0.10), Vector3.ZERO, Vector3(0.86, 1.0, 0.30))
	_mi(r, _tor(0.32, 0.37, 30), gold, Vector3(0.0, 2.05, -0.065), Vector3.ZERO, Vector3(0.86, 1.0, 0.30))
	_mi(r, _cyl(0.045, 0.045, 0.60, 12), gold, Vector3(0.0, 1.50, 0.32))
	_mi(r, _sph(0.10, 14), glow, Vector3(0.0, 1.83, 0.34))
	for k in range(7):
		var a := TAU * float(k) / 7.0
		_mi(r, _cyl(0.0, 0.115, 0.34, 4), icy if k % 2 == 0 else silver, Vector3(cos(a) * 0.74, 0.72 + 0.25 * sin(float(k) * 2.4), sin(a) * 0.47), Vector3(0.15 * sin(a), a * 1.7, 0.26 * cos(a)), Vector3(1.0, 1.0, 0.45))


func _pop_silkpull(r: Node3D, col: Color) -> void:
	# 吊丝伶：悬丝垂落的戏班机关蛛，落地会留下缠丝区域。
	var shell := _m(col.lerp(Color("#602243"), 0.56), 0.42, 0.18)
	var teal := _m(col.lightened(0.22), 0.32, 0.34)
	var gold := _m(Color("#f2c36d"), 0.30, 0.56)
	var ink := _m(Color("#211827"), 0.5)
	var pearl := _m(Color("#fff1cf"), 0.5, 0.05, 0.35)
	_mi(r, _sph(0.57, 22), shell, Vector3(0.0, 0.86, 0.0), Vector3.ZERO, Vector3(1.0, 1.08, 0.86))
	_mi(r, _sph(0.38, 20), ink, Vector3(0.0, 1.52, 0.12), Vector3.ZERO, Vector3(1.0, 0.92, 0.88))
	for side in [-1.0, 1.0]:
		for k in range(3):
			_mi(r, _sph(0.095 + 0.045 * float(k), 18), pearl, Vector3(side * (0.18 + 0.16 * float(k)), 1.66 + 0.09 * float(k), 0.43 - 0.02 * float(k)), Vector3.ZERO, Vector3(0.84, 1.0, 0.74))
		_mi(r, _tor(0.15, 0.23, 24), gold, Vector3(side * 0.40, 1.58, 0.05), Vector3(PI * 0.5, 0.0, side * 0.25), Vector3(1.0, 1.0, 0.7))
		for k in range(3):
			var shoulder := Vector3(side * 0.32, 0.96, 0.02)
			var knee := Vector3(side * (0.74 + 0.18 * float(k)), 1.55 - 0.12 * absf(float(k) - 1.0), -0.14 + 0.14 * float(k))
			var foot := Vector3(side * (1.18 + 0.13 * float(k)), 0.29 + 0.12 * absf(float(k) - 1.0), 0.22 - 0.04 * float(k))
			_rod(r, shoulder, knee, 0.075, shell)
			_rod(r, knee, foot, 0.055, teal)
			_mi(r, _sph(0.105, 14), gold, knee)
			_mi(r, _tor(0.065, 0.112, 18), teal, foot + Vector3(0.0, -0.06, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _tor(0.52, 0.61, 30), gold, Vector3(0.0, 0.86, 0.0), Vector3.ZERO, Vector3(1.0, 0.26, 0.86))
	for k in range(5):
		_mi(r, _sph(0.075, 14), gold, Vector3(-0.32 + 0.16 * float(k), 0.80 + 0.045 * sin(float(k) * 2.4), 0.46), Vector3.ZERO, Vector3(1.0, 0.9, 0.55))
	_mi(r, _tor(0.075, 0.135, 22), gold, Vector3(0.0, 1.96, 0.02), Vector3(PI * 0.5, 0.0, 0.0))
	_rod(r, Vector3(0.0, 2.04, 0.0), Vector3(0.0, 3.04, -0.06), 0.028, pearl)
	_mi(r, _tor(0.14, 0.190, 26), teal, Vector3(-0.33, 1.05, 0.44), Vector3(PI * 0.5, 0.15, 0.0))
	_mi(r, _tor(0.14, 0.190, 26), teal, Vector3(0.33, 1.05, 0.44), Vector3(PI * 0.5, -0.15, 0.0))

func _pop_alarm(r: Node3D, col: Color) -> void:
	# 踩铃：上紧发条的双铃闹钟，警报时响成三支追踪响铃。
	var brass := _m(Color("#d9a34f"), 0.27, 0.72)
	var brass_d := _m(Color("#8b5735"), 0.38, 0.56)
	var rose := _m(col.lerp(Color("#aa4a63"), 0.44), 0.50, 0.18)
	var cream := _m(Color("#fff2d2"), 0.62, 0.0, 0.08)
	var ink := _m(Color("#211725"), 0.4)
	var glow := _m(Color("#ffdca0"), 0.35, 0.12, 1.5)
	_mi(r, _cyl(0.64, 0.76, 0.22, 28), brass_d, Vector3(0.0, 0.14, 0.0))
	_mi(r, _tor(0.61, 0.74, 34), brass, Vector3(0.0, 0.26, 0.0), Vector3.ZERO, Vector3(1.0, 0.35, 1.0))
	for side in [-1.0, 1.0]:
		_mi(r, _cyl(0.12, 0.20, 0.28, 18), brass, Vector3(side * 0.40, 0.31, 0.12), Vector3(0.18, 0.0, side * -0.20))
		_mi(r, _tor(0.16, 0.22, 28), rose, Vector3(side * 0.44, 0.39, 0.10), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _sph(0.94, 28), brass, Vector3(0.0, 1.24, 0.0), Vector3.ZERO, Vector3(1.04, 0.96, 0.86))
	_mi(r, _tor(0.86, 0.98, 40), rose, Vector3(0.0, 1.24, 0.0), Vector3.ZERO, Vector3(1.04, 1.0, 0.30))
	_mi(r, _cyl(0.655, 0.655, 0.09, 40), cream, Vector3(0.0, 1.24, 0.775), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(r, _tor(0.63, 0.71, 40), brass_d, Vector3(0.0, 1.24, 0.775), Vector3(PI * 0.5, 0.0, 0.0))
	for k in range(12):
		var a := TAU * float(k) / 12.0
		_mi(r, _box(Vector3(0.036, 0.11 if k % 3 == 0 else 0.06, 0.025)), ink, Vector3(sin(a) * 0.52, 1.24 + cos(a) * 0.52, 0.835), Vector3(0.0, 0.0, -a))
	_mi(r, _box(Vector3(0.065, 0.40, 0.05)), ink, Vector3(-0.14, 1.45, 0.855), Vector3(0.0, 0.0, -0.80))
	_mi(r, _box(Vector3(0.055, 0.52, 0.05)), ink, Vector3(0.16, 1.38, 0.865), Vector3(0.0, 0.0, 0.86))
	_mi(r, _sph(0.115, 18), brass, Vector3(0.0, 1.24, 0.90), Vector3.ZERO, Vector3(1.0, 1.0, 0.62))
	_mi(r, _cyl(0.12, 0.16, 0.18, 18), brass_d, Vector3(0.0, 2.23, -0.02))
	for side in [-1.0, 1.0]:
		_mi(r, _cyl(0.065, 0.42, 0.47, 20), brass, Vector3(side * 0.60, 2.32, -0.05), Vector3(0.0, 0.0, side * -0.72), Vector3(1.0, 1.0, 0.92))
		_mi(r, _tor(0.35, 0.44, 32), brass_d, Vector3(side * 0.505, 2.345, -0.05), Vector3(0.0, 0.0, side * -0.72), Vector3(1.0, 1.0, 0.22))
		_rod(r, Vector3(side * 0.43, 2.72, -0.04), Vector3(side * 0.20, 2.94, -0.04), 0.060, brass_d)
	_mi(r, _tor(0.23, 0.315, 28), brass, Vector3(0.0, 2.94, -0.04), Vector3(PI * 0.5, 0.0, 0.0))
	_rod(r, Vector3(0.50, 1.27, 0.38), Vector3(0.86, 1.66, 0.56), 0.055, brass_d)
	_mi(r, _sph(0.145, 18), glow, Vector3(0.865, 1.68, 0.56))


func _pop_dancer(r: Node3D, col: Color) -> void:
	# 折扇舞伴：撑扇、旋身、落点砸下一圈纸屑。裙摆用扇骨一片片展开。
	var dress := _m(col.lerp(Color("#c44b85"), 0.34), 0.47, 0.18)
	var deep := _m(Color("#3f244f"), 0.55, 0.16)
	var gold := _m(Color("#f5c56b"), 0.28, 0.55)
	var paper := _m(Color("#fff0cf"), 0.68, 0.0, 0.12)
	var teal := _m(Color("#7bd5cc"), 0.35, 0.28)
	var ink := _m(Color("#24172b"), 0.5)
	var petal := _m(col.lightened(0.22), 0.42, 0.15)
	_mi(r, _tor(0.62, 0.76, 34), deep, Vector3(0.0, 0.12, 0.0), Vector3.ZERO, Vector3(1.0, 0.36, 1.0))
	_mi(r, _cyl(0.29, 0.73, 1.06, 26), dress, Vector3(0.0, 0.70, 0.0))
	for k in range(12):
		var a := TAU * float(k) / 12.0
		_mi(r, _sph(0.22, 16), paper if k % 3 == 0 else (gold if k % 3 == 1 else petal), Vector3(cos(a) * 0.70, 0.24, sin(a) * 0.64), Vector3(0.0, -a, 0.0), Vector3(1.15, 0.32, 0.72))
	_mi(r, _tor(0.40, 0.50, 30), gold, Vector3(0.0, 0.96, 0.0), Vector3.ZERO, Vector3(1.0, 0.34, 1.0))
	_mi(r, _sph(0.44, 22), dress, Vector3(0.0, 1.30, 0.0), Vector3.ZERO, Vector3(1.0, 0.92, 0.86))
	_mi(r, _sph(0.375, 24), _m(col.lerp(Color("#f3d3be"), 0.35), 0.56), Vector3(0.0, 1.80, 0.05), Vector3.ZERO, Vector3(0.94, 1.04, 0.88))
	for side in [-1.0, 1.0]:
		_mi(r, _tor(0.09, 0.132, 26), gold, Vector3(side * 0.15, 1.83, 0.345), Vector3(0.0, 0.0, side * -0.26), Vector3(1.1, 0.74, 0.25))
		_mi(r, _sph(0.045, 12), ink, Vector3(side * 0.145, 1.825, 0.366), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))
		_mi(r, _sph(0.17, 16), deep, Vector3(side * 0.45, 1.36, 0.02), Vector3.ZERO, Vector3(1.0, 1.12, 0.9))
		_rod(r, Vector3(side * 0.51, 1.34, 0.1), Vector3(side * 0.78, 1.02, 0.40), 0.092, _m(col.lightened(0.12), 0.46))
		_mi(r, _sph(0.125, 14), paper, Vector3(side * 0.32, 1.68, 0.25), Vector3.ZERO, Vector3(1.0, 0.75, 0.7))
	_mi(r, _sph(0.11, 16), gold, Vector3(0.0, 1.67, 0.37), Vector3.ZERO, Vector3(1.1, 0.84, 0.55))
	for k in range(7):
		var fa := -1.05 + 0.24 * float(k)
		var base := Vector3(-0.52, 1.31, -0.16)
		var tip := base + Vector3(sin(fa) * 0.88, cos(fa) * 0.98, -0.08 + 0.06 * float(k))
		_rod(r, base, tip, 0.036, gold)
		_mi(r, _sph(0.21, 18), teal if k % 2 == 0 else paper, Vector3(tip.x, tip.y + 0.04, tip.z), Vector3(0.0, 0.0, -fa), Vector3(0.72, 1.24, 0.20))
		_mi(r, _sph(0.05, 12), gold, Vector3(tip.x, tip.y + 0.13, tip.z + 0.01))
	for k in range(3):
		_mi(r, _sph(0.075, 14), gold if k != 1 else teal, Vector3(0.0, 2.15 + 0.11 * float(k), 0.02), Vector3.ZERO, Vector3(0.9, 0.95, 0.85))


# ---------- v1.11 · 回刻的 3D 护盾与停格石台 ----------
func _make_glass_shell(tint: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec4 tint : source_color = vec4(0.62, 0.88, 1.0, 1.0);
uniform float opacity = 0.16;
void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(clamp(1.0 - dot(n, normalize(VIEW)), 0.0, 1.0), 2.1);
	// View-space highlight sells the curved glass volume in a top-down camera.
	float glint = pow(clamp(dot(n, normalize(vec3(-0.34, 0.48, 0.80))), 0.0, 1.0), 8.0);
	ALBEDO = mix(mix(tint.rgb, vec3(0.96, 0.99, 1.0), rim * 0.58), vec3(1.0), glint * 0.78);
	ALPHA = clamp(opacity * (0.86 + rim * 0.72) + glint * 0.060, 0.0, 0.42);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b, 1.0))
	mat.set_shader_parameter("opacity", 0.16)
	return mat


func _build_huike_shield() -> void:
	# 回刻的护盾不是脚底光环：一层带冷青菲涅尔边的透明球罩，里面再罩经纬纸丝。
	hk_shield_rig = Node3D.new()
	hk_shield_rig.name = "HuikeSphereShield"
	hk_shield_rig.position = Vector3(0.0, 0.84, 0.0)
	player_view.add_child(hk_shield_rig)
	hk_shield_mat = _make_glass_shell(Color(0.50, 0.82, 1.0))
	hk_shield_mat.set_shader_parameter("opacity", 0.12)
	var bubble := MeshInstance3D.new()
	bubble.name = "GlassShell"
	bubble.mesh = _sph(0.675, 28)
	bubble.material_override = hk_shield_mat
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hk_shield_rig.add_child(bubble)
	hk_shield_lattice = MeshInstance3D.new()
	hk_shield_lattice.name = "SilkLattice"
	hk_shield_lattice.mesh = _make_paper_lattice()
	hk_shield_lattice.scale = Vector3.ONE * 0.688
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.albedo_color = Color(0.76, 0.95, 1.0, 0.25)
	hk_shield_lattice.material_override = lm
	hk_shield_lattice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hk_shield_rig.add_child(hk_shield_lattice)
	hk_shield_rig.visible = false
	hk_still_seen = false
	hk_still_break_at = -100.0


func _sync_huike_shield(p: Dictionary, ci: int) -> void:
	if hk_shield_rig == null or not is_instance_valid(hk_shield_rig):
		return
	if ci != 5:
		hk_shield_rig.visible = false
		return
	var hp := float(p.get("hk_shield", 0.0))
	var still := bool(p.get("hk_still_guard", false))
	var still_t := maxf(0.0, float(p.get("hk_still_t", 0.0)))
	var sim := float(game.anim_time)
	# A one-hit stone-platform guard replaces (and is brighter than) the numeric
	# auto-parry shield. The root clears the bool on hit or timeout; remember the
	# falling edge so the lasting visual can give a short cyan-white shatter flash.
	if hk_still_seen and not still and hp <= 0.001:
		hk_still_break_at = sim
	hk_still_seen = still
	var breaking := sim - hk_still_break_at >= 0.0 and sim - hk_still_break_at < 0.22
	var on := (hp > 0.001 or still) and player_view != null
	if not on and not breaking:
		hk_shield_rig.visible = false
		return
	hk_shield_rig.visible = true
	var fl := clampf(float(p.get("flash", 0.0)) * 10.0, 0.0, 1.0)
	var lm: StandardMaterial3D = hk_shield_lattice.material_override as StandardMaterial3D
	if hk_shield_lattice != null:
		hk_shield_lattice.rotation = Vector3(sin(sim * 0.43) * 0.16, sim * 0.58, 0.0)
	if still:
		# 石台一击护盾：青白、更凝实的完整球罩；剩 0.45 秒内加快呼吸作为消失预警。
		hk_shield_mat.set_shader_parameter("tint", Color(0.72, 0.95, 1.0))
		var hurry := clampf((0.45 - still_t) / 0.45, 0.0, 1.0)
		var beat := 1.0 + 0.035 * sin(sim * (5.0 + 12.0 * hurry))
		hk_shield_mat.set_shader_parameter("opacity", clampf(0.285 + 0.035 * sin(sim * 4.2) + fl * 0.035, 0.25, 0.40))
		hk_shield_rig.scale = Vector3.ONE * (1.045 * beat)
		if lm != null:
			lm.albedo_color = Color(0.86, 0.98, 1.0, 0.50 + 0.12 * sin(sim * 4.2 + 0.6))
	elif hp > 0.001:
		# Preserve the original numeric auto-parry shield exactly: 10%–20%, subtle breathing.
		var strength := clampf(hp / 32.0, 0.35, 1.0)
		hk_shield_mat.set_shader_parameter("tint", Color(0.50, 0.82, 1.0))
		hk_shield_mat.set_shader_parameter("opacity", clampf(lerpf(0.11, 0.18, strength) + fl * 0.012, 0.10, 0.20))
		hk_shield_rig.scale = Vector3.ONE * (1.0 + sin(sim * 3.4) * 0.017)
		if lm != null:
			lm.albedo_color = Color(0.76, 0.95, 1.0, 0.25)
	elif breaking:
		# Brief shatter after-image: quickly expanding, thinning glass. No lingering halo.
		var u := clampf((sim - hk_still_break_at) / 0.22, 0.0, 1.0)
		hk_shield_mat.set_shader_parameter("tint", Color(0.84, 0.99, 1.0))
		hk_shield_mat.set_shader_parameter("opacity", lerpf(0.34, 0.0, u))
		hk_shield_rig.scale = Vector3.ONE * lerpf(1.06, 1.52, u)
		if lm != null:
			lm.albedo_color = Color(0.90, 1.0, 1.0, lerpf(0.55, 0.0, u))


func _build_huike_clock(v: Dictionary) -> Dictionary:
	# 真实 3D 的停格石台：暗珐琅钟盘 + 黄铜时圈 + 12 格倒计时 + 钟针。
	# root 的 X/Z 缩放等于技能半径，本地坐标 1.0 = 一个半径。
	var root: Node3D = v.root
	var rig := Node3D.new()
	rig.name = "StopClock3D"
	root.add_child(rig)
	var enamel := _m(Color("#132838"), 0.28, 0.45, 0.04)
	var inset := _m(Color("#0b1824"), 0.36, 0.28, 0.02)
	var brass := _m(Color("#c99749"), 0.3, 0.68, 0.12)
	var pale := _m(Color("#fff0be"), 0.26, 0.2, 0.42)
	var cyan := _m(Color("#7fe4ff"), 0.22, 0.08, 0.9)
	cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cell_off := _m(Color("#2a4253"), 0.4, 0.32, 0.05)
	var cell_on := _m(Color("#ffd983"), 0.28, 0.22, 1.0)
	_mi(rig, _cyl(0.948, 0.96, 0.058, 52), enamel, Vector3(0.0, 0.032, 0.0))
	_mi(rig, _cyl(0.79, 0.79, 0.018, 50), inset, Vector3(0.0, 0.057, 0.0))
	_mi(rig, _tor(0.925, 0.988, 52), brass, Vector3(0.0, 0.068, 0.0))
	_mi(rig, _tor(0.83, 0.847, 46), brass, Vector3(0.0, 0.064, 0.0))
	_mi(rig, _tor(0.523, 0.543, 42), brass, Vector3(0.0, 0.064, 0.0))
	_mi(rig, _cyl(0.521, 0.521, 0.014, 38), enamel, Vector3(0.0, 0.062, 0.0))
	# 12 个时辰刻度。薄薄一片，从俯视角看是一圈象牙白刻度。
	for j in range(12):
		var a: float = -PI * 0.5 + TAU * float(j) / 12.0
		var cardinal: bool = j % 3 == 0
		var tick_len: float = 0.095 if cardinal else 0.056
		var tick := _mi(rig, _box(Vector3(0.026 if cardinal else 0.019, 0.018, tick_len)), pale, Vector3(cos(a) * 0.858, 0.073, sin(a) * 0.858))
		tick.rotation.y = PI * 0.5 - a
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cells: Array = []
	for j in range(12):
		var a: float = -PI * 0.5 + TAU * float(j) / 12.0
		var cell := _mi(rig, _box(Vector3(0.063, 0.028, 0.168)), cell_off, Vector3(cos(a) * 0.688, 0.086, sin(a) * 0.688))
		cell.rotation.y = PI * 0.5 - a
		cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cells.append(cell)
	# 时针与分针在各自枢轴上逐格跳动，没有平滑扫动。
	var hour_pivot := Node3D.new()
	hour_pivot.position = Vector3(0.0, 0.102, 0.0)
	rig.add_child(hour_pivot)
	_mi(hour_pivot, _box(Vector3(0.068, 0.024, 0.29)), pale, Vector3(0.0, 0.0, 0.105))
	var minute_pivot := Node3D.new()
	minute_pivot.position = Vector3(0.0, 0.118, 0.0)
	rig.add_child(minute_pivot)
	_mi(minute_pivot, _box(Vector3(0.043, 0.020, 0.445)), cyan, Vector3(0.0, 0.0, 0.168))
	_mi(rig, _sph(0.066, 16), cyan, Vector3(0.0, 0.132, 0.0))
	_mi(rig, _tor(0.071, 0.102, 24), brass, Vector3(0.0, 0.118, 0.0), Vector3.ZERO, Vector3(1.0, 0.52, 1.0))
	# 又大又薄的半球罩。球心在地面下沿，水平面以下是地板，从上方只看见一个罩。
	var dome := MeshInstance3D.new()
	dome.name = "TimeDome"
	dome.mesh = _sph(1.025, 36)
	var dome_mat := _make_glass_shell(Color(0.84, 0.95, 1.0))
	dome_mat.set_shader_parameter("opacity", 0.18)
	dome.material_override = dome_mat
	dome.position.y = 0.0
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(dome)
	# Three restrained glass meridians (real 3D tubes) make the dome's curvature
	# readable from the top-down camera; the floor naturally hides the other half.
	var meridian_mat := StandardMaterial3D.new()
	meridian_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	meridian_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	meridian_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	meridian_mat.albedo_color = Color(0.78, 0.94, 1.0, 0.16)
	for j in range(3):
		var meridian := _mi(rig, _tor(1.004, 1.019, 36), meridian_mat, Vector3(0.0, 0.0, 0.0), Vector3(PI * 0.5, PI * float(j) / 3.0, 0.0))
		meridian.name = "GlassMeridian%d" % j
		meridian.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"rig": rig, "cells": cells, "off": cell_off, "on": cell_on, "hour": hour_pivot, "minute": minute_pivot, "dome": dome, "dome_mat": dome_mat}


func _sync_huike_clock(v: Dictionary, z: Dictionary, sim: float, slot: int) -> void:
	if v.hk_rig == null:
		v.hk_rig = _build_huike_clock(v)
	var clock: Dictionary = v.hk_rig
	var rig: Node3D = clock.rig
	var triggered := bool(z.get("triggered", false))
	var age := float(z.get("age", 0.0))
	var delay: float = maxf(0.05, float(z.get("delay", 1.3)))
	var fuse: float = clampf(age / delay, 0.0, 1.0)
	# 每一格代表 1/12 秒；越接近爆炸，亮着的格子越少（12 → 1），
	# 触发瞬间所有格同时熄灭，留给半球罩的是一道淡青闪光。
	var lit: int = clampi(12 - int(floor(fuse * 12.0)), 0, 12)
	for j in range(12):
		(clock.cells[j] as MeshInstance3D).material_override = clock.off if triggered or j >= lit else clock.on
	var snapped: float = floor(fuse * 12.0) / 12.0
	# 钟针跟着倒计时一格一格地跳，俯视角下不用读数字也知道走到了哪里。
	var minute_angle: float = floor(fuse * 24.0) * (TAU / 24.0)
	var hour_angle: float = snapped * TAU * 0.75
	(clock.minute as Node3D).rotation.y = -minute_angle
	(clock.hour as Node3D).rotation.y = -hour_angle
	var dome: MeshInstance3D = clock.dome
	var dome_mat: ShaderMaterial = clock.dome_mat
	var fade: float = clampf(float(z.life) / maxf(float(z.max_life), 0.01), 0.0, 1.0)
	if triggered:
		var burst: float = 1.0 - fade
		dome.scale = Vector3.ONE * (1.0 + 0.11 * burst)
		dome_mat.set_shader_parameter("opacity", clampf(0.20 * fade, 0.0, 0.20))
		rig.scale = Vector3.ONE
	else:
		dome.scale = Vector3.ONE * (1.0 + 0.012 * sin(sim * 5.2 + float(slot)))
		# 中心约 15%–17%、轮廓最多 20% 不透明度，离落下越近越清晰，仍能看穿罩子。
		dome_mat.set_shader_parameter("opacity", lerpf(0.18, 0.198, fuse))
		rig.scale = Vector3.ONE


# ============================================================================
# Night 4–6: authored 3D particles, bestiary and architectural stage dressing.
# Everything below lives under actors / floor_root and is rebuilt with them.
# ============================================================================

func _ns(parent: Node3D, pos: Vector3, scl: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _mi(parent, _sph(1.0, 14), mat, pos, rot, scl)


func _nb(parent: Node3D, pos: Vector3, scl: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _mi(parent, _box(Vector3.ONE), mat, pos, rot, scl)


func _nc(parent: Node3D, pos: Vector3, scl: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _mi(parent, _cyl(1.0, 1.0, 1.0, 18), mat, pos, rot, scl)


func _nk(parent: Node3D, pos: Vector3, scl: Vector3, mat: Material, top: float = 0.18, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _mi(parent, _cyl(top, 1.0, 1.0, 18), mat, pos, rot, scl)


func _nt(parent: Node3D, pos: Vector3, scl: Vector3, mat: Material, rot: Vector3 = Vector3(PI * 0.5, 0, 0)) -> MeshInstance3D:
	return _mi(parent, _tor(0.80, 1.0, 28), mat, pos, rot, scl)


func _na(c: Color, a: float = 0.36, e: float = 0.45) -> StandardMaterial3D:
	var m := _m(c.lightened(0.12), 0.24, 0.08, e)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = a
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _special_mi(root: Node3D, mesh: Mesh, mat: StandardMaterial3D, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, tone: String = "main") -> MeshInstance3D:
	var mi := _mi(root, mesh, mat, pos, rot, scl)
	mi.set_meta("tone", tone)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_special_bullet(shape: String) -> Node3D:
	var root := Node3D.new()
	actors.add_child(root)
	root.visible = false
	if shape == "bubble":
		var glass := _na(Color("#63e9ef"), 0.36, 0.62)
		_special_mi(root, _tor(0.76, 0.94, 26), glass, Vector3(0, 0.0, 0), Vector3(PI * 0.5, 0, 0), Vector3.ONE, "glass")
		var glass2 := _na(Color("#b9fbff"), 0.28, 0.48)
		_special_mi(root, _tor(0.76, 0.94, 26), glass2, Vector3(0, 0, 0), Vector3(PI * 0.5, 0.9, 0), Vector3(1.03, 1.0, 1.03), "glass")
		var glint := _m(Color("#d9ffff"), 0.16, 0.25, 0.9)
		_special_mi(root, _sph(0.11, 10), glint, Vector3(-0.39, 0.42, 0.71), Vector3.ZERO, Vector3(1, 1, .45), "bright")
		# A little suspended music-note kernel inside the two bubble membranes.
		var note := _m(Color("#ffe5b3"), 0.25, 0.05, 1.1)
		_special_mi(root, _sph(1, 12), note, Vector3(-0.08, 0.03, 0), Vector3(0, 0, -0.22), Vector3(0.25, 0.20, 0.15), "bright")
		_special_mi(root, _box(Vector3(1, 1, 1)), note, Vector3(0.135, 0.23, 0), Vector3(0, 0, -0.22), Vector3(0.075, 0.61, 0.075), "bright")
		_special_mi(root, _box(Vector3(1, 1, 1)), note, Vector3(0.30, 0.48, 0), Vector3(0, 0, -0.55), Vector3(0.29, 0.10, 0.08), "bright")
	elif shape == "mask":
		var porcelain := _m(Color("#f6dfbf"), 0.32, 0.14, 0.14)
		_special_mi(root, _sph(1, 16), porcelain, Vector3.ZERO, Vector3.ZERO, Vector3(0.65, 0.84, 0.34), "light")
		var deep := _m(Color("#271a2a"), 0.52, 0.1, 0.02)
		for sx in [-1.0, 1.0]:
			_special_mi(root, _sph(1, 12), deep, Vector3(sx * 0.235, 0.15, 0.292), Vector3.ZERO, Vector3(0.175, 0.125, 0.075), "dark")
			var eye := _m(Color("#ffb56b"), 0.25, 0, 1.4)
			_special_mi(root, _sph(1, 10), eye, Vector3(sx * 0.225, 0.145, 0.358), Vector3.ZERO, Vector3(0.052, 0.052, 0.032), "bright")
			# Horns curl up from each temple, giving the mask a recognisable silhouette.
			_special_mi(root, _cyl(0.06, 0.20, 0.70, 12), porcelain, Vector3(sx * 0.49, 0.72, 0.02), Vector3(0, 0, -sx * 0.52), Vector3(1, 1, 1), "main")
			_special_mi(root, _cyl(0.04, 0.15, 0.66, 12), _m(Color("#e49a62"), 0.3, 0.25, 0.35), Vector3(sx * 0.69, 0.98, 0.05), Vector3(0, 0, -sx * 0.95), Vector3(1, 1, 1), "main")
		_special_mi(root, _cyl(0.0, 0.13, 0.28, 12), porcelain, Vector3(0, -0.02, 0.37), Vector3(0, 0, 0), Vector3(1, 1, .7), "main")
		_special_mi(root, _sph(1, 12), _m(Color("#8c364c"), 0.45, 0.1, 0.15), Vector3(0, -0.39, 0.29), Vector3.ZERO, Vector3(0.23, 0.085, 0.07), "main")
		for k in range(3):
			var fa := (float(k) - 1.0) * 0.36
			_special_mi(root, _sph(1, 12), _m(Color("#ff965a"), 0.3, 0.2, 0.5), Vector3(0.55 + float(k) * 0.16, 0.36 + float(k) * 0.13, -0.04), Vector3(0, 0, -0.9 + fa), Vector3(0.15, 0.58, 0.10), "main")
			_special_mi(root, _sph(1, 12), _m(Color("#76d9f2"), 0.25, 0.1, 0.55), Vector3(0.56 + float(k) * 0.16, 0.48 + float(k) * 0.14, 0.02), Vector3(0, 0, -0.9 + fa), Vector3(0.065, 0.47, 0.075), "bright")
	else:
		var fold_left := _m(Color("#f78bb2"), 0.38, 0.08, 0.42)
		_special_mi(root, _sph(1, 16), fold_left, Vector3(-0.30, 0.02, 0.04), Vector3(0, 0, -0.45), Vector3(0.39, 0.88, 0.19), "main")
		var fold_right := _m(Color("#ffc1d1"), 0.38, 0.08, 0.42)
		_special_mi(root, _sph(1, 16), fold_right, Vector3(0.30, 0.02, 0.04), Vector3(0, 0, 0.45), Vector3(0.39, 0.88, 0.19), "light")
		var heart := _m(Color("#dceea6"), 0.3, 0.12, 0.52)
		_special_mi(root, _sph(1, 16), heart, Vector3(0, 0.17, 0.16), Vector3(0, 0, 0), Vector3(0.27, 0.78, 0.23), "bright")
		for sx in [-1.0, 1.0]:
			_special_mi(root, _box(Vector3(1, 1, 1)), heart, Vector3(sx * 0.22, -0.02, 0.27), Vector3(0, 0, sx * 0.45), Vector3(0.042, 0.95, 0.06), "bright")
		_special_mi(root, _sph(1, 12), _m(Color("#fff0ba"), 0.24, 0.2, 0.72), Vector3(0, 0.58, 0.10), Vector3.ZERO, Vector3(0.20, 0.20, 0.19), "light")
		_special_mi(root, _tor(0.20, 0.27, 22), _m(Color("#ffe8a4"), 0.25, 0.3, 0.55), Vector3(-0.39, 0.28, 0.08), Vector3(PI * 0.5, 0, 0.5), Vector3(1.0, 0.75, 1.0), "bright")
		_special_mi(root, _tor(0.20, 0.27, 22), _m(Color("#ffe8a4"), 0.25, 0.3, 0.55), Vector3(0.39, 0.28, 0.08), Vector3(PI * 0.5, 0, -0.5), Vector3(1.0, 0.75, 1.0), "bright")
	return root


func _sync_special_bullet(shape: String, b: Dictionary) -> void:
	var arr: Array = e_fx_pools.get(shape, [])
	e_fx_pools[shape] = arr
	var used := int(e_fx_used.get(shape, 0))
	while arr.size() <= used:
		arr.append(_make_special_bullet(shape))
	e_fx_used[shape] = used + 1
	var root: Node3D = arr[used]
	root.visible = true
	var rad: float = maxf(4.0, float(b.get("radius", 6.0))) * SCALE * 1.18
	var sim: float = float(game.anim_time)
	root.position = w3(b.pos, 0.32 + 0.035 * sin(sim * 3.7 + float(used) * 1.7))
	root.rotation = Vector3(0.08 * sin(sim * 2.1 + float(used)), deg_to_rad(float(b.get("rot", 0.0))), 0.12 + 0.10 * sin(sim * 4.0 + float(used) * 2.3))
	if shape == "petal":
		root.rotation.z += 0.35 + 0.13 * sin(sim * 5.0 + float(used))
	root.scale = Vector3.ONE * rad * (1.22 if shape == "mask" else 1.32 if shape == "petal" else 1.36)
	var ec: Color = b.get("color", Color("#ff9aaa"))
	for c in root.get_children():
		var mi := c as MeshInstance3D
		if mi == null:
			continue
		var mat := mi.material_override as StandardMaterial3D
		if mat == null:
			continue
		var tone := String(mi.get_meta("tone", "main"))
		var tint := ec
		if tone == "light":
			tint = ec.lightened(0.42)
		elif tone == "bright":
			tint = ec.lightened(0.62)
		elif tone == "dark":
			tint = Color("#1b1226")
		elif tone == "glass":
			tint = ec.lightened(0.35)
			mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.34 if mat == (root.get_child(0) as MeshInstance3D).material_override else 0.23)
			mat.emission = tint
			mat.emission_energy_multiplier = 0.8
			continue
		elif tone == "main" and shape == "mask":
			tint = ec.lightened(0.30) if mat.albedo_color.r > 0.7 else ec
		mat.albedo_color = Color(tint.r, tint.g, tint.b, mat.albedo_color.a)
		if mat.emission_enabled:
			mat.emission = tint


func _hide_unused_special_bullets() -> void:
	for shape in e_fx_pools:
		var arr: Array = e_fx_pools[shape]
		var used := int(e_fx_used.get(shape, 0))
		for i in range(used, arr.size()):
			(arr[i] as Node3D).visible = false


# ---------- Night II: the inverted house ----------
func _pop_inverted_heckler(r: Node3D, col: Color) -> void:
	var ink := _m(Color("#251b37"), 0.55, 0.1, 0.04)
	var coat := _m(Color("#55406f"), 0.46, 0.18, 0.12)
	var skin := _m(Color("#d6c4de"), 0.52, 0.08, 0.08)
	var gold := _m(col.lightened(0.2), 0.32, 0.45, 0.3)
	_nk(r, Vector3(0, 0.96, 0), Vector3(0.48, 0.72, 0.33), coat, 0.48, Vector3(PI, 0, 0))
	_ns(r, Vector3(0, 1.20, 0), Vector3(0.31, 0.22, 0.25), ink)
	_ns(r, Vector3(0, 0.25, 0.02), Vector3(0.29, 0.34, 0.27), ink)
	_ns(r, Vector3(0, 0.27, 0.23), Vector3(0.21, 0.25, 0.16), skin)
	_ns(r, Vector3(-0.085, 0.24, 0.36), Vector3(0.048, 0.075, 0.035), gold)
	_ns(r, Vector3(0.085, 0.24, 0.36), Vector3(0.048, 0.075, 0.035), gold)
	_nb(r, Vector3(0, 0.06, 0.36), Vector3(0.22, 0.035, 0.035), gold, Vector3(0, 0, 0.26))
	for sx in [-1.0, 1.0]:
		_nc(r, Vector3(sx * 0.18, 1.48, 0), Vector3(0.085, 0.66, 0.085), ink, Vector3(0, 0, sx * 0.11))
		_ns(r, Vector3(sx * 0.215, 1.85, 0.07), Vector3(0.14, 0.10, 0.23), coat, Vector3(-0.18, 0, sx * 0.18))
		_nt(r, Vector3(sx * 0.20, 1.74, 0), Vector3(0.105, 0.105, 0.18), gold, Vector3(PI * 0.5, 0, 0))
		_nb(r, Vector3(sx * 0.47, 1.20, 0.04), Vector3(0.13, 0.39, 0.18), coat, Vector3(0, 0, -sx * 0.28))
		_ns(r, Vector3(sx * 0.54, 0.97, 0.15), Vector3(0.105, 0.11, 0.105), skin)
	_nb(r, Vector3(0, 1.07, 0.31), Vector3(0.19, 0.045, 0.045), gold, Vector3(0, 0, 0.12))
	_nt(r, Vector3(0, 0.72, 0), Vector3(0.43, 0.11, 0.34), gold)
	_nc(r, Vector3(0, 2.12, 0), Vector3(0.018, 0.5, 0.018), _m(Color("#a394cb"), 0.3, 0.2, 0.5))


func _pop_hollow_puppet(r: Node3D, col: Color) -> void:
	var husk := _m(Color("#71546e"), 0.58, 0.05, 0.05)
	var bone := _m(Color("#d9c6ae"), 0.52, 0.12, 0.08)
	var voidm := _m(Color("#0d0a19"), 0.8, 0.0, 0.0)
	var soul := _m(Color("#b58cff"), 0.28, 0.1, 0.65)
	# Open ribs: a black hollow core remains visible between four pale rails.
	_nb(r, Vector3(0, 0.87, -0.02), Vector3(0.40, 0.73, 0.21), voidm)
	for sx in [-1.0, 1.0]:
		_nb(r, Vector3(sx * 0.22, 0.88, 0.10), Vector3(0.075, 0.76, 0.15), bone, Vector3(0, 0, sx * 0.055))
		_nb(r, Vector3(sx * 0.37, 1.0, 0.04), Vector3(0.10, 0.46, 0.14), husk, Vector3(0, 0, -sx * 0.28))
		_ns(r, Vector3(sx * 0.49, 0.71, 0.10), Vector3(0.10, 0.12, 0.10), soul)
		_nt(r, Vector3(sx * 0.30, 0.28, 0), Vector3(0.10, 0.10, 0.19), soul, Vector3(PI * 0.5, 0, sx * 0.35))
		_nc(r, Vector3(sx * 0.15, 0.36, 0), Vector3(0.07, 0.46, 0.07), bone, Vector3(0, 0, sx * 0.08))
	for yy in [0.62, 0.88, 1.13]:
		_nb(r, Vector3(0, yy, 0.11), Vector3(0.47, 0.055, 0.13), bone)
		_ns(r, Vector3(0, yy, 0.22), Vector3(0.052, 0.052, 0.052), soul)
	_nt(r, Vector3(0, 1.56, 0.05), Vector3(0.28, 0.32, 0.27), bone)
	_ns(r, Vector3(0, 1.56, 0.06), Vector3(0.22, 0.255, 0.20), voidm)
	_ns(r, Vector3(-0.085, 1.58, 0.25), Vector3(0.038, 0.058, 0.03), soul)
	_ns(r, Vector3(0.085, 1.58, 0.25), Vector3(0.038, 0.058, 0.03), soul)
	_nc(r, Vector3(0, 1.09, 0), Vector3(0.028, 0.55, 0.028), soul)
	for k in range(3):
		_nb(r, Vector3(0.25 + k * 0.10, 0.74 + k * 0.11, -0.14), Vector3(0.075, 0.44, 0.045), _m(col.lerp(bone.albedo_color, 0.25), 0.4, 0.1, 0.25), Vector3(0, 0, 0.5 - k * 0.32))
	_nt(r, Vector3(0, 0.08, 0), Vector3(0.32, 0.10, 0.27), husk)


func _pop_box_usher(r: Node3D, col: Color) -> void:
	var navy := _m(Color("#1d1a37"), 0.6, 0.1, 0.02)
	var trim := _m(Color("#ba925d"), 0.35, 0.5, 0.16)
	var curtain := _m(Color("#693650"), 0.55, 0.08, 0.08)
	var violet := _m(Color("#d7b4ff"), 0.25, 0.1, 0.8)
	_nc(r, Vector3(0, 0.22, 0), Vector3(0.33, 0.44, 0.27), navy)
	_nb(r, Vector3(0, 0.93, 0), Vector3(1.12, 0.65, 0.62), navy)
	_nb(r, Vector3(0, 1.27, 0), Vector3(1.26, 0.12, 0.78), trim)
	_nb(r, Vector3(0, 0.62, 0.02), Vector3(1.20, 0.10, 0.74), trim)
	_ns(r, Vector3(0, 1.41, 0), Vector3(0.40, 0.13, 0.29), curtain)
	for sx in [-1.0, 1.0]:
		_nb(r, Vector3(sx * 0.58, 1.0, 0.07), Vector3(0.09, 0.77, 0.74), trim)
		_nb(r, Vector3(sx * 0.39, 1.20, 0.37), Vector3(0.29, 0.31, 0.07), curtain, Vector3(0, 0, sx * 0.47))
		_ns(r, Vector3(sx * 0.61, 1.57, 0), Vector3(0.075, 0.10, 0.075), trim)
		_nc(r, Vector3(sx * 0.30, 1.22, 0.26), Vector3(0.033, 0.16, 0.033), navy)
	_nb(r, Vector3(0, 1.03, 0.35), Vector3(0.30, 0.40, 0.08), _m(Color("#120f25"), 0.75, 0.05))
	_nc(r, Vector3(0, 1.02, 0.43), Vector3(0.105, 0.27, 0.105), _m(Color("#5b426e"), 0.35, 0.15, 0.2))
	_ns(r, Vector3(0, 0.99, 0.46), Vector3(0.075, 0.15, 0.075), violet)
	_ns(r, Vector3(0, 0.86, 0.49), Vector3(0.045, 0.07, 0.035), _m(Color("#fff3c9"), 0.2, 0.1, 1.1))
	_nk(r, Vector3(0, 1.02, 0.43), Vector3(0.18, 0.12, 0.18), trim, 0.3)
	_nb(r, Vector3(0, 1.13, 0), Vector3(0.72, 0.04, 0.05), trim)
	for i in range(5):
		_ns(r, Vector3(-0.42 + i * 0.21, 1.55, 0.17), Vector3(0.047, 0.064, 0.047), violet)


# ---------- Night III: clockwork matinee ----------
func _pop_bronze_heckler(r: Node3D, col: Color) -> void:
	var bronze := _m(Color("#b67838"), 0.38, 0.58, 0.16)
	var dark := _m(Color("#302633"), 0.55, 0.25, 0.02)
	var cream := _m(Color("#f0d7a1"), 0.52, 0.08, 0.1)
	var cyan := _m(col.lightened(0.28), 0.24, 0.2, 0.9)
	_nk(r, Vector3(0, 0.78, 0), Vector3(0.48, 0.95, 0.34), dark, 0.42)
	_ns(r, Vector3(0, 1.18, 0.02), Vector3(0.40, 0.30, 0.30), bronze)
	_ns(r, Vector3(0, 1.66, 0.03), Vector3(0.30, 0.32, 0.26), cream)
	_nt(r, Vector3(0, 1.83, 0.02), Vector3(0.39, 0.39, 0.36), bronze)
	for i in range(9):
		var a := TAU * float(i) / 9.0
		_nb(r, Vector3(cos(a) * 0.43, 1.83 + sin(a) * 0.35, 0.02), Vector3(0.17, 0.17, 0.17), bronze, Vector3(0, 0, a))
		_nb(r, Vector3(cos(a) * 0.52, 1.83 + sin(a) * 0.42, 0.02), Vector3(0.10, 0.10, 0.10), cyan, Vector3(0, 0, a))
	_ns(r, Vector3(-0.105, 1.67, 0.235), Vector3(0.04, 0.07, 0.035), cyan)
	_ns(r, Vector3(0.105, 1.67, 0.235), Vector3(0.04, 0.07, 0.035), cyan)
	_nb(r, Vector3(0, 1.48, 0.25), Vector3(0.31, 0.07, 0.07), dark)
	for sx in [-1.0, 1.0]:
		_nt(r, Vector3(sx * 0.47, 1.03, 0.04), Vector3(0.17, 0.17, 0.15), bronze, Vector3(PI * 0.5, 0, 0))
		_nc(r, Vector3(sx * 0.45, 0.77, 0), Vector3(0.085, 0.48, 0.085), bronze, Vector3(0, 0, -sx * 0.42))
		_ns(r, Vector3(sx * 0.57, 0.56, 0.15), Vector3(0.13, 0.13, 0.13), cream)
	_nc(r, Vector3(0, 0.45, 0.24), Vector3(0.027, 0.82, 0.027), bronze, Vector3(0, 0, 0.29))
	_nt(r, Vector3(0, 0.38, 0.0), Vector3(0.43, 0.06, 0.33), bronze)


func _pop_clockwork_puppet(r: Node3D, col: Color) -> void:
	var brass := _m(Color("#c08a48"), 0.38, 0.6, 0.14)
	var enamel := _m(Color("#26323a"), 0.42, 0.25, 0.05)
	var ivory := _m(Color("#e7d9b8"), 0.52, 0.08, 0.1)
	var signm := _m(col.lightened(0.25), 0.22, 0.1, 0.95)
	_nc(r, Vector3(0, 0.72, 0), Vector3(0.31, 0.82, 0.25), enamel, Vector3(0, 0, 0.04))
	_nt(r, Vector3(0, 0.86, 0.27), Vector3(0.29, 0.29, 0.25), brass)
	_ns(r, Vector3(0, 0.86, 0.27), Vector3(0.23, 0.23, 0.12), _m(Color("#533b3b"), 0.45, 0.25))
	_nb(r, Vector3(0, 0.98, 0.39), Vector3(0.055, 0.27, 0.065), signm, Vector3(0, 0, 0.18))
	_nb(r, Vector3(0.10, 0.84, 0.39), Vector3(0.20, 0.05, 0.065), ivory)
	_nb(r, Vector3(0, 1.38, 0.03), Vector3(0.37, 0.40, 0.31), ivory)
	_nb(r, Vector3(0, 1.41, 0.20), Vector3(0.24, 0.24, 0.08), enamel)
	_ns(r, Vector3(-0.08, 1.43, 0.245), Vector3(0.048, 0.065, 0.045), signm)
	_ns(r, Vector3(0.08, 1.43, 0.245), Vector3(0.048, 0.065, 0.045), signm)
	_nk(r, Vector3(0, 1.71, 0.02), Vector3(0.34, 0.28, 0.29), brass, 0.55)
	_ns(r, Vector3(0, 1.87, 0), Vector3(0.085, 0.11, 0.085), signm)
	_nb(r, Vector3(0.06, 0.96, -0.29), Vector3(0.06, 0.18, 0.29), brass)
	_nt(r, Vector3(0.17, 0.96, -0.49), Vector3(0.13, 0.13, 0.08), brass)
	for sx in [-1.0, 1.0]:
		_nt(r, Vector3(sx * 0.37, 1.19, 0), Vector3(0.10, 0.10, 0.09), brass)
		_nb(r, Vector3(sx * 0.49, 0.90, 0.09), Vector3(0.075, 0.57, 0.095), ivory, Vector3(0, 0, -sx * 0.22))
		_nb(r, Vector3(sx * 0.57, 0.59, 0.16), Vector3(0.16, 0.065, 0.10), signm, Vector3(0, 0, -sx * 0.5))
		_nc(r, Vector3(sx * 0.17, 0.23, 0.04), Vector3(0.085, 0.40, 0.085), enamel, Vector3(0, 0, sx * 0.10))
		_nb(r, Vector3(sx * 0.20, 0.04, 0.15), Vector3(0.19, 0.09, 0.32), brass)
	_nc(r, Vector3(0, 1.28, 0), Vector3(0.02, 0.61, 0.02), signm)


func _pop_chorus_singer(r: Node3D, col: Color) -> void:
	var bone := _m(Color("#e9ddc6"), 0.48, 0.14, 0.12)
	var rose := _m(Color("#b75c6c"), 0.45, 0.1, 0.18)
	var teal := _m(col.lightened(0.1), 0.32, 0.18, 0.3)
	var voidm := _m(Color("#2a152b"), 0.7, 0.02)
	_nk(r, Vector3(0, 0.58, 0), Vector3(0.55, 1.16, 0.38), rose, 0.30)
	for i in range(5):
		_ns(r, Vector3((i - 2) * 0.16, 0.07 + absf(i - 2) * 0.015, 0.30), Vector3(0.135, 0.185, 0.09), bone if i % 2 == 0 else teal)
	_ns(r, Vector3(0, 1.24, 0), Vector3(0.21, 0.23, 0.20), teal)
	_ns(r, Vector3(0, 1.51, 0.10), Vector3(0.30, 0.39, 0.21), bone)
	_ns(r, Vector3(-0.20, 1.54, -0.02), Vector3(0.25, 0.34, 0.18), _m(Color("#ad8b76"), 0.5, 0.1, 0.1), Vector3(0, -0.48, 0))
	_ns(r, Vector3(0.20, 1.54, -0.02), Vector3(0.25, 0.34, 0.18), _m(Color("#6e9ea4"), 0.48, 0.12, 0.12), Vector3(0, 0.48, 0))
	for sx in [-1.0, 1.0]:
		_ns(r, Vector3(sx * 0.10, 1.60, 0.285), Vector3(0.043, 0.06, 0.032), voidm)
		_ns(r, Vector3(sx * 0.22, 1.57, 0.122), Vector3(0.042, 0.060, 0.032), voidm)
		_nb(r, Vector3(sx * 0.10, 1.53, 0.29), Vector3(0.11, 0.032, 0.035), rose, Vector3(0, 0, sx * 0.21))
		_nb(r, Vector3(sx * 0.22, 1.50, 0.128), Vector3(0.10, 0.03, 0.035), rose, Vector3(0, 0, -sx * 0.18))
		_nc(r, Vector3(sx * 0.45, 0.95, 0.02), Vector3(0.085, 0.61, 0.085), teal, Vector3(0, 0, -sx * 0.42))
		_ns(r, Vector3(sx * 0.58, 1.24, 0.10), Vector3(0.095, 0.115, 0.085), bone)
	_ns(r, Vector3(0, 1.43, 0.30), Vector3(0.075, 0.09, 0.055), voidm)
	_nk(r, Vector3(0, 1.96, 0.02), Vector3(0.34, 0.17, 0.27), teal, 0.25)
	_ns(r, Vector3(0, 2.08, 0.02), Vector3(0.06, 0.07, 0.06), bone)
	for k in range(3):
		_nb(r, Vector3(0.37 + k * 0.12, 1.12 + k * 0.19, -0.05), Vector3(0.045, 0.63, 0.045), teal, Vector3(0, 0, 0.36 - k * 0.12))


# ---------- Night IV: the drowned orchestra ----------
func _pop_drowned_horn(r: Node3D, col: Color) -> void:
	var shell := _m(Color("#b76b50"), 0.42, 0.18, 0.12)
	var pearl := _m(Color("#f6d7b0"), 0.3, 0.26, 0.24)
	var brass := _m(Color("#e7ae59"), 0.28, 0.68, 0.26)
	var abyss := _m(Color("#142e3d"), 0.68, 0.1, 0.03)
	var glow := _m(col.lightened(0.3), 0.22, 0.12, 0.9)
	_ns(r, Vector3(0, 0.91, -0.04), Vector3(0.58, 0.48, 0.44), shell)
	_nt(r, Vector3(0, 1.02, -0.30), Vector3(0.37, 0.45, 0.30), shell, Vector3(PI * 0.5, 0, 0))
	_nt(r, Vector3(0, 0.96, -0.31), Vector3(0.23, 0.28, 0.23), pearl, Vector3(PI * 0.5, 0, 0))
	_nk(r, Vector3(0, 0.91, 0.57), Vector3(0.34, 0.65, 0.34), brass, 0.24, Vector3(PI * 0.5, 0, 0))
	_nc(r, Vector3(0, 0.91, 0.91), Vector3(0.16, 0.12, 0.16), abyss, Vector3(PI * 0.5, 0, 0))
	_nt(r, Vector3(0, 0.91, 0.98), Vector3(0.19, 0.19, 0.15), pearl, Vector3(PI * 0.5, 0, 0))
	for sx in [-1.0, 1.0]:
		_nc(r, Vector3(sx * 0.22, 1.31, 0.12), Vector3(0.066, 0.36, 0.066), shell, Vector3(sx * 0.22, 0, -sx * 0.18))
		_ns(r, Vector3(sx * 0.27, 1.54, 0.17), Vector3(0.12, 0.13, 0.12), pearl)
		_ns(r, Vector3(sx * 0.29, 1.55, 0.265), Vector3(0.052, 0.052, 0.04), abyss)
		_nc(r, Vector3(sx * 0.56, 0.94, 0.27), Vector3(0.15, 0.44, 0.15), shell, Vector3(0.25, 0, -sx * 0.9))
		_nk(r, Vector3(sx * 0.72, 1.15, 0.38), Vector3(0.15, 0.34, 0.15), glow, 0.1, Vector3(0.25, 0, -sx * 0.65))
		_nc(r, Vector3(sx * 0.42, 0.44, 0.12), Vector3(0.10, 0.44, 0.10), shell, Vector3(0, 0, -sx * 0.35))
		_ns(r, Vector3(sx * 0.53, 0.24, 0.22), Vector3(0.19, 0.10, 0.28), shell, Vector3(0, 0, -sx * 0.22))
	for i in range(4):
		_ns(r, Vector3(-0.2 + i * 0.13, 1.49 + (i % 2) * 0.14, 0.18), Vector3(0.07, 0.08, 0.07), glow)
	_nc(r, Vector3(0, 0.40, 0.0), Vector3(0.51, 0.13, 0.40), brass)
	_ns(r, Vector3(0, 1.38, -0.03), Vector3(0.08, 0.12, 0.08), _m(Color("#8ce5e4"), 0.25, 0.15, 0.7))


func _pop_sunken_cello(r: Node3D, col: Color) -> void:
	var wood := _m(Color("#99573e"), 0.53, 0.16, 0.08)
	var dark := _m(Color("#3e2c3c"), 0.65, 0.12, 0.03)
	var stringm := _m(Color("#f2cc86"), 0.25, 0.5, 0.55)
	var water := _m(col.lightened(0.25), 0.2, 0.15, 0.75)
	_ns(r, Vector3(0, 0.63, 0), Vector3(0.46, 0.57, 0.29), wood)
	_ns(r, Vector3(0, 1.10, 0), Vector3(0.34, 0.42, 0.23), wood)
	_ns(r, Vector3(0, 0.35, 0), Vector3(0.34, 0.34, 0.25), wood)
	_nc(r, Vector3(0, 1.63, 0), Vector3(0.105, 0.86, 0.105), dark)
	_ns(r, Vector3(0, 2.12, 0.04), Vector3(0.16, 0.18, 0.15), wood)
	_nt(r, Vector3(0.12, 2.10, 0.04), Vector3(0.15, 0.15, 0.15), stringm, Vector3(PI * 0.5, 0, 0))
	_nb(r, Vector3(0.045, 0.84, 0.27), Vector3(0.12, 0.51, 0.08), _m(Color("#130e1b"), 0.85, 0.0), Vector3(0, 0, 0.24))
	_nb(r, Vector3(0.15, 0.83, 0.25), Vector3(0.065, 0.19, 0.08), _m(Color("#8ff1ee"), 0.2, 0.1, 0.85), Vector3(0, 0, -0.22))
	for i in range(4):
		_nc(r, Vector3(-0.105 + i * 0.068, 0.95, 0.29), Vector3(0.013, 1.08, 0.013), stringm)
	_nb(r, Vector3(0, 0.44, 0.28), Vector3(0.30, 0.055, 0.10), dark)
	_nc(r, Vector3(-0.43, 1.15, 0.25), Vector3(0.027, 1.40, 0.027), _m(Color("#e6c99c"), 0.35, 0.15, 0.2), Vector3(0, 0, -0.29))
	_nb(r, Vector3(-0.64, 1.75, 0.27), Vector3(0.19, 0.10, 0.12), _m(Color("#e6c99c"), 0.35, 0.15, 0.2), Vector3(0, 0, -0.29))
	for i in range(5):
		_ns(r, Vector3(-0.18 + i * 0.095, 0.13 + (i % 3) * 0.12, 0.32 + (i % 2) * 0.12), Vector3(0.042, 0.055, 0.042), water)
	_nt(r, Vector3(0, 0.06, 0.04), Vector3(0.48, 0.08, 0.37), water, Vector3.ZERO)
	_nk(r, Vector3(0.30, 0.57, -0.02), Vector3(0.14, 0.38, 0.14), water, 0.3, Vector3(0.10, 0, -0.52))


func _pop_jelly_harp(r: Node3D, col: Color) -> void:
	var bell := _na(Color("#9beff3"), 0.62, 0.42)
	var violet := _m(Color("#d2a3ef"), 0.32, 0.1, 0.35)
	var pearl := _m(Color("#fff0cd"), 0.26, 0.25, 0.45)
	var stringm := _m(Color("#ffe3a0"), 0.24, 0.42, 0.62)
	_ns(r, Vector3(0, 1.35, 0), Vector3(0.72, 0.39, 0.53), bell)
	_ns(r, Vector3(0, 1.61, 0), Vector3(0.45, 0.28, 0.35), _na(Color("#ff9bbd"), 0.5, 0.35))
	_nt(r, Vector3(0, 1.25, 0), Vector3(0.67, 0.67, 0.54), violet, Vector3.ZERO)
	_nt(r, Vector3(0, 1.19, 0), Vector3(0.59, 0.59, 0.48), _m(col.lightened(0.3), 0.26, 0.2, 0.6), Vector3.ZERO)
	for i in range(5):
		var px := -0.35 + i * 0.175
		_nc(r, Vector3(px, 0.83, 0.30), Vector3(0.014, 0.84 - absf(i - 2) * 0.08, 0.014), stringm)
		_ns(r, Vector3(px, 0.40, 0.30), Vector3(0.055, 0.078, 0.052), pearl)
		_ns(r, Vector3(px * 1.15, 1.03 + (i % 2) * 0.17, -0.02), Vector3(0.075, 0.07, 0.065), pearl)
	for i in range(4):
		var px := -0.30 + i * 0.20
		_nc(r, Vector3(px, 0.34, -0.04), Vector3(0.046, 0.58 - (i % 2) * 0.13, 0.046), _na(Color("#ffb2d0"), 0.52, 0.4), Vector3(0.18 * (i - 1.5), 0, 0.14 * (i - 1.5)))
		_ns(r, Vector3(px + 0.05 * (i - 1.5), 0.02, -0.04), Vector3(0.085, 0.09, 0.085), violet)
	_nb(r, Vector3(0, 1.29, 0.44), Vector3(0.50, 0.08, 0.09), stringm)
	for sx in [-1.0, 1.0]:
		_nc(r, Vector3(sx * 0.40, 1.34, 0.28), Vector3(0.055, 0.51, 0.055), stringm, Vector3(0, 0, -sx * 0.45))
		_ns(r, Vector3(sx * 0.50, 1.63, 0.28), Vector3(0.10, 0.10, 0.10), pearl)


func _pop_falling_anchor(r: Node3D, col: Color) -> void:
	var drumwood := _m(Color("#b85b48"), 0.48, 0.15, 0.12)
	var rim := _m(Color("#edb77b"), 0.3, 0.58, 0.22)
	var chain := _m(Color("#7798a3"), 0.36, 0.64, 0.16)
	var dark := _m(Color("#112b35"), 0.62, 0.15, 0.03)
	_nc(r, Vector3(0, 1.05, 0), Vector3(0.59, 0.62, 0.59), drumwood, Vector3(PI * 0.5, 0, 0))
	for sz in [-1.0, 1.0]:
		_nt(r, Vector3(0, 1.05, sz * 0.31), Vector3(0.56, 0.56, 0.56), rim, Vector3(PI * 0.5, 0, 0))
		_ns(r, Vector3(0, 1.05, sz * 0.335), Vector3(0.48, 0.48, 0.035), _m(Color("#ead3af"), 0.62, 0.08, 0.1))
	for i in range(8):
		var a := TAU * float(i) / 8.0
		_ns(r, Vector3(cos(a) * 0.62, 1.05 + sin(a) * 0.62, 0.0), Vector3(0.065, 0.065, 0.48), rim, Vector3(0, 0, a))
	for sx in [-1.0, 1.0]:
		_nc(r, Vector3(sx * 0.72, 1.14, 0.20), Vector3(0.095, 0.29, 0.095), rim, Vector3(0, 0, -sx * 0.68))
	for i in range(3):
		_nt(r, Vector3(0.01 * (i - 1), 0.64 - i * 0.20, 0.36), Vector3(0.125, 0.145, 0.12), chain, Vector3(0.3, i * 0.9, 0))
	_nc(r, Vector3(0, 0.02, 0.36), Vector3(0.048, 0.55, 0.048), chain, Vector3(0, 0, 0.38))
	_nt(r, Vector3(0.0, -0.14, 0.36), Vector3(0.24, 0.23, 0.16), chain, Vector3(PI * 0.5, 0, 0.55))
	_ns(r, Vector3(-0.21, 0.42, 0.36), Vector3(0.11, 0.11, 0.09), _m(col.lightened(0.15), 0.3, 0.2, 0.3))
	_nt(r, Vector3(0, 1.77, 0), Vector3(0.32, 0.32, 0.26), rim, Vector3.ZERO)
	_ns(r, Vector3(0, 1.81, 0), Vector3(0.15, 0.20, 0.15), _m(Color("#ffae82"), 0.28, 0.1, 0.6))
	_nc(r, Vector3(0, 1.12, 0.43), Vector3(0.027, 0.94, 0.027), _m(Color("#fce7b4"), 0.32, 0.2, 0.5), Vector3(0, 0, 0.68))


func _pop_coral_lantern(r: Node3D, col: Color) -> void:
	var coral := _m(Color("#df755e"), 0.48, 0.12, 0.16)
	var ivory := _m(Color("#f2c0a2"), 0.42, 0.10, 0.14)
	var brass := _m(Color("#caa261"), 0.33, 0.57, 0.20)
	var lightm := _m(col.lightened(0.28), 0.24, 0.1, 0.9)
	_nk(r, Vector3(0, 0.28, 0), Vector3(0.37, 0.44, 0.29), coral, 0.58)
	_nc(r, Vector3(0, 0.93, 0.05), Vector3(0.30, 0.66, 0.30), _m(Color("#2c3f49"), 0.35, 0.35, 0.08))
	_nc(r, Vector3(0, 0.93, 0.05), Vector3(0.235, 0.53, 0.235), _m(Color("#ffc990"), 0.2, 0.05, 0.78))
	_nt(r, Vector3(0, 0.62, 0.05), Vector3(0.32, 0.32, 0.26), brass, Vector3.ZERO)
	_nt(r, Vector3(0, 1.25, 0.05), Vector3(0.32, 0.32, 0.26), brass, Vector3.ZERO)
	_nk(r, Vector3(0, 1.40, 0.05), Vector3(0.31, 0.24, 0.26), brass, 0.32)
	_nt(r, Vector3(0, 1.52, 0.05), Vector3(0.14, 0.14, 0.17), brass)
	_ns(r, Vector3(0, 0.97, 0.05), Vector3(0.10, 0.16, 0.10), lightm)
	for sx in [-1.0, 1.0]:
		for k in range(3):
			var a := (float(k) - 1.0) * 0.46
			_nc(r, Vector3(sx * (0.33 + k * 0.07), 0.57 + k * 0.11, 0.05 + (k - 1) * 0.12), Vector3(0.065 - k * 0.009, 0.65, 0.065), coral if k != 1 else ivory, Vector3(a, 0, -sx * (0.28 + k * 0.15)))
			_ns(r, Vector3(sx * (0.43 + k * 0.15), 0.85 + k * 0.11, 0.05 + (k - 1) * 0.12), Vector3(0.085, 0.095, 0.085), coral)
	for i in range(3):
		_nc(r, Vector3(0, 0.47 - i * 0.15, -0.06), Vector3(0.06, 0.20, 0.06), coral, Vector3(0, 0, 0.0))
		_ns(r, Vector3(0, 0.42 - i * 0.15, -0.06), Vector3(0.08, 0.075, 0.08), ivory, Vector3(0, 0, i * 1.2))


# ============================================================================
# The three new playhouses: authored miniature set-pieces for their home rooms.
# The vista belongs to room zero only; combat rooms share the bare arena floor.
# ============================================================================
func _clear_night_dressing() -> void:
	if is_instance_valid(night_vista):
		night_vista.visible = false
		var vista_parent := night_vista.get_parent()
		if vista_parent != null:
			vista_parent.remove_child(night_vista)
		night_vista.queue_free()
	night_vista = null
	night_vista_fi = -1
	night_vista_room = -2
	night_anim.clear()
	night_theme_lights.clear()
	if is_instance_valid(night_dressing):
		night_dressing.visible = false
		var dressing_parent := night_dressing.get_parent()
		if dressing_parent != null:
			dressing_parent.remove_child(night_dressing)
		night_dressing.queue_free()
	night_dressing = null
	night_theme_fi = -1


func _forget_night_dressing() -> void:
	_clear_night_dressing()
	for bucket in e_fx_pools.values():
		if bucket is Array:
			for n in bucket:
				if is_instance_valid(n):
					n.queue_free()
	e_fx_pools.clear()
	e_fx_used.clear()


func _sync_night_dressing() -> void:
	if game == null or not ("floor_map" in game):
		return
	if game.floor_map.is_empty():
		return
	var fi: int = clampi(int(game.night_i), 0, D.FLOORS.size() - 1)
	var room: int = int(game.room_i)
	# Scenery is part of the starting room only. Corridors and arenas keep
	# their floor, rails, doors, pillar/spike geometry and combat effects.
	# Remove the old vista immediately before freeing it so a room change
	# cannot leave even one frame of stale scenery at the new camera.
	if room != 0 or fi < 3:
		if night_vista != null or night_dressing != null or not night_anim.is_empty():
			_clear_night_dressing()
		return
	night_theme_fi = fi
	if night_dressing == null or not is_instance_valid(night_dressing):
		night_dressing = Node3D.new()
		night_dressing.name = "NightDressing"
		floor_root.add_child(night_dressing)
		night_vista = null
		night_vista_room = -2
	if (night_vista == null or not is_instance_valid(night_vista)
			or night_vista_fi != fi or night_vista_room != room):
		if is_instance_valid(night_vista):
			night_vista.visible = false
			night_vista.get_parent().remove_child(night_vista)
			night_vista.queue_free()
			night_anim.clear()
			night_theme_lights.clear()
		_build_night_vista(fi, room)
	var sim: float = float(game.anim_time)
	for item in night_anim:
		var n = item.get("node", null)
		if not is_instance_valid(n):
			continue
		if String(item.get("kind", "bob")) == "spin":
			(n as Node3D).rotation.y = float(item.get("yaw", 0.0)) + sim * float(item.get("speed", 1.0))
		else:
			(n as Node3D).position.y = float(item.get("y", 0.0)) + sin(sim * float(item.get("speed", 1.0)) + float(item.get("phase", 0.0))) * float(item.get("amp", 0.06))


func _night_bob(n: Node3D, y: float, speed: float, phase: float, amp: float = 0.07) -> void:
	night_anim.append({"node": n, "kind": "bob", "y": y, "speed": speed, "phase": phase, "amp": amp})


func _animate_enemy_art(rig: Node3D, sim: float, uid: int) -> void:
	# A small secondary sway keeps the sculpted masks, plumes, ribbons and
	# parasols alive on top of each behaviour's silhouette-changing pose.
	rig.rotation.y += sin(sim * 1.72 + float(uid) * 0.37) * 0.032


func _build_night_vista(fi: int, room: int) -> void:
	night_vista_fi = fi
	night_vista_room = room
	night_anim.clear()
	var v := Node3D.new()
	v.name = "Vista_%d" % fi
	night_dressing.add_child(v)
	night_vista = v
	var rect: Rect2 = game._room_rect(clampi(room, 0, maxi(0, game.floor_map.size() - 1)))
	# The top HUD occupies the first ~100 px and the room map holds the upper
	# right corner. Pull the sculpted backdrop a little closer and left so the
	# mask, porthole, grove and moon read clearly around the instruments instead
	# of surviving as a row of cropped crowns.
	v.position = w3(rect.get_center(), 0.0) + Vector3(-2.1, 0.0, 2.80)
	var f = D.FLOORS[fi]
	var ac: Color = f.accent
	var ac2: Color = f.accent2
	var metal := _m(ac2.lerp(Color("#f4d59d"), 0.32), 0.25, 0.68, 0.18)
	var dark := _m(Color("#071019").lerp(f.shadow, 0.38), 0.55, 0.26)
	var glow := _m(ac.lightened(0.25), 0.2, 0.1, 1.25)
	if fi == 3:
		# The Sunken Orchestra: a flooded brass porthole, coral racks and rising air.
		var water := _na(ac, 0.23, 0.32)
		_nt(v, Vector3(0, 1.72, -4.96), Vector3(1.62, 1.62, 1.62), metal)
		_nt(v, Vector3(0, 1.72, -4.73), Vector3(1.43, 1.43, 1.43), _m(ac2, 0.25, 0.45, 0.4))
		_ns(v, Vector3(0, 1.72, -4.82), Vector3(1.34, 1.34, 0.055), water)
		for k in range(4):
			var row_y: float = 1.18 + k * 0.36
			var half: float = sqrt(maxf(0.0, 1.29 * 1.29 - (row_y - 1.72) * (row_y - 1.72)))
			_nb(v, Vector3(0, row_y, -4.73), Vector3(half * 2.0, 0.035, 0.065), glow)
		_ns(v, Vector3(0.46, 2.14, -4.60), Vector3(0.16, 0.20, 0.05), _m(Color("#f8e6bb"), 0.3, 0.1, 1.45))
		_ns(v, Vector3(-0.82, 2.03, -4.6), Vector3(0.10, 0.12, 0.035), _m(Color("#f8e6bb"), 0.3, 0.1, 1.45))
		for sx in [-1.0, 1.0]:
			var root_x: float = sx * 6.3
			_nc(v, Vector3(root_x, 0.62, -4.66), Vector3(0.13, 1.24, 0.13), _m(ac.darkened(0.2), 0.4, 0.28))
			for k in range(4):
				var bx: float = root_x + sx * (0.34 + k * 0.16)
				var bh: float = 1.35 - k * 0.12
				_nc(v, Vector3(bx, bh * 0.5 + 0.1, -4.62), Vector3(0.085, bh, 0.09), _m(ac2.lerp(ac, 0.25 + k * 0.12), 0.42, 0.16, 0.24), Vector3(0, 0, -sx * (0.24 + k * 0.1)))
				_ns(v, Vector3(bx + sx * 0.12, bh + 0.12, -4.57), Vector3(0.17, 0.19, 0.15), glow)
			for k in range(4):
				var bub := _ns(v, Vector3(root_x - sx * (0.6 + k * 0.52), 1.3 + k * 0.35, -4.3), Vector3(0.10 + k * 0.016, 0.10 + k * 0.016, 0.10 + k * 0.016), water)
				_night_bob(bub, 1.3 + k * 0.35, 1.25 + k * 0.16, k * 1.7 + sx, 0.16)
		_nb(v, Vector3(0, 0.11, -4.98), Vector3(18.8, 0.16, 0.5), dark)
	elif fi == 4:
		# The Masquerade: a colossal porcelain domino mask under gilt plumes.
		var porcelain := _m(Color("#f7e1c5"), 0.3, 0.14, 0.12)
		var wine := _m(Color("#6d2944"), 0.45, 0.12, 0.05)
		var eye := _m(Color("#17101f"), 0.55, 0.12, 0.05)
		_ns(v, Vector3(0, 1.82, -4.88), Vector3(1.56, 1.35, 0.19), porcelain)
		_ns(v, Vector3(0, 1.93, -4.68), Vector3(0.72, 0.17, 0.06), metal)
		for sx in [-1.0, 1.0]:
			_ns(v, Vector3(sx * 0.62, 1.96, -4.65), Vector3(0.38, 0.25, 0.085), eye, Vector3(0, 0, sx * 0.14))
			_ns(v, Vector3(sx * 0.62, 1.96, -4.56), Vector3(0.075, 0.075, 0.035), glow)
			for k in range(3):
				_nc(v, Vector3(sx * (1.25 + k * 0.24), 2.18 + k * 0.15, -4.72), Vector3(0.16, 1.18 - k * 0.12, 0.10), metal if k == 1 else wine, Vector3(0, 0, -sx * (0.42 + k * 0.21)))
				_ns(v, Vector3(sx * (1.45 + k * 0.31), 2.74 + k * 0.17, -4.68), Vector3(0.24, 0.12, 0.11), _m(ac2 if k == 0 else ac, 0.3, 0.15, 0.55))
			var mroot := Node3D.new()
			mroot.position = Vector3(sx * 5.5, 1.35, -4.9)
			v.add_child(mroot)
			_ns(mroot, Vector3.ZERO, Vector3(0.72, 0.9, 0.15), porcelain)
			_ns(mroot, Vector3(sx * -0.26, 0.12, 0.15), Vector3(0.22, 0.13, 0.055), eye)
			_ns(mroot, Vector3(sx * 0.26, 0.12, 0.15), Vector3(0.22, 0.13, 0.055), eye)
			_ns(mroot, Vector3(0, -0.28, 0.15), Vector3(0.19, 0.07, 0.055), wine)
			_night_bob(mroot, 1.35, 1.15 + absf(sx) * 0.1, sx + 0.3, 0.11)
		_ns(v, Vector3(0, 1.22, -4.66), Vector3(0.42, 0.19, 0.08), wine)
		_ns(v, Vector3(0, 2.82, -4.88), Vector3(0.24, 0.24, 0.24), glow)
		for k in range(9):
			var a: float = TAU * float(k) / 9.0
			var cr := _ns(v, Vector3(cos(a) * 0.62, 2.82 + sin(a) * 0.25, -4.87), Vector3(0.075, 0.16, 0.075), _m(Color("#fff1bb"), 0.24, 0.05, 1.8))
			_night_bob(cr, 2.82 + sin(a) * 0.25, 2.0 + float(k) * 0.05, float(k), 0.025)
		_nb(v, Vector3(0, 0.12, -4.98), Vector3(18.8, 0.16, 0.5), dark)
	else:
		# The Moonlit Flower Court: a crescent moon over a wisteria pergola.
		var moon := _m(Color("#f4e3a2"), 0.34, 0.05, 0.85)
		var halo := _na(Color("#fff0b2"), 0.13, 0.44)
		var shadow_mat := _m(Color("#192c27"), 0.62, 0.1, 0.0)
		_ns(v, Vector3(5.45, 2.58, -4.89), Vector3(1.5, 1.5, 0.09), halo)
		_ns(v, Vector3(5.45, 2.58, -4.84), Vector3(1.22, 1.22, 0.11), moon)
		_ns(v, Vector3(5.98, 2.81, -4.71), Vector3(1.12, 1.12, 0.13), shadow_mat)
		var wood := _m(Color("#58453e"), 0.56, 0.14)
		var leaf := _m(Color("#4c996d"), 0.5, 0.1, 0.08)
		var bloom := _m(ac2, 0.38, 0.08, 0.42)
		_nb(v, Vector3(0, 2.98, -4.82), Vector3(15.0, 0.23, 0.29), wood)
		for sx in [-1.0, 1.0]:
			_nc(v, Vector3(sx * 7.2, 1.48, -4.82), Vector3(0.19, 3.0, 0.19), wood)
			_ns(v, Vector3(sx * 7.2, 3.04, -4.82), Vector3(0.32, 0.32, 0.32), metal)
			for k in range(4):
				_ns(v, Vector3(sx * (5.85 + k * 0.75), 0.38 + (k % 2) * 0.08, -4.6), Vector3(0.30, 0.16, 0.55), leaf, Vector3(0, sx * 0.45, sx * 0.25))
		for k in range(12):
			var x: float = -5.8 + float(k) * 1.04
			var top: float = 2.86
			var hang: float = 0.62 + (k % 3) * 0.18
			_nc(v, Vector3(x, top - hang * 0.5, -4.68), Vector3(0.026, hang, 0.026), leaf)
			for j in range(3):
				var bead := _ns(v, Vector3(x + sin(float(j) * 1.7) * 0.07, top - hang + float(j) * 0.18 - 0.3, -4.64), Vector3(0.13 - j * 0.02, 0.17, 0.12), bloom if j != 1 else _m(ac, 0.4, 0.08, 0.28))
				_night_bob(bead, bead.position.y, 1.4 + (k % 3) * 0.18, float(k), 0.028)
		for sx in [-1.0, 1.0]:
			var fc: Vector3 = Vector3(sx * 6.55, 0.82, -4.42)
			for k in range(8):
				var a2: float = TAU * float(k) / 8.0
				_ns(v, fc + Vector3(cos(a2) * 0.55, sin(a2) * 0.36, 0), Vector3(0.39, 0.21, 0.16), bloom if k % 2 == 0 else _m(ac2.lightened(0.18), 0.38, 0.08, 0.34), Vector3(0, 0, a2))
			_ns(v, fc + Vector3(0, 0, 0.10), Vector3(0.27, 0.27, 0.24), _m(Color("#ffe59a"), 0.3, 0.1, 0.9))
			_nc(v, fc + Vector3(0, -0.47, -0.04), Vector3(0.07, 0.75, 0.07), leaf)
		for k in range(6):
			var ff := _ns(v, Vector3(-4.8 + k * 1.9, 1.1 + (k % 3) * 0.32, -4.12), Vector3(0.045, 0.045, 0.045), _m(Color("#fff3a9"), 0.2, 0.05, 2.1))
			_night_bob(ff, ff.position.y, 1.3 + k * 0.12, k * 1.6, 0.23)
		_nb(v, Vector3(0, 0.12, -4.98), Vector3(18.8, 0.16, 0.5), dark)
	# A local coloured practical light lets the vista tint the surrounding
	# varnish and cast real soft shadows from its sculpted skyline.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.1, -3.9)
	lamp.light_color = ac.lerp(ac2, 0.28)
	lamp.light_energy = 1.15
	lamp.omni_range = 6.4
	lamp.shadow_enabled = false
	v.add_child(lamp)
	night_theme_lights.append(lamp)


# ---------- true-mesh enemy attacks and their floor markings ----------
func _clear_enemy_fx() -> void:
	for v in enemy_fx_views.values():
		if is_instance_valid(v):
			v.queue_free()
	enemy_fx_views.clear()


func _fx_mat(c: Color, alpha: float, energy: float = 1.2) -> StandardMaterial3D:
	var m := _m(Color(c.r, c.g, c.b, alpha), 0.36, 0.16, energy)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _fx_mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := _mi(parent, mesh, mat, pos, rot, scl)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _fx_wedge_mesh(r0: float, r1: float, half: float, thick: float = 0.07, steps: int = 0) -> ArrayMesh:
	# A closed, solid annular sector in the XZ plane. The fan-shaped attacks
	# therefore have real walls and depth, not a screen-space polygon.
	if steps <= 0:
		steps = clampi(int(ceil(half * 26.0)), 8, 80)
	var hh := thick * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(steps):
		var a0 := -half + 2.0 * half * float(i) / float(steps)
		var a1 := -half + 2.0 * half * float(i + 1) / float(steps)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var i0t := d0 * r0 + Vector3(0.0, hh, 0.0)
		var i1t := d1 * r0 + Vector3(0.0, hh, 0.0)
		var o0t := d0 * r1 + Vector3(0.0, hh, 0.0)
		var o1t := d1 * r1 + Vector3(0.0, hh, 0.0)
		var i0b := d0 * r0 + Vector3(0.0, -hh, 0.0)
		var i1b := d1 * r0 + Vector3(0.0, -hh, 0.0)
		var o0b := d0 * r1 + Vector3(0.0, -hh, 0.0)
		var o1b := d1 * r1 + Vector3(0.0, -hh, 0.0)
		for tri in [
			[i0t, o0t, o1t], [i0t, o1t, i1t],
			[i0b, o1b, o0b], [i0b, i1b, o1b],
			[o0t, o0b, o1b], [o0t, o1b, o1t],
			[i0t, i0b, i1b], [i0t, i1b, i1t],
			[i0t, i0b, o0b], [i0t, o0b, o0t],
			[i1t, i1b, o1b], [i1t, o1b, o1t],
		]:
			st.add_vertex(tri[0])
			st.add_vertex(tri[1])
			st.add_vertex(tri[2])
	return st.commit()


func _build_enemy_fx_view(f: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Threat_%d" % int(f.id)
	var shape := String(f.shape)
	var col: Color = f.get("color", Color("#ffc97a"))
	var m_main := _fx_mat(col, 0.95, 1.25)
	var m_hot := _fx_mat(col.lightened(0.36), 1.0, 1.8)
	var m_fill := _fx_mat(col.lightened(0.14), 0.18, 0.72)
	var mats: Array = [m_main, m_hot, m_fill]
	var bases: Array = [0.92, 1.0, 0.20]

	if shape == "sector":
		var half := float(f.half)
		var r0 := float(f.r0) * SCALE
		var r1 := maxf(float(f.r1) * SCALE, r0 + 0.05)
		_fx_mi(root, _fx_wedge_mesh(r0, r1, half, 0.075), m_main, Vector3(0.0, 0.038, 0.0))
		var edge0 := maxf(r0, r1 - 0.16)
		_fx_mi(root, _fx_wedge_mesh(edge0, r1, half, 0.135), m_hot, Vector3(0.0, 0.048, 0.0))
		if r1 - r0 > 0.35:
			_fx_mi(root, _fx_wedge_mesh(r0, minf(r1, r0 + 0.048), half, 0.095),
				m_hot, Vector3(0.0, 0.05, 0.0))
	elif shape == "ring_gap":
		var rmax := maxf(float(f.r1), 1.0)
		var inner := clampf(1.0 - float(f.thick) / rmax, 0.025, 0.94)
		var half := (TAU - float(f.gap)) * 0.5
		var steps := clampi(int(ceil(half * 28.0)), 14, 92)
		_fx_mi(root, _fx_wedge_mesh(inner, 1.0, half, 0.09, steps), m_main, Vector3(0.0, 0.04, 0.0))
		var rim_in := maxf(inner, 1.0 - 13.0 / rmax)
		_fx_mi(root, _fx_wedge_mesh(rim_in, 1.0, half, 0.14, steps),
			m_hot, Vector3(0.0, 0.052, 0.0))
	elif shape == "cross":
		var length := float(f.length) * SCALE
		var width := maxf(float(f.halfwidth) * SCALE, 0.03)
		var arms := maxi(1, int(f.arms))
		for k in range(arms):
			var arm := Node3D.new()
			arm.rotation.y = -TAU * float(k) / float(arms)
			root.add_child(arm)
			_fx_mi(arm, _box(Vector3(length, 0.075, width * 2.0)), m_main,
				Vector3(length * 0.5, 0.04, 0.0))
			_fx_mi(arm, _box(Vector3(length * 0.94, 0.04, width * 0.44)), m_hot,
				Vector3(length * 0.47, 0.09, 0.0))
			_fx_mi(arm, _sph(width * 1.2, 14), m_hot, Vector3(length, 0.085, 0.0),
				Vector3.ZERO, Vector3(1.0, 0.65, 1.0))
	elif shape == "spikes":
		var radius := maxf(float(f.radius) * SCALE, 0.06)
		_fx_mi(root, _cyl(1.0, 1.0, 0.042, 30), m_main, Vector3(0.0, 0.026, 0.0),
			Vector3.ZERO, Vector3(radius, 1.0, radius))
		_fx_mi(root, _tor(0.91, 1.025, 30), m_hot, Vector3(0.0, 0.07, 0.0),
			Vector3.ZERO, Vector3(radius, 0.42, radius))
		var cone_mesh := _cyl(0.006, 0.083, 0.68, 7)
		var count := 6
		for k in range(count):
			var ang := float(int(f.id) % 19) * 0.77 + TAU * float(k) / float(count)
			var offset := 0.0 if k == 0 else radius * (0.34 + 0.24 * float((k + int(f.id)) % 3))
			var size := 1.08 if k == 0 else (0.86 - 0.09 * float(k % 3))
			var sm: Material = m_hot if k % 2 == 0 else m_main
			_fx_mi(root, cone_mesh, sm, Vector3(cos(ang) * offset, 0.026 + 0.34 * size, sin(ang) * offset),
				Vector3.ZERO, Vector3(size, size, size))
	else:
		var radius := maxf(float(f.get("radius", 60.0)) * SCALE, 0.05)
		var look := String(f.get("look", ""))
		_fx_mi(root, _cyl(1.0, 1.0, 0.026, 36), m_fill, Vector3(0.0, 0.025, 0.0),
			Vector3.ZERO, Vector3(radius, 1.0, radius))
		_fx_mi(root, _tor(0.92, 1.02, 38), m_main, Vector3(0.0, 0.06, 0.0),
			Vector3.ZERO, Vector3(radius, 0.46, radius))
		_fx_mi(root, _tor(0.56, 0.592, 32), m_hot, Vector3(0.0, 0.057, 0.0),
			Vector3.ZERO, Vector3(radius, 0.34, radius))
		if look == "drop":
			var chain_h := 1.82
			_fx_mi(root, _cyl(0.021, 0.029, chain_h, 8), m_hot,
				Vector3(0.0, 0.06 + chain_h * 0.5, 0.0))
			for k in range(7):
				var yy := 0.24 + float(k) * 0.24
				var rr := Vector3(PI * 0.5, 0.0, 0.0) if k % 2 == 0 else Vector3.ZERO
				_fx_mi(root, _tor(0.044, 0.074, 16), m_hot, Vector3(0.0, yy, 0.0), rr)
			_fx_mi(root, _tor(0.115, 0.16, 22), m_hot, Vector3(0.0, 0.06 + chain_h, 0.0),
				Vector3.ZERO, Vector3(1.0, 0.48, 1.0))
		elif look == "mirror" or look == "mirror_bloom":
			var shard := _box(Vector3(0.255, 0.52, 0.06))
			for k in range(4):
				var ang := PI * 0.25 + float(k) * PI * 0.5
				_fx_mi(root, shard, m_hot,
					Vector3(cos(ang) * radius * 0.68, 0.32, sin(ang) * radius * 0.68),
					Vector3(0.0, -ang + PI * 0.5, 0.20 if k % 2 == 0 else -0.20))
			if look == "mirror_bloom":
				_fx_mi(root, _sph(maxf(radius * 0.22, 0.16), 16), m_hot,
					Vector3(0.0, 0.34, 0.0), Vector3.ZERO, Vector3(1.0, 1.4, 1.0))
		elif look == "bubble":
			var bub := _fx_mat(col.lightened(0.42), 0.24, 1.15)
			mats.append(bub)
			bases.append(0.25)
			var br := maxf(radius * 0.46, 0.22)
			var sphere := _sph(1.0, 18)
			_fx_mi(root, sphere, bub, Vector3(0.0, 0.08 + br * 0.86, 0.0),
				Vector3.ZERO, Vector3(br, br * 0.88, br))
			_fx_mi(root, sphere, bub, Vector3(radius * 0.37, 0.08 + br * 0.42, -radius * 0.14),
				Vector3.ZERO, Vector3(br * 0.50, br * 0.45, br * 0.50))
			_fx_mi(root, sphere, bub, Vector3(-radius * 0.38, 0.08 + br * 0.34, radius * 0.18),
				Vector3.ZERO, Vector3(br * 0.38, br * 0.34, br * 0.38))
	root.set_meta("fx_mats", mats)
	root.set_meta("fx_bases", bases)
	return root


func _sync_enemy_fx() -> void:
	enemy_fx_root.visible = true
	var seen: Dictionary = {}
	for f in game.enemy_fx:
		var fid := int(f.id)
		seen[fid] = true
		var v: Node3D = enemy_fx_views.get(fid)
		if not is_instance_valid(v):
			v = _build_enemy_fx_view(f)
			enemy_fx_root.add_child(v)
			enemy_fx_views[fid] = v
		_update_enemy_fx_view(v, f)
	for fid in enemy_fx_views.keys():
		if not seen.has(fid):
			var stale: Node3D = enemy_fx_views[fid]
			if is_instance_valid(stale):
				stale.queue_free()
			enemy_fx_views.erase(fid)


func _update_enemy_fx_view(v: Node3D, f: Dictionary) -> void:
	var shape := String(f.shape)
	var age := float(f.age)
	var windup := maxf(float(f.windup), 0.001)
	var active := maxf(float(f.active), 0.001)
	var linger := maxf(float(f.linger), 0.001)
	var t := clampf(age / windup, 0.0, 1.0)
	var alpha := lerpf(0.40, 1.0, t)
	if float(f.dmg) > 0.0:
		alpha *= 0.84 + 0.16 * sin(age * 27.0)
	if age >= windup and age < windup + active:
		alpha = 0.96 + 0.04 * sin(age * 38.0)
	elif age >= windup + active:
		alpha = clampf(1.0 - (age - windup - active) / linger, 0.0, 1.0)
	var mats: Array = v.get_meta("fx_mats", [])
	var bases: Array = v.get_meta("fx_bases", [])
	for i in range(mini(mats.size(), bases.size())):
		var mat := mats[i] as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = float(bases[i]) * alpha
	v.position = w3(f.pos, 0.018)
	v.rotation = Vector3.ZERO
	v.scale = Vector3.ONE
	if shape == "sector":
		v.rotation.y = -float(f.get("cur_ang", f.get("ang", 0.0)))
	elif shape == "ring_gap":
		var sr := maxf(float(f.cur_r) * SCALE, 0.085)
		v.scale = Vector3(sr, 1.0, sr)
		v.rotation.y = -(float(f.cur_gap) + PI)
	elif shape == "cross":
		v.rotation.y = -float(f.ang)
	elif shape == "spikes":
		var grow := t * t * (3.0 - 2.0 * t)
		if age >= windup + active:
			grow = lerpf(1.0, 0.22, clampf((age - windup - active) / linger, 0.0, 1.0))
		v.scale = Vector3(1.0, maxf(grow, 0.04), 1.0)
	else:
		v.rotation.y = 0.28 * sin(age * 2.4 + float(f.id)) + float(f.id) * 0.32
