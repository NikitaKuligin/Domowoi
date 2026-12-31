extends SceneTree
# Spielt die ganze Geschichte im laufenden Spiel durch: Buch, Birke, Brett, Steg, Wunderblume, Alyonuschka, Ende;
# Kolobok, Fuchs, Nadel, Rabe, Frosch, Krone. Aufruf aus dem Projektordner:
#   godot --path . -s res://tools/test_brett_buch.gd
# Mit SHOTS=<ordner> speichert er unterwegs Bildschirmfotos dorthin (dann mit Fenster starten, nicht headless).

var game: Node
var p: Node3D
var inv: Control
var dlg: Control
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


# Spiel neu laden und Kikimora stillhalten.
func start() -> void:
	paused = false
	change_scene_to_file("res://scenes/game.tscn")
	await frames(5)
	game = current_scene
	p = game.get_node("Player")
	inv = game.get_node("Inventar")
	dlg = game.get_node("Dialog")
	p.mouse_sensitivity = 0.0 # eine echte Mausbewegung im Fenster würde sonst die Laufrichtung verdrehen
	game.get_node("Hunger").eat(1.0) # satt, sonst kriecht er
	game.get_node("Kikimora").process_mode = Node.PROCESS_MODE_DISABLED


# Neben ein Ding stellen (off = Abstand) und E drücken.
func use(n: Node3D, off: Vector3) -> void:
	put(n.global_position + off, -off)
	await frames(3)
	await tap(KEY_E)


# Offenen Dialog prüfen und mit Antwort i beantworten.
func answer(i: int, speaker: String, contains := "") -> void:
	check(dlg.visible and dlg.name_label.text == speaker and (contains == "" or dlg.text_label.text.contains(contains)), "%s sagt: %s" % [speaker, dlg.text_label.text])
	dlg.selected = i
	dlg._choose()
	await frames(2)


func _go() -> void:
	var parts := [_bridge_and_end, _fox_raven_frog, _kolobok_alone, _comb, _kikimora]
	var only := OS.get_environment("TEIL") # z. B. TEIL=2: nur diesen Teil, sonst alle nacheinander
	for i in parts.size():
		if only == "" or only == str(i + 1):
			await start()
			await parts[i].call()
	print("ALLE TESTS OK" if fails == 0 else "%d FEHLER" % fails)
	quit()


