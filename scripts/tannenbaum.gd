@tool
extends Node3D
# Macht aus Tannenbaum.glb eine volle Tanne: im Modell hat jede Etage nur einen Zweig und der Stamm ist sehr dick.
# Aus dem untersten Zweig werden hier alle Etagen gebaut: rundum, nach oben immer kleiner, die Spitzen hängen nach unten,
# damit man auch aus Domowois Höhe auf die grüne Oberseite schaut. Der Stamm wird schlanker.
# Wie hoch und breit die Tanne ist, bestimmt die Größe des Knotens in der Szene.
# Ist das Modell einmal selbst vollständig, einfach dieses Skript vom Knoten entfernen.

const LEVELS := 9 # Etagen
const BRANCHES := 9 # Zweige pro Etage
const BOTTOM := 0.75 # Höhe der untersten Etage (Maße des Modells)
const TOP := 3.05 # Höhe der obersten, knapp über dem Ende des Stamms
const WIDE := 1.25 # Größe der Zweige unten
const NARROW := 0.3 # und oben
const DROOP := 0.45 # so weit hängen die Zweige (Radiant), an der Spitze mehr
const OUT := 0.75 # so weit rücken die Zweige nach außen (Anteil ihrer Größe)
const TRUNK := 0.28 # Dicke des Stamms gegenüber dem Modell

static var needles: ArrayMesh # alle Zweige in einem Mesh, einmal gebaut und von allen Tannen gemeinsam benutzt

var built := false # nicht als Metadatum: das würde der Editor mit der Szene speichern, und der Baum bliebe unfertig


func _ready() -> void:
	if built:
		return
	built = true
	var source: MeshInstance3D
	for part: Node3D in get_children():
		if part is MeshInstance3D: # die Zweige sind einzelne Meshes, von unten nach oben
			if source == null:
				source = part
			part.hide()
		else:
			part.transform = part.transform.scaled(Vector3(TRUNK, 1, TRUNK))
	if needles == null:
		needles = _build(source)
	var crown := MeshInstance3D.new()
	crown.mesh = needles
	add_child(crown)


func _build(source: MeshInstance3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	var mat: BaseMaterial3D = source.get_active_material(0).duplicate()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR # ausgeschnitten statt halb durchsichtig, sonst stimmt die Reihenfolge nicht
	mat.alpha_scissor_threshold = 0.3
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.roughness = 1.0 # sonst glänzen die Zweige gegen die Sonne grau
	mat.metallic_specular = 0.0
	for level in LEVELS:
		var t := float(level) / (LEVELS - 1)
		var size := lerpf(WIDE, NARROW, t)
		var at := Transform3D(source.basis.orthonormalized().scaled(Vector3.ONE * size), Vector3.LEFT * OUT * size)
		at = at.rotated(Vector3.BACK, DROOP + 0.5 * t * t) # im Bild zeigt der Zweig nach links, das breite Ende sinkt
		at.origin.y += lerpf(BOTTOM, TOP, t)
		var mesh := _two_sided(source.mesh, at.basis)
		for i in BRANCHES:
			st.append_from(mesh, 0, at.rotated(Vector3.UP, TAU * (i + 0.5 * (level % 2)) / BRANCHES)) # auf Lücke
	st.set_material(mat)
	return st.commit()


# Der Zweig mit zwei echten Seiten, beide beleuchtet wie eine Oberseite (nach oben und außen), sonst ist er von unten schwarz.
func _two_sided(source: Mesh, basis_of_branch: Basis) -> ArrayMesh:
	var a := source.surface_get_arrays(0)
	var n := (basis_of_branch.transposed() * Vector3(-0.6, 1, 0)).normalized()
	var normals := PackedVector3Array()
	normals.resize(a[Mesh.ARRAY_VERTEX].size())
	normals.fill(n)
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TANGENT] = null
	var front: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var back := front.duplicate()
	back.reverse()
	a[Mesh.ARRAY_INDEX] = front + back
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh
