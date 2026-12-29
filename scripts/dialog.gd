extends Control
# Dialogfenster mit Antwortmöglichkeiten. Während es offen ist, steht das Spiel still.
# W/S oder Pfeiltasten wählen eine Antwort, E bestätigt, Esc schließt das Fenster.
# Mit der Maus: Antwort zeigen = auswählen, Linksklick = bestätigen.

var selected := 0
var on_answer: Callable # bekommt den Index der gewählten Antwort
var on_cancel: Callable # wird gerufen, wenn der Spieler mit Esc abbricht (darf leer sein)

@onready var buch: Control = %Buch
@onready var name_label: Label = $Panel/VBox/Name
@onready var text_label: Label = $Panel/VBox/Text
@onready var options: Array[Node] = [$Panel/VBox/Option1, $Panel/VBox/Option2, $Panel/VBox/Option3]


func _ready() -> void:
	for i in options.size():
		options[i].mouse_entered.connect(func(): selected = i; _highlight())
		options[i].gui_input.connect(_on_option_input.bind(i))


# line = was die Figur sagt (darf leer sein), texts = Antworten des Spielers.
func open(speaker: String, texts: Array, callback: Callable, line := "", cancel := Callable()) -> void:
	buch.meet(speaker)
	name_label.text = speaker
	text_label.text = line
	text_label.visible = line != ""
	for i in options.size():
		options[i].visible = i < texts.size() # überzählige Felder ausblenden
		if i < texts.size():
			options[i].get_node("Label").text = texts[i]
	on_answer = callback
	on_cancel = cancel
	selected = 0
	_highlight()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE # Mauszeiger zeigen, damit man eine Antwort anklicken kann


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var count := options.filter(func(o): return o.visible).size()
	match event.physical_keycode:
		KEY_W, KEY_UP:
			selected = (selected - 1 + count) % count
			_highlight()
		KEY_S, KEY_DOWN:
			selected = (selected + 1) % count
			_highlight()
		KEY_E:
			_choose()
		KEY_ESCAPE:
			close()
			if on_cancel.is_valid():
				on_cancel.call()
		_:
			return
	get_viewport().set_input_as_handled() # damit E nicht gleich wieder ein Gespräch beginnt und Esc nicht das Pausenmenü öffnet


func _on_option_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		selected = i
		accept_event()
		_choose()


# Fenster schließen, dann die Antwort melden (die Figur darf daraufhin gleich ein neues Fenster öffnen).
func _choose() -> void:
	close()
	on_answer.call(selected)


func _highlight() -> void:
	for i in options.size():
		options[i].modulate = Color.WHITE if i == selected else Color(1, 1, 1, 0.4)
