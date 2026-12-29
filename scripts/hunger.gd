extends Control
# Hunger: Sättigung des Spielers (0 = ganz hungrig, 1 = ganz satt), als Energieleiste über der Inventarleiste
# (zehn gemalte Bilder, textures/ui/Energie).
# Am Anfang ist der Balken leer. Kolobok essen (im Dialog mit ihm) = ganz satt, eine Erdbeere = +25 %.
# Satt leert sich der Balken langsam: 25 % in 5 Minuten, in einer anderen Gestalt (Frosch) viermal so schnell.
# Ist der Balken leer, läuft Domowoi ganz langsam, kann sich nicht verwandeln und sagt alle 5 Minuten,
# dass er hungrig ist. Wird der Balken als Frosch leer, wird er wieder zu Domowoi.

const WIDTH := 440.0 # Breite der Leiste auf dem Bildschirm

@export var drain := 0.25 / 300.0 # so viel pro Sekunde als Domowoi
@export var other_form_factor := 4.0 # so viel schneller in einer anderen Gestalt
@export var complain_every := 300.0 # Sekunden zwischen "Ich bin so hungrig!"

var satiety := 0.0
var complain_timer := complain_every # voll, damit er gleich am Anfang einmal klagt
var bar: TextureRect
var pictures: Array[Texture2D] = [] # Energieleiste von leer (0) bis voll (9)

@onready var player: Node3D = %Player


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in 10:
		pictures.append(load("res://textures/ui/Energie/Energie_%d.png" % i))
	bar = TextureRect.new()
	bar.texture = pictures[0]
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bar)
	var high := WIDTH * pictures[0].get_height() / pictures[0].get_width()
	bar.set_anchors_preset(PRESET_CENTER_BOTTOM) # mittig über der Inventarleiste
	bar.offset_left = -WIDTH / 2
	bar.offset_right = WIDTH / 2
	bar.offset_top = -Inventar.TOP - 4 - high
	bar.offset_bottom = -Inventar.TOP - 4


func _process(delta: float) -> void:
	bar.texture = pictures[ceili(satiety * 9)] # ganz leer nur, wenn er wirklich hungrig ist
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
