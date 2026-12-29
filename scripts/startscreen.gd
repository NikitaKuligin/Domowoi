extends Control
# Startbildschirm: erste Szene des Spiels. Bild, Titel und Knöpfe liegen in textures/ui/Startscreen.
# Das Pausenmenü im Spiel ist eine eigene Szene (main_menu.tscn).


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	%Starten.grab_focus() # damit Enter sofort startet


func _on_starten_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/cutscene.tscn") # danach kommt das Spiel


func _on_verlassen_pressed() -> void:
	get_tree().quit()
