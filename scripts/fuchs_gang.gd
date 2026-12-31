class_name FuchsGang
extends Node
# Laufanimation für den Fuchs, wie laufen.gd bei Domowoi: hängt als Kind an seinem Modell und schaut nur, wie weit es sich bewegt.
# Der Shader (shaders/fuchs.gdshader) bewegt Beine, Schwanz und Kopf. sniff setzt fuchs.gd, wenn er am Boden schnuppert,
# turn und look beim Drehen: der Kopf schaut zuerst hin, dann biegt sich der Rücken in die Kurve.

const SHADER := preload("res://shaders/fuchs.gdshader")
const STEPS := 34.0 # Takt: Radiant pro Meter Weg bei der Anfangsgröße, der satte große Fuchs macht größere Schritte
const BLEND := 6.0
const BOB := 0.0015 # so weit wippt der Körper (Maße des Modells)

var sniff := false
var turn := 0.0 # so schnell dreht er sich gerade (Radiant pro Sekunde)
var look := 0.0 # dorthin will er schauen (Radiant, vom Körper aus)
var bend := 0.0
var head := 0.0
var phase := 0.0
var strength := 0.0 # 0 = steht, 1 = läuft
var nose := 0.0 # 0 = Kopf oben, 1 = Nase am Boden
var tail := 0.0
var last: Vector3
var size: float
var meshes: Array[MeshInstance3D] = []

@onready var model: Node3D = get_parent()
@onready var body: Node3D = model.get_child(0)
@onready var rest := body.position


func _ready() -> void:
	last = model.global_position
	size = model.global_basis.get_scale().x
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var t := model.global_transform.affine_inverse() * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var old := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var m := ShaderMaterial.new()
			m.shader = SHADER
			m.set_shader_parameter("ins_modell", t)
			m.set_shader_parameter("ins_mesh", t.affine_inverse())
			m.set_shader_parameter("farbe", old.albedo_color)
			m.set_shader_parameter("rauheit", old.roughness)
			mi.set_surface_override_material(s, m)
		mi.extra_cull_margin = 0.1
		meshes.append(mi)


func _process(delta: float) -> void:
	var way := model.global_position - last
	last = model.global_position
	way.y = 0
	strength = move_toward(strength, 1.0 if way.length() > 0.0001 else 0.0, BLEND * delta)
	phase = fmod(phase + minf(way.length(), 0.1) * STEPS * size / model.global_basis.get_scale().x, TAU)
	if strength == 0.0:
		phase = 0.0
	nose = lerpf(nose, (0.85 + 0.15 * sin(tail * 4.0)) if sniff else 0.0, 1.0 - exp(-5.0 * delta)) # schnuppert in kleinen Zügen
	tail += delta * lerpf(2.0, 7.0, strength)
	bend = lerpf(bend, clampf(turn * 2.2, -5.0, 5.0), 1.0 - exp(-6.0 * delta))
	head = lerpf(head, clampf(look, -0.8, 0.8), 1.0 - exp(-7.0 * delta))
	body.position.y = rest.y + BOB * absf(sin(phase)) * strength
	for mi in meshes:
		mi.set_instance_shader_parameter("schritt", phase)
		mi.set_instance_shader_parameter("tempo", strength)
		mi.set_instance_shader_parameter("schnuppern", nose)
		mi.set_instance_shader_parameter("wedeln", tail)
		mi.set_instance_shader_parameter("kurve", bend)
		mi.set_instance_shader_parameter("blick", head)
