extends Node3D
# Gegenstand, den Domowoi mit E ins Inventar nimmt: die goldene Nadel (scenes/nadel.tscn).
# Ihr Modell ist ein Platzhalter aus einfachen Formen, bis es ein richtiges gibt.
# Ist er unsichtbar, kann man ihn nicht nehmen (die Nadel zeigt erst der Fuchs, siehe fuchs.gd).

@export var slot := Inventar.NADEL
@export var icon: Texture2D
@export var pickup_radius := 0.45

@onready var player: Node3D = get_tree().current_scene.get_node("%Player")
@onready var inventar: Control = get_tree().current_scene.get_node("%Inventar")
@onready var ziele: Control = get_tree().current_scene.get_node("%Ziele")


func _ready() -> void:
	Hinweis.add_to(self, "[E] Nehmen", _player_near)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		get_viewport().set_input_as_handled()
		inventar.add(slot, icon)
		ziele.done("nadel")
		ziele.update_goal("rabe", "Bring dem Raben die goldene Nadel.")
		queue_free()


func _player_near() -> bool:
	var to := player.global_position - global_position
	return visible and Vector2(to.x, to.z).length() < pickup_radius and not player.dying
