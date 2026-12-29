extends Node3D
# Rand der Karte: Wiese und Wald rings um das begehbare Gelände, damit man keinen Abgrund sieht.
# Der Fluss läuft an seinen beiden Enden weiter in den Wald hinein.
# Domowoi kommt nur bis an die ersten Bäume (edge_walk in player.gd). Alles entsteht beim Start aus den Modellen, die es im Wald schon gibt,
# und ist in Stücke geteilt: was nicht im Bild ist, wird nicht gezeichnet.
# Vor dem Dorf (horizont.gd) sind die Bäume niedriger, damit man die Dächer noch sieht.

const OUTER := 45.0 # so weit reicht die Wiese (Meter von der Mitte), der gemalte Wald steht bei 35 (horizont.gd)
const GRID := Vector2(0.12, 0.3) # Feinheit der Wiese am Kartenrand: entlang (schmale Wege!) und nach außen
const UNDER := 0.35 # so weit reicht sie unter das Gelände, sonst klafft an den Flussmündungen ein Spalt
const FADE := Vector2(0.2, 2.2) # in diesem Abstand vom Rand gehen Weg, Moos und Kachelung des Geländes in reine Wiese über
const SOLID := 2.0 # Bäume bis zu diesem Abstand vom Rand sind fest (Spieler und Kamera), dahinter kommt niemand hin
# [Modell, Abstand vom Rand von, bis, Versuche, Größe von, bis]. Jeder Versuch wirft einen Baum an eine zufällige Stelle,
# er bleibt nur, wenn seine Krone keine andere berührt (auch keine im Wald). Die vorderste Reihe zuerst.
const ROWS := [
	["Tanne", 1.1, 1.9, 700, 0.45, 0.7],
	["Tanne", 2.2, 3.9, 600, 0.6, 0.95],
	["Birke", 2.0, 5.5, 400, 0.24, 0.3],
	["Tanne", 3.8, 6.4, 700, 0.75, 1.15],
	["Tanne", 1.1, 6.0, 1500, 0.3, 0.5], # zuletzt kleine in die Lücken
	["Birke", 1.3, 6.0, 700, 0.15, 0.2],
]
# Dahinter bis zum gemalten Wald nur noch Bilder von Bäumen, die sich zur Kamera drehen (tools/baum_backen.gd): so steht der Wald dicht,
# ohne dass es bremst. [Art, Anteil, Größe von, bis, Höhe im Verhältnis zur Breite]
const FAR := [["Tanne", 0.75, 0.9, 1.5, 1.05], ["Birke", 0.25, 0.4, 0.6, 1.05]]
const FAR_SHADE := Vector2(0.8, 0.46) # Helligkeit mit der Sonne im Rücken und gegen die Sonne
const FAR_FROM := 5.5 # Abstand vom Rand, vorher sieht man, dass es Bilder sind
const FAR_ATTEMPTS := 7000
const FAR_FRAME := { "Tanne": Rect2(-1.75, -0.6, 3.5, 3.9), "Birke": Rect2(-3.4, -0.5, 6.8, 7.4) } # Ausschnitt in Maßen des Modells
# Grasbüschel hinter dem Rand, so dicht wie auf der Karte und nach außen weniger
const GRASS := preload("res://models/environment/Gras/Grasbueschel.res")
const GRASS_WIDTH := 9.0
const GRASS_GROUPS := 2600
const CROWN := { "Tanne": 1.5, "Birke": 2.5 } # Radius der Krone bei Größe 1
const LAST := 33.0 # weiter von der Mitte steht kein Baum mehr, sonst ragt er in den gemalten Wald
const CHUNK := 9.0
const MODELS := { "Tanne": "Tannenbaum.glb", "Birke": "Birke.glb" }
# Fortsetzung des Flusses: [x, z, halbe Breite, Höhe]. Beginnt unsichtbar unter dem Wasser der Karte, steigt an der Mündung knapp über
# das Gelände (dessen Ufer dort ausgefranst sind) und endet hinter dem gemalten Wald.
const RIVERS := [
	[Vector4(-5.9, 14.7, 0.7, -0.04), Vector4(-5.12, 15.55, 1.02, -0.012), Vector4(-4.25, 16.65, 1.08, -0.010), Vector4(-3.25, 17.55, 1.15, -0.010), Vector4(-2.3, 18.9, 1.1, -0.012), Vector4(-1.4, 20.6, 1.1, -0.018), Vector4(-0.9, 22.5, 1.1, -0.02), Vector4(-1.4, 25.2, 1.1, -0.02), Vector4(-2.6, 29.0, 1.1, -0.02), Vector4(-3.2, 33.0, 1.1, -0.02), Vector4(-3.0, 38.0, 1.1, -0.02)],
	[Vector4(-15.6, -0.9, 0.9, -0.04), Vector4(-16.5, -1.75, 1.25, -0.012), Vector4(-17.7, -2.3, 1.2, -0.010), Vector4(-19.1, -2.95, 1.05, -0.012), Vector4(-20.8, -4.0, 1.0, -0.018), Vector4(-22.8, -4.6, 1.0, -0.02), Vector4(-25.2, -3.7, 1.0, -0.02), Vector4(-29.0, -2.5, 1.0, -0.02), Vector4(-33.5, -2.2, 1.0, -0.02), Vector4(-39.0, -3.0, 1.0, -0.02)],
]
const MEADOW := "res://textures/terrain/Rand.res" # vorab gebaut mit tools/rand_backen.gd; neu backen, wenn sich RIVERS oder das Gelände ändern
const RIVER_STEPS := 8 # Zwischenschritte je Punkt, damit die Ufer rund sind
const VILLAGE := 50.0 # so breit (Grad nach jeder Seite) sind die Bäume vor dem Dorf niedriger


