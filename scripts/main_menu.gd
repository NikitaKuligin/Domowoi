extends Control
# Ein Menü für zwei Fälle: Hauptmenü (in_game = false) und Pausenmenü im Spiel (in_game = true).
# Im Pausenmenü gibt es zusätzlich "Weiter", und "Start" heißt dort "Neustart" (lädt das Spiel neu).

@export var in_game := false


func _ready() -> void:
	visible = not in_game
	$Center/VBox/Weiter.visible = in_game
	if in_game:
		$Center/VBox/Start.text = "Neustart"
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		$Center/VBox/Start.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if in_game and event.is_action_pressed("ui_cancel"): # ui_cancel = Esc
		_set_open(not visible)


# Pausenmenü auf- oder zumachen; zu = weiterspielen.
func _set_open(open: bool) -> void:
	visible = open
	get_tree().paused = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		$Center/VBox/Weiter.grab_focus()


func _on_start_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/game.tscn") # aus der Pause = Neustart


func _on_exit_pressed() -> void:
	get_tree().quit()
