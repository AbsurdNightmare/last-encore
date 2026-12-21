extends RefCounted
## Night V–VI character sculpture bank. Every function only adds MeshInstance3Ds
## to the Rig supplied by diorama.gd, using its shared material/mesh helpers.


static func s(art, r: Node3D, p: Vector3, k: Vector3, m: Material, q: Vector3 = Vector3.ZERO) -> void:
	art._ns(r, p, k, m, q)


static func b(art, r: Node3D, p: Vector3, k: Vector3, m: Material, q: Vector3 = Vector3.ZERO) -> void:
	art._nb(r, p, k, m, q)


static func c(art, r: Node3D, p: Vector3, k: Vector3, m: Material, q: Vector3 = Vector3.ZERO) -> void:
	art._nc(r, p, k, m, q)


static func k(art, r: Node3D, p: Vector3, z: Vector3, m: Material, top: float = 0.2, q: Vector3 = Vector3.ZERO) -> void:
	art._nk(r, p, z, m, top, q)


static func t(art, r: Node3D, p: Vector3, z: Vector3, m: Material, q: Vector3 = Vector3(PI * 0.5, 0.0, 0.0)) -> void:
	art._nt(r, p, z, m, q)


# ===========================================================================
# Night V — mask_jester, ribbon_dancer, fan_duchess, mirror_waiter, champagne_muse
# ===========================================================================

static func pop_mask_jester(art, r: Node3D, col: Color) -> void:
	var gold: Material = art._m(Color("#f0b15a"), 0.34, 0.42, 0.18)
	var blue: Material = art._m(Color("#5ca9db"), 0.35, 0.25, 0.18)
	var vino: Material = art._m(Color("#673557"), 0.55, 0.1, 0.08)
	var ink: Material = art._m(Color("#151021"), 0.7, 0.05)
	var cream: Material = art._m(col.lightened(0.30), 0.4, 0.1, 0.12)
	k(art, r, Vector3(0, 0.72, 0), Vector3(0.34, 0.84, 0.28), vino, 0.38)
	t(art, r, Vector3(0, 1.08, 0), Vector3(0.42, 0.19, 0.35), gold, Vector3.ZERO)
	for i in range(4):
		s(art, r, Vector3(-0.13 + i * 0.085, 0.52 + (i % 2) * 0.14, 0.285), Vector3(0.058, 0.085, 0.06), gold if i % 2 == 0 else cream)
	# Two mismatched faces share one jester crown: a blue laughing mask and a gold weeping one.
	s(art, r, Vector3(-0.195, 1.43, 0.10), Vector3(0.235, 0.30, 0.19), blue, Vector3(0, -0.16, 0.10))
	s(art, r, Vector3(0.20, 1.43, 0.10), Vector3(0.235, 0.30, 0.19), gold, Vector3(0, 0.16, -0.10))
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.09, 1.50, 0.28), Vector3(0.040, 0.065, 0.032), ink)
		b(art, r, Vector3(sx * 0.20, 1.31, 0.265), Vector3(0.115, 0.034, 0.04), art._m(Color("#6e293c"), 0.5, 0.05), Vector3(0, 0, 0.27))
		k(art, r, Vector3(sx * 0.43, 1.93, -0.02), Vector3(0.14, 0.76, 0.14), blue if sx < 0 else gold, 0.08, Vector3(0, 0, -sx * 0.58))
		s(art, r, Vector3(sx * 0.62, 1.74, -0.02), Vector3(0.105, 0.105, 0.105), cream)
		s(art, r, Vector3(sx * 0.48, 0.86, 0.05), Vector3(0.10, 0.19, 0.10), cream, Vector3(0, 0, -sx * 0.45))
	s(art, r, Vector3(0, 1.82, 0), Vector3(0.13, 0.10, 0.13), cream)
	s(art, r, Vector3(0, 1.92, 0), Vector3(0.07, 0.07, 0.07), ink)
	for i in range(5):
		s(art, r, Vector3((i - 2) * 0.11, 0.12 + absf(i - 2) * 0.02, 0.30), Vector3(0.075, 0.085, 0.075), blue if i % 2 == 0 else gold)


