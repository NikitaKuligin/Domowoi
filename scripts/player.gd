extends Node3D
# Domowoi läuft mit WASD über die Karte, die Maus dreht die Kamera um ihn herum (Third-Person).
# W läuft in Blickrichtung der Kamera, das Modell dreht sich weich in Laufrichtung.
# Betritt Domowoi das Wasser, sinkt er langsam ein. Ertrinkt er oder erwischt ihn Kikimora, wird der Bildschirm
# kurz schwarz und er steht wieder auf, je nachdem wo er gestorben ist: im Fluss beim Frosch, im Sumpf am
# Eingang zum Sumpf, bei Kikimora (oder ertrunken nahe ihrer Insel) auf der Insel. Das Inventar bleibt, Kikimora schläft wieder.
# Hatte er die Wunderblume dabei, wächst sie bei jedem Tod wieder auf der Insel (muss neu gepflückt werden),
# sonst könnte man Kikimora entkommen, indem man sich absichtlich ertränkt.
# Steht das Dornentor vom Kamm, verschwindet es bei jedem Tod. Der Kamm liegt dann an seiner Stelle, dort muss er ihn wieder aufheben.
# Fluss und Sumpf unterscheidet der Sumpfnebel: über dem Fluss ist er 0 (Karte.swamp_density).
# Hunger (hunger.gd): hungrig läuft Domowoi ganz langsam und kann sich nicht verwandeln. Erdbeeren machen satt.
# Krone, Erdbeere, Kolobok und Kamm benutzt er mit der Taste des Felds, auf dem sie in der Schnellleiste liegen (inventar.gd, _use).
# Mit der Krone wird der Spieler zum Frosch: er hüpft (Animation). Ohne Kollision.
# Im Sumpf kann der Frosch nur auf Seerosenblättern stehen: läuft er aufs Wasser zu, springt er von selbst
# auf das nächste Blatt in Laufrichtung (oder zurück ans Ufer), wenn es nah genug ist. Sonst ertrinkt er wie Domowoi.
# Noch einmal die Krone macht ihn wieder zu Domowoi.
# Kolobok setzt er an der aktuellen Stelle ab.
# Den Kamm wirft er hinter sich (nur Domowoi), wo er landet, wächst ein Dornentor (siehe kamm.gd).
# Hindernisse wie dieses Tor, das Haus und Baumstämme (hindernisse.gd) kann man nicht durchlaufen, man gleitet an ihnen entlang (Karte.push_out).
# Durch Schilf und Gras am Sumpfufer läuft er einfach hindurch, dahinter ist gleich das Wasser.
# Die Höhe kommt aus der Höhenkarte (Karte.surface): Boden, Steg, hingelegtes Brett oder Wasseroberfläche.
# Den kaputten Steg zu Kikimoras Insel betritt Domowoi nicht: er bleibt stehen und sagt, was er braucht.
# Liegt das Brett über der Lücke (holz.gd), kann er hinüber. Der andere Weg zur Insel: als Frosch über die Seerosen.
# Jeder Tod kostet Energie (death_cost).
# Q öffnet das Buch (buch.gd).

