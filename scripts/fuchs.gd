extends Node3D
# Der Fuchs streift auf den Wegen (places, roads) über die Karte und sucht Kolobok. Unterwegs bleibt er stehen, schnuppert am Boden
# und geht weiter. In den Sumpf geht er nie, und Kolobok findet er so auch nicht: kommt er ihm zu nah, kehrt er um.
# Ist Domowoi in der Nähe, bleibt er stehen und schaut ihn an, dann kann man mit ihm reden.
# Bringt Domowoi ihm Kolobok (aus dem Inventar), frisst er ihn sofort, Krümel bleiben liegen, und der Fuchs ist doppelt so groß.
# Dafür führt er Domowoi zur goldenen Nadel (leading). Bleibt der zurück, wartet er und schaut sich um. Bei der Nadel bleibt er stehen, bis sie weg ist.
# Danach geht er hinter die Büsche bei Alyonuschka, wo er am Anfang stand. Dort bleibt er.
# Hat der Rabe den Pfeil schon hergegeben, ist die Nadel nutzlos: dann spricht er nicht von ihr.
# Er läuft immer dorthin, wo seine Nase hinzeigt, und dreht sich im Bogen (_steer): in engen Kurven wird er langsam.
# Beine, Rücken, Schwanz und Kopf bewegt fuchs_gang.gd.

@export var speed := 1.2 # auf dem Weg ins Versteck
@export var search_speed := 0.45 # beim Suchen
@export var sniff_time := Vector2(1.5, 3.5) # so lange schnuppert er an einer Stelle (Sekunden, von bis)
@export var notice_radius := 1.0 # so nah an Domowoi bleibt er stehen
@export var kolobok_radius := 2.5 # näher kommt er Kolobok beim Suchen nicht
# Stellen auf den Wegen (x, z) und welche davon verbunden sind. Alles außerhalb des Sumpfs.
@export var places: Array[Vector2] = [Vector2(-0.6, 3.1), Vector2(4.6, 9.4), Vector2(9.5, 9.0), Vector2(13.3, 8.7), Vector2(12.6, 4.9),
	Vector2(12.6, -3.1), Vector2(9.5, -5.2), Vector2(10.2, -11.8), Vector2(9.9, -16.3), Vector2(7.4, -1.4), Vector2(3.9, 2.4),
	Vector2(-2.3, 6.3), Vector2(-6.5, 8.0), Vector2(-8.7, 9.0), Vector2(-0.2, 11.5), Vector2(-2.0, 14.2), Vector2(13.3, 15.5)]
@export var roads: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(4, 5), Vector2i(5, 6),
	Vector2i(6, 7), Vector2i(7, 8), Vector2i(6, 9), Vector2i(9, 10), Vector2i(10, 0), Vector2i(0, 11), Vector2i(11, 12), Vector2i(12, 13),
	Vector2i(1, 14), Vector2i(14, 15), Vector2i(3, 16)]
@export var turn_speed := 2.6 # so schnell dreht er sich höchstens (Radiant pro Sekunde)
@export var turn_start := 9.0 # und so schnell kommt er in die Drehung
@export var lead_speed := 0.9 # so führt er Domowoi zur Nadel, etwas langsamer als der läuft
@export var wait_radius := 1.6 # ist Domowoi weiter weg, wartet er
@export var needle_way: Array[Vector2] = [Vector2(7.0, 9.4), Vector2(6.75, 11.2), Vector2(7.0, 12.4)] # von der Straße zur Nadel
@export var grow_time := 1.0 # Sekunden zum Wachsen
@export var crumb_count := 5
@export var crumb_radius := 0.08 # so weit liegen die Krümel verstreut
@export var crumb_scale := 2.0 # Größe der Krümel gegenüber dem Modell
@export var talk_radius := 0.6

const KRUEMEL := preload("res://models/environment/Kruemel/Kruemel.glb")

const NADEL_TEXT := "Komm mit, ich zeige dir die goldene Nadel. Sie liegt neben dem alten Boot beim Haus. Der Rabe liebt alles, was glänzt."

var state := "searching" # "searching", "eating", "leading" (führt zur Nadel), "showing" (steht bei ihr), "returning", "hiding" (satt im Versteck)
var helped := false # hat Kolobok von Domowoi bekommen und gefressen
var hide_spot: Vector3
var hide_rot: float # Blickrichtung am Versteck
var map := AStar2D.new() # die Wege
var route: Array[Vector2] = [] # Stellen, die noch vor ihm liegen
var goal := -1 # beim Suchen: nächste Stelle, und davor
var before := -1
var pause := 0.0 # so lange schnuppert er noch
var detour := 0.0 # so lange geht er noch schräg, weil etwas im Weg steht
var gait: FuchsGang
var turn := 0.0 # so schnell dreht er sich gerade
var steered := false # in diesem Bild gelenkt?
var facing := false # dreht sich gerade mit dem ganzen Körper zu Domowoi
var waiting := false # wartet auf Domowoi

