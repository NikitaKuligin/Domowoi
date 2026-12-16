extends Node3D
# Brett, das am Haus lehnt. Mit E kommt es ins Inventarfeld 7.
# Am schmalen Graben vor Kikimoras Insel (bridge_center) legt Domowoi es mit E über das Wasser,
# dann kann er darauf hinüberlaufen (Karte.bridges). Der Steg zur Insel hat eine Lücke, das hier ist der andere Weg.
# Das Modell ist noch unbemalt, darum vorerst einfach holzbraun eingefärbt.

@export var pickup_radius := 0.5
@export var bridge_center := Vector3(-4.39, 0, -9.03) # Mitte des Grabens zwischen Ufer und Insel
@export var bridge_dir := Vector3(-0.68, 0, 0.73) # vom Ufer zur Insel
@export var place_radius := 0.7 # so nah am Graben kann man das Brett hinlegen
@export var icon: Texture2D = preload("res://textures/ui/Icon_Holz.png")

var state := "lehnt" # "lehnt" (am Haus), "getragen" (im Inventar), "liegt" (über dem Graben)
var spot: Node3D # unsichtbarer Punkt am Graben, über dem "[E] Brett hinlegen" steht

@onready var player: Node3D = %Player
@onready var inventar: Control = %Inventar


func _ready() -> void:
	Karte.bridges.clear() # statisch: nach einem Neustart aus dem Menü sonst noch das alte Brett
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.37, 0.2)
	wood.roughness = 0.9
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.material_override = wood
	Hinweis.add_to(self, "[E] Nehmen", func(): return state == "lehnt" and _near(global_position, pickup_radius))
	spot = Node3D.new()
	spot.position = Vector3(bridge_center.x, Karte.surface(bridge_center) + 0.15, bridge_center.z)
	get_parent().add_child.call_deferred(spot)
	Hinweis.add_to(spot, "[E] Brett hinlegen", func(): return state == "getragen" and inventar.has(Inventar.HOLZ) and _near(bridge_center, place_radius))


func _unhandled_input(event: InputEvent) -> void:
	if not player.wants_interact(event):
		return
	if state == "lehnt" and _near(global_position, pickup_radius):
		get_viewport().set_input_as_handled()
		inventar.add(Inventar.HOLZ, icon)
		hide()
		state = "getragen"
	elif state == "getragen" and inventar.has(Inventar.HOLZ) and _near(bridge_center, place_radius):
		get_viewport().set_input_as_handled()
		inventar.take(Inventar.HOLZ)
		_lay_down()


# Flach über den Graben legen: Länge entlang bridge_dir, die Enden liegen auf beiden Ufern auf.
func _lay_down() -> void:
	state = "liegt"
	var s := scale.x # Größe wie am Haus
	var x := bridge_dir.normalized()
	var z := Vector3.UP # die dünnste Seite des Modells (z) zeigt nach oben
	var y := z.cross(x)
	var half := 1.95 * s # Modell ist 3,9 lang
	var thick := 0.46 * s
	var ends := [bridge_center - x * half, bridge_center + x * half]
	var bottom := maxf(Karte.surface(ends[0]), Karte.surface(ends[1]))
	var center := Vector3(bridge_center.x, bottom + thick / 2, bridge_center.z)
	transform = Transform3D(Basis(x * s, y * s, z * s), center + Vector3.UP * 0.3)
	show()
	create_tween().tween_property(self, "position", center, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	Karte.bridges.append([ends[0], ends[1], 0.575 * s + 0.03, bottom + thick]) # Modell ist 1,15 breit


func _near(p: Vector3, r: float) -> bool:
	var to := player.global_position - p
	return Vector2(to.x, to.z).length() < r and not player.dying