static func pop_ribbon_dancer(art, r: Node3D, col: Color) -> void:
	var rose: Material = art._m(Color("#df7d9b"), 0.38, 0.12, 0.26)
	var pale: Material = art._m(Color("#ffd3c0"), 0.36, 0.08, 0.2)
	var ice: Material = art._m(Color("#8bc9ff"), 0.28, 0.22, 0.48)
	var ink: Material = art._m(Color("#2e1b3b"), 0.58, 0.1)
	k(art, r, Vector3(0, 0.74, 0), Vector3(0.26, 0.76, 0.22), rose, 0.5, Vector3(0, 0, 0.12))
	s(art, r, Vector3(0, 1.25, 0.03), Vector3(0.20, 0.23, 0.18), pale)
	s(art, r, Vector3(0, 1.48, 0.02), Vector3(0.17, 0.20, 0.16), pale)
	s(art, r, Vector3(0, 1.68, -0.03), Vector3(0.22, 0.13, 0.21), ink)
	s(art, r, Vector3(0.15, 1.76, -0.02), Vector3(0.10, 0.12, 0.10), rose)
	t(art, r, Vector3(0, 1.33, 0), Vector3(0.23, 0.09, 0.22), ice, Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		c(art, r, Vector3(sx * 0.43, 1.18, 0.04), Vector3(0.065, 0.55, 0.065), pale, Vector3(0, 0, sx * 0.98))
		s(art, r, Vector3(sx * 0.70, 1.23, 0.10), Vector3(0.075, 0.085, 0.075), rose)
		# Wind turns the long ribbons into two tilted orbital trails.
		t(art, r, Vector3(sx * 0.19, 0.94, -0.10), Vector3(0.72, 0.83, 0.15), ice if sx < 0 else rose, Vector3(PI * 0.5, 0.4, sx * 0.42))
		b(art, r, Vector3(sx * 0.64, 0.81, 0.24), Vector3(0.105, 0.86, 0.045), pale, Vector3(0.2, 0, -sx * 0.25))
		b(art, r, Vector3(sx * 0.86, 0.81, -0.15), Vector3(0.08, 0.92, 0.04), rose, Vector3(-0.22, 0.3, sx * 0.28))
	for i in range(4):
		s(art, r, Vector3((i - 1.5) * 0.17, 0.15 + (i % 2) * 0.09, 0.24), Vector3(0.11, 0.15, 0.09), rose if i % 2 == 0 else pale)
		s(art, r, Vector3((i - 1.5) * 0.07, 1.16 + (i % 2) * 0.24, -0.23), Vector3(0.045, 0.045, 0.045), ice)
	b(art, r, Vector3(-0.29, 1.86, 0.10), Vector3(0.16, 0.068, 0.06), ice, Vector3(0, 0, 0.28))


static func pop_fan_duchess(art, r: Node3D, col: Color) -> void:
	var plum: Material = art._m(Color("#592e52"), 0.50, 0.14, 0.12)
	var gold: Material = art._m(Color("#e2ae61"), 0.32, 0.45, 0.20)
	var feather: Material = art._m(Color("#ffe1a3"), 0.32, 0.15, 0.25)
	var lblue: Material = art._m(Color("#92d5f1"), 0.35, 0.15, 0.22)
	var porcelain: Material = art._m(Color("#f4dfce"), 0.42, 0.08, 0.1)
	var ink: Material = art._m(Color("#28182e"), 0.55, 0.05)
	k(art, r, Vector3(0, 0.72, 0), Vector3(0.62, 1.00, 0.42), plum, 0.34)
	t(art, r, Vector3(0, 0.16, 0), Vector3(0.61, 0.1, 0.43), gold, Vector3.ZERO)
	s(art, r, Vector3(0, 1.25, 0), Vector3(0.23, 0.28, 0.20), plum)
	t(art, r, Vector3(0, 1.32, 0), Vector3(0.25, 0.14, 0.24), gold, Vector3.ZERO)
	s(art, r, Vector3(0, 1.55, 0.03), Vector3(0.205, 0.245, 0.18), porcelain)
	# One half of the face stays visible behind a fan of six tall feathers.
	s(art, r, Vector3(-0.07, 1.59, 0.185), Vector3(0.045, 0.058, 0.035), ink)
	s(art, r, Vector3(-0.07, 1.50, 0.185), Vector3(0.065, 0.028, 0.034), art._m(Color("#b85269"), 0.4, 0.1, 0.1))
	s(art, r, Vector3(-0.16, 1.83, -0.03), Vector3(0.21, 0.14, 0.19), ink)
	s(art, r, Vector3(-0.21, 1.92, 0.05), Vector3(0.09, 0.085, 0.09), gold)
	c(art, r, Vector3(0.23, 1.68, -0.10), Vector3(0.025, 1.13, 0.025), gold, Vector3(0, 0, -0.38))
	for i in range(6):
		var a: float = -1.20 + float(i) * 0.35
		var len: float = 0.61 - absf(float(i) - 2.5) * 0.055
		s(art, r, Vector3(-0.02 + sin(a) * len, 1.48 + cos(a) * len, -0.04), Vector3(0.135, len, 0.055), feather if i % 2 == 0 else lblue, Vector3(0, 0.08, -a))
		s(art, r, Vector3(-0.02 + sin(a) * len * 1.29, 1.48 + cos(a) * len * 1.29, 0.02), Vector3(0.065, 0.16, 0.045), gold if i % 2 == 0 else porcelain, Vector3(0, 0.08, -a))
	s(art, r, Vector3(0.0, 1.44, 0.12), Vector3(0.12, 0.14, 0.13), gold)
	c(art, r, Vector3(-0.43, 1.0, 0.05), Vector3(0.11, 0.37, 0.11), porcelain, Vector3(0.15, 0, -0.75))
	s(art, r, Vector3(-0.57, 0.91, 0.22), Vector3(0.13, 0.11, 0.13), porcelain)
	for i in range(3):
		s(art, r, Vector3((i - 1) * 0.23, 0.12, 0.36), Vector3(0.13, 0.08, 0.10), gold)


static func pop_mirror_waiter(art, r: Node3D, col: Color) -> void:
	var cloth: Material = art._m(Color("#241f35"), 0.52, 0.22, 0.06)
	var gray: Material = art._m(Color("#8791a5"), 0.34, 0.42, 0.14)
	var gold: Material = art._m(Color("#e0b26d"), 0.3, 0.55, 0.25)
	var glass: Material = art._m(Color("#9adcf3"), 0.15, 0.35, 0.65)
	var skin: Material = art._m(Color("#d8c1b6"), 0.5, 0.08, 0.08)
	var ink: Material = art._m(Color("#12111d"), 0.55, 0.08)
	b(art, r, Vector3(0, 0.78, 0), Vector3(0.36, 0.88, 0.25), cloth)
	b(art, r, Vector3(0, 0.88, 0.145), Vector3(0.10, 0.64, 0.045), gray)
	k(art, r, Vector3(0, 1.20, 0), Vector3(0.31, 0.18, 0.26), gray, 0.58)
	s(art, r, Vector3(0, 1.49, 0.0), Vector3(0.22, 0.25, 0.19), skin)
	s(art, r, Vector3(0, 1.68, -0.02), Vector3(0.25, 0.13, 0.22), ink)
	s(art, r, Vector3(0, 1.79, 0.05), Vector3(0.065, 0.075, 0.065), gold)
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.085, 1.51, 0.17), Vector3(0.04, 0.052, 0.035), ink)
		c(art, r, Vector3(sx * 0.16, 0.34, 0.02), Vector3(0.105, 0.62, 0.105), cloth, Vector3(0, 0, sx * 0.04))
		b(art, r, Vector3(sx * 0.19, 0.04, 0.12), Vector3(0.19, 0.09, 0.33), ink)
		# White gloves, one sustaining the tray, one bracing the hand mirror.
		s(art, r, Vector3(sx * 0.47, 1.0, 0.13), Vector3(0.115, 0.11, 0.105), skin)
	# Tray, cup, cloth: a crisp silhouette on the left.
	s(art, r, Vector3(-0.42, 1.19, 0.0), Vector3(0.29, 0.09, 0.225), gray)
	t(art, r, Vector3(-0.42, 1.25, 0.0), Vector3(0.27, 0.06, 0.22), gold, Vector3.ZERO)
	k(art, r, Vector3(-0.47, 1.36, 0.01), Vector3(0.085, 0.21, 0.085), glass, 0.72)
	c(art, r, Vector3(-0.36, 1.22, -0.02), Vector3(0.012, 0.11, 0.012), gold)
	# The polished hand mirror is deliberately a real forward-facing shield.
	t(art, r, Vector3(0.46, 1.10, 0.34), Vector3(0.38, 0.46, 0.20), gold, Vector3(PI * 0.5, 0.16, 0))
	c(art, r, Vector3(0.46, 1.10, 0.345), Vector3(0.365, 0.06, 0.43), glass, Vector3(PI * 0.5, 0.16, 0))
	t(art, r, Vector3(0.46, 1.10, 0.36), Vector3(0.25, 0.32, 0.20), art._m(Color("#d4f7ff"), 0.18, 0.22, 0.85), Vector3(PI * 0.5, 0.16, 0))
	c(art, r, Vector3(0.42, 0.72, 0.22), Vector3(0.04, 0.32, 0.04), gold, Vector3(-0.25, 0, 0.10))
	b(art, r, Vector3(0.46, 1.02, 0.37), Vector3(0.03, 0.61, 0.032), art._m(Color("#f0fbff"), 0.2, 0.2, 0.7), Vector3(0, 0.16, -0.47))


static func pop_champagne_muse(art, r: Node3D, col: Color) -> void:
	var fizz: Material = art._m(Color("#f8d98d"), 0.32, 0.40, 0.22)
	var cream: Material = art._m(Color("#fff1c8"), 0.42, 0.14, 0.2)
	var rosegold: Material = art._m(Color("#e6a28d"), 0.35, 0.38, 0.24)
	var glass: Material = art._m(Color("#b9eef0"), 0.15, 0.32, 0.5)
	var ink: Material = art._m(Color("#34202c"), 0.5, 0.08)
	# A three-tier fountain skirt: the fluted gown is also a fountain basin.
	k(art, r, Vector3(0, 0.34, 0), Vector3(0.66, 0.58, 0.46), rosegold, 0.71)
	t(art, r, Vector3(0, 0.62, 0), Vector3(0.60, 0.13, 0.42), cream, Vector3.ZERO)
	k(art, r, Vector3(0, 0.78, 0), Vector3(0.48, 0.55, 0.34), fizz, 0.66)
	t(art, r, Vector3(0, 1.00, 0), Vector3(0.45, 0.10, 0.32), cream, Vector3.ZERO)
	k(art, r, Vector3(0, 1.17, 0), Vector3(0.33, 0.47, 0.26), rosegold, 0.58)
	s(art, r, Vector3(0, 1.40, 0.02), Vector3(0.21, 0.24, 0.18), cream)
	s(art, r, Vector3(0, 1.62, 0.03), Vector3(0.18, 0.21, 0.16), art._m(Color("#ecd0b7"), 0.44, 0.08))
	s(art, r, Vector3(0, 1.82, -0.02), Vector3(0.22, 0.16, 0.20), fizz)
	s(art, r, Vector3(0.0, 1.93, 0.10), Vector3(0.07, 0.08, 0.07), glass)
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.07, 1.64, 0.165), Vector3(0.036, 0.048, 0.03), ink)
		c(art, r, Vector3(sx * 0.36, 1.25, 0.05), Vector3(0.065, 0.46, 0.065), cream, Vector3(0, 0, sx * 0.96))
		s(art, r, Vector3(sx * 0.60, 1.33, 0.12), Vector3(0.085, 0.09, 0.08), cream)
	# A tower of coupe glasses rises behind the right shoulder.
	for row in range(3):
		for j in range(3 - row):
			var px: float = 0.30 + j * 0.20 + row * 0.09
			var py: float = 0.77 + row * 0.22
			c(art, r, Vector3(px, py - 0.11, -0.20), Vector3(0.036, 0.23, 0.036), fizz)
			k(art, r, Vector3(px, py + 0.03, -0.20), Vector3(0.145, 0.115, 0.145), glass, 0.85)
			s(art, r, Vector3(px, py + 0.05, -0.20), Vector3(0.105, 0.035, 0.105), cream)
	# Arcing champagne spray and loose pearls become the floating hem ornaments.
	for i in range(7):
		var u: float = float(i) / 6.0
		s(art, r, Vector3(-0.57 + u * 1.14, 1.05 + sin(u * PI) * 0.55, -0.12 - 0.14 * sin(u * PI)), Vector3(0.042, 0.048, 0.042), cream if i % 2 == 0 else fizz)
	for i in range(4):
		s(art, r, Vector3(-0.30 + i * 0.19, 0.44 + (i % 2) * 0.10, 0.37), Vector3(0.045, 0.06, 0.045), glass)


# ===========================================================================
# Night VI — briar_ravager, moth_puppet, dew_archer, bellflower_watcher, wisteria_maid
# ===========================================================================