@onready var player: Node3D = %Player
@onready var dialog: Control = %Dialog
@onready var inventar: Control = %Inventar
@onready var kolobok: Node3D = %Kolobok
@onready var nadel: Node3D = %Nadel
@onready var ziele: Control = %Ziele


func _ready() -> void:
	hide_spot = global_position
	hide_rot = rotation.y
	for i in places.size():
		map.add_point(i, places[i])
	for r in roads:
		map.connect_points(r.x, r.y)
	gait = FuchsGang.new()
	$Model.add_child.call_deferred(gait)
	Hinweis.add_to(self, "[E] Sprechen", _player_near)


func _unhandled_input(event: InputEvent) -> void:
	if player.wants_interact(event) and _player_near():
		get_viewport().set_input_as_handled()
		var nothing := func(_i): pass
		if helped:
			dialog.open("Fuchs", ["Danke."], nothing, NADEL_TEXT if _needle_useful() else "Der Kolobok war so lecker! Danke.")
		elif inventar.has(Inventar.KOLOBOK):
			dialog.open("Fuchs", ["Hier, nimm ihn.", "Nein, er ist mein Freund."], _on_offer,
				"Hier riecht es nach Kolobok! " + ("Gib ihn mir, dann zeige ich dir, wo die goldene Nadel liegt." if _needle_useful() else "Schenkst du ihn mir? Ich habe solchen Hunger."))
		elif kolobok.state == "eaten": # Domowoi hat ihn selbst gegessen
			dialog.open("Fuchs", ["Schon gut."], nothing, "Du hast Kolobok selbst gegessen! Von mir erfährst du nichts.")
		elif not _needle_useful():
			dialog.open("Fuchs", ["Mal sehen."], nothing, "Psst! Ich suche Kolobok, er versteckt sich im Wald.")
		else:
			ziele.set_goal("fuchs", "Der Fuchs will Kolobok. Der versteckt sich im Wald.")
			dialog.open("Fuchs", ["Mal sehen."], nothing,
				"Psst! Ich suche Kolobok, er versteckt sich im Wald. Bring ihn mir, dann zeige ich dir, wo die goldene Nadel liegt.")


func _on_offer(index: int) -> void:
	if index == 1:
		return
	inventar.take(Inventar.KOLOBOK)
	helped = true
	var useful := _needle_useful()
	if useful:
		nadel.show()
		ziele.set_goal("nadel", "Folge dem Fuchs zur goldenen Nadel beim alten Boot neben dem Haus.")
	var to := player.global_position - global_position
	kolobok.eaten()
	_eat(global_position + Vector3(to.x, 0, to.z).normalized() * 0.2)
	dialog.open("Fuchs", ["Danke."], func(_i): pass, "Mmh, lecker! " + (NADEL_TEXT if useful else "Das werde ich dir nie vergessen."))


# Hat der Rabe den goldenen Pfeil noch? Nur dann braucht Domowoi die Nadel.
func _needle_useful() -> bool:
	return get_node_or_null("%Accessoirs/Goldener Pfeil") != null


# Ansprechen geht nicht, solange er frisst oder zum Versteck läuft.
func _player_near() -> bool:
	return state in ["searching", "hiding"] and _player_dist() < talk_radius and not player.dying


func _player_dist() -> float:
	var to := player.global_position - global_position
	return Vector2(to.x, to.z).length()


# Weg über die Straßen in die Nähe von p, damit er nicht quer durch den Sumpf läuft.
func _plan(p: Vector3) -> void:
	var here := Vector2(global_position.x, global_position.z)
	route.assign(map.get_point_path(map.get_closest_point(here), map.get_closest_point(Vector2(p.x, p.z))))
	if route.size() > 1 and here.distance_to(route[1]) < route[0].distance_to(route[1]): # nicht erst zurück
		route.pop_front()


# Weg zur Nadel: über die Straße bis zu dem Ende, von dem es kürzer ist, dann needle_way.
func _plan_needle() -> void:
	var best := INF
	var here := Vector2(global_position.x, global_position.z)
	var from := map.get_closest_point(here)
	var way: Array[Vector2] = []
	for i in [1, 2]:
		var path := map.get_point_path(from, i)
		var long := path[-1].distance_to(needle_way[0])
		for k in range(1, path.size()):
			long += path[k - 1].distance_to(path[k])
		if long < best:
			best = long
			way.assign(path)
	route = way + needle_way
	while route.size() > needle_way.size() and here.distance_to(route[1]) < route[0].distance_to(route[1]): # nicht erst zurück
		route.pop_front()


# Den geplanten Weg entlang und dann zu p, true wenn angekommen.
func _follow(p: Vector3, reach: float, v: float, delta: float) -> bool:
	if route.is_empty():
		return _walk_to(p, reach, v, delta)
	if _walk_to(Vector3(route[0].x, 0, route[0].y), 0.25, v, delta):
		route.pop_front()
	return false