func _bridge_and_end() -> void:
	var holz: Node3D = game.get_node("Holz")
	var buch: Control = game.get_node("Buch")
	var alyon: Node3D = game.get_node("Alyonuschka")
	await shot("1_start")
	await tap(KEY_Q)
	check(buch.page.visible and buch.title.text == "Steuerung", "Q schlägt das Buch bei der Steuerung auf")
	await tap(KEY_RIGHT)
	check(buch.title.text == "Figuren" and buch.content["Figuren"].is_empty(), "Pfeil rechts blättert um, noch kennt er niemanden")
	await shot("1b_buch")
	check(paused, "solange steht das Spiel still")
	await tap(KEY_Q)
	check(not buch.page.visible and not paused, "Q schlägt es wieder zu")
	await tap(KEY_Q)
	await tap(KEY_ESCAPE)
	check(not buch.page.visible and not paused and not game.get_node("Menu").visible, "Esc auch, ohne das Pausenmenü zu öffnen")

	await use(alyon, Vector3(0.3, 0, 0.3))
	await shot("2_alyonuschka")
	await answer(0, "Alyonuschka", "Wunderblume")
	var ziele: Control = game.get_node("Ziele")
	check(ziele.texts.keys() == ["blume"] and buch.content["Figuren"].size() == 1, "Aufgabe erscheint, Alyonuschka steht im Buch")
	put(alyon.global_position + Vector3(0, 0, 0.4), Vector3.FORWARD)
	await walk(60)
	check(p.position.distance_to(alyon.global_position) > 0.15, "durch Alyonuschka läuft man nicht hindurch")

	# Der Steg ist kaputt
	var rect: Rect2 = p.steg_rect
	var before := Vector3(rect.get_center().x, 0, rect.end.y + 0.3)
	put(before, Vector3.FORWARD)
	await walk(90)
	check(not p._on_steg(p.position) and not p.dying, "Domowoi betritt den kaputten Steg nicht")
	check(p.bubble.visible and p.bubble.get_node("Label").text.begins_with("Der Steg ist kaputt"), "und sagt, was er braucht")
	check(ziele.texts.has("steg"), "Aufgabe: Steg")
	await shot("3_steg")

	# Birke, Brett
	var birch: Node3D = game.get_node("Wald/Birke14")
	check(not holz.visible and not holz.laid, "am Anfang gibt es kein Brett")
	put(birch.global_transform * holz.TRUNK + Vector3(0.3, 0, 0), Vector3.LEFT)
	await frames(3)
	check(holz.birch == birch, "an der Birke steht [E] Fällen")
	check(ziele.texts.has("axt"), "Aufgabe: Axt")
	await tap(KEY_E)
	await create_timer(0.3).timeout
	check(not holz.felled and p.bubble.get_node("Label").text.contains("Axt"), "ohne Axt fällt sie nicht")
	var axt: Node3D = game.get_node("Axt")
	put(axt.global_position + Vector3(0.3, 0, 0.1), Vector3.LEFT)
	await frames(3)
	check(holz.birch == null, "solange die Axt steckt, kann man ihre Birke nicht fällen")
	await shot("4a_axt")
	await tap(KEY_E)
	check(inv.has(Inventar.AXT) and not axt.visible and not ziele.texts.has("axt"), "Axt herausgezogen")
	put(birch.global_transform * holz.TRUNK + Vector3(0.3, 0, 0), Vector3.LEFT)
	await frames(3)
	await shot("4_birke")
	await tap(KEY_E)
	await create_timer(0.12).timeout
	await shot("5a_axthieb")
	await create_timer(1.6).timeout
	await shot("5_birke_faellt")
	await create_timer(1.2).timeout
	check(inv.has(Inventar.HOLZ) and not is_instance_valid(birch), "Birke weg, Brett im Inventar")
	var second: Node3D = game.get_node("Wald/Birke13")
	put(second.global_transform * holz.TRUNK + Vector3(0.3, 0, 0), Vector3.LEFT)
	await frames(3)
	check(holz.birch == null, "eine zweite Birke lässt sich nicht fällen")
	await tap(KEY_E)
	await create_timer(1.8).timeout
	check(inv.amount[Inventar.HOLZ] == 1 and is_instance_valid(second), "sie bleibt stehen")
	var nest_birch: Node3D = game.get_node("Birke Haus")
	check(not nest_birch in holz.birches, "die Birke mit dem Nest bleibt stehen")

	# Brett auf den Steg und hinüber
	put(before, Vector3.FORWARD)
	await walk(60)
	await tap(KEY_E)
	await frames(30)
	check(holz.laid and not inv.has(Inventar.HOLZ), "E legt das Brett auf den Steg")
	check(not ziele.texts.has("steg"), "Aufgabe Steg erledigt")
	await shot("6_brett")
	key(KEY_W)
	await create_timer(2.6).timeout
	key(KEY_W, false)
	await process_frame
	check(not p.dying and p.position.z < rect.position.y, "über den Steg auf die Insel gelaufen (z %.2f)" % p.position.z)
	await use(game.get_node("Wunderblume"), Vector3(0.2, 0, 0.2))
	check(inv.has(Inventar.WUNDERBLUME), "Wunderblume gepflückt")

	# Ende
	await use(alyon, Vector3(0.3, 0, 0.3))
	await answer(0, "Alyonuschka", "Schenkst")
	check(not inv.has(Inventar.WUNDERBLUME), "Blume verschenkt")
	await answer(0, "Alyonuschka", "Weg")
	check(paused and p.blackout and game.has_node("Ende"), "Ende wird eingeblendet")
	await create_timer(2.0).timeout
	await shot("7_ende")
	await create_timer(4.5).timeout
	check(current_scene.name == "Startscreen" and not paused, "danach der Startbildschirm")


