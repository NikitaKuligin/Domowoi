extends Node3D
# Der Fuchs streift auf den Wegen (places, roads) über die Karte und sucht Kolobok. Unterwegs bleibt er stehen, schnuppert am Boden
# und geht weiter. In den Sumpf geht er nie, und Kolobok findet er so auch nicht: kommt er ihm zu nah, kehrt er um.
# Ist Domowoi in der Nähe, bleibt er stehen und schaut ihn an, dann kann man mit ihm reden.
# Lässt der Spieler Kolobok allein (hunt), läuft der Fuchs zu ihm und frisst ihn: Kolobok verschwindet, an seiner Stelle liegen Krümel.
# Nimmt der Spieler Kolobok unterwegs doch noch mit, sucht der Fuchs weiter.
# Danach ist der Fuchs doppelt so groß und geht hinter die Büsche bei Alyonuschka, wo er am Anfang stand. Dort bleibt er.
# Bringt Domowoi ihm Kolobok (aus dem Inventar), frisst er ihn sofort und verrät dafür, wo die goldene Nadel liegt.
# Hat er ihn selbst gefangen, verrät er nichts. Hat der Rabe den Pfeil schon hergegeben, ist die Nadel nutzlos: dann spricht er nicht von ihr.
# Beine, Schwanz und Kopf bewegt fuchs_gang.gd.

@export var speed := 1.2 # auf der Jagd und auf dem Rückweg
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
@export var turn_speed := 6.0
@export var grow_time := 1.0 # Sekunden zum Wachsen
@export var crumb_count := 5
@export var crumb_radius := 0.08 # so weit liegen die Krümel verstreut
@export var crumb_scale := 2.0 # Größe der Krümel gegenüber dem Modell
@export var talk_radius := 0.6

const KRUEMEL := preload("res://models/environment/Kruemel/Kruemel.glb")

const NADEL_TEXT := "Die goldene Nadel liegt neben dem alten Boot beim Haus. Der Rabe liebt alles, was glänzt."

var state := "searching" # "searching", "running", "eating", "returning", "hiding" (satt im Versteck)
var fed := false # hat Kolobok gefressen
var helped := false # und zwar von Domowoi bekommen
var target: Node3D
var hide_spot: Vector3
var hide_rot: float # Blickrichtung am Versteck
var map := AStar2D.new() # die Wege
var route: Array[Vector2] = [] # Stellen, die noch vor ihm liegen
var goal := -1 # beim Suchen: nächste Stelle, und davor
var before := -1
var pause := 0.0 # so lange schnuppert er noch
var detour := 0.0 # so lange geht er noch schräg, weil etwas im Weg steht
var gait: FuchsGang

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
		elif fed:
			dialog.open("Fuchs", ["Schon gut."], nothing, "Mmh, war der Kolobok lecker! Und jetzt lass mich in Ruhe.")
		elif inventar.has(Inventar.KOLOBOK):
			dialog.open("Fuchs", ["Hier, nimm ihn.", "Nein, er ist mein Freund."], _on_offer,
				"Hier riecht es nach Kolobok! " + ("Gib ihn mir, dann verrate ich dir, wo die goldene Nadel liegt." if _needle_useful() else "Schenkst du ihn mir? Ich habe solchen Hunger."))
		elif kolobok.state == "eaten": # Domowoi hat ihn selbst gegessen
			dialog.open("Fuchs", ["Schon gut."], nothing, "Du hast Kolobok selbst gegessen! Von mir erfährst du nichts.")
		elif not _needle_useful():
			dialog.open("Fuchs", ["Mal sehen."], nothing, "Psst! Ich suche Kolobok, er versteckt sich im Wald.")
		else:
			ziele.set_goal("fuchs", "Der Fuchs will Kolobok. Der versteckt sich im Wald.")
			dialog.open("Fuchs", ["Mal sehen."], nothing,
				"Psst! Ich suche Kolobok, er versteckt sich im Wald. Bring ihn mir, dann verrate ich dir, wo die goldene Nadel liegt.")


func _on_offer(index: int) -> void:
	if index == 1:
		return
	inventar.take(Inventar.KOLOBOK)
	helped = true
	var useful := _needle_useful()
	if useful:
		nadel.show()
		ziele.set_goal("nadel", "Hol die goldene Nadel beim alten Boot neben dem Haus.")
	var to := player.global_position - global_position
	kolobok.eaten()
	_eat(global_position + Vector3(to.x, 0, to.z).normalized() * 0.2)
	dialog.open("Fuchs", ["Danke."], func(_i): pass, "Mmh, lecker! " + (NADEL_TEXT if useful else "Das werde ich dir nie vergessen."))


# Hat der Rabe den goldenen Pfeil noch? Nur dann braucht Domowoi die Nadel.
func _needle_useful() -> bool:
	return get_node_or_null("%Accessoirs/Goldener Pfeil") != null


# Ansprechen geht nicht, solange er rennt oder frisst.
func _player_near() -> bool:
	return state in ["searching", "hiding"] and _player_dist() < talk_radius and not player.dying


func _player_dist() -> float:
	var to := player.global_position - global_position
	return Vector2(to.x, to.z).length()


func hunt(kolobok: Node3D) -> void:
	if fed or state != "searching":
		return
	target = kolobok
	state = "running"
	_plan(target.global_position)


# Weg über die Straßen in die Nähe von p, damit er nicht quer durch den Sumpf läuft.
func _plan(p: Vector3) -> void:
	var here := Vector2(global_position.x, global_position.z)
	route.assign(map.get_point_path(map.get_closest_point(here), map.get_closest_point(Vector2(p.x, p.z))))
	if route.size() > 1 and here.distance_to(route[1]) < route[0].distance_to(route[1]): # nicht erst zurück
		route.pop_front()


# Den geplanten Weg entlang und dann zu p, true wenn angekommen.
func _follow(p: Vector3, reach: float, delta: float) -> bool:
	if route.is_empty():
		return _walk_to(p, reach, speed, delta)
	if _walk_to(Vector3(route[0].x, 0, route[0].y), 0.25, speed, delta):
		route.pop_front()
	return false


# Von Stelle zu Stelle streifen und dazwischen schnuppern.
func _search(delta: float) -> void:
	if _player_dist() < notice_radius and not player.dying:
		var look := player.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z), turn_speed * 0.5 * delta)
		return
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
	match state:
		"searching":
			_search(delta)
		"running":
			if not target.state in ["hunted", "leaving"]: # Domowoi hat ihn doch noch mitgenommen
				state = "searching"
				goal = -1
				before = -1
			elif _follow(target.global_position, 0.12, delta):
				target.eaten()
				_eat(target.global_position)
		"returning":
			if _follow(hide_spot, 0.02, delta):
				state = "hiding"
		"hiding":
			rotation.y = lerp_angle(rotation.y, hide_rot, turn_speed * 0.5 * delta) # langsam umdrehen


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
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-turn_speed * delta))
	var way := minf(v * delta, to.length())
	var next := Karte.push_out(global_position + dir * way, 0.05, [self, kolobok]) # um Bäume herum
	if detour <= 0.0 and way > 0.0 and Vector2(next.x - global_position.x, next.z - global_position.z).length() < way * 0.3:
		detour = 0.6
	global_position = Vector3(next.x, Karte.surface(next), next.z)
	return false


# Frisst Kolobok an Stelle spot: Krümel, dann wächst er.
func _eat(spot: Vector3) -> void:
	state = "eating"
	fed = true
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
		_plan(hide_spot)
		state = "returning")