var rim: Image # das Gelände am Rand, nur beim Backen der Wiese (tools/rand_backen.gd)


var crowns := {} # Kachel (4 m) -> Array[Vector3]: (x, z, Radius) der Bäume, die schon stehen


func _ready() -> void:
	_build.call_deferred() # erst müssen die Bäume im Wald fertig sein


func _build() -> void:
	var ground: MeshInstance3D = get_node("%Map/Map_Dezimiert/Plane 2")
	var land := Karte.LAND
	var rivers := RIVERS.map(_smooth)
	Karte.rivers = rivers # vor der Wiese, sie wird am Ufer flacher
	var meadow := MeshInstance3D.new()
	meadow.mesh = load(MEADOW)
	meadow.material_override = ground.get_active_material(0)
	meadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(meadow)
	for r in rivers:
		_river(r)
	for tuft: Node3D in get_node("../Wiese").find_children("Gras*", "Node3D", true, false): # kein Gras im neuen Wasser
		if Karte.is_water(tuft.global_position):
			tuft.hide()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 # immer derselbe Wald
	var village: float = deg_to_rad(get_node("../Horizont").village_angle)
	var meshes := {}
	for kind in MODELS:
		for n in get_node("../Wald").get_children():
			if n.scene_file_path.get_file() == MODELS[kind]:
				meshes[kind] = _mesh_of(n)
				break
	var groups := {} # [Art, Kachel] -> Array[Transform3D]
	crowns.clear()
	for n in get_node("../Wald").get_children() + get_parent().get_children():
		for kind in MODELS:
			if n.scene_file_path.get_file() == MODELS[kind]:
				_add_crown(Vector2(n.global_position.x, n.global_position.z), CROWN[kind] * n.global_basis.get_scale().x)
	for row in ROWS:
		for attempt in row[3]:
			var at := _on_edge(land.grow(rng.randf_range(row[1], row[2])), rng.randf())
			var s := rng.randf_range(row[4], row[5])
			var dir := at - Karte.CENTER
			if absf(angle_difference(atan2(dir.x, dir.y), village)) < deg_to_rad(VILLAGE):
				s *= 0.55 if row[1] > 2.0 else 0.75
			var crown: float = CROWN[row[0]] * s
			if dir.length() > LAST or _touches(at, crown):
				continue
			if Karte.to_river(Vector3(at.x, 0, at.y)) < crown * 0.8:
				continue # hier fließt der Fluss
			_add_crown(at, crown)
			var high := s if row[0] != "Tanne" else s * 0.72
			var sink := {"Tanne": 0.4 * high, "Birke": 0.27 * high}[row[0]] as float # Ursprung der Modelle liegt verschieden hoch
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, high, s)), Vector3(at.x, sink - 0.006 + Karte.height(Vector3(at.x, 0, at.y)), at.y))
			if land.grow(SOLID).has_point(at):
				var trunk := Node3D.new()
				add_child(trunk)
				trunk.global_transform = t
				var obstacles := get_node("../Hindernisse")
				obstacles._round(trunk, obstacles.ROUND[MODELS[row[0]]])
			groups.get_or_add([row[0], Vector2i(floori(at.x / CHUNK), floori(at.y / CHUNK))], []).append(t)
	_far(rng, groups, meshes, village)
	_grass(rng, groups)
	meshes["Gras"] = GRASS
	var back: Vector3 = get_node("%Sun").global_basis.z # von hier kommt das Licht
	var sun := Vector2(back.x, back.z).normalized()
	for key in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key[0]]
		var far: bool = "Fern" in key[0]
		mm.use_colors = far
		mm.instance_count = groups[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, groups[key][i])
			if far: # die Bilder kennen kein Licht: gegen die Sonne dunkler, mit ihr im Rücken heller, wie die echten Bäume davor
				var dir := (Vector2(groups[key][i].origin.x, groups[key][i].origin.z) - Karte.CENTER).normalized()
				var shade := lerpf(FAR_SHADE.x, FAR_SHADE.y, dir.dot(sun) * 0.5 + 0.5)
				mm.set_instance_color(i, Color(shade * 0.92, shade, shade * 0.97))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _add_crown(at: Vector2, radius: float) -> void:
	crowns.get_or_add(Vector2i((at / 4.0).floor()), []).append(Vector3(at.x, at.y, radius))