static func pop_briar_ravager(art, r: Node3D, col: Color) -> void:
	var bark: Material = art._m(Color("#354a35"), 0.62, 0.05, 0.06)
	var leaf: Material = art._m(Color("#6fa36a"), 0.48, 0.08, 0.14)
	var thorn: Material = art._m(Color("#b5d685"), 0.32, 0.18, 0.22)
	var bud: Material = art._m(Color("#ee86aa"), 0.38, 0.10, 0.25)
	var wine: Material = art._m(Color("#5b3547"), 0.55, 0.08)
	s(art, r, Vector3(0, 0.77, 0), Vector3(0.48, 0.55, 0.38), bark)
	k(art, r, Vector3(0, 0.27, 0), Vector3(0.43, 0.36, 0.34), leaf, 0.52)
	s(art, r, Vector3(0, 1.32, 0.02), Vector3(0.29, 0.30, 0.25), leaf)
	s(art, r, Vector3(0, 1.31, 0.22), Vector3(0.21, 0.23, 0.135), _wood_face(art))
	t(art, r, Vector3(0, 1.63, 0.0), Vector3(0.36, 0.37, 0.27), thorn, Vector3(PI * 0.5, 0, 0))
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		var px: float = cos(a) * 0.38
		var py: float = 1.63 + sin(a) * 0.33
		k(art, r, Vector3(px, py, 0.0), Vector3(0.10, 0.43, 0.10), leaf if i % 2 == 0 else thorn, 0.06, Vector3(0, 0, a - PI * 0.5))
		s(art, r, Vector3(cos(a) * 0.55, 1.63 + sin(a) * 0.48, 0.02), Vector3(0.085, 0.085, 0.085), bud if i % 2 == 0 else wine)
		s(art, r, Vector3(cos(a) * 0.70, 1.63 + sin(a) * 0.62, 0.03), Vector3(0.11, 0.10, 0.08), bud)
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.075, 1.34, 0.32), Vector3(0.036, 0.05, 0.03), art._m(Color("#f5e3a2"), 0.3, 0.1, 0.85))
		c(art, r, Vector3(sx * 0.53, 0.91, 0.06), Vector3(0.15, 0.62, 0.15), bark, Vector3(0, 0, -sx * 0.63))
		s(art, r, Vector3(sx * 0.72, 0.63, 0.20), Vector3(0.27, 0.28, 0.25), bud)
		for q in range(3):
			s(art, r, Vector3(sx * 0.70, 0.23 + q * 0.11, 0.11), Vector3(0.24, 0.10, 0.19), leaf, Vector3(0, 0, -sx * (0.55 - q * 0.35)))
		# Coiling briars rise around both shoulders.
		t(art, r, Vector3(sx * 0.40, 1.14, 0.02), Vector3(0.27, 0.36, 0.18), wine, Vector3(PI * 0.5, 0, sx * 0.52))
		k(art, r, Vector3(sx * 0.42, 1.50, 0.02), Vector3(0.065, 0.43, 0.065), thorn, 0.05, Vector3(0, 0, -sx * 0.38))
	b(art, r, Vector3(0, 0.89, 0.37), Vector3(0.09, 0.45, 0.06), bark, Vector3(0, 0, 0.16))
	s(art, r, Vector3(0, 0.78, 0.42), Vector3(0.12, 0.12, 0.08), bud)


static func _wood_face(art) -> Material:
	return art._m(Color("#c4a68b"), 0.58, 0.08, 0.06)


static func pop_moth_puppet(art, r: Node3D, col: Color) -> void:
	var moon: Material = art._m(Color("#f6e6a3"), 0.30, 0.16, 0.35)
	var cream: Material = art._m(Color("#fff3cb"), 0.4, 0.08, 0.25)
	var wing: Material = art._m(Color("#b1be74"), 0.48, 0.08, 0.18)
	var rose: Material = art._m(Color("#de96af"), 0.45, 0.08, 0.18)
	var body: Material = art._m(Color("#303b38"), 0.55, 0.12, 0.04)
	var ink: Material = art._m(Color("#12201e"), 0.58, 0.08)
	c(art, r, Vector3(0, 0.83, 0), Vector3(0.17, 0.92, 0.17), body)
	s(art, r, Vector3(0, 0.96, 0.04), Vector3(0.20, 0.25, 0.17), cream)
	s(art, r, Vector3(0, 1.36, 0.03), Vector3(0.19, 0.22, 0.17), cream)
	s(art, r, Vector3(0, 1.58, 0.02), Vector3(0.165, 0.18, 0.15), moon)
	for sx in [-1.0, 1.0]:
		# Four real planar wing plates, each tilted back with a moon-eye marking.
		s(art, r, Vector3(sx * 0.55, 1.38, -0.17), Vector3(0.57, 0.49, 0.08), wing, Vector3(0.1, sx * 0.30, sx * 0.30))
		s(art, r, Vector3(sx * 0.38, 0.77, -0.16), Vector3(0.29, 0.36, 0.065), rose, Vector3(0.12, sx * 0.26, -sx * 0.26))
		t(art, r, Vector3(sx * 0.61, 1.43, 0.0), Vector3(0.23, 0.23, 0.14), moon, Vector3(1.25, sx * 0.3, 0))
		s(art, r, Vector3(sx * 0.61, 1.43, 0.02), Vector3(0.085, 0.10, 0.055), ink)
		s(art, r, Vector3(sx * 0.075, 1.61, 0.15), Vector3(0.042, 0.058, 0.03), ink)
		k(art, r, Vector3(sx * 0.15, 1.90, 0.0), Vector3(0.035, 0.48, 0.035), moon, 0.06, Vector3(0, 0, -sx * 0.44))
		s(art, r, Vector3(sx * 0.26, 2.08, 0.0), Vector3(0.075, 0.075, 0.075), moon)
		c(art, r, Vector3(sx * 0.14, 1.13, 0.04), Vector3(0.045, 0.43, 0.045), cream, Vector3(0, 0, -sx * 1.0))
		s(art, r, Vector3(sx * 0.38, 1.22, 0.15), Vector3(0.08, 0.09, 0.08), rose)
		c(art, r, Vector3(sx * 0.19, 0.29, 0), Vector3(0.06, 0.46, 0.06), body, Vector3(0, 0, sx * 0.08))
		s(art, r, Vector3(sx * 0.22, 0.06, 0.07), Vector3(0.12, 0.07, 0.20), ink)
	for i in range(5):
		s(art, r, Vector3((i - 2) * 0.095, 0.64, 0.139), Vector3(0.07, 0.085, 0.065), moon if i % 2 == 0 else rose)


static func pop_dew_archer(art, r: Node3D, col: Color) -> void:
	var leaf: Material = art._m(Color("#5a9c72"), 0.46, 0.1, 0.14)
	var dark: Material = art._m(Color("#263f39"), 0.55, 0.12, 0.05)
	var lime: Material = art._m(Color("#c7e884"), 0.32, 0.16, 0.34)
	var dew: Material = art._m(Color("#a4ecff"), 0.15, 0.35, 0.75)
	var rose: Material = art._m(Color("#e59ab0"), 0.4, 0.1, 0.2)
	var skin: Material = art._m(Color("#e1cfb1"), 0.46, 0.08, 0.1)
	k(art, r, Vector3(0, 0.67, 0), Vector3(0.35, 1.12, 0.27), leaf, 0.35)
	s(art, r, Vector3(0, 1.24, 0.01), Vector3(0.23, 0.28, 0.19), skin)
	s(art, r, Vector3(0, 1.64, -0.02), Vector3(0.27, 0.20, 0.24), leaf, Vector3(0, 0, 0.12))
	s(art, r, Vector3(-0.02, 1.73, 0.03), Vector3(0.16, 0.20, 0.16), dark)
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.085, 1.39, 0.18), Vector3(0.039, 0.055, 0.032), dark)
		s(art, r, Vector3(sx * 0.22, 1.65, -0.01), Vector3(0.12, 0.29, 0.075), leaf, Vector3(0, 0, -sx * 0.76))
		c(art, r, Vector3(sx * 0.35, 1.13, 0.06), Vector3(0.07, 0.46, 0.07), skin, Vector3(0, 0, sx * 0.98))
		s(art, r, Vector3(sx * 0.56, 1.12, 0.11), Vector3(0.085, 0.09, 0.085), leaf)
		c(art, r, Vector3(sx * 0.17, 0.28, 0.02), Vector3(0.08, 0.46, 0.08), dark, Vector3(0, 0, sx * 0.11))
		s(art, r, Vector3(sx * 0.20, 0.05, 0.12), Vector3(0.17, 0.085, 0.27), leaf)
		# Three dew pearls hang at each side of the mantle.
		for i in range(3):
			s(art, r, Vector3(sx * (0.21 + i * 0.085), 1.07 - i * 0.07, 0.24), Vector3(0.05, 0.065, 0.05), dew)
	# Yew bow: a tall torus arc with a fine taut string and a nocked arrow.
	t(art, r, Vector3(0.60, 1.13, 0.09), Vector3(0.32, 0.70, 0.16), lime, Vector3(PI * 0.5, 0.08, 0.08))
	b(art, r, Vector3(0.60, 1.13, 0.09), Vector3(0.018, 1.21, 0.018), dew, Vector3(0, 0, 0.08))
	c(art, r, Vector3(0.51, 1.16, 0.14), Vector3(0.024, 1.12, 0.024), rose, Vector3(0, 0, PI * 0.5 + 0.08))
	k(art, r, Vector3(0.99, 1.16, 0.14), Vector3(0.09, 0.22, 0.09), dew, 0.06, Vector3(0, 0, -PI * 0.5))
	for i in range(4):
		s(art, r, Vector3(-0.24 + i * 0.12, 0.27 + (i % 2) * 0.16, 0.29), Vector3(0.10, 0.12, 0.075), leaf if i % 2 == 0 else rose)
	s(art, r, Vector3(-0.27, 1.52, 0.08), Vector3(0.075, 0.085, 0.075), dew)
	s(art, r, Vector3(0.27, 1.60, 0.08), Vector3(0.075, 0.085, 0.075), dew)


