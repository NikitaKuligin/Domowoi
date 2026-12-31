extends Node3D
# Macht Haus, Bäume, Stümpfe, Boote, Schilder und Figuren fest: der Spieler läuft nicht mehr hindurch (Gruppe "Hindernis", Karte.push_out),
# und die Kamera bleibt davor stehen (StaticBody3D, der SpringArm3D des Spielers stößt daran).
# Beim Start werden alle Modelle der Szene (und im Knoten Wald) am Dateinamen erkannt. Ein neuer Baum derselben Art geht also von selbst,
# eine neue Art braucht nur eine Zeile in ROUND oder BOXES. Laub und Zweige sind durchlässig, nur der Stamm zählt.

# Datei -> [Mitte (x, z), Radius, Höhe], in Maßen des Modells (die Größe des Knotens kommt dazu)
const ROUND := {
	"Birke.glb": [Vector2(0.05, -0.48), 0.32, 5.5],
	"Tannenbaum.glb": [Vector2.ZERO, 0.5, 3.4], # breiter als der Stamm: die unteren Zweige reichen bis zum Boden
	"Stumpf.glb": [Vector2(-0.01, 0.1), 0.38, 1.3],
	"Stumpf hoch mit Baumpilz.glb": [Vector2(-0.03, 0.12), 0.38, 1.4],
	"Baumstumpf.glb": [Vector2(-0.03, 0.03), 0.46, 1.2],
	"Stumpf mit Baumpilz.glb": [Vector2(-0.02, 0.02), 0.45, 1.0],
	"Birkenstamm.glb": [Vector2(0.05, -0.48), 0.45, 5.5],
	"Tannenstamm.glb": [Vector2.ZERO, 0.43, 3.0],
}
# Datei -> Rechtecke (x, z) in Maßen des Modells
const BOXES := {
	"Haus.glb": [Rect2(-1.23, -1.17, 2.39, 3.28), Rect2(-0.82, 2.1, 0.77, 0.67)], # Boden mit Veranda, Treppe
	"Baum gefallen.glb": [Rect2(-0.9, -0.35, 9.9, 0.9)],
	"Melnitsa.glb": [Rect2(-1.9, -1.8, 3.8, 3.6)],
	"Stein.glb": [Rect2(-0.5, -0.5, 1.0, 1.0)],
}


# Für die Kamera die echte Form: unter Dach und Veranda des Hauses passt sie, durch die Mühle über dem Sockel nicht.
const EXACT := ["Haus.glb", "Melnitsa.glb"]

# Schilder (Datei oder Name in den Accessoirs) -> Radius des Pfostens in Metern. Die Kamera stößt nicht daran.
const POSTS := { "Wegweiser.glb": 0.05, "Wegweiser Sumpf.glb": 0.05, "Sumpf Wegweiser Original": 0.05 }
const BOATS := ["Boot", "Altes Boot"] # in den Accessoirs
# Figuren: Knoten -> Radius. Sie laufen herum, darum ist der Knoten selbst das Hindernis.
const PEOPLE := { "%Alyonuschka": 0.11, "%Kolobok": 0.07, "%Fuchs": 0.08, "%Frog": 0.07 }


func _ready() -> void:
	for path in PEOPLE:
		var figure: Node3D = get_node(path)
		figure.set_meta("radius", PEOPLE[path])
		figure.add_to_group("Hindernis")
	for n in get_parent().get_children() + get_node("%Accessoirs").get_children():
		var r: float = POSTS.get(n.scene_file_path.get_file(), POSTS.get(String(n.name), 0.0))
		if r > 0.0:
			var foot := _foot(n)
			var post := _body(null, Transform3D(Basis(), foot))
			post.set_meta("radius", r)
			post.add_to_group("Hindernis")
		elif String(n.name) in BOATS:
			_boat(n)
	for n in get_parent().get_children() + get_node("../Wald").get_children():
		var file := n.scene_file_path.get_file()
		if ROUND.has(file):
			_round(n, ROUND[file])
		for rect: Rect2 in BOXES.get(file, []):
			_box(n, rect, not file in EXACT)
		if file in EXACT:
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				var shape := CollisionShape3D.new()
				shape.shape = m.mesh.create_trimesh_shape()
				var body := StaticBody3D.new()
				body.add_child(shape)
				m.add_child(body)


func _round(n: Node3D, data: Array) -> void:
	var s := n.global_basis.get_scale()
	var shape := CylinderShape3D.new()
	shape.radius = data[1] * s.x
	shape.height = data[2] * s.y
	var at := n.global_transform * Vector3(data[0].x, 0, data[0].y)
	var body := _body(shape, Transform3D(Basis(), Vector3(at.x, Karte.surface(at) + shape.height / 2, at.z)))
	body.set_meta("radius", shape.radius)
	n.set_meta("stamm", body) # wird die Birke gefällt, kommt auch das Hindernis weg (holz.gd)
	body.add_to_group("Hindernis")


# solid = auch die Kamera stößt an das Rechteck
func _box(n: Node3D, rect: Rect2, solid: bool) -> void:
	var s := n.global_basis.get_scale()
	var shape := BoxShape3D.new()
	shape.size = Vector3(rect.size.x * s.x, 0.25, rect.size.y * s.z)
	var at := n.global_transform * Vector3(rect.get_center().x, 0, rect.get_center().y)
	var turn := Basis(Vector3.UP, atan2(-n.global_basis.x.z, n.global_basis.x.x)) # nur die Drehung um die Hochachse
	var body := _body(shape if solid else null, Transform3D(turn, Vector3(at.x, Karte.surface(at) + 0.1, at.z)))
	body.set_meta("box", Vector2(shape.size.x, shape.size.z) / 2)
	body.add_to_group("Hindernis")


# Alle Punkte eines Modells in der Welt.
func _points(n: Node3D) -> PackedVector3Array:
	var all := PackedVector3Array()
	for m: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			all.append_array(m.global_transform * (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return all


# Unterster Punkt: dort steckt der Pfosten im Boden.
func _foot(n: Node3D) -> Vector3:
	var foot := Vector3(0, INF, 0)
	for p in _points(n):
		if p.y < foot.y:
			foot = p
	return foot


# Rechteck um ein Boot, so gedreht, dass es möglichst klein ist (die Boote sind in der Szene verzerrt).
func _boat(n: Node3D) -> void:
	var points := _points(n)
	var best := INF
	var turn: Basis
	var rect: Rect2
	for i in 18:
		var b := Basis(Vector3.UP, PI / 2 * i / 18)
		var inv := b.inverse()
		var r := Rect2()
		for k in points.size():
			var q := inv * points[k]
			r = Rect2(q.x, q.z, 0, 0) if k == 0 else r.expand(Vector2(q.x, q.z))
		if r.get_area() < best:
			best = r.get_area()
			turn = b
			rect = r
	var mid := rect.get_center()
	var body := _body(null, Transform3D(turn, turn * Vector3(mid.x, 0, mid.y)))
	body.set_meta("box", rect.size / 2 * 0.9) # Bug und Heck sind rund
	body.add_to_group("Hindernis")


func _body(shape: Shape3D, t: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	if shape:
		var c := CollisionShape3D.new()
		c.shape = shape
		body.add_child(c)
	add_child(body)
	body.global_transform = t
	return body
