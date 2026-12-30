class_name Inventar
extends Control
# Inventar: unten die Schnellleiste (textures/ui/Inventar.png) mit 8 Feldern für die Tasten 1-8,
# und die Tasche, die mit I aufgeht (Rucksack in der Leiste). In der Tasche liegt alles, was Domowoi hat.
# Mit der Maus zieht man Dinge aus der Tasche auf ein Feld der Leiste, von Feld zu Feld (sie tauschen den Platz)
# oder zurück in die Tasche. Solange sie offen ist, steht das Spiel still. I, Esc oder ein Klick auf den Rucksack schließt sie.
# Was man mit einer Taste benutzt (USABLE), legt sich beim ersten Mal selbst auf ein freies Feld. Was die Dinge tun, steht in player.gd.

@export var start_berries := 1 # so viele Erdbeeren hat er am Anfang schon

# Alle Dinge. Überall nur diese Namen benutzen, keine Zahlen.
enum { KRONE, ERDBEERE, KOLOBOK, WUNDERBLUME, KAMM, PFEIL, HOLZ, NADEL, AXT }

const NAMES := ["Krone", "Erdbeere", "Kolobok", "Wunderblume", "Goldener Kamm", "Goldener Pfeil", "Brett", "Goldene Nadel", "Axt"]
const USABLE := [KRONE, ERDBEERE, KOLOBOK, KAMM]
const EMPTY := -1

# Maße im Bild der Leiste (Pixel)
const PICTURE := Vector2(1850, 305)
const SLOTS: Array[Rect2] = [Rect2(287, 86, 132, 127), Rect2(441, 86, 132, 127), Rect2(599, 86, 132, 127), Rect2(750, 86, 132, 127), Rect2(905, 86, 132, 127),
	Rect2(1150, 84, 132, 126), Rect2(1306, 84, 132, 126), Rect2(1463, 84, 132, 126)]
const FIRST_VIOLET := 5 # ab diesem Feld sind sie violett (Maske): dort landet zuerst, was Domowoi verwandelt
const BACKPACK := Rect2(52, 64, 172, 172)
const WIDTH := 660.0 # Breite der Leiste auf dem Bildschirm
const MARGIN := 10.0 # Abstand zum unteren Rand
const TOP := WIDTH * PICTURE.y / PICTURE.x + MARGIN # so weit reicht die Leiste vom unteren Rand nach oben

const CELL := 92.0 # Feld in der Tasche

var amount: Array[int] = []
var icons: Array[Texture2D] = []
var quick: Array[int] = [] # Feld der Leiste -> Ding oder EMPTY. Bleibt auch, wenn gerade keins mehr da ist: das nächste kommt wieder dorthin.
var quick_slots: Array[Control] = []
var bag: PanelContainer
var bag_cells: Array[Control] = []
var badge: Label

@onready var player: Node3D = %Player
@onready var buch: Control = %Buch


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS # die Tasche geht auch wieder zu, während das Spiel steht
	for i in NAMES.size():
		amount.append(0)
		icons.append(null)
	for i in SLOTS.size():
		quick.append(EMPTY)
	_make_bar()
	_make_bag()
	for i in start_berries:
		add(ERDBEERE, preload("res://textures/ui/Icon_Erdbeere.png"))


func add(item: int, icon: Texture2D) -> void:
	amount[item] += 1
	icons[item] = icon
	if buch.is_node_ready(): # was er am Anfang schon hat, steht von selbst im Buch
		buch.found(item)
	if item in USABLE and not item in quick:
		_put_on_free_slot(item)
	if not item in quick:
		badge.show()
	_refresh()


# Nimmt einen Gegenstand weg. Gibt false zurück, wenn keiner da ist.
func take(item: int) -> bool:
	if amount[item] == 0:
		return false
	amount[item] -= 1
	_refresh()
	return true


func has(item: int) -> bool:
	return amount[item] > 0


# Was liegt auf dem Feld der Schnellleiste (0 = Taste 1)? EMPTY, wenn nichts.
func on_slot(slot: int) -> int:
	return quick[slot] if quick[slot] != EMPTY and has(quick[slot]) else EMPTY


# Legt ein Ding auf ein Feld der Leiste. Lag es schon auf einem anderen, tauschen die beiden Felder.
func assign(item: int, slot: int) -> void:
	var old := quick.find(item)
	if old != -1:
		quick[old] = quick[slot]
	quick[slot] = item
	_refresh()


func _put_on_free_slot(item: int) -> void:
	var order := range(SLOTS.size())
	if item == KRONE:
		order = range(FIRST_VIOLET, SLOTS.size()) + range(FIRST_VIOLET)
	for free in [func(s): return quick[s] == EMPTY, func(s): return on_slot(s) == EMPTY]: # lieber eins, das noch für nichts vorgemerkt ist
		for s in order:
			if free.call(s):
				quick[s] = item
				return


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_I and (bag.visible or not (get_tree().paused or player.blackout or player.dying)):
		_set_open(not bag.visible)
	elif event.physical_keycode == KEY_ESCAPE and bag.visible:
		_set_open(false)
	else:
		return
	get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	bag.visible = open
	badge.hide()
	get_tree().paused = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _refresh() -> void:
	for s in quick_slots.size():
		_show_item(quick_slots[s], on_slot(s))
	var items := range(NAMES.size()).filter(has)
	for i in bag_cells.size():
		_show_item(bag_cells[i], items[i] if i < items.size() else EMPTY)