static func pop_bellflower_watcher(art, r: Node3D, col: Color) -> void:
	var bell: Material = art._m(Color("#b5d9db"), 0.36, 0.16, 0.22)
	var violet: Material = art._m(Color("#9571bf"), 0.4, 0.15, 0.18)
	var leaf: Material = art._m(Color("#436f55"), 0.5, 0.1, 0.10)
	var cream: Material = art._m(Color("#f2e2b5"), 0.42, 0.08, 0.16)
	var gold: Material = art._m(Color("#e8c36c"), 0.28, 0.40, 0.42)
	var ink: Material = art._m(Color("#172326"), 0.6, 0.05)
	k(art, r, Vector3(0, 0.76, 0), Vector3(0.36, 1.02, 0.27), leaf, 0.36)
	for i in range(5):
		s(art, r, Vector3((i - 2) * 0.16, 0.16 + absf(i - 2) * 0.025, 0.27), Vector3(0.13, 0.21, 0.10), leaf if i % 2 == 0 else violet, Vector3(0, 0, (i - 2) * -0.16))
	s(art, r, Vector3(0, 1.28, 0.02), Vector3(0.22, 0.25, 0.20), ink)
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.085, 1.30, 0.20), Vector3(0.044, 0.063, 0.035), gold)
		c(art, r, Vector3(sx * 0.37, 1.03, 0.05), Vector3(0.065, 0.48, 0.065), leaf, Vector3(0, 0, -sx * 0.80))
		s(art, r, Vector3(sx * 0.52, 1.22, 0.14), Vector3(0.10, 0.115, 0.09), cream)
		c(art, r, Vector3(sx * 0.15, 0.27, 0.03), Vector3(0.065, 0.41, 0.065), ink, Vector3(0, 0, sx * 0.08))
	# A five-petal bellflower bonnet; the clapper doubles as the creature's third eye.
	for i in range(5):
		var a: float = TAU * float(i) / 5.0
		s(art, r, Vector3(cos(a) * 0.31, 1.69 + sin(a) * 0.22, -0.02), Vector3(0.22, 0.30, 0.18), violet if i % 2 == 0 else bell, Vector3(0, 0, a - PI * 0.5))
	t(art, r, Vector3(0, 1.66, 0), Vector3(0.37, 0.37, 0.27), gold, Vector3.ZERO)
	k(art, r, Vector3(0, 1.95, 0), Vector3(0.35, 0.46, 0.29), bell, 0.12)
	s(art, r, Vector3(0, 2.23, 0), Vector3(0.085, 0.095, 0.085), gold)
	s(art, r, Vector3(0, 2.44, 0.01), Vector3(0.055, 0.075, 0.055), violet)
	c(art, r, Vector3(0, 2.25, 0.19), Vector3(0.022, 0.39, 0.022), gold)
	s(art, r, Vector3(0, 2.05, 0.205), Vector3(0.095, 0.11, 0.07), _bell_light(art))
	for i in range(3):
		s(art, r, Vector3(-0.20 + i * 0.20, 0.72 + (i % 2) * 0.22, 0.285), Vector3(0.06, 0.075, 0.055), cream)


static func _bell_light(art) -> Material:
	return art._m(Color("#fff3b7"), 0.25, 0.1, 0.95)


static func pop_wisteria_maid(art, r: Node3D, col: Color) -> void:
	var vine: Material = art._m(Color("#547755"), 0.55, 0.08, 0.08)
	var lilac: Material = art._m(Color("#a791d0"), 0.42, 0.1, 0.22)
	var blossom: Material = art._m(Color("#d9c5ee"), 0.36, 0.12, 0.26)
	var cream: Material = art._m(Color("#f0ddc1"), 0.44, 0.08, 0.12)
	var gold: Material = art._m(Color("#e2c57b"), 0.3, 0.38, 0.22)
	var ink: Material = art._m(Color("#1a2426"), 0.55, 0.06)
	k(art, r, Vector3(0, 0.62, 0), Vector3(0.42, 0.99, 0.31), vine, 0.34)
	k(art, r, Vector3(0, 0.58, 0.15), Vector3(0.26, 0.77, 0.16), cream, 0.58)
	t(art, r, Vector3(0, 1.06, 0), Vector3(0.29, 0.10, 0.24), lilac, Vector3.ZERO)
	s(art, r, Vector3(0, 1.37, 0.02), Vector3(0.205, 0.25, 0.18), cream)
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.08, 1.40, 0.17), Vector3(0.038, 0.05, 0.03), ink)
		c(art, r, Vector3(sx * 0.35, 0.98, 0.09), Vector3(0.07, 0.48, 0.07), cream, Vector3(0, 0, -sx * 0.86))
		s(art, r, Vector3(sx * 0.51, 1.12, 0.20), Vector3(0.09, 0.10, 0.085), blossom)
		c(art, r, Vector3(sx * 0.16, 0.24, 0.03), Vector3(0.07, 0.38, 0.07), ink, Vector3(0, 0, sx * 0.07))
		s(art, r, Vector3(sx * 0.19, 0.05, 0.13), Vector3(0.16, 0.08, 0.25), gold)
		# Heavy lilac tassels cascade over the brim, shoulder and apron.
		for j in range(4):
			c(art, r, Vector3(sx * (0.46 + j * 0.06), 1.54 - j * 0.08, -0.02 + j * 0.08), Vector3(0.075 - j * 0.01, 0.52, 0.075), lilac if j % 2 == 0 else blossom, Vector3(-0.10 + j * 0.11, 0, sx * (0.15 + j * 0.05)))
			s(art, r, Vector3(sx * (0.49 + j * 0.07), 1.24 - j * 0.09, 0.02 + j * 0.09), Vector3(0.105, 0.125, 0.10), blossom if j % 2 == 0 else lilac)
		for j in range(2):
			s(art, r, Vector3(sx * (0.17 + j * 0.10), 0.94 - j * 0.18, 0.25), Vector3(0.09, 0.12, 0.075), lilac)
	s(art, r, Vector3(0, 1.71, 0), Vector3(0.44, 0.10, 0.35), cream)
	t(art, r, Vector3(0, 1.73, 0), Vector3(0.42, 0.42, 0.32), gold, Vector3.ZERO)
	k(art, r, Vector3(0, 1.96, 0), Vector3(0.29, 0.27, 0.24), lilac, 0.58)
	s(art, r, Vector3(0, 2.16, 0), Vector3(0.10, 0.12, 0.10), gold)
	# Leafy sprigs and two wind chimes give the silhouette an unmistakable garden maid.
	for i in range(3):
		s(art, r, Vector3(-0.27 + i * 0.27, 1.91 + (i % 2) * 0.08, 0.14), Vector3(0.11, 0.16, 0.075), vine, Vector3(0, 0, (i - 1) * 0.55))
	c(art, r, Vector3(0.61, 1.69, 0.20), Vector3(0.018, 0.32, 0.018), gold)
	s(art, r, Vector3(0.61, 1.47, 0.20), Vector3(0.08, 0.11, 0.08), blossom)
	c(art, r, Vector3(-0.63, 1.62, 0.18), Vector3(0.018, 0.30, 0.018), gold)
	s(art, r, Vector3(-0.63, 1.42, 0.18), Vector3(0.075, 0.10, 0.075), gold)


# ===========================================================================
# Six headline hosts
# ===========================================================================

