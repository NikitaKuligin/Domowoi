extends TextureButton
# Gemalter Knopf (textures/ui/Startscreen): wird etwas größer, wenn er gewählt ist oder die Maus darüber steht.
# Benutzt im Startbildschirm, im Pausenmenü und im Video.

const BIG := 1.06


func _ready() -> void:
	mouse_entered.connect(func():
		if focus_mode == FOCUS_NONE:
			_grow(BIG)
		else:
			grab_focus())
	mouse_exited.connect(func():
		if not has_focus():
			_grow(1.0))
	focus_entered.connect(_grow.bind(BIG))
	focus_exited.connect(_grow.bind(1.0))


func _grow(to: float) -> void:
	pivot_offset = size / 2
	create_tween().tween_property(self, "scale", Vector2.ONE * to, 0.1)
