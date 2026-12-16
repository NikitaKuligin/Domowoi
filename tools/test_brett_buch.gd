extends SceneTree
# Prüft Brett, Steg-Sperre, Buch und Minikarte im laufenden Spiel. Aufruf aus dem Projektordner:
#   godot --path . -s res://tools/test_brett_buch.gd
# Mit SHOTS=<ordner> speichert er unterwegs Bildschirmfotos dorthin (dann mit Fenster starten, nicht headless).

var game: Node
var p: Node3D
var fails := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/game.tscn")
	_go()


func check(ok: bool, what: String) -> void:
	print(("OK    " if ok else "FEHLER ") + what)
	if not ok:
		fails += 1


func key(code: Key, pressed := true) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func tap(code: Key) -> void:
	key(code)
	await process_frame
	key(code, false)
	await process_frame


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	var dir := OS.get_environment("SHOTS")
	if dir != "":
		await frames(20)
		root.get_texture().get_image().save_png(dir.path_join(name + ".png"))


# Spieler hinstellen und Kamera (und damit W) in Richtung d drehen.
func put(at: Vector3, d: Vector3) -> void:
	p.position = Vector3(at.x, Karte.surface(at), at.z)
	p.get_node("CameraPivot").rotation.y = atan2(-d.x, -d.z)
	p.model.rotation.y = atan2(d.x, d.z)


func walk(n: int) -> void:
	key(KEY_W)
	await frames(n)
	key(KEY_W, false)
	await process_frame


func _go() -> void:
	await frames(5)
	game = current_scene
	p = game.get_node("Player")
	p.mouse_sensitivity = 0.0 # eine echte Mausbewegung im Fenster würde sonst die Laufrichtung verdrehen
	game.get_node("Hunger").eat(1.0) # satt, sonst kriecht er
	game.get_node("Kikimora").process_mode = Node.PROCESS_MODE_DISABLED
	var holz: Node3D = game.get_node("Holz")
	var inv: Control = game.get_node("Inventar")
	var buch: Control = game.get_node("Buch")
	await shot("1_start")

	# Buch
	check(not buch.page.visible, "Buch ist anfangs zu")
	await tap(KEY_Q)
	check(buch.page.visible, "Q schlägt das Buch auf")
	check(buch.entries.get_child_count() == 3, "darin Titel + Erdbeeren")
	await shot("2_buch")
	await tap(KEY_Q)
	check(not buch.page.visible, "Q schlägt es wieder zu")

	# Steg-Sperre: vom Süden auf den Steg zulaufen
	var rect: Rect2 = p.steg_rect
	put(Vector3(rect.get_center().x, 0, rect.end.y + 0.3), Vector3.FORWARD)
	await walk(90)
	check(not p._on_steg(p.position) and not p.dying, "Domowoi betritt den Steg nicht")
	check(p.bubble.visible and p.bubble.get_node("Label").text.begins_with("Hier komme ich nicht weiter"), "und sagt, dass er einen anderen Weg braucht")
	await shot("3_steg")

	# Brett am Haus nehmen
	check(holz.visible and holz.state == "lehnt", "Brett lehnt am Haus")
	put(holz.global_position + Vector3(-0.3, 0, -0.2), Vector3.BACK)
	await frames(2)
	await tap(KEY_E)
	check(inv.has(Inventar.HOLZ) and not holz.visible, "E nimmt das Brett ins Feld 7")

	# Am Graben hinlegen und hinüberlaufen
	var c: Vector3 = holz.bridge_center
	var d: Vector3 = holz.bridge_dir.normalized()
	check(Karte.is_water(c), "Graben ist vorher Wasser")
	put(c - d * 0.65, d)
	await shot("4_vor_graben")
	await tap(KEY_E)
	await frames(30)
	check(holz.state == "liegt" and not inv.has(Inventar.HOLZ), "E legt das Brett über den Graben")
	check(not Karte.is_water(c), "auf dem Brett ist kein Wasser mehr")
	await shot("5_brett")
	var track := []
	key(KEY_W)
	for i in 110:
		await process_frame
		if i % 10 == 0: track.append("%.2f,%.2f%s" % [p.position.x, p.position.z, "W" if Karte.is_water(p.position) else ""])
	key(KEY_W, false)
	await process_frame
	print("  Weg: ", " ".join(track), " dying ", p.dying)
	var to_flower: Vector3 = game.get_node("Wunderblume").global_position - p.position
	check(not p.dying and Vector2(to_flower.x, to_flower.z).length() < 1.8, "über das Brett auf die Insel gelaufen, nicht ertrunken (%.2f m zur Blume)" % Vector2(to_flower.x, to_flower.z).length())
	await shot("6_insel")

	# Krone: neuer Eintrag im Buch
	var krone: Node3D = load("res://scenes/krone.tscn").instantiate()
	game.add_child(krone)
	krone.global_position = p.global_position + Vector3(0.1, 0, 0)
	await frames(2)
	await tap(KEY_E)
	check(inv.has(Inventar.KRONE), "Krone genommen")
	check(buch.entries.get_child_count() == 5 and buch.badge.visible, "Buch hat jetzt den Frosch, mit 'Neu!'")
	await tap(KEY_Q)
	await shot("7_buch_frosch")

	print("ALLE TESTS OK" if fails == 0 else "%d FEHLER" % fails)
	quit()