static func pop_blind_piper(art, r: Node3D, col: Color) -> void:
	var shell: Material = art._m(Color("#d5a287"), 0.42, 0.22, 0.14)
	var pearl: Material = art._m(Color("#f7dfc2"), 0.32, 0.25, 0.2)
	var coat: Material = art._m(Color("#253b50"), 0.58, 0.14, 0.07)
	var trim: Material = art._m(Color("#d7aa61"), 0.34, 0.55, 0.22)
	var brass: Material = art._m(Color("#e4bd73"), 0.28, 0.68, 0.26)
	var bandage: Material = art._m(Color("#e6e2d1"), 0.6, 0.05, 0.13)
	var abyss: Material = art._m(Color("#152537"), 0.7, 0.05)
	var glow: Material = art._m(col.lightened(0.35), 0.22, 0.1, 0.9)
	k(art, r, Vector3(0, 0.74, 0), Vector3(0.62, 1.42, 0.45), coat, 0.43)
	s(art, r, Vector3(0, 1.38, 0), Vector3(0.37, 0.34, 0.30), coat)
	t(art, r, Vector3(0, 1.56, 0), Vector3(0.38, 0.16, 0.31), trim, Vector3.ZERO)
	s(art, r, Vector3(0, 1.82, 0.03), Vector3(0.36, 0.39, 0.32), shell)
	for i in range(3):
		t(art, r, Vector3(0, 1.91 + i * 0.04, -0.24 + i * 0.04), Vector3(0.30 - i * 0.06, 0.32 - i * 0.06, 0.20), pearl if i % 2 == 0 else shell, Vector3(PI * 0.5, 0, 0))
	# A pale blindfold crosses the shell face; a hot blue drop leaks below it.
	b(art, r, Vector3(0, 1.89, 0.32), Vector3(0.68, 0.13, 0.12), bandage, Vector3(0, 0, 0.09))
	s(art, r, Vector3(0.10, 1.76, 0.335), Vector3(0.045, 0.065, 0.045), glow)
	_nk_art(art, r, Vector3(-0.27, 1.42, 0.38), Vector3(0.16, 0.56, 0.19), brass, 0.28, Vector3(0.5, 0, 0.2))
	c(art, r, Vector3(-0.24, 1.20, 0.68), Vector3(0.14, 0.81, 0.14), brass, Vector3(1.15, 0.10, 0.2))
	_nk_art(art, r, Vector3(-0.21, 1.03, 1.12), Vector3(0.25, 0.36, 0.25), brass, 0.28, Vector3(1.15, 0.10, 0.2))
	t(art, r, Vector3(-0.20, 1.02, 1.31), Vector3(0.23, 0.23, 0.15), glow, Vector3(1.15, 0.10, 0.2))
	for i in range(5):
		s(art, r, Vector3(-0.16, 1.30 + i * 0.085, 0.68 + i * 0.095), Vector3(0.045, 0.045, 0.045), glow)
	for sx in [-1.0, 1.0]:
		c(art, r, Vector3(sx * 0.67, 1.13, 0.12), Vector3(0.13, 0.77, 0.13), coat, Vector3(0.18, 0, -sx * 0.83))
		s(art, r, Vector3(sx * 0.98, 1.20, 0.28), Vector3(0.16, 0.18, 0.16), pearl)
		s(art, r, Vector3(sx * 0.98, 1.20, 0.40), Vector3(0.04, 0.055, 0.04), glow)
		for j in range(3):
			c(art, r, Vector3(sx * (0.34 + j * 0.065), 0.28 - j * 0.02, 0.13 + j * 0.10), Vector3(0.055, 0.20, 0.055), glow)
			s(art, r, Vector3(sx * (0.34 + j * 0.065), 0.61 - j * 0.04, 0.15 + j * 0.10), Vector3(0.085, 0.08, 0.085), glow)
		s(art, r, Vector3(sx * 0.27, 0.04, 0.18), Vector3(0.24, 0.12, 0.36), abyss)
	_nk_art(art, r, Vector3(0, 2.26, -0.02), Vector3(0.42, 0.35, 0.35), coat, 0.34)
	_nk_art(art, r, Vector3(0.13, 2.52, -0.02), Vector3(0.28, 0.20, 0.26), coat, 0.30, Vector3(0, 0, -0.25))
	s(art, r, Vector3(-0.04, 2.37, 0.31), Vector3(0.095, 0.11, 0.075), glow)
	b(art, r, Vector3(0, 0.92, 0.46), Vector3(0.10, 1.02, 0.06), trim)
	t(art, r, Vector3(0, 0.30, 0.0), Vector3(0.57, 0.12, 0.43), abyss, Vector3.ZERO)


static func _nk_art(art, r: Node3D, p: Vector3, z: Vector3, m: Material, top: float, q: Vector3 = Vector3.ZERO) -> void:
	art._nk(r, p, z, m, top, q)


static func pop_drowned_diva(art, r: Node3D, col: Color) -> void:
	var wave1: Material = art._m(Color("#236078"), 0.42, 0.22, 0.16)
	var wave2: Material = art._m(Color("#3b95a3"), 0.35, 0.26, 0.18)
	var foam: Material = art._m(Color("#a9eee4"), 0.26, 0.22, 0.35)
	var coral: Material = art._m(Color("#eb8871"), 0.38, 0.16, 0.24)
	var pearl: Material = art._m(Color("#ffe6cc"), 0.26, 0.28, 0.28)
	var skin: Material = art._m(Color("#d4cdd4"), 0.42, 0.12, 0.08)
	var hair: Material = art._m(Color("#0e2c3c"), 0.5, 0.15, 0.05)
	var gold: Material = art._m(Color("#e9bd76"), 0.3, 0.58, 0.28)
	# A tidal ball gown: overlapping scalloped paddles fan out like a shoal of fins.
	k(art, r, Vector3(0, 0.55, 0), Vector3(0.79, 1.38, 0.55), wave1, 0.42)
	for i in range(7):
		var a: float = -1.05 + i * 0.35
		s(art, r, Vector3(sin(a) * 0.66, 0.68 - absf(sin(a)) * 0.19, 0.27 + 0.24 * cos(a)), Vector3(0.30, 0.65, 0.12), wave2 if i % 2 == 0 else foam, Vector3(0.25, 0, -a * 0.48))
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.73, 0.77, -0.08), Vector3(0.47, 0.69, 0.09), foam if sx < 0 else wave2, Vector3(0.05, 0, sx * 0.48))
		t(art, r, Vector3(sx * 0.87, 0.93, -0.08), Vector3(0.30, 0.40, 0.15), coral, Vector3(1.3, 0, sx * 0.28))
		c(art, r, Vector3(sx * 0.56, 1.54, 0.03), Vector3(0.085, 0.67, 0.085), skin, Vector3(0, 0, sx * 1.08))
		s(art, r, Vector3(sx * 0.89, 1.63, 0.15), Vector3(0.13, 0.15, 0.12), skin)
		for j in range(3):
			b(art, r, Vector3(sx * (0.25 + j * 0.055), 1.76 - j * 0.05, 0.30), Vector3(0.105, 0.46, 0.085), coral if sx > 0 else foam, Vector3(0, 0, -sx * (0.32 + j * 0.18)))
			s(art, r, Vector3(sx * (0.40 + j * 0.06), 1.57 - j * 0.06, 0.18), Vector3(0.065, 0.07, 0.065), pearl)
		for j in range(4):
			s(art, r, Vector3(sx * (0.16 + j * 0.10), 1.12 - j * 0.08, 0.37), Vector3(0.07, 0.075, 0.07), pearl)
		c(art, r, Vector3(sx * 0.25, 0.31, 0.19), Vector3(0.07, 0.35, 0.07), foam)
		s(art, r, Vector3(sx * 0.27, 0.10, 0.32), Vector3(0.11, 0.10, 0.17), foam)
	t(art, r, Vector3(0, 1.31, 0), Vector3(0.49, 0.19, 0.38), gold, Vector3.ZERO)
	k(art, r, Vector3(0, 1.57, 0), Vector3(0.37, 0.60, 0.28), wave2, 0.60)
	s(art, r, Vector3(0, 1.92, 0), Vector3(0.27, 0.22, 0.24), skin)
	s(art, r, Vector3(0, 2.27, 0.03), Vector3(0.25, 0.32, 0.23), skin)
	s(art, r, Vector3(0, 2.40, -0.10), Vector3(0.34, 0.42, 0.24), hair)
	s(art, r, Vector3(-0.08, 2.26, 0.215), Vector3(0.045, 0.055, 0.035), _diva_eye(art))
	s(art, r, Vector3(0.09, 2.26, 0.215), Vector3(0.045, 0.055, 0.035), _diva_eye(art))
	s(art, r, Vector3(0, 2.10, 0.24), Vector3(0.085, 0.035, 0.045), coral)
	# Coral crown: five branches of different heights and one pearlescent heart.
	t(art, r, Vector3(0, 2.52, -0.03), Vector3(0.34, 0.42, 0.26), gold, Vector3.ZERO)
	for i in range(5):
		var a: float = float(i) * TAU / 5.0 + 0.25
		var h: float = 0.39 + (i % 3) * 0.11
		c(art, r, Vector3(cos(a) * 0.25, 2.76 + h * 0.4, -0.04 + sin(a) * 0.16), Vector3(0.075, h, 0.075), gold if i % 2 == 0 else coral, Vector3(0.18 * sin(a), 0, 0.25 * cos(a)))
		s(art, r, Vector3(cos(a) * 0.34, 2.79 + h * 0.9, -0.04 + sin(a) * 0.18), Vector3(0.095, 0.11, 0.09), pearl)
	s(art, r, Vector3(0, 2.63, 0.20), Vector3(0.10, 0.14, 0.09), pearl)
	for i in range(3):
		s(art, r, Vector3(-0.13 + i * 0.13, 0.59, 0.49), Vector3(0.07, 0.085, 0.065), foam)
		s(art, r, Vector3(-0.76 + i * 0.16, 0.38 + (i % 2) * 0.13, 0.28), Vector3(0.06, 0.07, 0.06), foam)