# Berührt ein Baum mit diesem Kronenradius an der Stelle at einen anderen? share < 1: Kronen dürfen sich um so viel überdecken.
func _touches(at: Vector2, radius: float, share := 1.0) -> bool:
	var tile := Vector2i((at / 4.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for c: Vector3 in crowns.get(tile + Vector2i(x, y), []):
				if at.distance_to(Vector2(c.x, c.y)) < (radius + c.z) * share:
					return true
	return false


# Der ferne Wald aus Bildern.
func _far(rng: RandomNumberGenerator, groups: Dictionary, meshes: Dictionary, village: float) -> void:
	for kind in FAR_FRAME:
		var frame: Rect2 = FAR_FRAME[kind]
		for view in 2:
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://textures/horizont/Fern_%s_%d.png" % [kind, view + 1])
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
			m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			m.billboard_keep_scale = true
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			var quad := QuadMesh.new()
			quad.size = frame.size
			quad.center_offset = Vector3(frame.get_center().x, frame.get_center().y, 0)
			quad.material = m
			meshes["%sFern%d" % [kind, view + 1]] = quad
	var near := Karte.LAND.grow(FAR_FROM)
	for attempt in FAR_ATTEMPTS:
		var at := Karte.CENTER + Vector2.from_angle(rng.randf() * TAU) * LAST * sqrt(rng.randf_range(0.4, 1.0))
		if near.has_point(at):
			continue
		var type: Array = FAR[0] if rng.randf() < FAR[0][1] else FAR[1]
		var s := rng.randf_range(type[2], type[3])
		var dir := at - Karte.CENTER
		if absf(angle_difference(atan2(dir.x, dir.y), village)) < deg_to_rad(VILLAGE):
			s *= 0.6
		var crown: float = CROWN[type[0]] * s
		if _touches(at, crown, 0.52) or Karte.to_river(Vector3(at.x, 0, at.y)) < crown * 0.35:
			continue
		_add_crown(at, crown)
		var t := Transform3D(Basis.from_scale(Vector3(s, s * type[4], s)), Vector3(at.x, Karte.MEADOW_Y - (FAR_FRAME[type[0]].position.y + 0.15) * s * type[4], at.y))
		groups.get_or_add(["%sFern%d" % [type[0], rng.randi_range(1, 2)], Vector2i(floori(at.x / CHUNK), floori(at.y / CHUNK))], []).append(t)


# Gruppen von Grasbüscheln, nicht auf Wegen, im Wasser oder unter Bäumen. Das Ufer hinter dem Fluss bleibt mit Absicht kahl.
func _grass(rng: RandomNumberGenerator, groups: Dictionary) -> void:
	for i in GRASS_GROUPS:
		var out := GRASS_WIDTH * pow(rng.randf(), 1.4)
		var mid := _on_edge(Karte.LAND.grow(out), rng.randf())
		if _touches(mid, 0.0, 0.6):
			continue
		for k in rng.randi_range(2, 6):
			var at := mid + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 0.6
			var p := Vector3(at.x, 0, at.y)
			var inside := Karte.LAND.grow(-0.4) # ganz am Rand ist die Grasmaske lückenhaft
			var rim := at.clamp(inside.position, inside.end)
			var beyond := (rim.x < -17.0 and rim.y > -1.5) or (rim.y > 16.9 and rim.x < -4.0)
			if beyond or Karte.LAND.has_point(at) or Karte.to_river(p) < 0.15 or (out < 2.0 and Karte.is_path(Vector3(rim.x, 0, rim.y))):
				continue
			var s := rng.randf_range(0.16, 0.34)
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(at.x, Karte.height(p) - 0.01, at.y))
			groups.get_or_add(["Gras", Vector2i(floori(at.x / CHUNK), floori(at.y / CHUNK))], []).append(t)


# Punkt auf dem Rand des Rechtecks, share = 0..1 einmal rundum.
func _on_edge(r: Rect2, share: float) -> Vector2:
	var d := share * 2 * (r.size.x + r.size.y)
	if d < r.size.x:
		return r.position + Vector2(d, 0)
	d -= r.size.x
	if d < r.size.y:
		return Vector2(r.end.x, r.position.y + d)
	d -= r.size.y
	if d < r.size.x:
		return r.end - Vector2(d, 0)
	return Vector2(r.position.x, r.end.y - (d - r.size.x))


# Wiese rings um die Karte mit demselben Material (Grün der Vertexfarbe = Wiese) und derselben Kachelung wie das Gelände, damit
# man keine Naht sieht. Am Rand ein feines Gitter, das der Höhe des Geländes folgt, weiter draußen vier große flache Rechtecke.
func meadow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hole := Karte.LAND.grow(-UNDER)
	var fine := Karte.LAND.grow(Karte.EDGE_WIDTH)
	for r in [Rect2(-OUTER, -OUTER, 2 * OUTER, fine.position.y + OUTER), Rect2(-OUTER, fine.end.y, 2 * OUTER, OUTER - fine.end.y),
			Rect2(-OUTER, fine.position.y, fine.position.x + OUTER, fine.size.y), Rect2(fine.end.x, fine.position.y, OUTER - fine.end.x, fine.size.y)]:
		_quad(st, r)
	var xs := _lines(Karte.LAND.position.x, Karte.LAND.end.x)
	var zs := _lines(Karte.LAND.position.y, Karte.LAND.end.y)
	for i in xs.size() - 1:
		for k in zs.size() - 1:
			var cell := Rect2(xs[i], zs[k], xs[i + 1] - xs[i], zs[k + 1] - zs[k])
			if not hole.has_point(cell.get_center()):
				_quad(st, cell)
	st.index()
	return st.commit()


# Gitterlinien einer Richtung: ein Stück unter dem Gelände, genau auf seinem Rand und bis EDGE_WIDTH dahinter.
func _lines(from: float, to: float) -> Array:
	var all := []
	var outside := ceili(Karte.EDGE_WIDTH / GRID.y)
	for i in outside:
		all.append(from - Karte.EDGE_WIDTH * (1.0 - float(i) / outside))
	all.append(from)
	var a := from + UNDER
	var b := to - UNDER
	var n := ceili((b - a) / GRID.x)
	for i in n + 1:
		all.append(lerpf(a, b, float(i) / n))
	for i in outside + 1:
		all.append(to + Karte.EDGE_WIDTH * float(i) / outside)
	return all


func _quad(st: SurfaceTool, r: Rect2) -> void:
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, r.position, r.end, Vector2(r.position.x, r.end.y)]:
		var far: float = c.distance_to(c.clamp(Karte.LAND.position, Karte.LAND.end))
		var fade := smoothstep(FADE.x, FADE.y, far + 0.25 * sin(c.x * 2.3 + c.y * 3.1)) # leicht unregelmäßig
		var data := _rim_at(c, 0).lerp(Color(0, 0, 0, 1), fade)
		var normal := _rim_at(c, 4)
		st.set_uv((c - Karte.LAND.position) / Karte.LAND.size + Vector2(data.r, data.g))
		st.set_color(Color(data.b, data.a, 0))
		st.set_normal(Vector3(normal.r, normal.g, normal.b).lerp(Vector3.UP, fade).normalized())
		var y := Karte.height(Vector3(c.x, 0, c.y))
		if Karte.LAND.grow(0.01).has_point(c): # unter dem Gelände
			y = maxf(y - 0.006, Karte.MEADOW_Y)
		st.add_vertex(Vector3(c.x, y, c.y))


