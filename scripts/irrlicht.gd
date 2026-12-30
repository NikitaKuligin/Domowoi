extends MeshInstance3D
# Irrlicht über dem Sumpfwasser (scenes/irrlicht.tscn): schwebt langsam um seinen Platz und flackert.
# Es ist nur bei trübem Sumpfwetter zu sehen (wetter.gd). Man kann es im Editor einfach verschieben.

@export var drift := 0.25 # so weit treibt es umher (Meter)

var home: Vector3
var time := randf() * 100.0 # damit nicht alle im gleichen Takt schweben

@onready var weather: WorldEnvironment = get_tree().current_scene.get_node("WorldEnvironment")


func _ready() -> void:
	home = position


func _process(delta: float) -> void:
	time += delta
	position = home + Vector3(sin(time * 0.31), sin(time * 0.9) * 0.2, cos(time * 0.23)) * drift
	var glow := 0.75 + 0.15 * sin(time * 2.3) + 0.1 * sin(time * 5.1)
	scale = Vector3.ONE * maxf(0.01, glow * weather.gloom)
	visible = weather.gloom > 0.02