@export var speed := 1.0
@export var frog_speed := 0.6 # der Frosch ist langsamer als Domowoi
@export var hungry_factor := 0.35 # hungrig läuft er nur so schnell (Anteil der normalen Geschwindigkeit)
@export var berry_food := 0.25 # so viel macht eine Erdbeere satt
@export var turn_speed := 10.0 # wie schnell sich das Modell in Laufrichtung dreht
@export var mouse_sensitivity := 0.003 # Drehung pro Pixel Mausbewegung (Radiant)
@export var pitch_min := -1.2 # Kamera höchstens so steil von oben (Radiant)
@export var pitch_max := -0.05 # und höchstens so flach, sonst rutscht die Kamera unter den Boden
@export var camera_distance := 1.0 # Abstand der Kamera, vor Haus und Bäumen rückt sie näher heran
@export var camera_return := 2.0 # so schnell geht sie danach wieder zurück (Meter pro Sekunde)
@export var edge_walk := 0.6 # so weit kommt man über den Rand des Geländes hinaus: bis an die ersten Bäume (waldrand.gd)
@export var sink_time := 3.0 # Sekunden bis Domowoi ganz im Sumpf verschwunden ist
@export var sink_depth := 0.35 # so tief sinkt das Modell ein
@export var start_look := Vector3(4.6, 0, 9.4) # am Anfang steht er vor der Haustür und schaut dorthin, den Weg entlang
@export var respawn_point := Vector3(-2.25, 0, 1.875) # Eingang zum Sumpf (Weg von Alyonuschka her)
@export var respawn_look := Vector3(-3.3, 0, -0.75) # dorthin schaut er nach dem Wiedergeboren-Werden
@export var respawn_island := Vector3(-4.9, 0, -7.4) # Insel mit der Wunderblume, nach Kikimora
@export var respawn_island_look := Vector3(-3.0, 0, -7.4)
@export var island_radius := 1.5 # wer so nah an der Wunderblume ertrinkt, steht auf der Insel wieder auf
@export var respawn_frog := Vector3(-12.3, 0, 6.75) # am Ostufer bei den Flussblättern, wenn der Frosch noch drüben ist
@export var frog_offset := Vector3(0.35, 0, 0) # so weit neben dem Frosch (+x oder -x, je nachdem wo Land ist) steht er auf
@export var black_time := 1.0 # so lange bleibt der Bildschirm ganz schwarz
@export var death_cost := 0.25 # so viel Energie kostet jeder Tod (Anteil der vollen Leiste)
@export var fade_time := 0.4 # Ab- und Aufblenden
@export var jump_range := 0.8 # so weit springt der Frosch höchstens (Meter)
@export var jump_angle := 50.0 # Ziel darf so weit (Grad) neben der Laufrichtung liegen
@export var jump_height := 0.12
@export var pad_radius := 0.065 # so nah an der Blattmitte steht der Frosch noch auf dem Blatt
@export var body_radius := 0.08 # so nah kommt die Figur an Hindernisse heran

# Aktuelle Gestalt des Spielers: "domowoi" oder "frosch".
var form := "domowoi"
var dying := false
var blackout := false # Bildschirm ist (fast) schwarz: solange kein Pausenmenü und kein Dialog, die lägen unsichtbar darunter
var death_cause := "sumpf" # "fluss", "sumpf", "insel" oder "kikimora": bestimmt, wo er wieder aufsteht
var jumping := false
var say_count := 0 # damit eine ältere Sprechblase eine neuere nicht zu früh ausblendet
var steg_rect: Rect2 # Grundfläche des Stegs zur Insel, dort springt der Frosch nicht
var anim: AnimationPlayer # nur beim Frosch, Domowois Schritte macht laufen.gd

const DOMOWOI_SCENE := preload("res://models/characters/Domowoi/Domowoi.glb")
const DOMOWOI_SCALE := 0.128
const DOMOWOI_LIFT := 0.18 # Ursprung des Modells liegt in der Körpermitte, so stehen die Füße auf dem Boden
const FROG_SCENE := preload("res://models/characters/Frog Pet/Frog Pet.glb") # ohne Krone, die trägt nur der NPC-Frosch (scenes/frog_pet.tscn)
const FROG_SCALE := 0.15
const STEG_TEXT := "Der Steg ist kaputt.\nIch brauche ein Brett aus einer Birke."
const PLANK_TEXT := "Hier kann ich das Brett hinlegen."

@onready var model: Node3D = $Model
@onready var pivot: Node3D = $CameraPivot
@onready var arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var bubble: Node3D = $Bubble
@onready var hunger: Control = %Hunger
@onready var inventar: Control = %Inventar
@onready var ziele: Control = %Ziele
@onready var kolobok: Node3D = %Kolobok
@onready var kikimora: Node3D = %Kikimora
@onready var kamm: Node3D = get_node("%Accessoirs/Kamm")
@onready var wunderblume: Node3D = %Wunderblume


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # Maus verstecken und festhalten
	for g: GeometryInstance3D in get_node("%Map/Steg").find_children("*", "GeometryInstance3D", true, false):
		var b := g.global_transform * g.get_aabb()
		var r := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		steg_rect = r if steg_rect.size == Vector2.ZERO else steg_rect.merge(r)
	steg_rect = steg_rect.grow(0.05)
	position.y = Karte.surface(position)
	_look_at(start_look)
	_add_steps()
	bubble.hide() # die Sprechblase zeigt say(), z. B. der Hunger gleich am Anfang