func _fox_raven_frog() -> void:
	var kolobok: Node3D = game.get_node("Kolobok")
	var fuchs: Node3D = game.get_node("Fuchs")
	var nadel: Node3D = game.get_node("Nadel")
	var arrow: Node3D = game.get_node("Accessoirs/Goldener Pfeil")
	var frog: Node3D = game.get_node("Frog")
	await use(fuchs, Vector3(0.3, 0, 0))
	await answer(0, "Fuchs", "Ich suche Kolobok")
	await use(arrow, Vector3(-0.2, 0, 0.1))
	await answer(0, "Rabe", "etwas anderes")
	check(not inv.has(Inventar.PFEIL), "ohne Tausch kein Pfeil")
	await use(nadel, Vector3(0.2, 0, 0))
	check(not inv.has(Inventar.NADEL), "die Nadel kann man vorher nicht nehmen")
	await use(kolobok, Vector3(-0.3, 0, 0))
	await shot("8_kolobok")
	await answer(0, "Kolobok")
	await answer(0, "Kolobok", "Angst")
	check(inv.has(Inventar.KOLOBOK), "Kolobok kommt mit")
	await use(fuchs, Vector3(0.3, 0, 0))
	await answer(0, "Fuchs", "riecht")
	check(not inv.has(Inventar.KOLOBOK) and nadel.visible, "Fuchs hat Kolobok, die Nadel ist da")
	await answer(0, "Fuchs", "Boot")
	var t := 0.0
	Engine.time_scale = 3.0
	put(fuchs.global_position + Vector3(4, 0, 0), Vector3.LEFT)
	while (fuchs.state != "leading" or not fuchs.waiting) and t < 20.0:
		await process_frame
		t += root.get_process_delta_time()
	var stood := fuchs.global_position
	await create_timer(3.0).timeout
	check(fuchs.waiting and fuchs.global_position.distance_to(stood) < 0.1 and fuchs.scale.x > 1.8, "Fuchs ist groß und wartet auf Domowoi")
	t = 0.0
	while fuchs.state == "leading" and t < 60.0: # Domowoi läuft hinterher
		p.position = fuchs.global_position - Vector3(sin(fuchs.rotation.y), 0, cos(fuchs.rotation.y)) * 0.6
		await process_frame
		t += root.get_process_delta_time()
	check(fuchs.state == "showing" and fuchs.global_position.distance_to(nadel.global_position) < 0.5, "Fuchs hat ihn zur Nadel geführt (nach %.0f s)" % t)
	await create_timer(3.0).timeout
	Engine.time_scale = 1.0
	await shot("8b_nadel")
	await use(nadel, Vector3(0.2, 0, 0.1))
	check(inv.has(Inventar.NADEL), "Nadel genommen")
	Engine.time_scale = 5.0
	t = 0.0
	while fuchs.state != "hiding" and t < 90.0: # danach geht er hinter die Büsche
		await process_frame
		t += root.get_process_delta_time()
	Engine.time_scale = 1.0
	check(fuchs.state == "hiding", "danach geht er in sein Versteck (nach %.0f s)" % t)
	await use(arrow, Vector3(-0.2, 0, 0.1))
	await answer(0, "Rabe", "glänzt")
	check(inv.has(Inventar.PFEIL) and not inv.has(Inventar.NADEL), "Nadel gegen Pfeil getauscht")
	frog.side = "near" # sonst müsste er erst herüberhüpfen
	frog.position = frog.waypoints[2]
	await use(frog, Vector3(0.4, 0, 0))
	await answer(0, "Frosch", "gefunden")
	await create_timer(1.5).timeout
	check(frog.princess and not frog.has_node("Model") and not inv.has(Inventar.PFEIL), "Frosch ist jetzt die Froschprinzessin")
	await shot("9_prinzessin")
	await answer(0, "Froschprinzessin", "Seerosen")
	await tap(KEY_E)
	check(inv.has(Inventar.KRONE), "Krone genommen")
	check(game.get_node("Buch").content["Verwandlungen"].size() == 1, "Frosch steht im Buch")
	check(game.get_node("Ziele").texts.is_empty(), "alle Aufgaben erledigt")
	await frames(3)
	check(frog.side in ["waving", "leaving"], "die Prinzessin winkt und geht nach Hause")
	await tap(KEY_1 + inv.quick.find(Inventar.KRONE))
	check(p.form == "frosch", "Krone verwandelt Domowoi in den Frosch")
	await tap(KEY_1 + inv.quick.find(Inventar.KRONE))
	p.death_cause = "fluss"
	p._respawn()
	check(p.position.distance_to(p.respawn_frog) < 0.5, "nach dem Fluss steht er am Ufer auf")
	t = 0.0
	Engine.time_scale = 5.0 # der Weg ist lang
	while frog.side != "gone" and t < 150.0:
		await process_frame
		t += root.get_process_delta_time()
	Engine.time_scale = 1.0
	check(frog.side == "gone" and not frog.visible and frog.position.z < -19.0, "sie verschwindet im Wald (nach %.0f s)" % t)


