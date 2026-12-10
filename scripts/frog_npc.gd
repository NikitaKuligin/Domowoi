extends Node3D
# Frosch hüpft am gegenüberliegenden (westlichen) Flussufer zwischen den Wegpunkten far_waypoints hin und her.
# Kommt der Spieler auf der Ostseite an die Seerosenblätter im Fluss (Gruppe "Flussseerose"), hüpft der Frosch
# über die Blätter zu ihm herüber und bleibt danach auf der Ostseite (waypoints).
# Kommt Domowoi nah heran, bleibt er stehen und schaut ihn an. Mit E beginnt ein Dialog:
# Er hat seinen goldenen Pfeil verloren (steckt beim Haus, siehe pfeil.gd) und bittet, ihn zu bringen.
# Hat Domowoi den Pfeil im Inventar (Feld 6), kann er ihn abgeben: der Frosch verschwindet und an seiner
# Stelle liegt eine Krone. Sonst hüpft er weiter.

@export var far_waypoints: Array[Vector3] = [Vector3(-15.55, 0, 5.6), Vector3(-15.6, 0, 6.3), Vector3(-15.5, 0, 7.0), Vector3(-15.65, 0, 7.9), Vector3(-15.8, 0, 8.8), Vector3(-15.9, 0, 9.6)]
@export var waypoints: Array[Vector3] = [Vector3(-12.71, -0.0255, 6.75), Vector3(-12.38, -0.0165, 7.545), Vector3(-12.13, -0.015, 8.55), Vector3(-11.38, 0.0015, 9.21), Vector3(-10.96, 0.0015, 10.05), Vector3(-10.57, -0.003, 10.41)]
@export var speed := 0.3
@export var talk_radius := 0.6 # ab dieser Entfernung (Meter) bleibt der Frosch stehen
@export var turn_speed := 8.0
@export var cross_from := Vector3(-15.4, 0, 7.0) # hier springt er auf das erste Blatt
@export var cross_to := Vector3(-12.5, 0, 7.0) # hier kommt er auf der Ostseite an
@export var call_radius := 1.2 # so nah an cross_to muss der Spieler kommen, damit der Frosch herüberkommt
@export var hop_time := 0.35 # Sekunden pro Sprung von Blatt zu Blatt

var target := 1 # Index des nächsten Wegpunkts
var step := 1 # +1 vorwärts, -1 zurück
var declined := false # nach "Nein" hüpft er weiter, bis der Spieler einmal weggegangen ist
var side := "far" # "far" = drüben, "to_river" = läuft zum ersten Blatt, "crossing" = springt, "near" = Ostseite

const KRONE := preload("res://scenes/krone.tscn")

@onready var player: Node3D = get_node("../Player")
@onready var dialog: Control = get_node("../Dialog")
@onready var inventar: Control = get_node("../Inventar")
@onready var anim: AnimationPlayer = find_children("*", "AnimationPlayer", true, false)[0]


func _ready() -> void:
	position = _ground(far_waypoints[0])
	for a in ["run", "stand"]:
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	Hinweis.add_to(self, "[E] Sprechen", _player_near)


func _process(delta: float) -> void:
	match side:
		"far":
			var to := player.global_position - cross_to
			if Vector2(to.x, to.z).length() < call_radius and not player.dying:
				side = "to_river"
			else:
				_patrol(far_waypoints, delta)
		"to_river":
			anim.play("run")
			if _hop_toward(cross_from, speed * 2, delta):
				_cross()
		"near":
			if declined and not _player_in_radius():
				declined = false
			if _player_near():
				anim.play("stand")
				_face(player.global_position - global_position, delta)
			else:
				_patrol(waypoints, delta)


# Hin und her zwischen den Punkten (am Ende umkehren).
func _patrol(points: Array[Vector3], delta: float) -> void:
	anim.play("run") # "run" ist beim Frosch das Hüpfen
	if _hop_toward(points[target], speed, delta):
		if target + step < 0 or target + step >= points.size():
			step = -step
		target += step


# Ein Stück auf p zu, true wenn angekommen.
func _hop_toward(p: Vector3, v: float, delta: float) -> bool:
	var to := p - position
	to.y = 0
	if to.length() < 0.02:
		return true
	position = _ground(position + to.normalized() * minf(v * delta, to.length()))
	_face(to, delta)
	return false


# Über die Blätter im Fluss auf die Ostseite, Blatt für Blatt im Bogen.
func _cross() -> void:
	side = "crossing"
	var pads := get_tree().get_nodes_in_group("Flussseerose")
	pads.sort_custom(func(a, b): return a.global_position.distance_to(cross_from) < b.global_position.distance_to(cross_from))
	var tween := create_tween()
	var from := position
	for p in pads.map(func(pad): return pad.global_position) + [_ground(cross_to)]:
		var a := from
		var b: Vector3 = p
		tween.tween_callback(func(): rotation.y = atan2(b.x - a.x, b.z - a.z))
		tween.tween_method(func(k: float): position = a.lerp(b, k) + Vector3.UP * sin(k * PI) * 0.1, 0.0, 1.0, hop_time)
		from = b
	tween.tween_callback(_arrived)


func _arrived() -> void:
	side = "near"
	step = 1
	target = 0 # nächster Wegpunkt auf der Ostseite
	for i in waypoints.size():
		if position.distance_to(waypoints[i]) < position.distance_to(waypoints[target]):
			target = i


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Karte.surface(p), p.z)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		get_viewport().set_input_as_handled()
		if inventar.has(5):
			dialog.open("Frosch", ["Hier ist dein Pfeil!", "Noch nicht."], _on_answer, "Hast du meinen goldenen Pfeil gefunden?")
		else:
			dialog.open("Frosch", ["Ich suche ihn.", "Keine Zeit."], func(_i): declined = true,
				"Ich habe meinen goldenen Pfeil verloren. Bringst du ihn mir? Dann bekommst du etwas Schönes.")


func _on_answer(index: int) -> void:
	if index == 1:
		declined = true
		return
	inventar.take(5)
	var krone := KRONE.instantiate()
	krone.position = Vector3(position.x, Karte.surface(position), position.z)
	get_parent().add_child(krone)
	queue_free()


func _player_near() -> bool:
	return side == "near" and _player_in_radius() and not declined and player.form == "domowoi" and not player.dying


func _player_in_radius() -> bool:
	var to := player.global_position - global_position
	return Vector2(to.x, to.z).length() < talk_radius


func _face(dir: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), turn_speed * delta)
