extends Node3D
# Kolobok steht da und summt (Sprechblase mit Noten). Kommt der Spieler nah heran, dreht er sich zu ihm
# und ruft ihn. Mit E beginnt der Dialog:
#   "Hallo! Wie geht's?" -> "Ich komme später wieder." = Kolobok ist danach verschwunden
#                        -> "Mir geht's gut. Und dir?" = er hat Angst und will mit
#   "Nimm mich mit!"     -> "Komm mit!" = Kolobok kommt ins Inventar
#                        -> "Ich komme später wieder." = Kolobok ist danach verschwunden
# Er versteckt sich im Wald. Bricht der Spieler ab (Antwort "später" oder Esc) und geht ein Stück weg,
# macht sich der Fuchs auf den Weg und frisst ihn (siehe fuchs.gd). Bis der da ist, kann man es sich noch anders überlegen.
# Aus dem Inventar kann man ihn auch dem Fuchs geben.
# Von der Schnellleiste aus setzt der Spieler ihn irgendwo ab (place). Erreicht ihn dort Kikimora (scare),
# rennt er zurück an seinen Anfangsplatz: über Land und, wo Wasser im Weg ist, in Sprüngen über die Seerosenblätter (_find_way_home).
# Abgesetzt kann man auch mit ihm reden: "Gehen wir weiter!" = er kommt wieder ins Inventar.
# In jedem Gespräch kann Domowoi ihn auch aufessen ("Ich esse dich auf!"): Kolobok ist weg, der Hunger ganz gestillt.

@export var talk_radius := 0.6 # ab dieser Entfernung (Meter) ruft er den Spieler
@export var hum_radius := 2.5 # erst ab hier sieht man die Noten: er versteckt sich ja
@export var turn_speed := 5.0
@export var run_speed := 1.5 # so schnell rennt er vor Kikimora weg
@export var hop_height := 0.15 # so hoch springt er von Blatt zu Blatt
@export var icon: Texture2D = preload("res://textures/ui/Icon_Kolobok.png")

const EAT := "Ich esse dich auf!"

# "home" = am Anfangsplatz, "leaving" = der Fuchs kommt, sobald der Spieler weg ist, "hunted" = der Fuchs ist unterwegs, "eaten" = gefressen, "carried" = im Inventar,
# "placed" = vom Spieler abgesetzt, "fleeing" = rennt nach Hause
var state := "home"
var home: Vector3
var notes: Sprite3D
var way: Array[Vector2] = [] # Stellen auf der Flucht nach Hause, die noch vor ihm liegen
var hop_from := Vector2.ZERO # hier ist er abgesprungen oder losgelaufen

const GRID := 0.25 # Raster für die Wegsuche (Meter)
const HOP := 0.95 # so weit springt er höchstens

@onready var player: Node3D = %Player
@onready var dialog: Control = %Dialog
@onready var inventar: Control = %Inventar
@onready var hunger: Control = %Hunger
@onready var fuchs: Node3D = %Fuchs
@onready var ziele: Control = %Ziele
@onready var bubble: Node3D = $Bubble
@onready var bubble_label: Label3D = $Bubble/Label


func _ready() -> void:
	home = global_position
	notes = Sprite3D.new() # Sprechblase mit Noten, an derselben Stelle wie die Ruf-Blase
	notes.texture = preload("res://textures/ui/Sprechblase_Noten.png")
	notes.pixel_size = 0.0012
	notes.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	notes.position = bubble.position
	add_child(notes)
	Hinweis.add_to(self, "[E] Sprechen", func(): return bubble.visible)


func _process(delta: float) -> void:
	var to := player.global_position - global_position
	var far := Vector2(to.x, to.z).length()
	var near: bool = far < talk_radius and not player.dying
	if state == "leaving" and not near:
		state = "hunted"
		fuchs.hunt(self)
	if state == "fleeing":
		_run_home(delta)
	bubble.visible = state in ["home", "placed", "hunted"] and near
	notes.visible = state in ["home", "placed", "hunted"] and not bubble.visible and far < hum_radius
	notes.position.y = bubble.position.y + sin(Time.get_ticks_msec() * 0.004) * 0.015 # leicht wippen
	if bubble.visible:
		bubble_label.text = "He, Domowoi!" if player.form == "domowoi" else "He, Frosch!"
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), turn_speed * delta) # zum Spieler drehen


func _unhandled_input(event: InputEvent) -> void:
	if not (bubble.visible and player.wants_interact(event)):
		return
	get_viewport().set_input_as_handled()
	if state == "placed":
		dialog.open("Kolobok", ["Gehen wir weiter!", "Warte hier auf mich.", EAT], _on_placed, "Und jetzt?")
	else:
		dialog.open("Kolobok", ["Ich komme später wieder.", "Mir geht's gut. Und dir?", EAT], _on_greeting, "Hallo! Wie geht's?", _on_cancel)


func _on_greeting(index: int) -> void:
	if index == 2:
		_get_eaten()
	elif index == 0:
		state = "leaving"
	else:
		dialog.open("Kolobok", ["Komm mit!", "Ich komme später wieder.", EAT], _on_offer,
			"Ich habe Angst, hier allein zu bleiben. Nimm mich mit, vielleicht kann ich dir helfen!", _on_cancel)


func _on_offer(index: int) -> void:
	if index == 2:
		_get_eaten()
	elif index == 0:
		state = "carried"
		hide()
		inventar.add(Inventar.KOLOBOK, icon)
	else:
		state = "leaving"


