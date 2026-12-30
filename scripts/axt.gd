extends Node3D
# Axt: steckt ganz hinten im Nordwesten in einer Birke (tree). Mit E zieht Domowoi sie heraus.
# Nur mit ihr kann er eine Birke fällen (holz.gd). Beim Fällen sieht man sie dreimal zuschlagen (chop).
# Ursprung des Modells ist die Mitte der Schneide, die Klinge zeigt nach -x und der Stiel nach unten.

@export var pickup_radius := 0.5
@export var icon: Texture2D = preload("res://textures/ui/Icon_Axt.png")

const HEIGHT := 0.3 # so hoch über dem Boden trifft sie den Stamm
const DEPTH := 0.02 # so tief steckt die Schneide im Holz (Meter)
const SIZE := 1.3 # Größe gegenüber dem Modell
const TRUNK_RADIUS := 0.32 # wie in hindernisse.gd, in Maßen des Birken-Modells

var stuck := true # steckt noch im Baum

@onready var tree: Node3D = get_node("../Wald/Birke27")
@onready var player: Node3D = %Player
@onready var inventar: Control = %Inventar
@onready var ziele: Control = %Ziele


func _ready() -> void:
	Hinweis.add_to(self, "[E] Nehmen", _player_near)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		get_viewport().set_input_as_handled()
		stuck = false
		hide()
		inventar.add(Inventar.AXT, icon)
		ziele.done("axt")


# Domowoi merkt, dass er sie braucht.
func wanted() -> void:
	if stuck:
		ziele.set_goal("axt", "Hol die Axt: Sie steckt weit im Nordwesten, hinter dem Sumpf, in einer Birke.")


# Drei Schläge an den Stamm von b, dir = waagerecht zum Stamm hin. Der Tween läuft danach weiter (die Birke fällt).
func chop(b: Node3D, dir: Vector3) -> Tween:
	var hit := at_trunk(b, dir, HEIGHT, 1.2)
	var back := Transform3D(Basis(Vector3.UP, 0.9) * hit.basis, hit.origin - dir.normalized() * 0.2)
	global_transform = back
	show()
	var tween := create_tween()
	for i in 3:
		tween.tween_property(self, "global_transform", hit, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_interval(0.06)
		tween.tween_property(self, "global_transform", back, 0.2)
	tween.tween_callback(hide)
	return tween


# Lage der Axt, wenn sie im Stamm von b steckt. tilt = so weit (Radiant) ist der Stiel aus der Senkrechten gedreht.
func at_trunk(b: Node3D, dir: Vector3, height: float, tilt: float) -> Transform3D:
	var s := b.global_basis.get_scale()
	var y := (Karte.surface(b.global_position) + height - b.global_position.y) / s.y
	var c: Vector2 = b.middle[clampi(roundi((y - b.low) / (b.high - b.low) * b.SLICES), 0, b.SLICES)] # der Stamm ist krumm (birke.gd)
	dir.y = 0
	dir = dir.normalized()
	var handle := Vector3.DOWN.rotated(dir, tilt)
	var x := -dir
	var up := -handle
	var spot := b.global_transform * Vector3(c.x, y, c.y) - dir * (TRUNK_RADIUS * s.x - DEPTH)
	return Transform3D(Basis(x, up, x.cross(up)) * SIZE, spot)


func _player_near() -> bool:
	var to := player.global_position - global_position
	return stuck and Vector2(to.x, to.z).length() < pickup_radius and not player.dying
