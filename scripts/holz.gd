extends Node3D
# Brett für den kaputten Steg zu Kikimoras Insel. Am Anfang gibt es keins:
# Hat Domowoi die Axt (axt.gd) und drückt E an einer Birke, schlägt er dreimal zu, sie fällt um und verschwindet, und er hat ein Brett im Inventar.
# Am Steg legt er es mit E über die Lücke (bridge_center), dann kann er hinüberlaufen (Karte.bridges, player.gd).
# Er darf sich eine beliebige Birke aussuchen (nicht die mit dem Rabennest), aber nur eine: mehr als ein Brett braucht er nicht.
# Das Modell ist noch unbemalt, darum vorerst einfach holzbraun eingefärbt.

@export var bridge_center := Vector3(-5.53, 0, -6.03) # Mitte der Lücke im Steg
@export var bridge_dir := Vector3(0, 0, -1) # vom Ufer zur Insel
@export var place_radius := 1.05 # so nah an der Lücke kann man das Brett hinlegen (Domowoi bleibt vor dem Steg stehen)
@export var chop_radius := 0.45 # so nah am Stamm kann man fällen
@export var width := 1.4 # Breite gegenüber dem Modell, damit das Brett so breit wie der Steg ist
@export var flat := 0.22 # Dicke gegenüber dem Modell: das ist ein Balken, hier soll es ein dünnes Brett sein
@export var icon: Texture2D = preload("res://textures/ui/Icon_Holz.png")

const TRUNK := Vector3(0.05, 0, -0.48) # Mitte des Stamms im Birken-Modell (wie in hindernisse.gd)

var laid := false # ein Brett liegt über der Lücke
var felled := false # er hat schon eine Birke gefällt
var spot: Node3D # unsichtbarer Punkt über der Lücke, dort steht "[E] Brett hinlegen"
var chop_spot: Node3D # unsichtbarer Punkt an der nächsten Birke, dort steht "[E] Fällen"
var birches: Array[Node3D] = []
var birch: Node3D # Birke, vor der Domowoi gerade steht, sonst null

@onready var player: Node3D = %Player
@onready var inventar: Control = %Inventar
@onready var ziele: Control = %Ziele
@onready var axt: Node3D = %Axt


func _ready() -> void:
	Karte.bridges.clear() # statisch: nach einem Neustart aus dem Menü sonst noch das alte Brett
	hide()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.37, 0.2)
	wood.roughness = 0.9
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.material_override = wood
	for n in get_parent().get_children() + get_node("../Wald").get_children():
		if n.scene_file_path.get_file() == "Birke.glb" and n.name != "Birke Haus": # darauf ist das Nest
			birches.append(n)
	spot = Node3D.new()
	spot.position = Vector3(bridge_center.x, Karte.surface(bridge_center) + 0.15, bridge_center.z)
	chop_spot = Node3D.new()
	for s in [spot, chop_spot]:
		get_parent().add_child.call_deferred(s)
	Hinweis.add_to(spot, "[E] Brett hinlegen", func(): return _can_lay())
	Hinweis.add_to(chop_spot, "[E] Fällen", func(): return birch != null)


func _process(_delta: float) -> void:
	birch = null
	if felled:
		return
	for b in birches:
		if axt.stuck and b == axt.tree: # erst die Axt herausziehen
			continue
		var at := b.global_transform * TRUNK
		if _near(at, chop_radius):
			birch = b
			chop_spot.global_position = Vector3(at.x, Karte.surface(at) + 0.35, at.z)
			return


func _unhandled_input(event: InputEvent) -> void:
	if not player.wants_interact(event):
		return
	if birch:
		get_viewport().set_input_as_handled()
		if inventar.has(Inventar.AXT):
			_chop(birch)
		else:
			player.say("Dafür brauche ich eine Axt.")
			axt.wanted()
	elif _can_lay():
		get_viewport().set_input_as_handled()
		inventar.take(Inventar.HOLZ)
		_lay_down()


# Drei Axtschläge, dann kippt die Birke von Domowoi weg, verschwindet, und er hat das Brett.
func _chop(b: Node3D) -> void:
	birch = null
	felled = true
	birches.erase(b)
	if b.has_meta("stamm"): # unsichtbares Hindernis am Stamm (hindernisse.gd)
		b.get_meta("stamm").queue_free()
	var foot := b.global_transform * TRUNK
	foot.y = Karte.surface(foot)
	var away := foot - player.global_position
	away.y = 0
	var axis := Vector3.UP.cross(away.normalized() if away.length() > 0.01 else Vector3.FORWARD)
	var start := b.global_transform
	var tween: Tween = axt.chop(b, away)
	tween.tween_method(func(a: float): b.global_transform = Transform3D(Basis(), foot) * Transform3D(Basis(axis, a), Vector3.ZERO) * Transform3D(Basis(), -foot) * start,
		0.0, PI / 2 * 0.95, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.3)
	tween.tween_callback(func():
		b.queue_free()
		inventar.add(Inventar.HOLZ, icon)
		ziele.update_goal("steg", "Leg das Brett auf den kaputten Steg im Sumpf."))


# Flach über die Lücke legen: Länge entlang bridge_dir, die Enden liegen auf den heilen Teilen des Stegs auf.
func _lay_down() -> void:
	laid = true
	ziele.done("steg")
	var s := scale.x
	var x := bridge_dir.normalized()
	var z := Vector3.UP # die dünnste Seite des Modells (z) zeigt nach oben
	var y := z.cross(x)
	var half := 1.95 * s # Modell ist 3,9 lang
	var thick := 0.46 * s * flat
	var ends := [bridge_center - x * half, bridge_center + x * half]
	var bottom := maxf(Karte.surface(ends[0]), Karte.surface(ends[1]))
	var center := Vector3(bridge_center.x, bottom + thick / 2, bridge_center.z)
	transform = Transform3D(Basis(x * s, y * s * width, z * s * flat), center + Vector3.UP * 0.3)
	show()
	create_tween().tween_property(self, "position", center, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	Karte.bridges.append([ends[0], ends[1], 0.575 * s * width + 0.03, bottom + thick]) # Modell ist 1,15 breit


func _can_lay() -> bool:
	return not laid and inventar.has(Inventar.HOLZ) and _near(bridge_center, place_radius)


func _near(p: Vector3, r: float) -> bool:
	var to := player.global_position - p
	return Vector2(to.x, to.z).length() < r and not player.dying
