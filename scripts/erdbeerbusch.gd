extends Node3D
# Erdbeerbusch: Beim Spielstart wird er auf die Bodenhöhe gesetzt.
# Im Editor muss man ihn also nur waagerecht (x/z) verschieben.
# Steht der Spieler davor und drückt E, verschwindet der Busch und eine Erdbeere kommt ins Inventar.
# Nach regrow_time wächst er an derselben Stelle nach, sonst gäbe es irgendwann nichts mehr zu essen.

@export var pickup_radius := 0.5
@export var regrow_time := 300.0 # Sekunden bis zum Nachwachsen (so lange hält eine Erdbeere als Domowoi satt)
@export var icon: Texture2D = preload("res://textures/ui/Icon_Erdbeere.png")

var ripe := true # erst wieder pflückbar, wenn er ganz ausgewachsen ist

@onready var player: Node3D = %Player
@onready var inventar: Control = %Inventar


func _ready() -> void:
	global_position.y = Karte.height(global_position)
	Hinweis.add_to(self, "[E] Pflücken", _player_near)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		inventar.add(Inventar.ERDBEERE, icon)
		get_viewport().set_input_as_handled()
		_regrow()


# Unsichtbar warten (steht in der Pause still), dann aus dem Boden wachsen.
func _regrow() -> void:
	ripe = false
	hide()
	var full := scale
	var tween := create_tween()
	tween.tween_interval(regrow_time)
	tween.tween_callback(func(): scale = full * 0.01; show())
	tween.tween_property(self, "scale", full, 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): ripe = true)


func _player_near() -> bool:
	var to := player.global_position - global_position
	return ripe and Vector2(to.x, to.z).length() < pickup_radius and not player.dying