static func _diva_eye(art) -> Material:
	return art._m(Color("#66e1e8"), 0.22, 0.1, 0.95)


static func pop_twin_mask_host(art, r: Node3D, col: Color) -> void:
	var coat: Material = art._m(Color("#211b31"), 0.56, 0.18, 0.05)
	var lapel: Material = art._m(Color("#b35166"), 0.45, 0.14, 0.16)
	var gold: Material = art._m(Color("#e5ad60"), 0.32, 0.48, 0.22)
	var maskA: Material = art._m(Color("#ffe2b0"), 0.35, 0.15, 0.15)
	var maskB: Material = art._m(Color("#8ac7e4"), 0.35, 0.18, 0.18)
	var ink: Material = art._m(Color("#181220"), 0.68, 0.05)
	var silver: Material = art._m(Color("#d6d3dd"), 0.3, 0.5, 0.22)
	k(art, r, Vector3(0, 0.82, 0), Vector3(0.58, 1.50, 0.42), coat, 0.41)
	for sx in [-1.0, 1.0]:
		b(art, r, Vector3(sx * 0.24, 0.95, 0.26), Vector3(0.30, 0.95, 0.14), lapel, Vector3(0, 0, sx * 0.33))
		c(art, r, Vector3(sx * 0.22, 0.34, 0.08), Vector3(0.13, 0.62, 0.13), coat, Vector3(0, 0, sx * 0.13))
		s(art, r, Vector3(sx * 0.26, 0.05, 0.22), Vector3(0.22, 0.115, 0.39), ink)
		# Forked tailcoats trail behind the legs like two dark pennants.
		k(art, r, Vector3(sx * 0.54, 0.48, -0.27), Vector3(0.30, 0.81, 0.16), coat, 0.30, Vector3(-0.18, 0, sx * 0.31))
		c(art, r, Vector3(sx * 0.62, 1.22, 0.10), Vector3(0.12, 0.78, 0.12), coat, Vector3(0.15, 0, -sx * 0.89))
		s(art, r, Vector3(sx * 0.93, 1.26, 0.24), Vector3(0.15, 0.15, 0.14), silver)
		# Suspension threads disappear upward into the flies.
		c(art, r, Vector3(sx * 0.40, 2.14, -0.06), Vector3(0.018, 2.12, 0.018), silver)
		s(art, r, Vector3(sx * 0.93, 0.94, 0.26), Vector3(0.13, 0.15, 0.12), maskA if sx < 0 else maskB)
	k(art, r, Vector3(0, 1.72, 0.0), Vector3(0.37, 0.55, 0.31), coat, 0.68)
	t(art, r, Vector3(0, 1.56, 0), Vector3(0.43, 0.15, 0.35), lapel, Vector3.ZERO)
	b(art, r, Vector3(0, 1.38, 0.35), Vector3(0.14, 0.57, 0.06), gold)
	# Two masks joined by a dark seam: the left laughs, the right weeps.
	s(art, r, Vector3(-0.27, 2.08, 0.10), Vector3(0.30, 0.38, 0.26), maskA, Vector3(0, -0.20, 0.13))
	s(art, r, Vector3(0.27, 2.08, 0.10), Vector3(0.30, 0.38, 0.26), maskB, Vector3(0, 0.20, -0.13))
	s(art, r, Vector3(0, 2.08, 0.04), Vector3(0.11, 0.43, 0.26), ink)
	for sx in [-1.0, 1.0]:
		for ex in [-0.115, 0.115]:
			s(art, r, Vector3(sx * 0.27 + ex, 2.18, 0.335), Vector3(0.062, 0.09, 0.038), ink)
		s(art, r, Vector3(sx * 0.38, 2.25, 0.28), Vector3(0.028, 0.115, 0.03), _twin_tear(art) if sx > 0 else art._m(Color("#7e3d45"), 0.44, 0.08))
	s(art, r, Vector3(-0.25, 1.94, 0.32), Vector3(0.18, 0.09, 0.075), ink, Vector3(0, -0.2, 0.10))
	s(art, r, Vector3(0.25, 1.92, 0.32), Vector3(0.18, 0.08, 0.075), ink, Vector3(0, 0.2, -0.10))
	s(art, r, Vector3(-0.24, 1.88, 0.335), Vector3(0.10, 0.035, 0.03), art._m(Color("#cc6679"), 0.42, 0.1, 0.1))
	s(art, r, Vector3(0.25, 1.88, 0.335), Vector3(0.10, 0.03, 0.03), ink)
	for i in range(3):
		k(art, r, Vector3(-0.18 + i * 0.18, 2.55, -0.04), Vector3(0.12, 0.51, 0.11), gold if i != 1 else maskB, 0.10, Vector3(0, 0, (i - 1) * -0.36))
		s(art, r, Vector3(-0.30 + i * 0.30, 2.77, -0.04), Vector3(0.10, 0.10, 0.10), gold)
	t(art, r, Vector3(0.94, 0.77, 0.26), Vector3(0.18, 0.18, 0.12), gold, Vector3(PI * 0.5, 0, 0))
	s(art, r, Vector3(0.94, 0.61, 0.26), Vector3(0.065, 0.08, 0.065), ink)
	t(art, r, Vector3(0, 0.10, 0.08), Vector3(0.57, 0.11, 0.43), gold, Vector3.ZERO)


static func _twin_tear(art) -> Material:
	return art._m(Color("#78d9fa"), 0.22, 0.1, 0.9)


