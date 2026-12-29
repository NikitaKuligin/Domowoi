class_name Laufen
extends Node
# Laufanimation für Domowoi: hängt als Kind an seinem Modell und schaut nur, wie weit es sich waagerecht bewegt.
# Das Modell hat kein Skelett, darum bewegt ein Shader (shaders/laufen.gdshader) Beine, Schuhe und Arme.
# Der Takt folgt dem Weg: hungrig macht er also von selbst langsamere Schritte, beim Stehen kommt er zur Ruhe.

signal step(speed: float) # ein Fuß berührt gerade den Boden (für die Schrittgeräusche), speed in m/s

const SHADER := preload("res://shaders/laufen.gdshader")
# Materialname im Modell -> Teil im Shader. Die Hände heißen im Modell "Augen".
const PARTS := { "Hose": 0, "Beine": 0, "Schuhe": 1, "_rmel": 2, "Augen": 2 }
const STEPS := 19.0 # Takt: Radiant pro Meter Weg (2 PI = ein Schritt links und einer rechts)
const LEG_ANGLE := 0.6 # größter Ausschlag der Beine (Radiant)
const LEG_LENGTH := 0.55 # Hüfte bis Sohle in Maßen des Modells
const SOLE := 0.045
const SWAY := 0.05 # so weit wiegt sich der Körper zur Seite (Radiant)
const BLEND := 8.0 # wie schnell er in den Schritt kommt und wieder zur Ruhe (pro Sekunde)

var phase := 0.0
var strength := 0.0 # 0 = steht, 1 = läuft
var last: Vector3

@onready var model: Node3D = get_parent()
@onready var body: Node3D = model.get_child(0)
@onready var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]


func _ready() -> void:
	last = model.global_position
	for s in mesh.mesh.get_surface_count():
		var old := mesh.mesh.surface_get_material(s) as StandardMaterial3D
		if old == null or not PARTS.has(old.resource_name):
			continue
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("farbe", old.albedo_texture)
		m.set_shader_parameter("rau_metall", old.roughness_texture)
		m.set_shader_parameter("vertexfarben", old.vertex_color_use_as_albedo)
		m.set_shader_parameter("teil", PARTS[old.resource_name])
		m.set_shader_parameter("bein_winkel", LEG_ANGLE)
		mesh.set_surface_override_material(s, m)


func _process(delta: float) -> void:
	var way := model.global_position - last
	last = model.global_position
	way.y = 0
	strength = move_toward(strength, 1.0 if way.length() > 0.0001 else 0.0, BLEND * delta)
	var before := phase
	phase += minf(way.length(), 0.1) * STEPS
	if floori(phase / PI + 0.5) != floori(before / PI + 0.5): # bei PI/2 und 3 PI/2 setzt der vordere Fuß auf (heben wechselt das Vorzeichen)
		step.emit(way.length() / delta)
	phase = fmod(phase, TAU)
	if strength == 0.0:
		phase = 0.0 # der nächste Schritt beginnt wieder aus dem Stand
	var swing := sin(phase) * strength
	mesh.set_instance_shader_parameter("schwung", swing)
	mesh.set_instance_shader_parameter("heben", cos(phase) * strength)
	# Gespreizte Beine sind kürzer: der Körper sinkt, die Sohle bleibt am Boden (SOLE gleicht Schuhspitze und Wiegen aus).
	body.position.y = SOLE * absf(swing) - LEG_LENGTH * (1.0 - cos(LEG_ANGLE * swing))
	body.rotation.z = SWAY * swing