# Von Stelle zu Stelle streifen und dazwischen schnuppern.
func _search(delta: float) -> void:
	if _player_dist() < notice_radius and not player.dying:
		_look_at_player(delta)
		return
	facing = false
	if pause > 0.0:
		pause -= delta
		gait.sniff = pause > 0.4 # vor dem Weitergehen hebt er den Kopf
		return
	if goal < 0:
		goal = map.get_closest_point(Vector2(global_position.x, global_position.z))
	var to := Vector2(places[goal].x - global_position.x, places[goal].y - global_position.z)
	var prey := Vector2(kolobok.global_position.x - global_position.x, kolobok.global_position.z - global_position.z)
	if kolobok.visible and before >= 0 and prey.length() < kolobok_radius and prey.dot(to) > 0.0: # so nah war er noch nie, aber er merkt es nicht
		var back := before
		before = goal
		goal = back
		pause = sniff_time.x
	elif _walk_to(Vector3(places[goal].x, 0, places[goal].y), 0.2, search_speed, delta):
		var next := Array(map.get_point_connections(goal)).filter(func(i): return i != before)
		var here := goal
		goal = next.pick_random() if not next.is_empty() else before
		before = here
		pause = randf_range(sniff_time.x, sniff_time.y)


func _process(delta: float) -> void:
	gait.sniff = false
	steered = false
	match state:
		"searching":
			_search(delta)
		"returning":
			if _follow(hide_spot, 0.05, speed, delta):
				state = "hiding"
		"leading", "showing":
			_lead(delta)
		"hiding":
			_steer(hide_rot, delta) # langsam umdrehen
	if not steered:
		turn = move_toward(turn, 0.0, turn_start * delta)
		rotation.y += turn * delta
		gait.look = 0.0
	gait.turn = turn


# Zur Nadel voraus, warten, wenn Domowoi nicht nachkommt, und dort stehen bleiben, bis er sie hat.
func _lead(delta: float) -> void:
	if not is_instance_valid(nadel) or nadel.is_queued_for_deletion() or not _needle_useful():
		_plan(hide_spot)
		state = "returning"
	elif state == "showing": # Nase zur Nadel und schnuppern
		var to := nadel.global_position - global_position
		_steer(atan2(to.x, to.z), delta)
		gait.sniff = absf(gait.look) < 0.3
	else:
		var far := _player_dist()
		waiting = far > (wait_radius * 0.6 if waiting else wait_radius) # erst weiter, wenn er wieder nah ist
		if waiting:
			_look_at_player(delta)
		elif _follow(nadel.global_position, 0.35, lead_speed, delta):
			state = "showing"


# Erst schaut nur der Kopf, liegt Domowoi zu weit seitlich, dreht sich der ganze Fuchs.
func _look_at_player(delta: float) -> void:
	var to := player.global_position - global_position
	var yaw := atan2(to.x, to.z)
	var off := absf(angle_difference(rotation.y, yaw))
	facing = off > (0.2 if facing else 0.8)
	if facing:
		_steer(yaw, delta)
	else:
		steered = true
		turn = move_toward(turn, 0.0, turn_start * delta)
		rotation.y += turn * delta
		gait.look = angle_difference(rotation.y, yaw)


# Dreht sich weich in Richtung yaw: kommt langsam in die Drehung und bremst vor dem Ziel ab.
func _steer(yaw: float, delta: float) -> void:
	steered = true
	var off := angle_difference(rotation.y, yaw)
	turn = move_toward(turn, clampf(off * 4.0, -turn_speed, turn_speed), turn_start * delta)
	rotation.y += turn * delta
	gait.look = off


# Läuft auf p zu, true wenn angekommen.
func _walk_to(p: Vector3, reach: float, v: float, delta: float) -> bool:
	var to := p - global_position
	to.y = 0
	if to.length() < reach:
		return true
	var dir := to.normalized()
	if detour > 0.0:
		detour -= delta
		dir = dir.rotated(Vector3.UP, 1.1)
	_steer(atan2(dir.x, dir.z), delta)
	var ahead := maxf(0.0, cos(gait.look)) # quer zum Ziel wird er langsam, sonst kreist er darum herum
	if to.length() > 0.5:
		ahead = maxf(ahead, 0.3)
	var way := minf(v * ahead * delta, to.length())
	var next := Karte.push_out(global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * way, 0.05, [self, kolobok]) # um Bäume herum
	if detour <= 0.0 and ahead > 0.5 and Vector2(next.x - global_position.x, next.z - global_position.z).length() < way * 0.3:
		detour = 0.9
	global_position = Vector3(next.x, Karte.surface(next), next.z)
	return false


# Frisst Kolobok an Stelle spot: Krümel, dann wächst er.
func _eat(spot: Vector3) -> void:
	state = "eating"
	for i in crumb_count:
		var k: Node3D = KRUEMEL.instantiate()
		get_parent().add_child(k)
		var p := spot + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * crumb_radius
		k.global_position = Vector3(p.x, Karte.surface(p), p.z)
		k.rotation.y = randf() * TAU
		k.scale = Vector3.ONE * crumb_scale
	var tween := create_tween()
	tween.tween_property(self, "scale", scale * 2.0, grow_time)
	tween.tween_callback(func():
		if _needle_useful():
			_plan_needle()
			state = "leading"
		else:
			_plan(hide_spot)
			state = "returning")