# Sprechblase über dem Spieler für ein paar Sekunden. Ist eine Zeile breiter als die Blase, wird nur die Blase
# in die Breite gezogen (die Schrift nicht). Längere Sätze mit \n umbrechen.
func say(text: String, seconds := 3.0) -> void:
	var label: Label3D = bubble.get_node("Label")
	label.text = text
	var font := label.font if label.font else ThemeDB.fallback_font
	var wide := maxf(1.0, font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size).x / 215.0) # 215 px passen ins Bild
	bubble.scale.x = wide
	label.scale.x = 1.0 / wide
	bubble.show()
	say_count += 1
	var mine := say_count
	await get_tree().create_timer(seconds).timeout
	if mine == say_count:
		bubble.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.y -= event.relative.x * mouse_sensitivity
		pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * mouse_sensitivity, pitch_min, pitch_max)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # nach Fensterwechsel per Klick wieder einfangen
	elif event is InputEventKey and event.pressed and not event.echo and not dying and not jumping:
		var slot: int = event.physical_keycode - KEY_1
		if slot >= 0 and slot < inventar.quick.size():
			_use(inventar.on_slot(slot))


# Benutzt das Ding aus der Schnellleiste. Was hier nicht steht (Pfeil, Brett, Nadel, Wunderblume, Axt), braucht er nur mit E.
func _use(item: int) -> void:
	match item:
		Inventar.KRONE: # in den Frosch verwandeln, noch einmal = zurück zu Domowoi
			if form != "domowoi":
				become_domowoi()
			elif hunger.is_hungry():
				say("Erst essen!")
			else:
				become_frog()
		Inventar.ERDBEERE:
			if hunger.satiety + berry_food > 1.0: # passt nicht mehr ganz hinein, wäre verschwendet
				say("Ich bin satt!")
			elif inventar.take(Inventar.ERDBEERE):
				hunger.eat(berry_food)
		Inventar.KOLOBOK: # hier absetzen, nur als Domowoi: auf einem Seerosenblatt käme er nie wieder an ihn heran
			if form != "domowoi":
				say("Das geht nur als Domowoi.")
			elif inventar.take(Inventar.KOLOBOK):
				kolobok.place(global_position)
		Inventar.KAMM: # über die Schulter nach hinten werfen, der Verfolgerin vor die Füße
			if form == "domowoi" and inventar.take(Inventar.KAMM):
				kamm.throw(global_position, -Vector3(sin(model.rotation.y), 0, cos(model.rotation.y)))


# Kamera: ein Hindernis schiebt sie sofort heran (SpringArm3D), zurück gleitet sie langsam, sonst ruckt sie an jedem Baum.
func _physics_process(delta: float) -> void:
	var now := arm.get_hit_length()
	arm.spring_length = minf(camera_distance, now + camera_return * delta) if now > 0.0 else camera_distance
	model.visible = now == 0.0 or now > 0.25 # ganz nah würde sie von innen in die Figur schauen


