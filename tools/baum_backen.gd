extends SceneTree
# Rendert die fernen Bäume von waldrand.gd als Bilder (nicht im Spiel benutzt). Aufruf aus dem Projektordner, mit Fenster:
#   godot --path . -s res://tools/baum_backen.gd
# textures/horizont/Fern_Tanne_1.png, Fern_Tanne_2.png, Fern_Birke_1.png, Fern_Birke_2.png (zwei Ansichten je Art), mit dem Licht des Spiels.
# Nötig, wenn sich die Modelle oder das Licht ändern. Der Ausschnitt steht in waldrand.gd (FAR_FRAME).


func _initialize() -> void:
	change_scene_to_file("res://scenes/game.tscn")
	for i in 5:
		await process_frame
	var game := current_scene
	var edge: Script = load("res://scripts/waldrand.gd")
	for kind in edge.FAR_FRAME:
		var frame: Rect2 = edge.FAR_FRAME[kind] # Breite und Höhe des Modells, y = 0 ist sein Ursprung
		var model: Node3D
		for n in game.get_node("Wald").get_children():
			if n.scene_file_path.get_file() == edge.MODELS[kind]:
				model = n
				break
		for view in 2:
			var vp := SubViewport.new()
			vp.size = Vector2i(int(1024 * frame.size.x / frame.size.y), 1024)
			vp.transparent_bg = true
			vp.own_world_3d = true
			vp.msaa_3d = Viewport.MSAA_4X
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var copy: Node3D = model.duplicate()
			copy.transform = Transform3D(Basis(Vector3.UP, view * PI / 2), Vector3.ZERO)
			vp.add_child(copy)
			var sun: DirectionalLight3D = game.get_node("Sun").duplicate()
			sun.shadow_enabled = false
			sun.rotation.y = 0.9 # schräg von vorn, ein Mittel aus allen Blickrichtungen
			vp.add_child(sun)
			var world := WorldEnvironment.new()
			world.environment = game.get_node("WorldEnvironment").environment.duplicate()
			world.environment.fog_enabled = false
			world.environment.background_mode = Environment.BG_SKY
			vp.add_child(world)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = frame.size.y
			cam.position = Vector3(frame.get_center().x, frame.get_center().y, 20)
			vp.add_child(cam)
			cam.current = true
			for i in 20:
				await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.fix_alpha_edges()
			img.save_png("res://textures/horizont/Fern_%s_%d.png" % [kind, view + 1])
			vp.queue_free()
	print("Fertig")
	quit()
