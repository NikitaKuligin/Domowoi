extends Control
# Buch der Verwandlungen: liegt immer unten links auf dem Bildschirm, Q schlägt es auf und wieder zu.
# Darin steht, was Domowoi kann und was die Dinge bewirken. Neue Einträge kommen mit add_entry dazu
# (z. B. der Frosch, sobald er die Krone hat); bis man das Buch aufschlägt, steht "Neu!" daneben.

const ICON_SIZE := 84

var entries: VBoxContainer
var page: PanelContainer
var badge: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

	var icon := TextureRect.new()
	icon.texture = preload("res://textures/ui/Buch.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(icon)
	icon.size = icon.custom_minimum_size # Größe vor dem Verankern setzen, sonst landet es außerhalb
	icon.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_KEEP_SIZE, 12)
	icon.add_child(_label("Q", 18, Color.WHITE, Vector2(4, ICON_SIZE - 26)))
	badge = _label("Neu!", 16, Color(1, 0.85, 0.3), Vector2(ICON_SIZE - 30, -4))
	badge.hide()
	icon.add_child(badge)

	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.97, 0.91, 0.78)
	paper.border_color = Color(0.55, 0.2, 0.1)
	paper.set_border_width_all(4)
	paper.set_corner_radius_all(10)
	paper.set_content_margin_all(24)
	page = PanelContainer.new()
	page.add_theme_stylebox_override("panel", paper)
	page.custom_minimum_size = Vector2(480, 0)
	page.mouse_filter = MOUSE_FILTER_IGNORE
	page.hide()
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_CENTER)
	page.grow_horizontal = GROW_DIRECTION_BOTH
	page.grow_vertical = GROW_DIRECTION_BOTH
	entries = VBoxContainer.new()
	entries.add_theme_constant_override("separation", 10)
	page.add_child(entries)
	var title := _label("Verwandlungen", 28, Color(0.6, 0.15, 0.08))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	entries.add_child(title)

	add_entry("Erdbeeren", "Stillen ein wenig den Hunger.")
	badge.hide() # der erste Eintrag ist nicht "neu"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q:
		page.visible = not page.visible
		badge.hide()


func add_entry(head: String, text: String) -> void:
	entries.add_child(_label(head, 22, Color(0.25, 0.15, 0.08)))
	var body := _label(text, 18, Color(0.3, 0.22, 0.15))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entries.add_child(body)
	badge.show()


func _label(text: String, size: int, color: Color, pos := Vector2.ZERO) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if color.v > 0.8: # helle Schrift auf dem Spielbild braucht einen Rand
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l
