extends RefCounted
## Sculpted cast of the Molten Opera. Coordinates are local to each enemy rig.


static func _mats(art, col: Color) -> Dictionary:
	return {
		"iron": art._m(Color("#30222a"), 0.48, 0.66),
		"copper": art._m(Color("#c17a48"), 0.32, 0.68, 0.05),
		"gold": art._m(Color("#f8cc83"), 0.28, 0.58, 0.18),
		"hot": art._m(col.lerp(Color("#ffd394"), 0.25), 0.26, 0.22, 1.25),
		"dark": art._m(Color("#170f18"), 0.54, 0.28),
	}


static func _face(art, r: Node3D, p: Vector3, size: float, m: Dictionary) -> void:
	art._ns(r, p, Vector3(size * 0.84, size, size * 0.60), m.iron)
	art._nt(r, p + Vector3(0, 0, size * 0.48), Vector3(size * 0.72, size * 0.88, size * 0.35), m.copper)
	art._ns(r, p + Vector3(0, 0, size * 0.49), Vector3(size * 0.57, size * 0.69, size * 0.19), m.dark)
	for i in range(3):
		art._nb(r, p + Vector3(0, (i - 1) * size * 0.27, size * 0.68),
			Vector3(size * (0.88 - absf(i - 1) * 0.16), size * 0.09, size * 0.08), m.hot)


static func _boots(art, r: Node3D, m: Dictionary, spread: float = 0.17) -> void:
	for side in [-1.0, 1.0]:
		art._nc(r, Vector3(side * spread, 0.33, 0), Vector3(0.11, 0.54, 0.11), m.iron)
		art._nb(r, Vector3(side * spread, 0.09, 0.10), Vector3(0.22, 0.17, 0.40), m.copper)


static func pop_slag_runner(art, r: Node3D, col: Color) -> void:
	var m := _mats(art, col)
	_boots(art, r, m, 0.19)
	art._nk(r, Vector3(0, 0.80, 0), Vector3(0.36, 0.75, 0.30), m.iron, 0.68)
	_face(art, r, Vector3(0, 1.40, 0.02), 0.29, m)
	for side in [-1.0, 1.0]:
		art._ns(r, Vector3(side * 0.40, 1.05, 0), Vector3(0.17, 0.17, 0.19), m.copper)
		art._nc(r, Vector3(side * 0.49, 0.80, 0.06), Vector3(0.10, 0.40, 0.10), m.iron, Vector3(0, 0, side * 0.30))
		art._ns(r, Vector3(side * 0.55, 0.61, 0.08), Vector3(0.11, 0.12, 0.11), m.hot)
		art._nk(r, Vector3(side * 0.16, 1.71, -0.05), Vector3(0.11, 0.33, 0.11), m.copper, 0.10, Vector3(0, 0, -side * 0.4))


static func pop_rivet_sentry(art, r: Node3D, col: Color) -> void:
	var m := _mats(art, col)
	_boots(art, r, m)
	art._nb(r, Vector3(0, 0.86, 0), Vector3(0.55, 0.67, 0.35), m.iron)
	_face(art, r, Vector3(0, 1.40, 0), 0.31, m)
	art._nb(r, Vector3(-0.42, 1.00, 0.03), Vector3(0.24, 0.30, 0.32), m.copper)
	art._nc(r, Vector3(0.45, 1.00, 0.26), Vector3(0.16, 0.82, 0.16), m.copper, Vector3(PI * 0.5, 0, 0))
	art._nt(r, Vector3(0.45, 1.00, 0.64), Vector3(0.20, 0.20, 0.12), m.gold)
	art._ns(r, Vector3(0.45, 1.00, 0.66), Vector3(0.13, 0.13, 0.08), m.hot)
	for y in [0.66, 0.86, 1.06]:
		art._ns(r, Vector3(-0.18, y, 0.19), Vector3(0.055, 0.055, 0.04), m.gold)


static func pop_crucible_crab(art, r: Node3D, col: Color) -> void:
	var m := _mats(art, col)
	art._ns(r, Vector3(0, 0.68, 0), Vector3(0.65, 0.42, 0.48), m.iron)
	art._nt(r, Vector3(0, 0.86, 0), Vector3(0.54, 0.15, 0.42), m.copper, Vector3.ZERO)
	art._ns(r, Vector3(0, 0.89, 0), Vector3(0.44, 0.11, 0.33), m.hot)
	for side in [-1.0, 1.0]:
		for j in range(3):
			art._nc(r, Vector3(side * (0.53 + j * 0.04), 0.34, -0.29 + j * 0.28),
				Vector3(0.09, 0.58, 0.09), m.copper, Vector3(0, 0, side * 0.65))
		art._ns(r, Vector3(side * 0.53, 0.68, 0.40), Vector3(0.24, 0.21, 0.24), m.copper)
		art._nk(r, Vector3(side * 0.58, 0.72, 0.62), Vector3(0.12, 0.33, 0.12), m.gold, 0.1, Vector3(PI * 0.5, 0, 0))


