extends Node3D
# Rabe im Nest auf dem Ast einer Birke am östlichen Kartenrand (Knoten Elsternest), quer im Schnabel hält er den goldenen Pfeil, den der Frosch verloren hat (pfeil.gd).
# Er wiegt sich hin und her und dreht ab und zu ruckartig den Körper, wie ein echter Vogel.
# Der Pfeil macht jede Bewegung mit, bis Domowoi ihn eintauscht.

@export var sway := 5.0 # so weit neigt er sich zur Seite (Grad)
@export var sway_speed := 1.8 # Tempo des Wiegens
@export var look := 20.0 # so weit dreht er sich beim Umschauen (Grad)

const FEET := Vector3(0, -0.477, 0) # um diesen Punkt des Modells wiegt er sich (da sitzt er auf)

var rest: Transform3D # Haltung wie in der Szene
var in_beak: Transform3D # Lage des Pfeils, vom Vogel aus gesehen
var time := 0.0
var turn := 0.0
var turn_to := 0.0
var next_look := 1.5

@onready var arrow: Node3D = get_node_or_null("%Accessoirs/Goldener Pfeil")


func _ready() -> void:
	rest = transform
	if arrow:
		in_beak = global_transform.affine_inverse() * arrow.global_transform


func _process(delta: float) -> void:
	time += delta
	if time > next_look: # kurz woandershin schauen, dann wieder still sitzen
		turn_to = deg_to_rad(randf_range(-look, look))
		next_look = time + randf_range(1.2, 4.0)
	turn = lerpf(turn, turn_to, 1.0 - exp(-12.0 * delta))
	var side := sin(time * sway_speed) * (0.7 + 0.3 * sin(time * 0.53)) # nicht jedes Mal gleich weit
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(sway) * side) * Basis(Vector3.BACK, deg_to_rad(2.0) * sin(time * 2.9))
	transform = rest * Transform3D(Basis(), FEET) * Transform3D(Basis(Vector3.UP, turn) * tilt, Vector3.ZERO) * Transform3D(Basis(), -FEET)
	if is_instance_valid(arrow):
		arrow.global_transform = global_transform * in_beak
