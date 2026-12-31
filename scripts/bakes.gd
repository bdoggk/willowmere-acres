class_name Bakes
## Bread, buns, tarts and cakes, for the bakery's shelves and anywhere else there's a table.

static func loaf(p: Node3D, at: Vector3, kind: int, turn: float = 0.0) -> void:
	var g := Node3D.new()
	g.position = at
	g.rotation.y = turn
	p.add_child(g)
	var crust := B.mat(["d9974c", "c9853f", "e3ad66"][kind % 3], 0.8)
	var cut := B.mat("fbe3b8", 0.9)
	match kind % 3:
		0:  # a long loaf with slashes
			B.mesh_inst(g, B.round_box(Vector3(0.42, 0.17, 0.2), 0.08), Vector3(0, 0.085, 0), crust)
			for k in range(3):
				B.mesh_inst(g, B.round_box(Vector3(0.03, 0.02, 0.15), 0.008), Vector3(-0.11 + k * 0.11, 0.165, 0), cut, Vector3(0, 0.5, 0))
		1:  # a round cob with a cross
			B.sphere(g, 0.17, Vector3(0, 0.08, 0), crust, Vector3(1, 0.65, 1), 20)
			for a in [0.4, 0.4 + PI / 2.0]:
				B.mesh_inst(g, B.round_box(Vector3(0.22, 0.02, 0.025), 0.008), Vector3(0, 0.186, 0), cut, Vector3(0, a, 0))
		2:  # a cottage loaf: a little one sitting on a big one
			B.sphere(g, 0.16, Vector3(0, 0.08, 0), crust, Vector3(1, 0.7, 1), 20)
			B.sphere(g, 0.1, Vector3(0, 0.2, 0), crust, Vector3(1, 0.75, 1), 16)

static func bun(p: Node3D, at: Vector3, icing: String = "fff6ee") -> void:
	B.sphere(p, 0.085, at + Vector3(0, 0.045, 0), B.mat("dba05c", 0.8), Vector3(1, 0.7, 1), 16)
	B.sphere(p, 0.072, at + Vector3(0, 0.068, 0), B.mat(icing, 0.35), Vector3(1, 0.6, 1), 16)
	B.sphere(p, 0.02, at + Vector3(0, 0.115, 0), B.mat("dc4b50", 0.35), Vector3.ONE, 10)

static func tart(p: Node3D, at: Vector3, r: float = 0.11, fill: String = "dc4b50") -> void:
	B.cyl(p, r, r * 0.8, 0.055, at + Vector3(0, 0.03, 0), B.mat("e6b36a", 0.85), Vector3.ZERO, 22)
	for k in range(6):
		var a := k * TAU / 6.0
		B.sphere(p, r * 0.3, at + Vector3(cos(a) * r * 0.55, 0.06, sin(a) * r * 0.55), B.mat(fill, 0.3), Vector3(1, 0.8, 1), 12)
	B.sphere(p, r * 0.3, at + Vector3(0, 0.07, 0), B.mat("fff6ee", 0.4), Vector3(1, 0.8, 1), 12)

## A cake on a stand, so many tiers high.
static func cake(p: Node3D, at: Vector3, tiers: int, sponge: String, icing: String, dots: String) -> void:
	var white := B.mat("fdf6e6", 0.3)
	B.cyl(p, 0.05, 0.1, 0.12, at + Vector3(0, 0.06, 0), white, Vector3.ZERO, 16)
	B.cyl(p, 0.26, 0.23, 0.02, at + Vector3(0, 0.125, 0), white, Vector3.ZERO, 30)
	var y := 0.135
	for t in range(tiers):
		var r := 0.21 - t * 0.055
		B.mesh_inst(p, B.round_cyl(r, r, 0.12, 30), at + Vector3(0, y + 0.06, 0), B.mat(sponge, 0.8))
		B.mesh_inst(p, B.round_cyl(r + 0.01, r + 0.005, 0.045, 30), at + Vector3(0, y + 0.115, 0), B.mat(icing, 0.45))
		for k in range(9):
			var a := k * TAU / 9.0
			B.sphere(p, 0.024, at + Vector3(cos(a) * (r + 0.004), y + 0.1, sin(a) * (r + 0.004)), B.mat(icing, 0.45), Vector3(1, 1.5, 0.8), 10)
			if t == tiers - 1:
				B.sphere(p, 0.02, at + Vector3(cos(a) * r * 0.72, y + 0.147, sin(a) * r * 0.72), B.mat(dots, 0.35), Vector3.ONE, 10)
		y += 0.13
	B.sphere(p, 0.04, at + Vector3(0, y + 0.03, 0), B.mat(dots, 0.3), Vector3.ONE, 14)
