extends Node3D
# Kikimora wartet unsichtbar unter Wasser. Nimmt der Spieler die Wunderblume (wake), taucht sie langsam auf
# und jagt ihn. Sie ist schneller als er: ohne Hilfe erwischt sie ihn, bevor er aus dem Sumpf ist.
# Aufhalten kann man sie auf zwei Arten, danach reicht der Vorsprung:
#   Kolobok, im Sumpf abgesetzt: sie geht erst zu ihm, er rennt weg, und sie schaut ihm eine Weile nach (lure_time).
#   Kamm, geworfen: zwischen ihr und dem Spieler wachsen Büsche, sie muss sich hindurchbeißen (gnaw_time).
# Sind beide für immer weg (Kolobok gefressen, Kamm eingetauscht), wird sie jedes Mal etwas langsamer, wenn sie ihn erwischt.
# Sie läuft nur im Sumpfgebiet (Karte.in_swamp) und bleibt sonst am Rand stehen.
# Das Modell hat ein Skelett mit zwei Animationen (in Blender gemacht): "gehen" im Takt des Wegs und "stehen".
# Stirbt der Spieler, schläft sie wieder unsichtbar an ihrem Anfangsplatz (sleep).

@export var speed := 1.5
@export var catch_radius := 0.25
@export var rise_time := 2.0 # Sekunden zum Auftauchen
@export var rise_depth := 0.75 # so tief steckt sie vorher im Wasser
@export var turn_speed := 5.0
@export var lure_time := 7.0 # so lange schaut sie Kolobok nach
@export var gnaw_time := 7.0 # so lange beißt sie sich durch die Büsche
@export var tired_step := 0.15 # so viel langsamer wird sie pro Fang, wenn es keine Hilfe mehr gibt
@export var tired_min := 0.9

const STRIDE := 0.64 # so weit (Meter) kommt sie in einer Sekunde der Animation "gehen", dann rutschen die Füße nicht

var state := "sleeping" # "sleeping", "rising", "hunting"
var home: Vector3
var home_rot: float
var top: float # Höhe des Modells, wenn sie ganz aufgetaucht ist
var rise: Tween
var busy := 0.0 # so lange (Sekunden) ist sie noch mit Kolobok oder den Büschen beschäftigt
var gnawing := false
var last: Vector3 # hier stand sie im vorigen Bild

@onready var model: Node3D = $Model
@onready var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
@onready var player: Node3D = %Player
@onready var kolobok: Node3D = %Kolobok
@onready var kamm: Node3D = get_node("%Accessoirs/Kamm")
@onready var inventar: Control = %Inventar
@onready var buch: Control = %Buch


func _ready() -> void:
	global_position.y = Karte.surface(global_position)
	home = global_position
	home_rot = rotation.y
	top = model.position.y
	last = global_position
	for a in ["gehen", "stehen"]:
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	hide()


func wake() -> void:
	if state != "sleeping":
		return
	state = "rising"
	busy = 0.0
	gnawing = false
	buch.meet("Kikimora")
	player.say("Kikimora! Schnell weg!\nKolobok oder der Kamm halten sie auf.", 4.0)
	show()
	model.position.y = top - rise_depth
	rise = create_tween()
	rise.tween_property(model, "position:y", top, rise_time)
	rise.tween_callback(func(): state = "hunting")


func sleep() -> void:
	if rise:
		rise.kill()
	state = "sleeping"
	global_position = home
	rotation.y = home_rot
	model.position.y = top
	hide()


func _process(delta: float) -> void:
	_hunt(delta)
	var way := global_position - last
	last = global_position
	way.y = 0
	var v := way.length() / maxf(delta, 0.001)
	if v > 0.05 and state == "hunting":
		anim.play("gehen", 0.15, v / STRIDE)
	else:
		anim.play("stehen", 0.3)


func _hunt(delta: float) -> void:
	if state != "hunting" or player.dying:
		return
	if busy > 0.0:
		_wait(delta)
		return
	# Steht Kolobok außerhalb des Sumpfs, kommt sie nicht an ihn heran und geht gleich zum Spieler.
	var target := player.global_position
	var to_bushes := _bushes_in_the_way()
	var to_kolobok: bool = kolobok.state == "placed" and Karte.in_swamp(kolobok.global_position)
	if to_bushes:
		target = kamm.global_position
	elif to_kolobok:
		target = kolobok.global_position
	var to := target - global_position
	to.y = 0
	if to.length() < (0.45 if to_bushes else catch_radius):
		if to_bushes:
			gnawing = true
			busy = gnaw_time
		elif to_kolobok:
			kolobok.scare()
			busy = lure_time
		else:
			_catch()
		return
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), turn_speed * delta)
	var next := Karte.push_out(global_position + to.normalized() * speed * delta, 0.1, [kolobok]) # um Hindernisse herum
	if Karte.in_swamp(next): # außerhalb des Sumpfs bleibt sie am Rand stehen
		global_position = Vector3(next.x, Karte.surface(next), next.z)


# Beschäftigt: beißt sich durch die Büsche oder schaut Kolobok nach. Hebt der Spieler den Kamm auf, ist sie sofort wieder frei.
func _wait(delta: float) -> void:
	busy -= delta
	var at := kamm.global_position if gnawing else kolobok.global_position
	rotation.y = lerp_angle(rotation.y, atan2(at.x - global_position.x, at.z - global_position.z), turn_speed * delta)
	if gnawing:
		if kamm.bushes.is_empty():
			busy = 0.0
		elif busy <= 0.0:
			kamm.remove_bushes()
	if busy <= 0.0:
		gnawing = false


# Büsche aus dem Kamm ungefähr auf dem Weg zum Spieler?
func _bushes_in_the_way() -> bool:
	if kamm.bushes.is_empty():
		return false
	var k := Vector2(kamm.global_position.x, kamm.global_position.z)
	var near := Geometry2D.get_closest_point_to_segment(k, Vector2(global_position.x, global_position.z), Vector2(player.global_position.x, player.global_position.z))
	return near.distance_to(k) < 1.2 and Karte.in_swamp(kamm.global_position)


func _catch() -> void:
	if kolobok.state == "eaten" and not inventar.has(Inventar.KAMM) and not kamm.visible:
		speed = maxf(tired_min, speed - tired_step)
	player.caught()
