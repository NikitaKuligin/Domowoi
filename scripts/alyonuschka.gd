extends Node3D
# Alyonuschka wartet am Wegweiser. Bringt Domowoi ihr die Wunderblume, zeigt sie ihm den Weg: Ende des Spiels.
# Im ersten Gespräch gibt sie ihm dafür ihren goldenen Kamm (kamm.gd).
# Kommt er nah heran, dreht sie sich zu ihm.

@export var talk_radius := 0.6
@export var end_time := 4.0 # so lange steht "Ende" da, dann kommt der Startbildschirm

var comb := true # hat den Kamm noch

@onready var kamm: Node3D = get_tree().current_scene.get_node("%Accessoirs/Kamm")
@onready var player: Node3D = get_tree().current_scene.get_node("%Player")
@onready var dialog: Control = get_tree().current_scene.get_node("%Dialog")
@onready var inventar: Control = get_tree().current_scene.get_node("%Inventar")
@onready var ziele: Control = get_tree().current_scene.get_node("%Ziele")


func _ready() -> void:
	Hinweis.add_to(self, "[E] Sprechen", _player_near)


func _process(delta: float) -> void:
	if _player_near():
		var to := player.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 5.0 * delta)


func _unhandled_input(event: InputEvent) -> void:
	if not (player.wants_interact(event) and _player_near()):
		return
	get_viewport().set_input_as_handled()
	if inventar.has(Inventar.WUNDERBLUME):
		dialog.open("Alyonuschka", ["Hier, für dich!", "Noch nicht."], _on_flower, "Die Wunderblume! Schenkst du sie mir?")
	else:
		ziele.set_goal("blume", "Bring Alyonuschka die Wunderblume aus dem Sumpf.")
		dialog.open("Alyonuschka", ["Ich bringe sie dir."], func(_i): _give_comb(),
			"Hallo, Domowoi! Bring mir die Wunderblume aus dem Sumpf, dann zeige ich dir den Weg." +
			(" Nimm meinen goldenen Kamm mit: Wirf ihn hinter dich, wenn Kikimora dich jagt." if comb else ""), _give_comb)


func _give_comb() -> void:
	if comb:
		comb = false
		kamm.give()


func _on_flower(index: int) -> void:
	if index == 0:
		inventar.take(Inventar.WUNDERBLUME)
		dialog.open("Alyonuschka", ["Gehen wir!"], func(_i): _end(), "Danke, Domowoi! Komm, ich zeige dir den Weg.", _end)


# Langsam schwarz, "Ende", dann zurück zum Startbildschirm. Das Spiel steht dabei still.
func _end() -> void:
	player.blackout = true # kein Pausenmenü mehr
	get_tree().paused = true
	var layer := CanvasLayer.new()
	layer.name = "Ende"
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.modulate.a = 0.0
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var text := Label.new()
	text.text = "Ende"
	text.add_theme_font_size_override("font_size", 64)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.add_child(text)
	get_tree().current_scene.add_child(layer)
	var tween := layer.create_tween()
	tween.tween_property(black, "modulate:a", 1.0, 1.5)
	tween.tween_interval(end_time)
	tween.tween_callback(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/startscreen.tscn"))


func _player_near() -> bool:
	var to := player.global_position - global_position
	return Vector2(to.x, to.z).length() < talk_radius and not player.dying