func _process(delta: float) -> void:
	if dying or jumping:
		return
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): dir.z -= 1
	if Input.is_physical_key_pressed(KEY_S): dir.z += 1
	if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D): dir.x += 1
	if anim:
		anim.play("stand" if dir == Vector3.ZERO else "run") # "run" ist beim Frosch das Hüpfen
	if dir == Vector3.ZERO:
		return
	dir = dir.normalized().rotated(Vector3.UP, pivot.rotation.y) # relativ zur Kamera
	delta = minf(delta, 0.1) # bei einem Ruckler keinen Riesenschritt über Steg, Wasser oder Hindernisse hinweg
	var v := (speed if form == "domowoi" else frog_speed) * (hungry_factor if hunger.is_hungry() else 1.0)
	var next := Karte.push_out(position + dir * v * delta, body_radius)
	if form == "domowoi" and Karte.bridges.is_empty() and _on_steg(next) and not _on_steg(position):
		var text := PLANK_TEXT if inventar.has(Inventar.HOLZ) else STEG_TEXT
		if not (bubble.visible and bubble.get_node("Label").text == text):
			say(text)
		if text == STEG_TEXT:
			ziele.set_goal("steg", "Der Steg zur Blume ist kaputt: Fälle eine Birke für ein Brett.")
			%Axt.wanted()
		return
	if form == "frosch" and _drowns_at(next):
		var goal = _jump_goal(dir)
		if goal != null:
			_jump_to(goal)
			return
	position = next
	var area := Karte.LAND.grow(edge_walk)
	position.x = clampf(position.x, area.position.x, area.end.x)
	position.z = clampf(position.z, area.position.y, area.end.y)
	position.y = Karte.surface(position) # dem Gelände folgen
	model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), turn_speed * delta) # weich drehen
	if _drowns_at(position):
		sink()


# Sumpfwasser ohne Seerosenblatt (Domowoi trägt auch ein Blatt nicht).
func _drowns_at(p: Vector3) -> bool:
	return Karte.is_water(p) and (form == "domowoi" or _lily_pad_at(p) == null)


# Das Seerosenblatt, auf dem man an Stelle p steht, sonst null.
func _lily_pad_at(p: Vector3) -> Node3D:
	for pad in get_tree().get_nodes_in_group("Seerose"):
		var to: Vector3 = pad.global_position - p
		if Vector2(to.x, to.z).length() < pad_radius:
			return pad
	return null


# Sprungziel in Laufrichtung: Mitte des nächsten Seerosenblatts oder das Ufer, was näher ist. null = keins in Reichweite.
# Auf dem Steg und zum Steg hin springt er nie: die Lücke im Steg ist für den Frosch genauso tödlich wie für Domowoi.
func _jump_goal(dir: Vector3) -> Variant:
	if _on_steg(position):
		return null
	var best = null
	var best_dist := jump_range
	var current := _lily_pad_at(position)
	var start := current.global_position if current else position # vom Blatt aus: Richtung ab Blattmitte messen
	for pad in get_tree().get_nodes_in_group("Seerose"):
		var to: Vector3 = pad.global_position - start
		to.y = 0
		if pad != current and to.length() < best_dist and to.normalized().dot(dir) > cos(deg_to_rad(jump_angle)):
			best = pad.global_position
			best_dist = to.length()
	var step := 0.05
	var d := step
	while d < best_dist: # Ufer: erster Punkt in Laufrichtung, der kein Wasser ist, plus ein Stück weiter
		if not Karte.is_water(position + dir * d):
			best = position + dir * minf(d + step, jump_range)
			break
		d += step
	if best != null and _on_steg(best):
		return null
	return best


# Liegt p (waagerecht) auf dem Steg zur Insel?
func _on_steg(p: Vector3) -> bool:
	return steg_rect.has_point(Vector2(p.x, p.z))


func _jump_to(goal: Vector3) -> void:
	jumping = true
	goal.y = Karte.surface(goal)
	var from := position
	var to := goal - from
	model.rotation.y = atan2(to.x, to.z)
	var tween := create_tween()
	tween.tween_method(func(k: float): position = from.lerp(goal, k) + Vector3.UP * sin(k * PI) * jump_height,
		0.0, 1.0, 0.25 + to.length() * 0.3)
	tween.tween_callback(func(): jumping = false)


# Für Figuren und Gegenstände: Will der Spieler gerade mit etwas in der Nähe interagieren?
# Nur mit E und nur als Domowoi.
func wants_interact(event: InputEvent) -> bool:
	if dying or blackout:
		return false
	return form == "domowoi" and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E


func sink() -> void:
	dying = true
	var to_flower := wunderblume.global_position - position
	if Karte.swamp_density(position) < 0.05:
		death_cause = "fluss"
	elif Vector2(to_flower.x, to_flower.z).length() < island_radius:
		death_cause = "insel"
	else:
		death_cause = "sumpf"
	# Nur das Modell sinkt, die Kamera bleibt oben und schaut zu.
	var tween := create_tween()
	tween.tween_property(model, "position:y", model.position.y - sink_depth, sink_time)
	tween.tween_callback(_black_and_respawn)


