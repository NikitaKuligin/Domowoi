extends Control
# Minikarte oben rechts: runder Rahmen (Norden oben), darin die ganze Karte von oben,
# und ein Pfeil zeigt, wo Domowoi steht und wohin er läuft.
# Das Kartenbild ist vorab gerendert (tools/karte_backen.gd), Mitte und Größe stehen in Karte.CENTER und Karte.TOP_VIEW_SIZE.

const SIZE := 190.0 # Rahmen in Pixeln
const HOLE := 0.332 # Radius des Lochs im Rahmen (Anteil der Rahmengröße)

var map: TextureRect
var arrow: Control

@onready var player: Node3D = %Player


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := Control.new() # alles relativ zu diesem Quadrat oben rechts
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(SIZE, SIZE)
	add_child(box)
	box.size = box.custom_minimum_size # Größe vor dem Verankern setzen, sonst landet sie außerhalb
	box.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_KEEP_SIZE, 12)

	map = TextureRect.new()
	map.texture = preload("res://textures/ui/Karte_oben.png")
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.mouse_filter = MOUSE_FILTER_IGNORE
	var d := SIZE * (HOLE + 0.01) * 2 # minimal größer als das Loch, der Rand liegt unter dem Rahmen
	map.size = Vector2(d, d)
	map.position = Vector2(SIZE - d, SIZE - d) / 2
	var circle := ShaderMaterial.new()
	circle.shader = Shader.new()
	circle.shader.code = "shader_type canvas_item;\nvoid fragment() { if (length(UV - 0.5) > 0.5) discard; }\n"
	map.material = circle
	box.add_child(map)

	var frame := TextureRect.new()
	frame.texture = preload("res://textures/ui/Kartenrahmen.png")
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.size = Vector2(SIZE, SIZE)
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(frame)

	arrow = Control.new()
	arrow.mouse_filter = MOUSE_FILTER_IGNORE
	arrow.draw.connect(_draw_arrow)
	map.add_child(arrow)


func _process(_delta: float) -> void:
	arrow.queue_redraw()


# Pfeil an der Stelle des Spielers, Spitze in Laufrichtung. Außerhalb des Kreises bleibt er am Rand.
func _draw_arrow() -> void:
	var p: Vector3 = player.global_position
	var uv := (Vector2(p.x, p.z) - Karte.CENTER) / Karte.TOP_VIEW_SIZE # -0.5 .. 0.5, oben = -z = Norden
	uv = uv.limit_length(0.45)
	var at := map.size / 2 + uv * map.size
	var a: float = player.model.rotation.y
	var fwd := Vector2(sin(a), cos(a)) # Blickrichtung des Modells auf der Karte (x nach rechts, z nach unten)
	var side := Vector2(-fwd.y, fwd.x)
	var pts := PackedVector2Array([at + fwd * 10, at - fwd * 6 + side * 7, at - fwd * 3, at - fwd * 6 - side * 7])
	arrow.draw_colored_polygon(pts, Color(0.85, 0.12, 0.08))
	arrow.draw_polyline(pts + PackedVector2Array([pts[0]]), Color.WHITE, 1.5, true)
