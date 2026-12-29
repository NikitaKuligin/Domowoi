extends SceneTree
# Baut die Wiese hinter dem Kartenrand (waldrand.gd, meadow_mesh): textures/terrain/Rand.res
# Dafür wird das Gelände rings am Rand abgetastet, damit Wege, Moos und Kachelung ohne Naht anschließen.
# Nötig, wenn sich das Gelände, Karte.LAND oder der Fluss (RIVERS in waldrand.gd) ändert:
#   Godot --headless --path . -s tools/rand_backen.gd
# Zwischenbild: x = Stelle am Rand von -18 bis 18 m, Zeilen 0-3 = Westen, Osten, Norden, Süden: (Versatz der Kachelung u, v, Vertexfarbe r, g),
# Zeilen 4-7 dasselbe für die Normale (x, y, z).

const INSETS := [0.0, 0.02, 0.05, 0.12] # so weit innen wird gemessen: möglichst außen, aber der Rand ist ausgefranst
const WIDTH := 361


func _initialize() -> void:
	var game: Node = load("res://scenes/game.tscn").instantiate()
	var ground: MeshInstance3D = game.get_node("Map/Map_Dezimiert/Plane 2")
	var t := ground.transform
	var up := ground.get_parent()
	while up is Node3D:
		t = up.transform * t
		up = up.get_parent()
	var a := ground.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var inner := Karte.LAND.grow(-INSETS[-1] - 0.01)
	var tris := [] # nur Dreiecke, die den Randstreifen berühren
	for i in range(0, index.size(), 3):
		var r := Rect2(points[index[i]].x, points[index[i]].z, 0, 0)
		r = r.expand(Vector2(points[index[i + 1]].x, points[index[i + 1]].z)).expand(Vector2(points[index[i + 2]].x, points[index[i + 2]].z))
		if not inner.encloses(r):
			tris.append([r, index[i], index[i + 1], index[i + 2]])
	var img := Image.create_empty(WIDTH, 8, false, Image.FORMAT_RGBAF)
	var normals := t.basis.inverse().transposed()
	var missing := 0
	for side in 4:
		var last := [Color(0, 0, 0, 1), Color(0, 1, 0)]
		for x in WIDTH:
			var s := -18.0 + x * 36.0 / (WIDTH - 1)
			var hit := false
			for n in INSETS.size() * tris.size():
				if hit and n < (INSETS.size() - 1) * tris.size():
					continue
				var edge := Karte.LAND.grow(-INSETS[n / tris.size()])
				var p: Vector2 = [Vector2(edge.position.x, s), Vector2(edge.end.x, s), Vector2(s, edge.position.y), Vector2(s, edge.end.y)][side]
				p = p.clamp(edge.position, edge.end)
				var tri: Array = tris[n % tris.size()]
				if not tri[0].grow(0.001).has_point(p):
					continue
				var c := [Vector2(points[tri[1]].x, points[tri[1]].z), Vector2(points[tri[2]].x, points[tri[2]].z), Vector2(points[tri[3]].x, points[tri[3]].z)]
				var area: float = (c[1] - c[0]).cross(c[2] - c[0])
				if absf(area) < 1e-9:
					continue
				var w := [(c[1] - p).cross(c[2] - p) / area, (c[2] - p).cross(c[0] - p) / area, (c[0] - p).cross(c[1] - p) / area]
				if w.min() < -0.001:
					continue
				var uv := Vector2.ZERO
				var color := Color(0, 0, 0, 0)
				var normal := Vector3.ZERO
				for k in 3:
					uv += a[Mesh.ARRAY_TEX_UV][tri[k + 1]] * w[k]
					color += a[Mesh.ARRAY_COLOR][tri[k + 1]] * w[k]
					normal += a[Mesh.ARRAY_NORMAL][tri[k + 1]] * w[k]
				uv -= (p - Karte.LAND.position) / Karte.LAND.size
				normal = (normals * normal).normalized()
				if not hit:
					last = [Color(uv.x, uv.y, color.r, color.g), Color(normal.x, normal.y, normal.z)]
				hit = true
				if n >= (INSETS.size() - 1) * tris.size(): # Farbe von innen, ganz außen verblassen die Wege
					last[0] = Color(last[0].r, last[0].g, color.r, color.g)
					break
			if not hit:
				missing += 1
			img.set_pixel(x, side, last[0])
			img.set_pixel(x, side + 4, last[1])
	var edge: Node3D = load("res://scripts/waldrand.gd").new()
	edge.rim = img
	Karte.rivers = edge.RIVERS.map(edge._smooth)
	var mesh: ArrayMesh = edge.meadow_mesh()
	print("Punkte: ", mesh.surface_get_array_len(0))
	print("Dreiecke am Rand: ", tris.size(), ", Stellen ohne Gelände: ", missing)
	print("Gespeichert: ", error_string(ResourceSaver.save(mesh, "res://textures/terrain/Rand.res", ResourceSaver.FLAG_COMPRESS)))
	edge.free()
	game.free()
	quit()
