@tool
extends Node3D
# Birke.glb: jeder Zweig ist im Modell nur ein flaches Bild und verschwindet, wenn man genau von der Seite schaut.
# Hier bekommt jeder Zweig zwei weitere Bilder, um seine eigene Achse gedreht. So sieht man ihn von überall.
# Außerdem wird der Stamm schlanker: er ist krumm, darum schrumpft er in jeder Höhe zu seiner eigenen Mitte hin,
# und die Zweige rücken mit, damit sie am Stamm bleiben.

const TRUNK := 0.7 # Dicke des Stamms gegenüber dem Modell (Radius in hindernisse.gd passt dazu)
const SLICES := 24 # in so vielen Höhen wird die Mitte des Stamms gemessen
const CARDS := 3 # Bilder pro Zweig
const ALPHA := 0.3 # ab dieser Deckkraft wird gezeichnet, niedriger = dichteres Laub aus der Ferne
# Bild -> [Ansatz am Stamm, Spitze] des gemalten Zweigs (0..1, von links oben)
const AXES := {
	"unnamed": [Vector2(0.18, 0.54), Vector2(0.70, 0.12)],
	"IMG_8242": [Vector2(0.50, 0.52), Vector2(0.50, 0.08)],
	"IMG_8243": [Vector2(0.10, 0.57), Vector2(0.86, 0.45)],
}

static var trunk: ArrayMesh # der schlanke Stamm, ebenfalls für alle Birken
static var middle: PackedVector2Array = [] # Mitte des Stamms (x, z) je Höhe, von unten nach oben
static var low := 0.0 # Höhe des Stamms unten und oben
static var high := 0.0
static var leaves: ArrayMesh # alle Zweige in einem Mesh (eine Fläche pro Bild), einmal gebaut und von allen Birken benutzt

var built := false # nicht als Metadatum: das würde der Editor mit der Szene speichern, und der Baum bliebe unfertig


func _ready() -> void:
	if built:
		return
	built = true
	var cards: Array[MeshInstance3D] = []
	var wood: MeshInstance3D
	for part in get_children():
		if part is MeshInstance3D: # das andere Kind ist der Stamm
			cards.append(part)
			part.hide()
		else:
			wood = part.find_children("*", "MeshInstance3D", true, false)[0]
	if trunk == null:
		trunk = _slim(wood)
	wood.mesh = trunk
	if leaves == null:
		leaves = _build(cards)
	var crown := MeshInstance3D.new()
	crown.mesh = leaves
	add_child(crown)


func _build(cards: Array[MeshInstance3D]) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for picture in AXES:
		var from := _on_card(AXES[picture][0])
		var axis := (_on_card(AXES[picture][1]) - from).normalized()
		var st := SurfaceTool.new()
		var mat: StandardMaterial3D
		for card in cards:
			var source: StandardMaterial3D = card.get_active_material(0)
			if not source.albedo_texture.resource_path.contains(picture):
				continue
			mat = source
			for i in CARDS:
				var turn := Transform3D(Basis(axis, PI * i / CARDS), Vector3.ZERO)
				st.append_from(card.mesh, 0, Transform3D(Basis(), _inward(card.transform * from)) * card.transform * Transform3D(Basis(), from) * turn * Transform3D(Basis(), -from))
		mat = mat.duplicate()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(mat)
		st.commit(mesh)
	return mesh


# Stamm in jeder Höhe zur Mitte hin zusammenziehen.
func _slim(wood: MeshInstance3D) -> ArrayMesh:
	var to_tree := global_transform.affine_inverse() * wood.global_transform
	var back := to_tree.affine_inverse()
	var box := to_tree * wood.mesh.get_aabb()
	low = box.position.y
	high = box.end.y
	var from: PackedVector2Array = []
	var to: PackedVector2Array = []
	for i in SLICES + 1:
		from.append(Vector2.INF)
		to.append(-Vector2.INF)
	for s in wood.mesh.get_surface_count():
		for v: Vector3 in wood.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var p := to_tree * v
			var i := roundi((p.y - low) / (high - low) * SLICES)
			from[i] = from[i].min(Vector2(p.x, p.z))
			to[i] = to[i].max(Vector2(p.x, p.z))
	middle.clear()
	for i in SLICES + 1:
		middle.append((from[i] + to[i]) / 2 if from[i].is_finite() else middle[i - 1])
	var mesh := ArrayMesh.new()
	for s in wood.mesh.get_surface_count():
		var a := wood.mesh.surface_get_arrays(s)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in points.size():
			var p := to_tree * points[i]
			points[i] = back * (p + _inward(p))
		a[Mesh.ARRAY_VERTEX] = points
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(s, wood.mesh.surface_get_material(s))
	return mesh


# So weit rückt ein Punkt des Baums waagerecht zur Mitte des Stamms, wenn der Stamm schlanker wird.
func _inward(p: Vector3) -> Vector3:
	var at := clampf((p.y - low) / (high - low), 0.0, 1.0) * SLICES
	var c := middle[floori(at)].lerp(middle[ceili(at)], at - floorf(at))
	return Vector3(c.x - p.x, 0, c.y - p.z) * (1.0 - TRUNK)


# Punkt im Bild -> Punkt auf der Fläche (2 x 2 groß, liegt in x und z)
func _on_card(uv: Vector2) -> Vector3:
	return Vector3(uv.x * 2 - 1, 0, uv.y * 2 - 1)
