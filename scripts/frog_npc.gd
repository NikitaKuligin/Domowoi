extends Node3D
# Frosch hüpft am gegenüberliegenden (westlichen) Flussufer zwischen den Wegpunkten far_waypoints hin und her.
# Kommt der Spieler auf der Ostseite an die Seerosenblätter im Fluss (Gruppe "Flussseerose"), hüpft der Frosch
# über die Blätter zu ihm herüber und bleibt danach auf der Ostseite (waypoints).
# Kommt Domowoi nah heran, bleibt er stehen und schaut ihn an. Mit E beginnt ein Dialog:
# Er hat seinen goldenen Pfeil verloren (der Rabe hat ihn, siehe pfeil.gd) und bittet, ihn zu bringen.
# Gibt Domowoi ihm den Pfeil, verwandelt er sich in die Froschprinzessin, und vor ihr liegt ihre Krone.
# Sie bedankt sich, verabschiedet sich, winkt und geht langsam nach Norden zur Stadt (way_home), zwischen Fluss und Sumpf hindurch.
# Im Wald hinter dem Kartenrand löst sie sich auf und ist weg.

@export var far_waypoints: Array[Vector3] = [Vector3(-15.55, 0, 5.6), Vector3(-15.6, 0, 6.3), Vector3(-15.5, 0, 7.0), Vector3(-15.65, 0, 7.9), Vector3(-15.8, 0, 8.8), Vector3(-15.9, 0, 9.6)]
@export var waypoints: Array[Vector3] = [Vector3(-12.71, -0.0255, 6.75), Vector3(-12.38, -0.0165, 7.545), Vector3(-12.13, -0.015, 8.55), Vector3(-11.38, 0.0015, 9.21), Vector3(-10.96, 0.0015, 10.05), Vector3(-10.57, -0.003, 10.41)]
@export var speed := 0.3
@export var talk_radius := 0.6 # ab dieser Entfernung (Meter) bleibt der Frosch stehen
@export var turn_speed := 8.0
@export var cross_from := Vector3(-15.4, 0, 7.0) # hier springt er auf das erste Blatt
@export var cross_to := Vector3(-12.5, 0, 7.0) # hier kommt er auf der Ostseite an
@export var call_radius := 1.2 # so nah an cross_to muss der Spieler kommen, damit der Frosch herüberkommt
@export var way_home: Array[Vector2] = [Vector2(-11.2, 5.5), Vector2(-11.2, 2.0), Vector2(-11.8, -1.0), Vector2(-13.0, -4.0), Vector2(-13.0, -17.0), Vector2(-13.0, -23.0)] # Weg der Prinzessin (x, z)
@export var wave_time := 2.6 # so lange winkt sie vorher (Sekunden)
@export var walk_speed := 0.4 # so langsam geht sie
@export var fade_z := -19.3 # ab hier (nördlich davon) verschwindet sie
@export var fade_time := 3.0
@export var hop_time := 0.35 # Sekunden pro Sprung von Blatt zu Blatt

var target := 1 # Index des nächsten Wegpunkts
var step := 1 # +1 vorwärts, -1 zurück
var declined := false # nach "Nein" hüpft er weiter, bis der Spieler einmal weggegangen ist
var side := "far" # "far" = drüben, "to_river" = läuft zum ersten Blatt, "crossing" = springt, "near" = Ostseite,
	# nur als Prinzessin: "waving" = winkt zum Abschied, "leaving" = geht nach Hause, "gone" = im Wald verschwunden

var princess := false # schon verwandelt
var krone: Node3D
var lady: Node3D # Modell der Prinzessin
var grown := false # Verwandlung fertig, jetzt spricht sie
var sway := 0.0 # Phase beim Gehen
var wave := 0.0 # so lange winkt sie schon
var raised := 0.0 # 0 = Arm unten, 1 = oben
var lady_mesh: MeshInstance3D

const KRONE := preload("res://scenes/krone.tscn")
const PRINZESSIN := preload("res://models/characters/Froschprinzessin/Froschprinzessin.glb") # 1 m hoch, Füße im Ursprung
const ARMS := ["Prinzessin_Zylinder", "Prinzessin_Ro_hre_3"] # Materialien der Hände und Arme im Modell
const LADY_SHADER := preload("res://shaders/prinzessin.gdshader")
const PRINCESS_SIZE := 0.6 # gut doppelt so groß wie Domowoi

@onready var player: Node3D = %Player
@onready var dialog: Control = %Dialog
@onready var inventar: Control = %Inventar
@onready var ziele: Control = %Ziele
@onready var anim: AnimationPlayer = find_children("*", "AnimationPlayer", true, false)[0]


func _ready() -> void:
	position = _ground(far_waypoints[0])
	for a in ["run", "stand"]:
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	Hinweis.add_to(self, "[E] Sprechen", _player_near)


