extends SceneTree
# Rendert Bilder für die Oberfläche vorab (nicht im Spiel benutzt). Aufruf aus dem Projektordner, mit Fenster:
#   godot --path . -s res://tools/karte_backen.gd
# textures/ui/Karte_oben.png: die ganze Karte von oben für die Minikarte (minikarte.gd), ohne Figuren und Nebel.
# textures/ui/Icon_Holz.png, Icon_Nadel.png: Brett und Nadel, freigestellt, fürs Inventar.
# Nach Änderungen am Gelände neu ausführen.

const HIDE := ["Player", "Kolobok", "Kikimora", "Fuchs", "Frog", "Horizont", "Holz", "Nadel"]


func _initialize() -> void:
	_go()


func _go() -> void:
	var holz: Node3D = load("res://models/environment/Holz/Holz.glb").instantiate()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.37, 0.2)
	wood.roughness = 0.9
	for mi: MeshInstance3D in holz.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = wood
	holz.rotation_degrees = Vector3(90, 0, 30)
	holz.scale.z = 0.22 # dünn wie im Spiel (flat in holz.gd)
	await _icon(holz, 4.4, Vector3.ZERO, "res://textures/ui/Icon_Holz.png")
	var nadel: Node3D = load("res://scenes/nadel.tscn").instantiate()
	nadel.set_script(null) # nur das Aussehen, ohne Spiel
	nadel.rotation_degrees = Vector3(-90, -45, 0)
	await _icon(nadel, 0.19, nadel.basis * Vector3(0.015, 0.065, 0), "res://textures/ui/Icon_Nadel.png")

	# Karte von oben
	change_scene_to_file("res://scenes/game.tscn") # wie im Spiel, damit current_scene stimmt
	for i in 5:
		await process_frame
	var game := current_scene
	for n in HIDE:
		var x := game.get_node_or_null(n)
		if x:
			x.hide()
			x.process_mode = Node.PROCESS_MODE_DISABLED
	for c in game.get_children():
		if c is Control or c is CanvasLayer:
			c.hide()
	var w := game.get_node("WorldEnvironment")
	w.set_process(false)
	w.environment.fog_enabled = false
	var top := Camera3D.new()
	top.projection = Camera3D.PROJECTION_ORTHOGONAL
	top.size = Karte.TOP_VIEW_SIZE
	top.far = 200
	game.add_child(top)
	top.look_at_from_position(Vector3(Karte.CENTER.x, 60, Karte.CENTER.y), Vector3(Karte.CENTER.x, 0, Karte.CENTER.y), Vector3.FORWARD)
	top.current = true
	root.size = Vector2i(1024, 1024)
	for i in 30:
		await process_frame
	var img := root.get_texture().get_image()
	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	img.save_png("res://textures/ui/Karte_oben.png")
	print("Fertig: Icon_Holz.png, Icon_Nadel.png, Karte_oben.png")
	quit()


# Rendert ein Modell schräg von oben mit durchsichtigem Hintergrund. size = Bildbreite in Metern, center = Bildmitte.
func _icon(thing: Node3D, size: float, center: Vector3, path: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS # sonst rendert es ohne Container nie
	root.add_child(vp)
	vp.add_child(thing)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	vp.add_child(cam)
	cam.look_at_from_position(center + Vector3(0, 6, 3), center)
	for i in 10:
		await process_frame
	vp.get_texture().get_image().save_png(path)
	vp.queue_free()