func _kolobok_alone() -> void:
	var kolobok: Node3D = game.get_node("Kolobok")
	var fuchs: Node3D = game.get_node("Fuchs")
	await use(kolobok, Vector3(-0.3, 0, 0))
	check(dlg.options.filter(func(o): return o.visible).size() == 2, "Kolobok lässt zwei Antworten zu, 'später' gibt es nicht")
	await tap(KEY_ESCAPE)
	check(not dlg.visible and kolobok.state == "home", "Esc lässt ihn einfach dort")
	put(kolobok.home + Vector3(-3.0, 0, 0), Vector3.RIGHT)
	fuchs.position = Vector3(10.2, Karte.surface(Vector3(10.2, 0, -11.8)), -11.8) # ganz in seiner Nähe
	fuchs.goal = -1
	fuchs.before = -1
	Engine.time_scale = 5.0
	await create_timer(120.0).timeout
	Engine.time_scale = 1.0
	check(kolobok.state == "home" and kolobok.visible and fuchs.state == "searching", "nach zwei Minuten hat der Fuchs ihn nicht gefressen")


# Kikimora: ohne Hilfe erwischt sie ihn, Kolobok und Kamm halten sie auf, der Tod kostet Energie.
func _kikimora() -> void:
	for help in ["ohne", "Kolobok", "Kamm", "Kamm daneben"]:
		if help != "ohne":
			await start()
		var k: Node3D = game.get_node("Kikimora")
		var kolobok: Node3D = game.get_node("Kolobok")
		k.process_mode = Node.PROCESS_MODE_INHERIT
		game.get_node("Holz")._lay_down()
		p.set_process(false)
		p.position = Vector3(-5.45, 0, -7.4)
		if help == "Kolobok":
			inv.add(Inventar.KOLOBOK, kolobok.icon)
			p.become_frog()
			p._use(Inventar.KOLOBOK)
			check(inv.has(Inventar.KOLOBOK), "als Frosch kann er Kolobok nicht absetzen")
			p.become_domowoi()
			p._use(Inventar.KOLOBOK)
			check(kolobok.state == "placed", "als Domowoi schon")
		elif help.begins_with("Kamm"):
			p.kamm.give()
		inv.add(Inventar.WUNDERBLUME, null)
		k.wake()
		var way := [Vector3(-5.53, 0, -6.75), Vector3(-5.53, 0, -5.0), Vector3(-3.3, 0, -0.75), Vector3(-2.25, 0, 1.9)]
		var thrown := false
		while way and not p.dying:
			await process_frame
			var d: Vector3 = way[0] - p.position
			d.y = 0
			if d.length() < 0.06:
				way.pop_front()
				continue
			if help.begins_with("Kamm") and not thrown and p.position.z > -4.6:
				p.model.rotation.y = 0.0 if help == "Kamm" else PI * 0.75 # hinter sich, oder zur Seite nach vorn
				p._use(Inventar.KAMM)
				check(p.kamm.visible and not inv.has(Inventar.KAMM), "Kamm geworfen")
				thrown = true
			p.position += d.normalized() * minf(p.speed * root.get_process_delta_time(), d.length())
			p.position.y = Karte.surface(p.position)
		check(p.dying == (help == "ohne" or help == "Kamm daneben"), "Flucht vor Kikimora, Hilfe: " + help)
		if help == "Kamm daneben":
			check(not k.stuck and p.kamm.gate != null, "ein Tor woanders hält sie nicht auf")
			await create_timer(3.2).timeout
			check(p.kamm.gate == null and p.kamm.visible and not inv.has(Inventar.KAMM), "nach dem Tod ist das Tor weg, der Kamm liegt noch da")
			await use(p.kamm, Vector3(0.2, 0, 0))
			check(inv.has(Inventar.KAMM) and not p.kamm.visible, "und lässt sich wieder aufheben")
		if help == "Kolobok":
			var swim := false
			var t := 0.0
			while kolobok.state != "home" and t < 25.0:
				await process_frame
				t += root.get_process_delta_time()
				swim = swim or (Karte.is_water(kolobok.global_position) and kolobok.global_position.y < Karte.WATER_Y + 0.005 and not _on_pad(kolobok.global_position))
			check(kolobok.state == "home" and not swim, "Kolobok ist über die Seerosen nach Hause gesprungen (nach %.0f s)" % t)
		if help == "ohne":
			check(k.anim.has_animation("gehen"), "Kikimora hat eine Gehanimation")
			await create_timer(2.5).timeout
			check(game.get_node("Hunger").satiety < 0.76 and not inv.has(Inventar.WUNDERBLUME), "Tod kostet Energie und die Blume")
			check(game.get_node("Buch").content["Figuren"].any(func(e): return e[0] == "Kikimora"), "Kikimora steht im Buch")


