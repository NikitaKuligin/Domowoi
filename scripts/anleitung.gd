extends Control
# Anleitung am Anfang des Spiels: oben in der Mitte steht immer ein Hinweis zur Steuerung.
# Hat der Spieler es gemacht (oder nach PATIENCE Sekunden), kommt der nächste. Nach einem Neustart aus der Pause
# kommt sie nicht noch einmal. Alles zum Nachlesen steht im Buch.

const STEPS := [
	["W A S D", "laufen"],
	["Maus", "umschauen"],
	["1", "die Erdbeere essen, dann läuft Domowoi schneller"],
	["Q", "das Buch lesen"],
	["I", "das Inventar öffnen"],
	["E", "sprechen und nehmen, wenn [E] über etwas steht"],
]
const PATIENCE := 25.0
const WALK := 0.8 # so lange (Sekunden) muss er laufen
const LOOK := 250.0 # und so weit (Pixel) die Maus bewegen

static var seen := false # bleibt über einen Neustart hinweg

var step := 0
var waited := 0.0
var amount := 0.0 # gelaufene Zeit oder Mausweg
var panel: PanelContainer
var key_label: Label
var text_label: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if seen:
		queue_free()
		return
	seen = true
	var paper := StyleBoxFlat.new() # wie das Buch
	paper.bg_color = Color(0.97, 0.91, 0.78, 0.95)
	paper.border_color = Color(0.55, 0.2, 0.1)
	paper.set_border_width_all(3)
	paper.set_corner_radius_all(10)
	paper.set_content_margin_all(10)
	panel = PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", paper)
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	middle.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	middle.offset_top = 16
	add_child(middle)
	middle.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	key_label = _label(Color(0.6, 0.15, 0.08))
	text_label = _label(Color(0.25, 0.15, 0.08))
	row.add_child(key_label)
	row.add_child(text_label)
	_show()


func _process(delta: float) -> void:
	waited += delta
	if step == 0 and [KEY_W, KEY_A, KEY_S, KEY_D].any(func(k): return Input.is_physical_key_pressed(k)):
		amount += delta
	if waited > PATIENCE or (step == 0 and amount > WALK) or (step == 1 and amount > LOOK):
		_next()


# Schaut nur zu, die Taste wirkt ganz normal.
func _input(event: InputEvent) -> void:
	if step == 1 and event is InputEventMouseMotion:
		amount += event.relative.length()
	elif step >= 2 and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == [KEY_1, KEY_Q, KEY_I, KEY_E][step - 2]:
			_next()


func _next() -> void:
	step += 1
	waited = 0.0
	amount = 0.0
	if step == STEPS.size():
		queue_free()
	else:
		_show()


func _show() -> void:
	key_label.text = STEPS[step][0]
	text_label.text = STEPS[step][1]
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.4)


func _label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", color)
	return l
