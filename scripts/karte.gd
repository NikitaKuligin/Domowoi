class_name Karte
extends RefCounted
# Abfragen zur Karte über vorberechnete Bilder (1024 x 1024, decken x und z von -12 bis 12 ab).
# Wassermaske: weiß = Sumpfwasser, schwarz = Land oder Steg.
# Höhenkarte: Boden bzw. Oberkante der Stegbretter; schwarz = HEIGHT_MIN, weiß = HEIGHT_MAX.
# Sumpfgebiet (256 x 256): Wasser plus Inseln und Ufer bis ca. 1 m daneben, hier darf Kikimora laufen.
# Sumpfnebel (256 x 256): Anteil Sumpfwasser im Umkreis von 1,5 m (ohne den Fluss), steuert das Wetter.
# Ändert sich das Gelände, müssen die Bilder neu erzeugt werden.
# Die Karte wurde später um SCALE vergrößert (Lage und Höhe). Die Bilder gelten weiter für die alte Größe,
# deshalb wird beim Nachschlagen durch SCALE geteilt und die Höhe mit SCALE malgenommen.

const SCALE := 1.5
const EXTENT := 12.0 # in alten Maßen, also vor SCALE
const HEIGHT_MIN := -0.3
const HEIGHT_MAX := 0.2
const WATER_Y := -0.0229 * SCALE # Höhe der Wasseroberfläche im Sumpf
# In heutigen Metern (nach SCALE): Kartenmitte (x, z) für Minikarte und Horizont,
# und Seitenlänge des Kartenbilds von oben (textures/ui/Karte_oben.png, tools/karte_backen.gd).
const CENTER := Vector2(-0.5, -0.25)
const TOP_VIEW_SIZE := 35.5
# Grundfläche des Geländes (x, z). Dahinter liegt die Wiese von waldrand.gd: am Rand so hoch wie das Gelände,
# bis EDGE_WIDTH Meter weiter draußen auf MEADOW_Y abfallend.
const LAND := Rect2(-17.731, -17.288, 35.397, 34.805)
const EDGE_WIDTH := 3.0
const MEADOW_Y := -0.024

static var water_mask: Image = preload("res://textures/swamp/Wassermaske.png").get_image()
static var height_map: Image = preload("res://textures/terrain/Hoehenkarte.png").get_image()
static var swamp_area: Image = preload("res://textures/swamp/Sumpfgebiet.png").get_image()
# Grasmaske (512 x 512): rot = Wiese, grün = Moos, schwarz = Weg (tools/gras_backen.gd).
static var grass_mask: Image = preload("res://textures/terrain/Grasmaske.png").get_image()
static var swamp_fog: Image = preload("res://textures/swamp/Sumpfnebel.png").get_image()
# Hingelegte Holzbretter über dem Wasser (holz.gd): [von, bis, halbe Breite, Höhe der Oberkante].
# Dort ist kein Wasser mehr, man läuft auf dem Brett.
static var bridges: Array = []
# Der Fluss hinter dem Kartenrand (waldrand.gd): Linien aus dicht liegenden Punkten (x, z, halbe Breite, Höhe).
static var rivers: Array = []


static func is_water(p: Vector3) -> bool:
	if not LAND.has_point(Vector2(p.x, p.z)):
		return to_river(p) < 0.0
	if _sample(water_mask, p) > 0.5:
		return bridge_top(p) == -INF
	if LAND.grow(-3.0).has_point(Vector2(p.x, p.z)):
		return false
	# an den Mündungen liegt das Wasser von waldrand.gd über dem Gelände
	var ground := height(p)
	for line in rivers:
		for q: Vector4 in line:
			if q.w > ground and Vector2(p.x - q.x, p.z - q.y).length() < q.z:
				return true
	return false


# Abstand zum Ufer des Flusses hinter dem Kartenrand, negativ = im Wasser.
static func to_river(p: Vector3) -> float:
	var best := INF
	for line in rivers:
		for q: Vector4 in line:
			best = minf(best, Vector2(p.x - q.x, p.z - q.y).length() - q.z)
	return best


static func in_swamp(p: Vector3) -> bool:
	return _sample(swamp_area, p) > 0.5


# Wiese, also nicht Weg, Moos, Wasser oder ein hingelegtes Brett.
static func is_grass(p: Vector3) -> bool:
	return _sample(grass_mask, p) > 0.5 and not is_water(p) and bridge_top(p) == -INF