func _on_pad(at: Vector3) -> bool:
	return get_nodes_in_group("Seerose").any(func(n): return Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length() < 0.1)


func _comb() -> void:
	check(not p.kamm.visible, "beim Haus liegt kein Kamm mehr")
	await use(game.get_node("Alyonuschka"), Vector3(0.3, 0, 0.3))
	check(not inv.has(Inventar.KAMM), "erst nach dem Gespräch")
	await answer(0, "Alyonuschka", "Kamm")
	check(inv.has(Inventar.KAMM), "Alyonuschka gibt ihm den Kamm")
	await tap(KEY_E)
	await answer(0, "Alyonuschka")
	check(inv.amount[Inventar.KAMM] == 1, "aber nur einmal")
	await use(game.get_node("Accessoirs/Goldener Pfeil"), Vector3(-0.2, 0, 0.1))
	await shot("10_rabe")
	await answer(1, "Rabe", "glänzt")
	check(inv.has(Inventar.KAMM) and not inv.has(Inventar.PFEIL), "'Noch nicht' tauscht nichts")
	await tap(KEY_E)
	await answer(0, "Rabe", "glänzt")
	check(inv.has(Inventar.PFEIL) and not inv.has(Inventar.KAMM), "Kamm gegen Pfeil getauscht")
	# Den Pfeil hat er schon: vom Fuchs bekommt er keine Aufgabe mit der Nadel mehr
	inv.add(Inventar.KOLOBOK, null)
	await use(game.get_node("Fuchs"), Vector3(0.3, 0, 0))
	await answer(0, "Fuchs", "Hunger")
	await answer(0, "Fuchs", "vergessen")
	var tasks: Dictionary = game.get_node("Ziele").texts
	check(not tasks.has("nadel") and not tasks.has("fuchs") and not game.get_node("Nadel").visible, "keine überflüssige Aufgabe mit der Nadel")
