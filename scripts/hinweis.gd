class_name Hinweis
extends Label3D
# Hinweis wie "[E] Nehmen" über einem Objekt, mit dem Domowoi etwas tun kann.
# Er erscheint nur, solange near.call() wahr ist und der Spieler Domowoi ist (nur er kann mit E etwas tun).
# Steht knapp über der Oberkante des Objekts, dreht sich immer zur Kamera und ist immer gleich groß. Drehung und Größe des
# Objekts gelten für ihn nicht (top_level), er folgt nur seiner Position.

const GAP := 0.06 # Abstand über der Oberkante des Objekts

var near: Callable
var lift: float # Höhe über dem Ursprung des Objekts, bei dessen Größe 1 (wächst mit, z. B. der satte Fuchs)
var target: Node3D

@onready var player: Node3D = get_tree().current_scene.get_node("%Player") # Hinweise entstehen zur Laufzeit, % geht nur über die Hauptszene


# Hängt einen Hinweis an obj. near = Bedingung, wann er zu sehen ist (z. B. obj._player_near).
static func add_to(obj: Node3D, label: String, near_check: Callable) -> Hinweis:
	var h := Hinweis.new()
	h.text = label
	h.near = near_check
	h.target = obj
	obj.add_child(h)
	return h


func _ready() -> void:
	top_level = true
	global_basis = Basis.IDENTITY # top_level behält sonst Drehung und Größe des Objekts (der Kamm ist flach gestaucht)
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true # auch hinter Büschen und Blättern lesbar
	render_priority = 10
	fixed_size = true # auf dem Bildschirm immer gleich groß, egal wie weit weg
	font_size = 32
	pixel_size = 0.002 # bei fixed_size: Größe wie in 1 m Abstand
	outline_size = 10
	modulate = Color(1.0, 0.95, 0.75)
	var top := -INF
	for g: GeometryInstance3D in target.find_children("*", "GeometryInstance3D", true, false):
		if not g is Label3D:
			top = maxf(top, (g.global_transform * g.get_aabb()).end.y)
	lift = ((top if top > -INF else target.global_position.y) - target.global_position.y) / target.global_basis.get_scale().y
	visible = false


func _process(_delta: float) -> void:
	global_position = target.global_position + Vector3.UP * (lift * target.global_basis.get_scale().y + GAP)
	var bubble: Sprite3D = player.bubble
	if bubble.visible: # spricht der Spieler gerade, rückt der Hinweis über seine Sprechblase, sonst verdeckt sie ihn
		global_position.y = maxf(global_position.y, (bubble.global_transform * bubble.get_aabb()).end.y + GAP)
	visible = player.form == "domowoi" and not player.dying and near.call()