static func pop_bellows_warden(art, r: Node3D, col: Color) -> void:
	var m := _mats(art, col)
	_boots(art, r, m)
	art._nb(r, Vector3(0, 0.86, -0.08), Vector3(0.60, 0.62, 0.49), m.copper)
	for i in range(4):
		art._nb(r, Vector3(0, 0.62 + i * 0.15, -0.29), Vector3(0.67, 0.065, 0.24), m.iron)
	_face(art, r, Vector3(0, 1.42, 0.04), 0.27, m)
	for side in [-1.0, 1.0]:
		art._nc(r, Vector3(side * 0.50, 0.90, 0.05), Vector3(0.13, 0.62, 0.13), m.copper, Vector3(0, 0, side * 0.28))
		art._nk(r, Vector3(side * 0.61, 0.59, 0.05), Vector3(0.18, 0.23, 0.18), m.gold, 0.7)


static func pop_anvil_duelist(art, r: Node3D, col: Color) -> void:
	var m := _mats(art, col)
	_boots(art, r, m, 0.21)
	art._nk(r, Vector3(0, 0.84, 0), Vector3(0.43, 0.76, 0.30), m.iron, 0.74)
	art._nb(r, Vector3(0, 1.07, 0), Vector3(0.91, 0.20, 0.39), m.copper)
	_face(art, r, Vector3(0, 1.44, 0.02), 0.30, m)
	art._nb(r, Vector3(0.59, 1.03, 0.19), Vector3(0.10, 0.55, 0.12), m.copper)
	art._nk(r, Vector3(0.68, 1.46, 0.20), Vector3(0.15, 0.86, 0.08), m.gold, 0.03, Vector3(0, 0, -0.19))
	art._nb(r, Vector3(0.61, 1.12, 0.20), Vector3(0.35, 0.07, 0.14), m.hot)


static func pop_forge_foreman(art, r: Node3D, col: Color) -> void:
	var m := _mats(art, col)
	_boots(art, r, m, 0.24)
	art._nb(r, Vector3(0, 0.87, 0), Vector3(0.80, 0.72, 0.50), m.iron)
	# A master smith's silhouette: furnace heart, twin anvil shoulders and a
	# tall broken-gear halo. These read before the smaller face details at the
	# game's strategy camera distance.
	art._nt(r, Vector3(0, 1.43, -0.34), Vector3(0.72, 0.72, 0.25), m.copper)
	art._nt(r, Vector3(0, 1.43, -0.29), Vector3(0.49, 0.49, 0.18), m.hot)
	for k in range(7):
		var ha: float = -1.15 + float(k) * 0.383
		var spike_h: float = 0.28 + (0.13 if k == 3 else 0.0)
		art._nc(r, Vector3(sin(ha) * 0.68, 1.43 + cos(ha) * 0.68, -0.24),
			Vector3(0.095, spike_h, 0.095), m.gold if k % 2 == 0 else m.copper,
			Vector3(0.0, 0.0, -ha))
	art._ns(r, Vector3(0, 1.00, 0.37), Vector3(0.31, 0.25, 0.13), m.dark)
	for bar_x in [-0.18, 0.0, 0.18]:
		art._nb(r, Vector3(bar_x, 1.00, 0.51), Vector3(0.045, 0.42, 0.045), m.gold)
	art._ns(r, Vector3(0, 0.99, 0.48), Vector3(0.16, 0.14, 0.11), m.hot)
	_face(art, r, Vector3(0, 1.46, 0), 0.37, m)
	for side in [-1.0, 1.0]:
		art._ns(r, Vector3(side * 0.56, 1.16, 0.02), Vector3(0.33, 0.29, 0.40), m.copper)
		art._nb(r, Vector3(side * 0.62, 1.35, -0.02), Vector3(0.37, 0.13, 0.34), m.gold,
			Vector3(0.0, 0.0, -side * 0.22))
		art._nk(r, Vector3(side * 0.76, 1.53, -0.02), Vector3(0.11, 0.28, 0.11), m.iron,
			0.02, Vector3(0.0, 0.0, -side * 0.42))
	art._nc(r, Vector3(0.64, 1.12, 0.18), Vector3(0.07, 1.15, 0.07), m.copper)
	art._nb(r, Vector3(0.64, 1.65, 0.18), Vector3(0.58, 0.28, 0.32), m.gold)
	art._nb(r, Vector3(0.64, 1.65, 0.35), Vector3(0.32, 0.12, 0.05), m.hot)
	# Reverse hammer on the off hand closes the silhouette into a two-handed
	# fighter rather than a small clerk holding one prop.
	art._nc(r, Vector3(-0.54, 1.02, 0.17), Vector3(0.06, 0.96, 0.06), m.copper,
		Vector3(0.0, 0.0, -0.20))
	art._nb(r, Vector3(-0.66, 1.47, 0.17), Vector3(0.50, 0.25, 0.29), m.iron,
		Vector3(0.0, 0.0, 0.12))
	art._nb(r, Vector3(-0.66, 1.47, 0.32), Vector3(0.28, 0.09, 0.05), m.hot,
		Vector3(0.0, 0.0, 0.12))


