extends SceneTree
# Erzeugt textures/terrain/Grasmaske.png für Karte.is_grass (nicht im Spiel benutzt). Aufruf aus dem Projektordner:
#   godot --headless --path . -s res://tools/gras_backen.gd
# Rot = Wiese (das benutzt is_grass), grün = Moos, schwarz = Weg.
# Im Geländeshader (Map_Texturen) mischt das Grün der Vertexfarben die Wiese ein, das Rot das Moos.
# Gleicher Ausschnitt wie die anderen Bilder in karte.gd. Nach Änderungen am Gelände oder seiner Bemalung neu ausführen.

const SIZE := 512


func _initialize() -> void:
	change_scene_to_file("res://scenes/game.tscn")
	await process_frame
	await process_frame
	var ground: MeshInstance3D = current_scene.get_node("%Map/Map_Dezimiert/Plane 2")
	var a := ground.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var half := Karte.EXTENT * Karte.SCALE
	var px := PackedVector2Array() # Ecken in Bildpunkten
	for v in verts:
		var w := ground.global_transform * v
		px.append(Vector2(w.x + half, w.z + half) / (2.0 * half) * SIZE)
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for i in range(0, index.size(), 3):
		var p0 := px[index[i]]
		var e1 := px[index[i + 1]] - p0
		var e2 := px[index[i + 2]] - p0
		var area := e1.cross(e2)
		if absf(area) < 0.000001:
			continue
		var lo := p0.min(px[index[i + 1]]).min(px[index[i + 2]]).floor()
		var hi := p0.max(px[index[i + 1]]).max(px[index[i + 2]])
		for y in range(maxi(0, int(lo.y)), mini(SIZE - 1, int(hi.y)) + 1):
			for x in range(maxi(0, int(lo.x)), mini(SIZE - 1, int(hi.x)) + 1):
				var d := Vector2(x + 0.5, y + 0.5) - p0
				var u := d.cross(e2) / area
				var v := e1.cross(d) / area
				if u >= -0.001 and v >= -0.001 and u + v <= 1.001:
					var c := colors[index[i]] * (1.0 - u - v) + colors[index[i + 1]] * u + colors[index[i + 2]] * v
					var meadow := c.g > 0.7
					img.set_pixel(x, y, Color(float(meadow), float(not meadow and (1.0 - c.r) * (1.0 - c.g) < 0.3), 0)) # 0.7: auch schmale Wege sind durchgehend
	img.save_png("res://textures/terrain/Grasmaske.png")
	print("Fertig: Grasmaske.png")
	quit()