static func pop_thousand_face_queen(art, r: Node3D, col: Color) -> void:
	var plum: Material = art._m(Color("#45213f"), 0.48, 0.18, 0.10)
	var velvet: Material = art._m(Color("#713152"), 0.52, 0.12, 0.12)
	var gold: Material = art._m(Color("#e5ac5b"), 0.30, 0.5, 0.25)
	var ice: Material = art._m(Color("#91ccec"), 0.3, 0.2, 0.28)
	var porcelain: Material = art._m(Color("#f3ddc5"), 0.34, 0.13, 0.16)
	var rose: Material = art._m(Color("#dd8da4"), 0.38, 0.1, 0.25)
	var ink: Material = art._m(Color("#190e20"), 0.62, 0.05)
	# Wide seven-point court gown: alternating pleats fan out from the waist.
	k(art, r, Vector3(0, 0.53, 0), Vector3(0.89, 1.38, 0.61), plum, 0.38)
	for i in range(7):
		var a: float = -1.20 + i * 0.40
		s(art, r, Vector3(sin(a) * 0.67, 0.45, 0.29 + 0.26 * cos(a)), Vector3(0.25, 0.69, 0.10), velvet if i % 2 == 0 else gold, Vector3(0.24, 0, -a * 0.50))
	t(art, r, Vector3(0, 0.12, 0.02), Vector3(0.84, 0.13, 0.58), gold, Vector3.ZERO)
	for i in range(6):
		s(art, r, Vector3(-0.63 + i * 0.25, 0.23, 0.49), Vector3(0.095, 0.11, 0.09), rose if i % 2 == 0 else gold)
	t(art, r, Vector3(0, 1.30, 0), Vector3(0.47, 0.20, 0.36), gold, Vector3.ZERO)
	k(art, r, Vector3(0, 1.53, 0), Vector3(0.34, 0.55, 0.27), velvet, 0.60)
	t(art, r, Vector3(0, 1.80, 0), Vector3(0.34, 0.35, 0.25), gold, Vector3(PI * 0.5, 0, 0))
	s(art, r, Vector3(0, 2.04, 0.05), Vector3(0.26, 0.33, 0.22), porcelain)
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.085, 2.07, 0.25), Vector3(0.04, 0.055, 0.032), ink)
		s(art, r, Vector3(sx * 0.08, 1.96, 0.25), Vector3(0.06, 0.03, 0.035), rose)
		c(art, r, Vector3(sx * 0.55, 1.44, 0.03), Vector3(0.12, 0.67, 0.12), velvet, Vector3(0, 0, sx * 0.99))
		s(art, r, Vector3(sx * 0.89, 1.53, 0.18), Vector3(0.13, 0.15, 0.12), porcelain)
		for j in range(3):
			s(art, r, Vector3(sx * (0.35 + j * 0.12), 1.26 + j * 0.035, 0.28), Vector3(0.13, 0.16, 0.085), ice if j % 2 == 0 else rose)
	# The crown is a rotating fan: seven lacquered faces on tall gold spokes.
	for i in range(7):
		var a: float = -1.32 + i * 0.44
		var bx: float = sin(a) * 0.84
		var by: float = 2.55 + cos(a) * 0.50
		c(art, r, Vector3(bx * 0.60, 2.64 + (by - 2.55) * 0.55, -0.06), Vector3(0.038, 0.74, 0.038), gold, Vector3(0, 0, -a))
		s(art, r, Vector3(bx, by, 0.06), Vector3(0.225, 0.285, 0.15), porcelain if i % 2 == 0 else (rose if i % 3 == 0 else ice), Vector3(0, 0, -a * 0.64))
		s(art, r, Vector3(bx - 0.06, by + 0.035, 0.195), Vector3(0.028, 0.043, 0.025), ink)
		s(art, r, Vector3(bx + 0.06, by + 0.035, 0.195), Vector3(0.028, 0.043, 0.025), ink)
		s(art, r, Vector3(bx, by - 0.09, 0.20), Vector3(0.06, 0.028, 0.023), ink)
		s(art, r, Vector3(bx, by - 0.29, 0.05), Vector3(0.085, 0.085, 0.085), gold)
	# Six lesser masks orbit the true face at different heights and depths.
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.27
		var px: float = cos(a) * 1.10
		var pz: float = sin(a) * 0.64
		var py: float = 2.14 + sin(a * 2.0) * 0.34
		s(art, r, Vector3(px, py, pz), Vector3(0.21, 0.28, 0.16), [porcelain, rose, ice][i % 3], Vector3(0, -a * 0.68, a * 0.25))
		s(art, r, Vector3(px + cos(a) * 0.10, py + 0.035, pz + sin(a) * 0.14), Vector3(0.03, 0.05, 0.03), ink)
		s(art, r, Vector3(px - cos(a) * 0.08, py + 0.035, pz - sin(a) * 0.13), Vector3(0.03, 0.05, 0.03), ink)
		t(art, r, Vector3(px, py, pz), Vector3(0.25, 0.31, 0.17), gold, Vector3(PI * 0.5, -a, 0))
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.73, 0.14, 0.37), Vector3(0.17, 0.13, 0.16), gold)
		c(art, r, Vector3(sx * 0.66, 1.06, 0.0), Vector3(0.05, 0.50, 0.05), ice, Vector3(0, 0, sx * 0.30))
	s(art, r, Vector3(0, 2.85, -0.06), Vector3(0.18, 0.22, 0.17), gold)
	s(art, r, Vector3(0, 3.05, -0.06), Vector3(0.095, 0.12, 0.095), rose)


static func pop_nightingale_gardener(art, r: Node3D, col: Color) -> void:
	var leaf: Material = art._m(Color("#3f7652"), 0.5, 0.12, 0.1)
	var moss: Material = art._m(Color("#739b63"), 0.46, 0.14, 0.14)
	var feather: Material = art._m(Color("#c7b190"), 0.48, 0.12, 0.12)
	var cream: Material = art._m(Color("#f0dfb9"), 0.44, 0.1, 0.16)
	var rose: Material = art._m(Color("#e998ae"), 0.4, 0.1, 0.2)
	var gold: Material = art._m(Color("#f0c56e"), 0.28, 0.38, 0.32)
	var bark: Material = art._m(Color("#604838"), 0.6, 0.1, 0.05)
	var steel: Material = art._m(Color("#c7d9dc"), 0.28, 0.55, 0.22)
	var ink: Material = art._m(Color("#172222"), 0.64, 0.05)
	k(art, r, Vector3(0, 0.73, 0), Vector3(0.60, 1.42, 0.42), leaf, 0.44)
	k(art, r, Vector3(0, 0.58, 0.25), Vector3(0.35, 0.98, 0.18), cream, 0.59)
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.49, 1.23, -0.12), Vector3(0.46, 0.47, 0.16), moss, Vector3(0.2, 0, sx * 0.60))
		s(art, r, Vector3(sx * 0.67, 0.86, -0.04), Vector3(0.20, 0.34, 0.13), feather, Vector3(0.05, 0, sx * 0.45))
		for j in range(3):
			s(art, r, Vector3(sx * 0.63, 0.65 + j * 0.065, -0.05 + j * 0.05), Vector3(0.19, 0.08, 0.11), feather if j % 2 == 0 else rose, Vector3(0, 0, sx * (0.3 + j * 0.13)))
		c(art, r, Vector3(sx * 0.26, 1.13, 0.10), Vector3(0.09, 0.71, 0.09), cream, Vector3(0, 0, sx * 0.95))
		s(art, r, Vector3(sx * 0.57, 1.10, 0.18), Vector3(0.14, 0.15, 0.12), feather)
		c(art, r, Vector3(sx * 0.25, 0.28, 0.07), Vector3(0.11, 0.53, 0.11), moss, Vector3(0, 0, sx * 0.10))
		s(art, r, Vector3(sx * 0.28, 0.04, 0.19), Vector3(0.21, 0.10, 0.37), bark)
		s(art, r, Vector3(sx * 0.68, 1.52, -0.03), Vector3(0.095, 0.10, 0.095), gold)
	# Nightingale head: a bright eye, long golden beak, swept crest and a gardener's hat.
	s(art, r, Vector3(0, 1.89, 0.03), Vector3(0.31, 0.34, 0.28), feather)
	s(art, r, Vector3(0, 1.87, 0.235), Vector3(0.17, 0.205, 0.10), cream)
	s(art, r, Vector3(-0.12, 1.93, 0.29), Vector3(0.055, 0.065, 0.045), ink)
	s(art, r, Vector3(0.12, 1.93, 0.29), Vector3(0.055, 0.065, 0.045), ink)
	s(art, r, Vector3(-0.115, 1.94, 0.33), Vector3(0.021, 0.024, 0.02), gold)
	s(art, r, Vector3(0.115, 1.94, 0.33), Vector3(0.021, 0.024, 0.02), gold)
	k(art, r, Vector3(0, 1.84, 0.40), Vector3(0.135, 0.34, 0.13), gold, 0.04, Vector3(PI * 0.5, 0, 0))
	s(art, r, Vector3(0, 1.87, 0.595), Vector3(0.08, 0.075, 0.07), ink)
	t(art, r, Vector3(0, 2.12, -0.01), Vector3(0.50, 0.48, 0.37), moss, Vector3.ZERO)
	k(art, r, Vector3(0, 2.27, -0.02), Vector3(0.27, 0.36, 0.24), cream, 0.54)
	t(art, r, Vector3(0, 2.20, -0.02), Vector3(0.27, 0.29, 0.22), rose, Vector3.ZERO)
	for i in range(3):
		s(art, r, Vector3(0.26 + i * 0.075, 2.31 + i * 0.07, -0.03), Vector3(0.087, 0.16, 0.075), rose if i % 2 == 0 else gold, Vector3(0, 0, -0.5 - i * 0.24))
		s(art, r, Vector3(-0.10 + i * 0.07, 2.53, -0.02), Vector3(0.065, 0.11, 0.06), moss if i % 2 == 0 else rose)
	# Pruning shears in the right hand; a watering can in the left.
	b(art, r, Vector3(0.81, 1.20, 0.18), Vector3(0.085, 0.55, 0.055), steel, Vector3(0, 0.2, -0.40))
	b(art, r, Vector3(0.91, 1.20, 0.18), Vector3(0.085, 0.55, 0.055), steel, Vector3(0, -0.2, 0.40))
	t(art, r, Vector3(0.86, 1.06, 0.18), Vector3(0.11, 0.11, 0.10), gold, Vector3(PI * 0.5, 0, 0))
	k(art, r, Vector3(-0.75, 0.84, 0.25), Vector3(0.27, 0.44, 0.25), moss, 0.68)
	t(art, r, Vector3(-0.75, 1.00, 0.25), Vector3(0.25, 0.18, 0.25), gold, Vector3.ZERO)
	t(art, r, Vector3(-0.95, 0.97, 0.25), Vector3(0.20, 0.25, 0.15), gold, Vector3(PI * 0.5, 0, 0))
	k(art, r, Vector3(-0.57, 0.97, 0.45), Vector3(0.095, 0.48, 0.095), gold, 0.48, Vector3(-0.72, 0, 0.55))
	for i in range(5):
		s(art, r, Vector3(-0.51 + i * 0.02, 1.14 - i * 0.05, 0.65 + i * 0.06), Vector3(0.04, 0.05, 0.04), _garden_drop(art))
	# A shoulder cloak of real twisting vines and leaves.
	for i in range(4):
		t(art, r, Vector3(-0.22 + i * 0.15, 1.52 - i * 0.04, 0.24), Vector3(0.20, 0.21, 0.15), rose if i % 2 == 0 else moss, Vector3(0.3, 0, 0.5 + i * 0.3))
		s(art, r, Vector3(-0.32 + i * 0.16, 1.47 - i * 0.07, 0.37), Vector3(0.085, 0.095, 0.06), rose if i % 2 == 0 else cream)
	s(art, r, Vector3(0.17, 1.28, 0.40), Vector3(0.09, 0.12, 0.075), rose)