static func pop_furnace_sovereign(art, r: Node3D, col: Color) -> void:
	var m := _mats(art, col)
	art._nk(r, Vector3(0, 0.56, 0), Vector3(0.79, 0.97, 0.55), m.iron, 0.52)
	art._nt(r, Vector3(0, 0.16, 0), Vector3(0.78, 0.11, 0.56), m.copper, Vector3.ZERO)
	art._nk(r, Vector3(0, 1.14, 0), Vector3(0.54, 0.68, 0.41), m.copper, 0.70)
	# The sovereign is a walking furnace: a tall burner halo, seven crown
	# chimneys, a lit maw and two asymmetric cleaver arms make the arena lord
	# unmistakable against the normal cast.
	art._nt(r, Vector3(0, 1.68, -0.42), Vector3(1.12, 1.12, 0.36), m.copper)
	art._nt(r, Vector3(0, 1.68, -0.35), Vector3(0.86, 0.86, 0.26), m.hot)
	art._ns(r, Vector3(0, 1.68, -0.30), Vector3(0.58, 0.58, 0.18), m.dark)
	for k in range(7):
		var ca: float = -1.28 + float(k) * 0.426
		var crown_h: float = 0.40 + (0.19 if k == 3 else (0.08 if k in [2, 4] else 0.0))
		art._nk(r, Vector3(sin(ca) * 0.82, 1.69 + cos(ca) * 0.82, -0.32),
			Vector3(0.12, crown_h, 0.12), m.gold if k % 2 == 0 else m.copper,
			0.05, Vector3(0.0, 0.0, -ca))
		art._ns(r, Vector3(sin(ca) * 0.88, 1.69 + cos(ca) * 0.88 + crown_h * 0.42, -0.21),
			Vector3(0.085, 0.10, 0.075), m.hot)
	art._ns(r, Vector3(0, 1.08, 0.39), Vector3(0.42, 0.36, 0.16), m.dark)
	art._ns(r, Vector3(0, 1.07, 0.52), Vector3(0.26, 0.24, 0.11), m.hot)
	for tooth_i in range(5):
		var tx: float = float(tooth_i - 2) * 0.13
		art._nb(r, Vector3(tx, 1.31 - absf(tx) * 0.24, 0.55), Vector3(0.055, 0.24, 0.055), m.gold,
			Vector3(0.0, 0.0, -tx * 1.4))
	_face(art, r, Vector3(0, 1.65, 0.04), 0.36, m)
	for side in [-1.0, 1.0]:
		art._ns(r, Vector3(side * 0.64, 1.35, 0), Vector3(0.37, 0.29, 0.43), m.gold)
		art._nc(r, Vector3(side * 0.84, 1.82, -0.12), Vector3(0.16, 0.78, 0.16), m.copper,
			Vector3(0.0, 0.0, -side * 0.20))
		art._nt(r, Vector3(side * 0.84, 2.22, -0.12), Vector3(0.22, 0.22, 0.12), m.gold,
			Vector3(0.0, 0.0, -side * 0.20))
		art._ns(r, Vector3(side * 0.84, 2.23, -0.04), Vector3(0.14, 0.14, 0.10), m.hot)
		for k in range(3):
			art._nk(r, Vector3(side * (0.20 + k * 0.18), 2.02 + k * 0.08, -0.08),
				Vector3(0.10, 0.40 + k * 0.08, 0.10), m.copper, 0.03, Vector3(0, 0, -side * (0.10 + k * 0.13)))
		art._nc(r, Vector3(side * 0.87, 0.92, 0.09), Vector3(0.16, 0.68, 0.16), m.iron,
			Vector3(0.0, 0.0, -side * 0.12))
		art._ns(r, Vector3(side * 0.91, 0.56, 0.16), Vector3(0.23, 0.24, 0.23), m.hot)
		art._nk(r, Vector3(side * 1.01, 0.40, 0.22), Vector3(0.18, 0.58, 0.12), m.gold,
			0.01, Vector3(1.15, 0.0, -side * 0.28))
		art._nb(r, Vector3(side * 1.04, 0.20, 0.39), Vector3(0.20, 0.075, 0.46), m.gold,
			Vector3(-0.38, 0.0, -side * 0.28))
	for k in range(5):
		art._ns(r, Vector3((k - 2) * 0.23, 0.31, 0.50), Vector3(0.085, 0.12, 0.07), m.hot)