# Weg: weder Wiese noch Moos.
static func is_path(p: Vector3) -> bool:
	return _sample(grass_mask, p) < 0.5 and _sample(grass_mask, p, 1) < 0.5


# 0 = kein Sumpfwasser in der Nähe, 1 = nur Wasser ringsum.
static func swamp_density(p: Vector3) -> float:
	return _sample(swamp_fog, p)


static func height(p: Vector3) -> float:
	var flat := Vector2(p.x, p.z)
	var rim := flat.clamp(LAND.position + Vector2(0.1, 0.1), LAND.end - Vector2(0.1, 0.1))
	if LAND.has_point(flat):
		rim = flat
	var h := lerpf(HEIGHT_MIN, HEIGHT_MAX, _sample(height_map, Vector3(rim.x, 0, rim.y))) * SCALE
	if rim == flat:
		return h
	# hinter dem Rand: zur Wiese hin und am Ufer flacher
	var out := flat.distance_to(flat.clamp(LAND.position, LAND.end))
	var bank := lerpf(1.0, smoothstep(0.0, 0.6, to_river(p)), smoothstep(0.0, 0.5, out))
	return lerpf(MEADOW_Y, maxf(h, MEADOW_Y), (1.0 - smoothstep(1.2, EDGE_WIDTH, out)) * bank)


static func _sample(img: Image, p: Vector3, channel := 0) -> float:
	p /= SCALE
	var size := img.get_size()
	var px := clampi(int((p.x + EXTENT) / (2.0 * EXTENT) * size.x), 0, size.x - 1)
	var pz := clampi(int((p.z + EXTENT) / (2.0 * EXTENT) * size.y), 0, size.y - 1)
	return img.get_pixel(px, pz)[channel]


# Höhe, auf der man steht: Boden oder, wo er tiefer liegt, Wasseroberfläche.
static func surface(p: Vector3) -> float:
	return maxf(maxf(height(p), WATER_Y), bridge_top(p))


# Oberkante des Bretts, auf dem p (waagerecht) liegt, sonst -INF.
static func bridge_top(p: Vector3) -> float:
	var top := -INF
	for b in bridges:
		var a := Vector2(b[0].x, b[0].z)
		var c := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, Vector2(b[1].x, b[1].z))
		if c.distance_to(Vector2(p.x, p.z)) < b[2]:
			top = maxf(top, b[3])
	return top


# Schiebt Punkt p aus allen Hindernissen heraus (Gruppe "Hindernis"): rund mit Meta "radius" oder rechteckig mit Meta "box"
# (halbe Breite und Tiefe, gedreht wie der Knoten). Haus, Bäume, Boote, Schilder und Figuren macht hindernisse.gd, das Dornentor kamm.gd.
# Was unsichtbar ist, steht nicht im Weg. ignore = Figuren, die nicht zählen (die laufende selbst und ihr Ziel).
# r = Radius der Figur. Wer gegen ein Hindernis läuft, gleitet so an seinem Rand entlang.
static func push_out(p: Vector3, r: float, ignore: Array[Node3D] = []) -> Vector3:
	for h: Node3D in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("Hindernis"):
		if h in ignore or not h.is_visible_in_tree():
			continue
		if h.has_meta("box"):
			var half: Vector2 = h.get_meta("box")
			var local := h.global_transform.affine_inverse() * p
			var q := Vector2(local.x, local.z)
			var edge := q.clamp(-half, half) # nächster Punkt des Rechtecks
			if edge == q: # steckt drin: zur nächsten Seite hinaus
				var depth := half - q.abs()
				if depth.x < depth.y:
					q.x = (half.x + r) * (1.0 if q.x >= 0 else -1.0)
				else:
					q.y = (half.y + r) * (1.0 if q.y >= 0 else -1.0)
			elif edge.distance_to(q) < r:
				q = edge + (q - edge).normalized() * r
			else:
				continue
			var out := h.global_transform * Vector3(q.x, local.y, q.y)
			p.x = out.x
			p.z = out.z
			continue
		var to := Vector2(p.x - h.global_position.x, p.z - h.global_position.z)
		var min_dist: float = h.get_meta("radius") + r
		if to.length() < min_dist:
			to = (to.normalized() if to.length() > 0.001 else Vector2.RIGHT) * min_dist
			p.x = h.global_position.x + to.x
			p.z = h.global_position.z + to.y
	return p
