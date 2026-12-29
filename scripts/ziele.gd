extends Control
# Aufgaben: kleine Liste links unter dem Buch. Eine Aufgabe erscheint erst, wenn Domowoi von ihr erfährt
# (z. B. im Gespräch mit dem Frosch), und verschwindet, wenn sie erledigt ist.

const WIDTH := 300.0

var texts := {} # Kennung -> Text, in der Reihenfolge, in der sie dazukamen
var list: VBoxContainer


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	list = VBoxContainer.new()
	list.position = Vector2(20, 124) # unter dem Buch
	list.custom_minimum_size = Vector2(WIDTH, 0)
	list.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(list)


# Neue Aufgabe oder neuer Text für eine, die es schon gibt.
func set_goal(id: String, text: String) -> void:
	if texts.get(id) != text:
		texts[id] = text
		_refresh(id)


# Ändert den Text nur, wenn Domowoi die Aufgabe schon kennt.
func update_goal(id: String, text: String) -> void:
	if texts.has(id):
		set_goal(id, text)


func done(id: String) -> void:
	if texts.erase(id):
		_refresh("")


# fresh = Kennung der Aufgabe, die gerade neu ist: sie leuchtet kurz auf.
func _refresh(fresh: String) -> void:
	for c in list.get_children():
		c.free()
	if texts.is_empty():
		return
	list.add_child(_label("Aufgaben", 18, Color(1, 0.85, 0.3)))
	for id in texts:
		var l := _label("• " + texts[id], 16, Color.WHITE)
		list.add_child(l)
		if id == fresh:
			l.modulate = Color(1, 0.8, 0.2)
			l.create_tween().tween_property(l, "modulate", Color.WHITE, 3.0).set_delay(1.0)


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(WIDTH, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	return l