func _show_item(cell: Control, item: int) -> void:
	cell.set_meta("item", item)
	cell.tooltip_text = "" if item == EMPTY else NAMES[item]
	cell.get_node("Icon").texture = null if item == EMPTY else icons[item]
	cell.get_node("Count").text = str(amount[item]) if item != EMPTY and amount[item] > 1 else ""


func _make_bar() -> void:
	var bar := TextureRect.new()
	bar.texture = preload("res://textures/ui/Inventar.png")
	bar.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bar)
	bar.set_anchors_preset(PRESET_CENTER_BOTTOM)
	bar.offset_left = -WIDTH / 2
	bar.offset_right = WIDTH / 2
	bar.offset_top = -TOP
	bar.offset_bottom = -MARGIN
	var k := WIDTH / PICTURE.x
	for s in SLOTS.size():
		var cell := _make_cell(SLOTS[s].size * k, 3)
		cell.position = SLOTS[s].position * k
		var icon: TextureRect = cell.get_node("Icon") # klein und unten links, damit die gemalte Nummer oben rechts frei bleibt
		icon.anchor_left = 0.06
		icon.anchor_top = 0.28
		icon.anchor_right = 0.72
		icon.anchor_bottom = 0.94
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			icon.set_offset(side, 0)
		cell.set_drag_forwarding(_drag.bind(cell), _can_drop, _drop_on_slot.bind(s))
		bar.add_child(cell)
		quick_slots.append(cell)
	var backpack := Control.new() # nur zum Anklicken, gemalt ist er schon
	backpack.position = BACKPACK.position * k
	backpack.size = BACKPACK.size * k
	backpack.gui_input.connect(func(event: InputEvent):
		if bag.visible and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_set_open(false))
	bar.add_child(backpack)
	backpack.add_child(_label("[I]", 18, Color.WHITE, Vector2(-8, backpack.size.y - 16)))
	badge = _label("Neu!", 16, Color(1, 0.85, 0.3), Vector2(backpack.size.x - 24, -10))
	badge.hide()
	backpack.add_child(badge)


func _make_bag() -> void:
	bag = PanelContainer.new()
	var paper := StyleBoxFlat.new() # Farben wie die Leiste
	paper.bg_color = Color("fdedca")
	paper.border_color = Color("d06a4c")
	paper.set_border_width_all(4)
	paper.set_corner_radius_all(14)
	paper.set_content_margin_all(18)
	bag.add_theme_stylebox_override("panel", paper)
	bag.hide()
	add_child(bag)
	bag.set_anchors_and_offsets_preset(PRESET_CENTER)
	bag.grow_horizontal = GROW_DIRECTION_BOTH
	bag.grow_vertical = GROW_DIRECTION_BOTH
	bag.offset_top = -50 # etwas über der Mitte, damit die Leiste frei bleibt
	bag.offset_bottom = -50
	bag.set_drag_forwarding(Callable(), _can_drop, _drop_in_bag)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 12)
	bag.add_child(box)
	var title := _label("Inventar", 28, Color("a03c1e"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.mouse_filter = MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for i in NAMES.size():
		var cell := _make_cell(Vector2(CELL, CELL), 10)
		var back := StyleBoxFlat.new()
		back.bg_color = Color("f0cfab")
		back.set_corner_radius_all(8)
		cell.add_theme_stylebox_override("panel", back)
		cell.set_drag_forwarding(_drag.bind(cell), _can_drop, _drop_in_bag)
		grid.add_child(cell)
		bag_cells.append(cell)
	var help := _label("Zieh die Sachen mit der Maus auf die Leiste.", 16, Color("a03c1e"))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(help)


# Feld mit Bild und Anzahl (unten rechts, nur ab 2 Stück).
func _make_cell(cell_size: Vector2, inset: int) -> Panel:
	var cell := Panel.new()
	cell.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	cell.custom_minimum_size = cell_size
	cell.size = cell_size
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, inset)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	cell.add_child(icon)
	var count := _label("", 16, Color.WHITE)
	count.name = "Count"
	count.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 2)
	count.grow_horizontal = GROW_DIRECTION_BEGIN
	count.grow_vertical = GROW_DIRECTION_BEGIN
	cell.add_child(count)
	return cell


func _label(text: String, font_size: int, color: Color, pos := Vector2.ZERO) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if color.v > 0.8: # helle Schrift braucht einen Rand
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l


# Ziehen und Ablegen (Godot ruft das über set_drag_forwarding). Die Daten sind einfach die Nummer des Dings.
func _drag(_at: Vector2, cell: Control) -> Variant:
	var item: int = cell.get_meta("item")
	if not bag.visible or item == EMPTY:
		return null
	var preview := TextureRect.new()
	preview.texture = icons[item]
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.size = Vector2(56, 56)
	preview.position = -preview.size / 2 # Mitte unter dem Mauszeiger
	var holder := Control.new()
	holder.add_child(preview)
	cell.set_drag_preview(holder)
	return item


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return bag.visible and data is int


func _drop_on_slot(_at: Vector2, data: Variant, slot: int) -> void:
	assign(data, slot)


# Zurück in die Tasche: nur das Feld der Leiste wird frei, das Ding behält er.
func _drop_in_bag(_at: Vector2, data: Variant) -> void:
	var slot := quick.find(data)
	if slot != -1:
		quick[slot] = EMPTY
		_refresh()