static func _garden_drop(art) -> Material:
	return art._m(Color("#a5ebff"), 0.2, 0.25, 0.8)


static func pop_paper_moon_sovereign(art, r: Node3D, col: Color) -> void:
	var paper: Material = art._m(Color("#e9dfb7"), 0.58, 0.05, 0.16)
	var moonlight: Material = art._m(Color("#fff0ad"), 0.32, 0.12, 0.38)
	var leaf: Material = art._m(Color("#628a64"), 0.46, 0.12, 0.14)
	var deepleaf: Material = art._m(Color("#294b3d"), 0.52, 0.15, 0.08)
	var rose: Material = art._m(Color("#e99bb3"), 0.4, 0.1, 0.26)
	var gold: Material = art._m(Color("#e7c275"), 0.30, 0.48, 0.28)
	var ivory: Material = art._m(Color("#fff0d4"), 0.48, 0.10, 0.18)
	var ink: Material = art._m(Color("#1c282b"), 0.6, 0.08)
	# Folded paper ball gown, faceted with deliberate contrasting origami planes.
	k(art, r, Vector3(0, 0.55, 0), Vector3(0.83, 1.42, 0.56), paper, 0.36)
	for i in range(7):
		var a: float = -1.17 + i * 0.39
		s(art, r, Vector3(sin(a) * 0.68, 0.46, 0.23 + cos(a) * 0.31), Vector3(0.25, 0.77, 0.075), leaf if i % 2 == 0 else (rose if i % 3 == 0 else paper), Vector3(0.18, 0, -a * 0.44))
	t(art, r, Vector3(0, 0.12, 0.02), Vector3(0.81, 0.13, 0.58), gold, Vector3.ZERO)
	for i in range(4):
		b(art, r, Vector3(0, 0.42 + i * 0.17, 0.45 + i * 0.035), Vector3(0.29 - i * 0.035, 0.23, 0.06), paper if i % 2 == 0 else ivory, Vector3(0, 0, 0.04 if i % 2 == 0 else -0.05))
	k(art, r, Vector3(0, 1.35, 0), Vector3(0.36, 0.58, 0.27), paper, 0.62)
	t(art, r, Vector3(0, 1.61, 0), Vector3(0.47, 0.19, 0.35), leaf, Vector3.ZERO)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.2
		s(art, r, Vector3(cos(a) * 0.46, 1.61 + sin(a) * 0.12, -0.04 + sin(a) * 0.27), Vector3(0.22, 0.12, 0.19), rose if i % 2 == 0 else ivory, Vector3(0, 0, a * 0.25))
	s(art, r, Vector3(0, 1.83, 0.04), Vector3(0.235, 0.30, 0.20), ivory)
	s(art, r, Vector3(-0.08, 1.84, 0.22), Vector3(0.039, 0.055, 0.032), ink)
	s(art, r, Vector3(0.08, 1.84, 0.22), Vector3(0.039, 0.055, 0.032), ink)
	s(art, r, Vector3(0, 1.74, 0.228), Vector3(0.06, 0.025, 0.03), rose)
	# Folded crown leaves flare around the head like a paper lotus.
	for i in range(5):
		var a: float = -1.0 + i * 0.5
		b(art, r, Vector3(sin(a) * 0.38, 2.10 + cos(a) * 0.19, 0.03), Vector3(0.18, 0.53, 0.095), moonlight if i % 2 == 0 else paper, Vector3(0, 0, -a * 0.85))
		s(art, r, Vector3(sin(a) * 0.58, 2.18 + cos(a) * 0.29, 0.05), Vector3(0.085, 0.12, 0.085), gold)
	t(art, r, Vector3(0, 2.24, -0.03), Vector3(0.36, 0.38, 0.29), gold, Vector3.ZERO)
	# The back-lit double crescent is built from two deep concentric arcs, never a solid ball.
	t(art, r, Vector3(0, 2.55, -0.45), Vector3(1.02, 1.02, 0.39), deepleaf, Vector3(PI * 0.5, 0, 0.06))
	t(art, r, Vector3(0.0, 2.55, -0.48), Vector3(0.93, 0.93, 0.36), moonlight, Vector3(PI * 0.5, 0, 0.06))
	t(art, r, Vector3(0.06, 2.58, -0.53), Vector3(0.78, 0.78, 0.33), paper, Vector3(PI * 0.5, 0, 0.06))
	for i in range(5):
		var a: float = -1.1 + i * 0.55
		s(art, r, Vector3(cos(a) * 0.76, 2.55 + sin(a) * 0.76, -0.60), Vector3(0.16, 0.23, 0.07), gold if i % 2 == 0 else moonlight, Vector3(0, 0, a - 0.9))
	for sx in [-1.0, 1.0]:
		s(art, r, Vector3(sx * 0.72, 1.40, -0.21), Vector3(0.49, 0.43, 0.13), leaf if sx < 0 else deepleaf, Vector3(0.12, 0, sx * 0.35))
		c(art, r, Vector3(sx * 0.54, 1.20, 0.06), Vector3(0.11, 0.65, 0.11), ivory, Vector3(0, 0, sx * 1.05))
		s(art, r, Vector3(sx * 0.87, 1.29, 0.18), Vector3(0.12, 0.13, 0.11), ivory)
		for j in range(3):
			s(art, r, Vector3(sx * (0.36 + j * 0.095), 1.61 + j * 0.015, 0.11 + j * 0.05), Vector3(0.15, 0.10, 0.12), rose if j % 2 == 0 else paper, Vector3(0, 0, sx * (0.55 - j * 0.22)))
		s(art, r, Vector3(sx * 0.31, 0.05, 0.20), Vector3(0.21, 0.11, 0.35), leaf)
	# Lantern crook: slender gold staff with faceted paper lamp at its tip.
	c(art, r, Vector3(0.91, 1.18, 0.15), Vector3(0.045, 1.89, 0.045), gold, Vector3(0, 0, -0.10))
	t(art, r, Vector3(0.92, 2.12, 0.15), Vector3(0.22, 0.22, 0.18), gold, Vector3(PI * 0.5, 0, 0))
	s(art, r, Vector3(0.93, 2.01, 0.16), Vector3(0.145, 0.205, 0.145), moonlight)
	k(art, r, Vector3(0.92, 2.21, 0.15), Vector3(0.16, 0.13, 0.16), gold, 0.15)
	k(art, r, Vector3(0.92, 1.82, 0.15), Vector3(0.16, 0.12, 0.16), gold, 0.3, Vector3(PI, 0, 0))
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		s(art, r, Vector3(0.93 + cos(a) * 0.23, 1.29 + sin(a * 2.0) * 0.12, 0.23 + sin(a) * 0.16), Vector3(0.065, 0.09, 0.055), rose if i % 2 == 0 else moonlight)
	s(art, r, Vector3(-0.83, 0.56, 0.40), Vector3(0.12, 0.13, 0.11), rose)
	s(art, r, Vector3(-0.59, 0.34, 0.42), Vector3(0.09, 0.10, 0.09), moonlight)
	s(art, r, Vector3(0.57, 0.32, 0.43), Vector3(0.11, 0.12, 0.10), leaf)
