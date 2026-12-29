extends Control
# Pausenmenü im Spiel (Esc). "Neustart" lädt das Spiel neu. Der Startbildschirm ist startscreen.tscn.


func _ready() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not %Player.blackout: # ui_cancel = Esc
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
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _on_exit_pressed() -> void:
	get_tree().quit()
