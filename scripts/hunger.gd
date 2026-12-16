extends Control
# Hunger: Sättigung des Spielers (0 = ganz hungrig, 1 = ganz satt), als Balken über der Inventarleiste.
# Am Anfang ist der Balken leer. Kolobok essen (im Dialog mit ihm) = ganz satt, eine Erdbeere (Taste 2) = +25 %.
# Satt leert sich der Balken langsam: 25 % in 5 Minuten, in einer anderen Gestalt (Frosch) viermal so schnell.
# Ist der Balken leer, läuft Domowoi ganz langsam, kann sich nicht verwandeln und sagt alle 5 Minuten,
# dass er hungrig ist. Wird der Balken als Frosch leer, wird er wieder zu Domowoi.

@export var drain := 0.25 / 300.0 # so viel pro Sekunde als Domowoi
@export var other_form_factor := 4.0 # so viel schneller in einer anderen Gestalt
@export var complain_every := 300.0 # Sekunden zwischen "Ich bin so hungrig!"

var satiety := 0.0
var complain_timer := complain_every # voll, damit er gleich am Anfang einmal klagt
var bar: ProgressBar

@onready var player: Node3D = %Player


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.custom_minimum_size = Vector2(300, 18)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.12, 0.1, 0.6)
	back.border_color = Color(0.8, 0.8, 0.75, 0.9)
	back.set_border_width_all(2)
	back.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.6, 0.2)
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	add_child(bar)
	bar.set_anchors_preset(PRESET_CENTER_BOTTOM) # mittig über der Inventarleiste
	bar.offset_left = -150
	bar.offset_right = 150
	bar.offset_top = -108
	bar.offset_bottom = -90
	var label := Label.new()
	label.text = "Hunger"
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(PRESET_FULL_RECT)
	bar.add_child(label)


func _process(delta: float) -> void:
	bar.value = satiety
	if player.dying:
		return
	if satiety > 0.0:
		satiety = maxf(0.0, satiety - drain * (1.0 if player.form == "domowoi" else other_form_factor) * delta)
		if satiety == 0.0: # gerade leer geworden
			complain_timer = complain_every
	if satiety == 0.0 and player.form != "domowoi" and not player.jumping: # erst nach der Landung, sonst ertrinkt er über dem Wasser
		player.become_domowoi()
	if satiety == 0.0:
		complain_timer += delta
		if complain_timer >= complain_every:
			complain_timer = 0.0
			player.say("Ich bin so hungrig!")


func eat(amount: float) -> void:
	satiety = minf(1.0, satiety + amount)


func is_hungry() -> bool:
	return satiety <= 0.0