func _process(delta: float) -> void:
	if princess:
		_princess(delta)
		return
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


func _princess(delta: float) -> void:
	if side == "near":
		_face(player.global_position - global_position, delta)
		if grown and not player.dying and not player.blackout:
			dialog.open("Froschprinzessin", ["Leb wohl!"], func(_i): side = "waving",
				"Danke, du hast mich erlöst! Nimm meine Krone: Mit ihr wirst du zum Frosch und kannst über die Seerosen springen. Ich gehe nun heim in die Stadt.",
				func(): side = "waving")
		return
	if side == "waving":
		_face(player.global_position - global_position, delta)
		wave += delta
		if wave > wave_time:
			side = "leaving"
	raised = move_toward(raised, 1.0 if side == "waving" and wave < wave_time - 0.3 else 0.0, delta * 3.0)
	lady_mesh.set_instance_shader_parameter("winken", smoothstep(0.0, 1.0, raised))
	lady_mesh.set_instance_shader_parameter("welle", sin(wave * 9.0))
	if side != "leaving":
		return
	var to := way_home[0] - Vector2(position.x, position.z)
	if to.length() < 0.2 and way_home.size() > 1:
		way_home.pop_front()
		return
	var dir := Vector3(to.x, 0, to.y).normalized()
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-2.5 * delta))
	var next := Karte.push_out(position + dir * walk_speed * delta, 0.12, [self])
	var from_player := Vector2(next.x - player.position.x, next.z - player.position.z)
	if from_player.length() < 0.25: # um Domowoi herum
		var out := from_player.normalized() * 0.25 + from_player.normalized().orthogonal() * walk_speed * delta
		next = Vector3(player.position.x + out.x, 0, player.position.z + out.y)
	position = _ground(next)
	# Kleid bis zum Boden: Wiegen und Wippen genügen, dazu schwingen die Arme
	sway += delta * 5.0
	lady.rotation.z = sin(sway) * 0.035
	lady_mesh.set_instance_shader_parameter("schwung", sin(sway) * minf(1.0, sway / 3.0)) # aus dem Stand langsam mehr
	lady.position.y = absf(sin(sway)) * 0.012
	if position.z < fade_z and grown:
		grown = false
		var tween := create_tween()
		tween.tween_method(func(a: float): lady_mesh.set_instance_shader_parameter("weg", a), 0.0, 1.0, fade_time)
		tween.tween_callback(func():
			side = "gone"
			hide())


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
		if inventar.has(Inventar.PFEIL):
			dialog.open("Frosch", ["Hier ist dein Pfeil!", "Noch nicht."], _on_answer, "Hast du meinen goldenen Pfeil gefunden?")
		else:
			ziele.set_goal("pfeil", "Finde den goldenen Pfeil des Froschs.")
			dialog.open("Frosch", ["Ich suche ihn.", "Keine Zeit."], func(_i): declined = true,
				"Ich habe meinen goldenen Pfeil verloren. Bringst du ihn mir? Dann bekommst du etwas Schönes.")


func _on_answer(index: int) -> void:
	if index == 1:
		declined = true
		return
	inventar.take(Inventar.PFEIL)
	ziele.done("pfeil")
	princess = true
	var frog: Node3D = $Model
	lady = PRINZESSIN.instantiate()
	lady.scale = Vector3.ONE * 0.01
	add_child(lady)
	lady_mesh = lady.find_children("*", "MeshInstance3D", true, false)[0]
	lady_mesh.extra_cull_margin = 0.3
	for s in lady_mesh.mesh.get_surface_count():
		var old := lady_mesh.mesh.surface_get_material(s) as BaseMaterial3D
		var m := ShaderMaterial.new()
		m.shader = LADY_SHADER
		m.set_shader_parameter("farbe", old.albedo_texture)
		m.set_shader_parameter("rauheit", old.roughness)
		m.set_shader_parameter("arme", old.resource_name in ARMS)
		lady_mesh.set_surface_override_material(s, m)
	set_meta("radius", 0.14) # Hindernis (hindernisse.gd), breiter als der Frosch
	var tween := create_tween()
	tween.tween_property(frog, "scale", Vector3.ONE * 0.01, 0.5)
	tween.tween_callback(frog.queue_free)
	tween.tween_property(lady, "scale", Vector3.ONE * PRINCESS_SIZE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): grown = true)
	krone = KRONE.instantiate() # zwischen ihr und Domowoi, dort ist sicher Land
	krone.position = _ground(position.lerp(player.global_position, 0.6))
	get_parent().add_child(krone)


func _player_near() -> bool:
	return side == "near" and not princess and _player_in_radius() and not declined and player.form == "domowoi" and not player.dying


func _player_in_radius() -> bool:
	var to := player.global_position - global_position
	return Vector2(to.x, to.z).length() < talk_radius


func _face(dir: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), turn_speed * delta)
