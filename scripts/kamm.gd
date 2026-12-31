extends MeshInstance3D
# Gold-Kamm aus den Accessoirs (vorerst einfach golden eingefärbt, das Modell ist noch unbemalt).
# Am Anfang hat ihn Alyonuschka, sie gibt ihn Domowoi im ersten Gespräch (give, alyonuschka.gd).
# Von der Schnellleiste aus wirft Domowoi ihn hinter sich (throw): er fliegt im Bogen, und wo er landet, wächst
# ein Tor aus zwei Steinen und Dornenranken quer zur Wurfrichtung aus dem Boden. Da kommt niemand hindurch (Gruppe "Hindernis", siehe Karte.push_out).
# Trifft er unterwegs Kikimora, wächst es genau um sie herum. Läuft sie in das Tor, bleibt sie in den Dornen hängen (kikimora.gd).
# Dort kann man ihn wieder aufheben (E), dann verschwindet das Tor wieder.
# Stirbt der Spieler, verschwindet nur das Tor (clear). Der Kamm bleibt an seiner Stelle liegen, bis er ihn wieder aufhebt.

@export var pickup_radius := 0.4
@export var throw_range := 0.6 # so weit fliegt er (Meter), landet aber nie im Wasser
@export var throw_height := 0.4 # Höhe des Bogens
@export var throw_time := 0.6
@export var hit_radius := 0.3 # so nah an Kikimora trifft er sie
@export var gate_scale := 0.35 # Größe des Tors gegenüber dem Modell
@export var icon: Texture2D = preload("res://textures/ui/Icon_Kamm.png")

const TOR := preload("res://models/environment/Tor/Tor.glb")
const TOR_HALF := Vector2(1.72, 0.47) # halbe Breite und Tiefe des Modells

var lift: float # Höhe der Kamm-Mitte über dem Boden, wenn er liegt
var flying := false
var land_at: Vector3 # dort landet er
var flight: Tween
var gate: Node3D # das Tor, solange es steht, sonst null

@onready var player: Node3D = get_tree().current_scene.get_node("%Player")
@onready var inventar: Control = get_tree().current_scene.get_node("%Inventar")
@onready var kikimora: Node3D = get_tree().current_scene.get_node("%Kikimora")


func _ready() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.78, 0.25)
	gold.metallic = 1.0
	gold.roughness = 0.3
	for mi in [self] + find_children("*", "MeshInstance3D", true, false): # Zähne sind eigene Kind-Meshes
		mi.material_override = gold
	lift = global_position.y - Karte.surface(global_position)
	hide() # hat noch Alyonuschka
	Hinweis.add_to(self, "[E] Nehmen", _player_near)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		get_viewport().set_input_as_handled()
		_pick_up()


# Alyonuschka gibt ihn Domowoi.
func give() -> void:
	_pick_up()


# Der Spieler ist gestorben: Tor weg, der Kamm liegt an seiner Stelle (auch wenn er gerade noch flog).
func clear() -> void:
	if flying:
		flight.kill()
		flying = false
		global_position = land_at
	remove_gate()


func _pick_up() -> void:
	inventar.add(Inventar.KAMM, icon)
	hide() # bleibt in der Szene, damit er wieder geworfen werden kann
	remove_gate()


# Hängt jemand mit Radius r an Stelle p im Tor?
func holds(p: Vector3, r: float) -> bool:
	if gate == null:
		return false
	var at := gate.global_transform.affine_inverse() * p
	var flat := Vector2(at.x, at.z)
	return flat.distance_to(flat.clamp(-TOR_HALF * gate_scale, TOR_HALF * gate_scale)) < r


# Das Tor versinkt, der Kamm bleibt, wo er ist (auch Kikimora macht das, wenn sie sich losgerissen hat).
func remove_gate() -> void:
	if gate == null:
		return
	gate.remove_from_group("Hindernis")
	var tween := gate.create_tween()
	tween.tween_property(gate.get_child(0), "position:y", -0.6, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(gate.queue_free)
	gate = null


# Von from aus in Richtung dir (waagerecht, Länge 1) werfen.
func throw(from: Vector3, dir: Vector3) -> void:
	var goal := from + dir * throw_range
	while (Karte.is_water(goal) or Karte.push_out(goal, 0.0) != goal) and goal.distance_to(from) > 0.3: # nicht ins Wasser oder ins Haus, lieber kürzer
		goal -= dir * 0.1
	goal.y = Karte.surface(goal) + lift
	land_at = goal
	var start := from + Vector3.UP * 0.15
	global_position = start
	show()
	flying = true
	flight = create_tween()
	flight.tween_method(func(k: float):
		global_position = start.lerp(goal, k) + Vector3.UP * sin(k * PI) * throw_height
		var to := kikimora.global_position - global_position
		if flying and kikimora.state == "hunting" and Vector2(to.x, to.z).length() < hit_radius:
			_hit(from, dir),
		0.0, 1.0, throw_time)
	flight.tween_callback(func():
		if flying:
			_grow_gate(global_position + dir * (TOR_HALF.y * gate_scale + 0.09), dir))


# Trifft Kikimora: das Tor wächst um sie herum, der Kamm fällt davor auf trockenen Boden.
func _hit(from: Vector3, dir: Vector3) -> void:
	var at := kikimora.global_position
	var dry := at - dir * (TOR_HALF.y * gate_scale + 0.09)
	while Karte.is_water(dry) and dry.distance_to(from) > 0.05:
		dry = dry.move_toward(from, 0.05)
	flight.kill()
	global_position = Vector3(dry.x, Karte.surface(dry) + lift, dry.z)
	_grow_gate(at, dir)


# Das Tor steigt an Stelle at aus dem Boden, quer zur Wurfrichtung.
func _grow_gate(at: Vector3, dir: Vector3) -> void:
	flying = false
	gate = Node3D.new() # selbst nicht verkleinert, sonst stimmen die Maße für Karte.push_out nicht
	gate.position = Vector3(at.x, Karte.surface(at) - 0.02, at.z)
	gate.rotation.y = atan2(dir.x, dir.z)
	gate.set_meta("box", TOR_HALF * gate_scale)
	gate.add_to_group("Hindernis")
	var stones: Node3D = TOR.instantiate()
	stones.scale = Vector3.ONE * gate_scale
	stones.position.y = -0.6
	gate.add_child(stones)
	get_tree().current_scene.add_child(gate)
	gate.create_tween().tween_property(stones, "position:y", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _player_near() -> bool:
	var to := player.global_position - global_position
	return visible and not flying and Vector2(to.x, to.z).length() < pickup_radius and not player.dying
