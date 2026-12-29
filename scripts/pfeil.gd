extends MeshInstance3D
# Goldener Pfeil aus den Accessoirs. Der Rabe in seinem Nest auf der Birke am östlichen Kartenrand hält ihn im Schnabel (vogel.gd),
# der Frosch sucht ihn (siehe frog_npc.gd).
# Steht Domowoi unter dem Nest und drückt E, spricht er mit dem Raben: der tauscht den Pfeil
# gegen den goldenen Kamm oder die goldene Nadel. Dann kommt der Pfeil ins Inventar.

@export var pickup_radius := 0.4
@export var icon: Texture2D = preload("res://textures/ui/Icon_Pfeil.png")

@onready var player: Node3D = get_tree().current_scene.get_node("%Player")
@onready var inventar: Control = get_tree().current_scene.get_node("%Inventar")
@onready var ziele: Control = get_tree().current_scene.get_node("%Ziele")
@onready var dialog: Control = get_tree().current_scene.get_node("%Dialog")


func _ready() -> void:
	# Eigener Punkt für den Hinweis: über dem Kopf des Raben, und er wackelt nicht mit ihm mit.
	var spot := Node3D.new()
	spot.top_level = true
	add_child(spot)
	spot.global_position = global_position + Vector3.UP * 0.08
	Hinweis.add_to(spot, "[E] Sprechen", _player_near)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		get_viewport().set_input_as_handled()
		var gifts := []
		var texts := []
		if inventar.has(Inventar.KAMM):
			gifts.append(Inventar.KAMM)
			texts.append("Nimm den goldenen Kamm.")
		if inventar.has(Inventar.NADEL):
			gifts.append(Inventar.NADEL)
			texts.append("Nimm die goldene Nadel.")
		if gifts:
			dialog.open("Rabe", texts + ["Noch nicht."], _on_answer.bind(gifts), "Krah! Was glänzt da so schön? Gib es mir, dann bekommst du den Pfeil!")
		else:
			ziele.set_goal("rabe", "Der Rabe tauscht den Pfeil gegen etwas Goldenes. Finde etwas.")
			dialog.open("Rabe", ["Ich suche etwas."], func(_i): pass, "Krah! Mein Pfeil! Den bekommst du nur, wenn du mir etwas anderes Goldenes bringst.")


func _on_answer(index: int, gifts: Array) -> void:
	if index < gifts.size() and inventar.take(gifts[index]):
		inventar.add(Inventar.PFEIL, icon)
		for id in ["rabe", "fuchs", "nadel"]: # Fuchs und Nadel waren nur für den Tausch wichtig
			ziele.done(id)
		ziele.update_goal("pfeil", "Bring dem Frosch am Fluss seinen goldenen Pfeil.")
		queue_free()


func _player_near() -> bool:
	var to := player.global_position - global_position
	return Vector2(to.x, to.z).length() < pickup_radius and not player.dying
