extends Control
# Vorgeschichte als Video zwischen Startbildschirm und Spiel. Jede Taste und jeder Mausklick überspringt sie.
# Der Knopf "Ueberspringen" zeigt nur, dass es geht. Den Klick fängt _input ab.
# videos/Cutscene.ogv: Godot spielt nur .ogv ab, das Original ist ein .mov.

var leaving := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE # für den Knopf


func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_start_game()


func _start_game() -> void:
	if leaving: # Videoende und Tastendruck im selben Moment
		return
	leaving = true
	get_tree().change_scene_to_file("res://scenes/game.tscn")
