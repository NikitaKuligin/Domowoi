extends Node3D
# Krümel der Spur zu Kolobok (scenes/kruemel.tscn): hell wie frisches Brot, das Modell allein sieht man im Gras kaum.


func _ready() -> void:
	var bread := StandardMaterial3D.new()
	bread.albedo_color = Color(1.0, 0.8, 0.45)
	bread.roughness = 0.9
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.material_override = bread
