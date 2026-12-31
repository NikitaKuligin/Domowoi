extends Control
# Domowois Buch: liegt immer oben links auf dem Bildschirm, Q schlägt es auf und wieder zu, Pfeil links/rechts blättert um.
# Solange es offen ist, steht das Spiel still. Esc schließt es auch.
# Vier Seiten: Steuerung, Figuren, Dinge, Verwandlungen. Figuren und Dinge kommen von selbst dazu, sobald Domowoi sie
# kennenlernt (meet ruft dialog.gd, found ruft inventar.gd). Bis man das Buch aufschlägt, steht "Neu!" daneben,
# und es öffnet sich auf der Seite mit dem neuen Eintrag.

const ICON_SIZE := 84
const PAGES := ["Steuerung", "Figuren", "Dinge", "Verwandlungen"]
const CONTROLS := [["W A S D", "Laufen"], ["Maus", "Umschauen"], ["E", "Sprechen, nehmen, fällen, hinlegen"], ["1 – 8", "Dinge aus der Leiste benutzen"],
	["I", "Inventar öffnen und Dinge auf die Leiste ziehen"], ["Q", "Dieses Buch auf- und zuschlagen"], ["Esc", "Pause"]]
const PEOPLE := {
	"Alyonuschka": "Sie wartet am Wegweiser auf die Wunderblume. Dafür zeigt sie dir den Weg.",
	"Kolobok": "Er versteckt sich im Wald und hat Angst vor dem Fuchs. Kikimora läuft ihm gern hinterher.",
	"Fuchs": "Er jagt Kolobok und weiß, wo die goldene Nadel liegt.",
	"Rabe": "Er wohnt in einer Birke am Kartenrand und tauscht gern gegen alles, was golden ist.",
	"Frosch": "Er wohnt am Fluss und hat seinen goldenen Pfeil verloren.",
	"Froschprinzessin": "Sie war der Frosch. Ihre Krone verwandelt dich.",
	"Kikimora": "Sie bewacht die Wunderblume und ist schneller als du. Kolobok oder das Dornentor aus dem Kamm halten sie auf. Den Sumpf verlässt sie nicht.",
}
const THINGS := [ # Reihenfolge wie im Inventar
	"Verwandelt dich in den Frosch und wieder zurück.",
	"Stillt ein wenig den Hunger. Die Büsche wachsen nach.",
	"Setz ihn im Sumpf ab, dann läuft Kikimora zu ihm statt zu dir.",
	"Bring sie Alyonuschka.",
	"Du wirfst ihn hinter dich: wo er landet, wächst ein Dornentor. Läuft Kikimora hinein, bleibt sie kurz darin hängen.",
	"Er gehört dem Frosch.",
	"Damit kannst du den kaputten Steg im Sumpf reparieren.",
	"Der Rabe tauscht sie gegen den Pfeil.",
	"Damit kannst du eine Birke fällen.",
]

var content := {} # Seite -> Liste von [Überschrift, Text]
var current := 0 # aufgeschlagene Seite
var entries: VBoxContainer
var page: PanelContainer
var title: Label
var footer: Label
var badge: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS # lässt sich auch schließen, während das Spiel steht
	for p in PAGES:
		content[p] = []
	content["Steuerung"] = CONTROLS.duplicate()
	content["Dinge"].append([Inventar.NAMES[Inventar.ERDBEERE], THINGS[Inventar.ERDBEERE]]) # hat er von Anfang an
	var icon := TextureRect.new()
	icon.texture = preload("res://textures/ui/Buch.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(icon)
	icon.size = icon.custom_minimum_size # Größe vor dem Verankern setzen, sonst landet es außerhalb
	icon.set_anchors_and_offsets_preset(PRESET_TOP_LEFT, PRESET_MODE_KEEP_SIZE, 12)
	icon.add_child(_label("Q", 18, Color.WHITE, Vector2(4, ICON_SIZE - 26)))
	badge = _label("Neu!", 16, Color(1, 0.85, 0.3), Vector2(ICON_SIZE - 30, -4))
	badge.hide()
	icon.add_child(badge)

	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.97, 0.91, 0.78)
	paper.border_color = Color(0.55, 0.2, 0.1)
	paper.set_border_width_all(4)
	paper.set_corner_radius_all(10)
	paper.set_content_margin_all(16)
	page = PanelContainer.new()
	page.add_theme_stylebox_override("panel", paper)
	page.custom_minimum_size = Vector2(640, 0)
	page.mouse_filter = MOUSE_FILTER_IGNORE
	page.hide()
	var middle := CenterContainer.new() # hält die Seite in der Mitte, egal wie lang sie ist
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(middle)
	middle.add_child(page)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	page.add_child(box)
	title = _label("", 28, Color(0.6, 0.15, 0.08))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	entries = VBoxContainer.new()
	entries.add_theme_constant_override("separation", 0)
	box.add_child(entries)
	footer = _label("", 16, Color(0.6, 0.15, 0.08))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(footer)
	_show()


# _input und nicht _unhandled_input: sonst öffnet Esc das Pausenmenü, statt das Buch zu schließen.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var code: int = event.physical_keycode
	if page.visible and code in [KEY_Q, KEY_ESCAPE]:
		_set_open(false)
	elif page.visible and code in [KEY_LEFT, KEY_RIGHT]:
		current = posmod(current + (1 if code == KEY_RIGHT else -1), PAGES.size())
		_show()
	elif code == KEY_Q and not (get_tree().paused or %Player.blackout or %Player.dying): # nicht über Dialog, Tasche oder Pause
		_set_open(true)
	else:
		return
	get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	page.visible = open
	%Ziele.visible = not open # die Liste läge sonst über dem Buch
	badge.hide()
	get_tree().paused = open


# Domowoi spricht zum ersten Mal mit jemandem.
func meet(who: String) -> void:
	if PEOPLE.has(who):
		add_entry(who, PEOPLE[who], "Figuren")


# Domowoi hat zum ersten Mal so ein Ding (Nummer aus Inventar).
func found(item: int) -> void:
	add_entry(Inventar.NAMES[item], THINGS[item], "Dinge")


# Jede Überschrift gibt es auf einer Seite nur einmal.
func add_entry(head: String, text: String, where := "Verwandlungen") -> void:
	if content[where].any(func(e): return e[0] == head):
		return
	content[where].append([head, text])
	current = PAGES.find(where)
	badge.show()
	_show()


func _show() -> void:
	for c in entries.get_children():
		c.free()
	var name_of := PAGES[current] as String
	title.text = name_of
	footer.text = "←  Seite %d von %d  →" % [current + 1, PAGES.size()]
	for e in content[name_of]:
		entries.add_child(_label(e[0], 17, Color(0.25, 0.15, 0.08)))
		var body := _label(e[1], 14, Color(0.3, 0.22, 0.15))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		entries.add_child(body)
	if content[name_of].is_empty():
		entries.add_child(_label("Hier steht noch nichts.", 16, Color(0.3, 0.22, 0.15)))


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