# Kikimora hat den Spieler erwischt.
func caught() -> void:
	dying = true
	death_cause = "kikimora"
	await get_tree().create_timer(1.0, false).timeout # steht mit dem Spiel still (Pausenmenü)
	_black_and_respawn()


# Bildschirm schwarz, im Dunkeln zurück an den Ort zum Wiederaufstehen, dann wieder hell.
func _black_and_respawn() -> void:
	blackout = true
	var layer := CanvasLayer.new()
	layer.layer = 100 # über Inventar und Dialog
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	add_child(layer)
	var tween := create_tween()
	tween.tween_property(black, "color:a", 1.0, fade_time)
	tween.tween_callback(_respawn)
	tween.tween_interval(black_time)
	tween.tween_property(black, "color:a", 0.0, fade_time)
	tween.tween_callback(layer.queue_free)
	tween.tween_callback(func(): blackout = false)


# Wieder Domowoi, je nach Todesart beim Frosch, am Eingang zum Sumpf oder auf Kikimoras Insel.
func _respawn() -> void:
	var spot := respawn_point
	var look := respawn_look
	var frog := %Frog # ist sie als Prinzessin schon gegangen, steht er bei respawn_frog auf
	match death_cause:
		"kikimora", "insel":
			spot = respawn_island
			look = respawn_island_look
		"fluss":
			spot = respawn_frog
			look = respawn_frog + frog_offset * 2
			for off in ([frog_offset, -frog_offset] if frog.side == "near" else []): # neben dem Frosch, wenn er auf unserer Seite ist
				if not Karte.is_water(frog.global_position + off):
					spot = frog.global_position + off
					look = frog.global_position
					break
	kamm.clear()
	if inventar.take(Inventar.WUNDERBLUME): # Kikimora schläft wieder, also muss auch die Blume zurück
		wunderblume.grow_back()
	position = Vector3(spot.x, Karte.surface(spot), spot.z)
	form = "domowoi"
	anim = null
	_swap_model(DOMOWOI_SCENE, DOMOWOI_SCALE, DOMOWOI_LIFT) # auch nach dem Einsinken wieder in voller Höhe
	_look_at(look)
	kikimora.sleep()
	hunger.satiety = maxf(0.0, hunger.satiety - death_cost)
	say("Puh! Das hat Kraft gekostet.", 4.0)
	jumping = false
	dying = false


# Figur und Kamera schauen von hier aus zu p.
func _look_at(p: Vector3) -> void:
	var dir := p - position
	model.rotation.y = atan2(dir.x, dir.z)
	pivot.rotation.y = atan2(-dir.x, -dir.z)


# Der Spieler wird an Ort und Stelle zum Frosch.
func become_frog() -> void:
	form = "frosch"
	_swap_model(FROG_SCENE, FROG_SCALE)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ["run", "stand"]:
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR


# Zurück zu Domowoi. Steht er dabei im Sumpfwasser, versinkt er.
func become_domowoi() -> void:
	form = "domowoi"
	anim = null
	_swap_model(DOMOWOI_SCENE, DOMOWOI_SCALE, DOMOWOI_LIFT)
	if Karte.is_water(position):
		sink()


# Laufanimation (laufen.gd) an Domowois Modell hängen und mit den Schrittgeräuschen (schritte.gd) verbinden.
func _add_steps() -> void:
	var steps := Laufen.new()
	steps.step.connect($Schritte.step)
	model.add_child(steps)


# Neues Modell an Stelle des alten, Blickrichtung bleibt.
func _swap_model(scene: PackedScene, model_scale: float, lift := 0.0) -> void:
	var facing := model.rotation.y
	model.queue_free()
	model = scene.instantiate()
	model.scale = Vector3.ONE * model_scale
	model.position.y = lift
	model.rotation.y = facing
	if scene == DOMOWOI_SCENE:
		_add_steps()
	add_child(model)
