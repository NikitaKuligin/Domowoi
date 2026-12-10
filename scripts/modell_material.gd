@tool
extends Node3D
# Korrigiert die Materialien eines importierten Modells, auch im Editor:
# vertex_colors = in Nomad bemalte Modelle zeigen ihre Vertexfarben (sonst bleiben sie weiß),
# alpha_cut = durchsichtige Stellen der Textur werden ausgeschnitten und beide Seiten gezeichnet (Schilf).
# Die Materialien gehören zur importierten Datei, die Änderung gilt also für alle Kopien des Modells.

@export var vertex_colors := false
@export var alpha_cut := false


func _ready() -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat == null:
				continue
			if vertex_colors:
				mat.vertex_color_use_as_albedo = true
			if alpha_cut:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
