extends Node3D
# Wunderblume auf der Insel im Sumpf. Nur Domowoi kann sie pflücken (mit E):
# sie kommt ins Inventarfeld 4 und Kikimora wacht auf. Erwischt Kikimora ihn danach, wächst sie wieder (grow_back).

@export var pickup_radius := 0.5
@export var icon: Texture2D = preload("res://textures/ui/Icon_Wunderblume.png")

@onready var player: Node3D = %Player
@onready var inventar: Control = %Inventar
@onready var kikimora: Node3D = %Kikimora


func _ready() -> void:
	Hinweis.add_to(self, "[E] Pflücken", func(): return visible and _player_near())


func _unhandled_input(event: InputEvent) -> void:
	if visible and player.wants_interact(event) and _player_near():
		inventar.add(Inventar.WUNDERBLUME, icon)
		kikimora.wake()
		get_viewport().set_input_as_handled()
		hide()


func grow_back() -> void:
	show()


func _player_near() -> bool:
	var to := player.global_position - global_position
	return Vector2(to.x, to.z).length() < pickup_radius