# Das Gelände an der Stelle des Randes, die c am nächsten liegt (row = 0: Versatz und Farbe, 4: Normale).
func _rim_at(c: Vector2, row: int) -> Color:
	var land := Karte.LAND
	var d := [land.position.x - c.x, c.x - land.end.x, land.position.y - c.y, c.y - land.end.y] # wie weit draußen auf jeder Seite
	var side := d.find(d.max())
	var along := clampf(c.y, land.position.y, land.end.y) if side < 2 else clampf(c.x, land.position.x, land.end.x)
	var x := (along + 18.0) / 36.0 * (rim.get_width() - 1)
	return rim.get_pixel(floori(x), row + side).lerp(rim.get_pixel(ceili(x), row + side), x - floorf(x))


# Runde Linie durch die Punkte.
func _smooth(points: Array) -> Array:
	var line := []
	for i in points.size() - 1:
		for k in RIVER_STEPS:
			line.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(k) / RIVER_STEPS))
	line.append(points[-1])
	return line


# Wasserband knapp über der Wiese, mit dem Material und der Kachelung des Wassers auf der Karte.
func _river(line: Array) -> void:
	var water: MeshInstance3D = get_node("%Map/Gewässer_Ebene/Ebene")
	var box := water.global_transform * water.get_aabb()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	st.set_normal(Vector3.UP)
	# Farbe (Anteil Schlamm) vom Wasser an der Mündung übernehmen
	var data := water.mesh.surface_get_arrays(0)
	var mouth := water.global_transform.affine_inverse() * Vector3(line[0].x, 0, line[0].y)
	var near := 0
	for i in data[Mesh.ARRAY_VERTEX].size():
		if data[Mesh.ARRAY_VERTEX][i].distance_squared_to(mouth) < data[Mesh.ARRAY_VERTEX][near].distance_squared_to(mouth):
			near = i
	st.set_color(data[Mesh.ARRAY_COLOR][near])
	for i in line.size():
		var along: Vector4 = line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var side: Vector2 = Vector2(along.x, along.y).normalized().orthogonal() * line[i].z
		for c in [Vector2(line[i].x, line[i].y) - side, Vector2(line[i].x, line[i].y) + side]:
			st.set_uv(Vector2((c.x - box.position.x) / box.size.x, (c.y - box.position.z) / box.size.z))
			st.add_vertex(Vector3(c.x, line[i].w, c.y))
	st.set_material(water.get_active_material(0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# Alle sichtbaren Teile eines fertigen Baums in einem Mesh, in den Maßen des Modells.
func _mesh_of(model: Node3D) -> ArrayMesh:
	var by_material := {}
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree():
			continue
		for s in m.mesh.get_surface_count():
			var st: SurfaceTool = by_material.get_or_add(m.get_active_material(s), SurfaceTool.new())
			st.append_from(m.mesh, s, model.global_transform.affine_inverse() * m.global_transform)
	var mesh := ArrayMesh.new()
	for mat in by_material:
		by_material[mat].set_material(mat)
		by_material[mat].commit(mesh)
	return mesh