# Abgesetzt angesprochen: wieder mitnehmen oder stehen lassen.
func _on_placed(index: int) -> void:
	if index == 2:
		_get_eaten()
	elif index == 0:
		state = "carried"
		hide()
		inventar.add(Inventar.KOLOBOK, icon)


# Dialog mit Esc abgebrochen: wie "Ich komme später wieder."
func _on_cancel() -> void:
	state = "leaving"


# Domowoi isst ihn auf: weg, und Domowoi ist ganz satt.
func _get_eaten() -> void:
	state = "eaten"
	hide()
	ziele.done("fuchs")
	hunger.eat(1.0)


# Der Fuchs hat ihn erreicht oder von Domowoi bekommen.
func eaten() -> void:
	state = "eaten"
	ziele.done("fuchs")
	hide()


# Vom Spieler an Stelle p abgesetzt.
func place(p: Vector3) -> void:
	global_position = Vector3(p.x, Karte.surface(p), p.z)
	state = "placed"
	show()


# Kikimora ist da: weglaufen.
func scare() -> void:
	state = "fleeing"
	_find_way_home()


# Kürzester Weg nach Hause: Raster aus trockenen Stellen (ohne Bäume und Haus), dazu die Seerosenblätter als Trittsteine.
func _find_way_home() -> void:
	var net := AStar2D.new()
	var land := {} # Rasterfeld -> Nummer im Netz
	var a := Vector2i((Karte.LAND.position / GRID).ceil())
	var b := Vector2i((Karte.LAND.end / GRID).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			if not Karte.is_water(Vector3(x, 0, y) * GRID):
				land[Vector2i(x, y)] = 0
	for h: Node3D in get_tree().get_nodes_in_group("Hindernis"): # Felder in Hindernissen wieder weg
		if h == self or h == fuchs or not h.is_visible_in_tree():
			continue
		var r: float = (h.get_meta("box") as Vector2).length() if h.has_meta("box") else h.get_meta("radius")
		var mid := Vector2(h.global_position.x, h.global_position.z)
		var reach := ceili((r + 0.07) / GRID)
		var tile := Vector2i((mid / GRID).round())
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var c := tile + Vector2i(x, y)
				var p := Vector3(c.x, 0, c.y) * GRID
				if h.has_meta("box"):
					if Karte.push_out(p, 0.07, [self, fuchs]) != p:
						land.erase(c)
				elif mid.distance_to(Vector2(p.x, p.z)) < r + 0.07:
					land.erase(c)
	for c: Vector2i in land:
		land[c] = net.get_point_count()
		net.add_point(land[c], Vector2(c) * GRID)
	for c: Vector2i in land:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			if land.has(c + d):
				net.connect_points(land[c], land[c + d])
	var pads: Array[int] = []
	var hops := ceili(HOP / GRID)
	for pad: Node3D in get_tree().get_nodes_in_group("Seerose"):
		var at := Vector2(pad.global_position.x, pad.global_position.z)
		var id := net.get_point_count()
		net.add_point(id, at)
		for other in pads:
			if at.distance_to(net.get_point_position(other)) < HOP:
				net.connect_points(id, other)
		pads.append(id)
		var tile := Vector2i((at / GRID).round())
		for x in range(-hops, hops + 1):
			for y in range(-hops, hops + 1):
				var c := tile + Vector2i(x, y)
				if land.has(c) and at.distance_to(Vector2(c) * GRID) < HOP:
					net.connect_points(id, land[c])
	var here := Vector2(global_position.x, global_position.z)
	var goal := Vector2(home.x, home.z)
	var path := net.get_point_path(net.get_closest_point(here), net.get_closest_point(goal))
	# Zacken des Rasters weglassen, solange die gerade Strecke trocken und frei ist
	way.clear()
	hop_from = here
	var from := here
	for i in range(1, path.size()):
		if not _dry(from, path[i], land):
			if from != path[i - 1]:
				way.append(path[i - 1])
				from = path[i - 1]
			if not _dry(from, path[i], land): # hier wird gesprungen
				way.append(path[i])
				from = path[i]
	way.append(goal)


func _dry(from: Vector2, to: Vector2, land: Dictionary) -> bool:
	var steps := ceili(from.distance_to(to) / 0.1)
	for i in range(steps + 1):
		var p := from.lerp(to, float(i) / maxi(steps, 1))
		if not land.has(Vector2i((p / GRID).round())) or Karte.is_water(Vector3(p.x, 0, p.y)):
			return false
	return true


func _run_home(delta: float) -> void:
	var here := Vector2(global_position.x, global_position.z)
	var next := here.move_toward(way[0], run_speed * delta)
	var ground := Vector3(next.x, 0, next.y)
	ground.y = Karte.surface(ground)
	# Führt das Stück über Wasser, springt er im Bogen
	var whole := hop_from.distance_to(way[0])
	if whole < HOP + GRID and _over_water(hop_from, way[0]):
		ground.y += sin(PI * clampf(hop_from.distance_to(next) / maxf(whole, 0.01), 0.0, 1.0)) * hop_height
	global_position = ground
	var to := way[0] - here
	if to.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.y), turn_speed * 2 * delta)
	if next == way[0]:
		hop_from = way.pop_front()
		if way.is_empty():
			global_position = home
			state = "home"


func _over_water(from: Vector2, to: Vector2) -> bool:
	for i in 11:
		var p := from.lerp(to, i / 10.0)
		if Karte.is_water(Vector3(p.x, 0, p.y)):
			return true
	return false
