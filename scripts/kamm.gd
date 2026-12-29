extends MeshInstance3D
# Gold-Kamm aus den Accessoirs beim Haus (vorerst einfach golden eingefärbt, das Modell ist noch unbemalt).
# Steht der Spieler daneben und drückt E, kommt er ins Inventar.
# Von der Schnellleiste aus wirft Domowoi ihn in Blickrichtung (throw): er fliegt im Bogen, und wo er landet, wachsen
# zwei Büsche quer zur Wurfrichtung. Durch die kommt niemand hindurch (Gruppe "Hindernis", siehe Karte.push_out).
# Dort kann man ihn wieder aufheben (E), dann verschwinden die Büsche wieder.
# Erwischt Kikimora den Spieler, holt recall einen geworfenen Kamm samt Büschen zurück ins Inventar.

@export var pickup_radius := 0.4
@export var throw_range := 0.6 # so weit fliegt er (Meter), landet aber nie im Wasser
@export var throw_height := 0.4 # Höhe des Bogens
@export var throw_time := 0.6
@export var bush_radius := 0.2 # Hindernis-Radius eines Busches (der Busch ist ca. 0,4 m breit)
@export var icon: Texture2D = preload("res://textures/ui/Icon_Kamm.png")

const BUSCH := preload("res://models/environment/Busch/Busch.glb")

var lift: float # Höhe der Kamm-Mitte über dem Boden, wenn er liegt
var flying := false
var thrown := false # wurde schon einmal geworfen (liegt also nicht mehr beim Haus)
var flight: Tween
var bushes: Array[Node3D] = []

@onready var player: Node3D = get_tree().current_scene.get_node("%Player")
@onready var inventar: Control = get_tree().current_scene.get_node("%Inventar")


func _ready() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.78, 0.25)
	gold.metallic = 1.0
	gold.roughness = 0.3
	for mi in [self] + find_children("*", "MeshInstance3D", true, false): # Zähne sind eigene Kind-Meshes
		mi.material_override = gold
	lift = global_position.y - Karte.surface(global_position)
	Hinweis.add_to(self, "[E] Nehmen", _player_near)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		get_viewport().set_input_as_handled()
		_pick_up()


# Ein geworfener Kamm (liegt bei seinen Büschen oder fliegt noch) kommt zurück ins Inventar.
func recall() -> void:
	if thrown and visible:
		_pick_up()


func _pick_up() -> void:
	inventar.add(Inventar.KAMM, icon)
	thrown = false
	if flight:
		flight.kill()
	flying = false
	hide() # bleibt in der Szene, damit er wieder geworfen werden kann
	remove_bushes()


# Die Büsche verschwinden, der Kamm bleibt, wo er ist (auch Kikimora macht das, wenn sie sich durchgebissen hat).
func remove_bushes() -> void:
	for b in bushes:
		b.remove_from_group("Hindernis")
		var tween := b.create_tween()
		tween.tween_property(b, "scale", Vector3.ONE * 0.01, 0.4)
		tween.tween_callback(b.queue_free)
	bushes.clear()


# Von from aus in Richtung dir (waagerecht, Länge 1) werfen.
func throw(from: Vector3, dir: Vector3) -> void:
	var goal := from + dir * throw_range
	while (Karte.is_water(goal) or Karte.push_out(goal, 0.0) != goal) and goal.distance_to(from) > 0.3: # nicht ins Wasser oder ins Haus, lieber kürzer
		goal -= dir * 0.1
	goal.y = Karte.surface(goal) + lift
	var start := from + Vector3.UP * 0.15
	global_position = start
	show()
	flying = true
	thrown = true
	flight = create_tween()
	flight.tween_method(func(k: float): global_position = start.lerp(goal, k) + Vector3.UP * sin(k * PI) * throw_height,
		0.0, 1.0, throw_time)
	flight.tween_callback(_grow_bushes.bind(dir))


# Zwei Büsche nebeneinander, quer zur Wurfrichtung, knapp hinter dem Kamm.
func _grow_bushes(dir: Vector3) -> void:
	flying = false
	var side := Vector3(dir.z, 0, -dir.x)
	for s in [-1, 1]:
		var p: Vector3 = global_position + dir * (bush_radius + 0.05) + side * s * bush_radius
		var b: Node3D = BUSCH.instantiate()
		b.position = Vector3(p.x, Karte.surface(p), p.z)
		b.rotation.y = randf() * TAU
		b.scale = Vector3.ONE * 0.01
		b.set_meta("radius", bush_radius)
		b.add_to_group("Hindernis")
		get_tree().current_scene.add_child(b)
		b.create_tween().tween_property(b, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bushes.append(b)


func _player_near() -> bool:
	var to := player.global_position - global_position
	return visible and not flying and Vector2(to.x, to.z).length() < pickup_radius and not player.dying
