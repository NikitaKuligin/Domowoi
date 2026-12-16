extends MeshInstance3D
# Goldener Pfeil aus den Accessoirs, steckt beim Haus im Boden. Der Frosch sucht ihn (siehe frog_npc.gd).
# Steht der Spieler daneben und drückt E, kommt er ins Inventarfeld 6.

@export var pickup_radius := 0.4
@export var icon: Texture2D = preload("res://textures/ui/Icon_Pfeil.png")

@onready var player: Node3D = get_tree().current_scene.get_node("%Player")
@onready var inventar: Control = get_tree().current_scene.get_node("%Inventar")


func _ready() -> void:
	Hinweis.add_to(self, "[E] Nehmen", _player_near)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		inventar.add(Inventar.PFEIL, icon)
		get_viewport().set_input_as_handled()
		queue_free()


func _player_near() -> bool:
	var to := player.global_position - global_position
	return Vector2(to.x, to.z).length() < pickup_radius and not player.dying
