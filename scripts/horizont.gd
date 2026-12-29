@tool
extends Node3D
# Kulisse hinter dem Kartenrand: gebogene Bänder mit gemalten Silhouetten in mehreren Abständen.
# Nah ein Waldring, in einer Richtung dahinter ein Dorf mit Rauch aus den Schornsteinen, ganz hinten Hügel.
# Weil die Bänder verschieden weit weg sind, verschieben sie sich beim Laufen gegeneinander (Parallaxe).
# Unbeleuchtet und ohne Schatten; der Nebel aus wetter.gd lässt die fernen Schichten verblassen.

const DIR := "res://textures/horizont/"

const CENTER := Vector3(Karte.CENTER.x, 0, Karte.CENTER.y) # Mitte der Karte
@export var village_angle := 164.0 # Richtung zum Dorf in Grad (0 = +z, 90 = +x); 164 = genau vor dem Spieler beim Start

@export_group("Wald")
@export var forest_radius := 35.0 # muss hinter den Bäumen von waldrand.gd liegen, auch an den Ecken der Karte (bis 34)
@export var forest_height := 9.0
@export var forest_bottom := -2.5
@export var forest_segments := 9

@export_group("Dorf")
@export var village_radius := 40.0
@export var village_height := 16.0
@export var village_bottom := -1.0

@export_group("Hügel")
@export var hills_radius := 90.0
@export var hills_height := 45.0
@export var hills_bottom := -5.0
@export var hills_repeat := 3


func _ready() -> void:
	for c in get_children():
		c.free() # im Editor bei jedem Laden neu bauen
	var a_village := deg_to_rad(village_angle)

	# Waldring: das Stück vor dem Dorf ist niedrig, damit man darüber die Dächer sieht
	var forest := ArrayMesh.new()
	var seg := TAU / forest_segments
	var tex_of := {}
	for i in forest_segments:
		var a0 := a_village - seg / 2 + i * seg
		var tex := "Wald_niedrig.png" if i == 0 else "Wald_%d.png" % (i % 3 + 1)
		if not tex_of.has(tex):
			tex_of[tex] = _begin()
		_strip(tex_of[tex], forest_radius, a0, a0 + seg, forest_bottom, forest_height, 0.0, 1.0)
	for tex in tex_of:
		_commit(forest, tex_of[tex], tex)
	_add("Wald", forest)

	# Dorf: ein Band, so breit wie das Bild es verlangt (Seitenverhältnis 2:1)
	var span := village_height * 2.0 / village_radius
	var st := _begin()
	_strip(st, village_radius, a_village - span / 2, a_village + span / 2, village_bottom, village_height, 0.0, 1.0)
	var village := ArrayMesh.new()
	_commit(village, st, "Dorf.png")
	_add("Dorf", village)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "Dorf_Schornsteine.json"))
	for c in info.chimneys:
		var a: float = a_village - span / 2 + c[0] * span
		var pos := CENTER + Vector3(sin(a), 0, cos(a)) * (village_radius - 0.3)
		pos.y = village_bottom + (1.0 - c[1]) * village_height
		_add_smoke(pos)

	# Hügel: nahtloses Bild, mehrmals rundum
	st = _begin()
	_strip(st, hills_radius, 0.0, TAU, hills_bottom, hills_height, 0.0, float(hills_repeat), 96)
	var hills := ArrayMesh.new()
	_commit(hills, st, "Huegel.png")
	_add("Huegel", hills)


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


# Gebogenes Band auf einem Kreis um CENTER, von Winkel a0 bis a1; u läuft von u0 bis u1 mit.
func _strip(st: SurfaceTool, r: float, a0: float, a1: float, bottom: float, h: float, u0: float, u1: float, steps := 8) -> void:
	for s in steps:
		var t0 := float(s) / steps
		var t1 := float(s + 1) / steps
		var p0 := CENTER + Vector3(sin(lerpf(a0, a1, t0)), 0, cos(lerpf(a0, a1, t0))) * r
		var p1 := CENTER + Vector3(sin(lerpf(a0, a1, t1)), 0, cos(lerpf(a0, a1, t1))) * r
		var ua := lerpf(u0, u1, t0)
		var ub := lerpf(u0, u1, t1)
		var quad := [[p0, bottom + h, ua, 0.0], [p1, bottom + h, ub, 0.0], [p1, bottom, ub, 1.0],
			[p0, bottom + h, ua, 0.0], [p1, bottom, ub, 1.0], [p0, bottom, ua, 1.0]]
		for v in quad:
			st.set_uv(Vector2(v[2], v[3]))
			st.add_vertex(Vector3(v[0].x, v[1], v[0].z))


func _commit(mesh: ArrayMesh, st: SurfaceTool, tex: String) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = load(DIR + tex)
	st.set_material(m)
	st.commit(mesh)


func _add(node_name: String, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# Langsam aufsteigender, vom Wind leicht verwehter Rauch über einem Schornstein.
func _add_smoke(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = pos # Horizont liegt im Ursprung
	p.amount = 8
	p.lifetime = 7.0
	p.preprocess = 7.0 # schon beim Start qualmt es
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0.12, 0.03, 0.0) # Wind
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.add_point(Vector2(0, 0.6))
	p.scale_amount_curve.add_point(Vector2(1, 3.0))
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	var quad := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load(DIR + "Rauch.png")
	quad.material = m
	p.mesh = quad
	add_child(p)
