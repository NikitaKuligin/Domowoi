extends Node3D
# Schrittgeräusche von Domowoi. laufen.gd meldet jeden Schritt genau dann, wenn ein Fuß den Boden berührt (step).
# Langsam (hungrig) klingt der Spieler Gehen, schnell (satt) der Spieler Rennen.
# Die Dateien heißen <boden>_gehen_01.wav bis _05.wav und <boden>_rennen_01.wav bis _05.wav, jede ist ein einzelner Schritt.
# Neuer Boden (weg, sumpf): Dateien in den Ordner DIR legen und in surface() den Namen zurückgeben, mehr nicht.
# Gibt es für einen Boden keine Dateien, bleibt es dort still.

const DIR := "res://sounds/schritte/"
const VARIANTS := 5

@export var volume_db := 6.0 # Lautstärke (Godot lässt höchstens 6 zu)
@export var run_from := 0.7 # ab dieser Geschwindigkeit (m/s) ist es Rennen
@export var walk_interval := 0.4 # Mindestabstand zwischen zwei Schritten beim Gehen (Sekunden), der Takt kommt aus der Animation
@export var run_interval := 0.12 # und beim Rennen
@export var pitch_semitones := 0.8 # so weit schwankt die Tonhöhe zufällig (Halbtöne)

var sounds := {} # "gras_gehen" -> AudioStreamRandomizer, oder null wenn es keine Dateien gibt
var last_step := -1.0 # Zeitpunkt des letzten Schritts (Sekunden)

@onready var walk: AudioStreamPlayer3D = $Gehen
@onready var run: AudioStreamPlayer3D = $Rennen


func _ready() -> void:
	walk.stream = _sound("gras_gehen") # gleich laden, damit der erste Schritt nicht ruckelt
	run.stream = _sound("gras_rennen")


# Ein Fuß hat den Boden berührt. speed = Geschwindigkeit in m/s.
func step(speed: float) -> void:
	var running := speed >= run_from
	var now := Time.get_ticks_msec() / 1000.0
	if now - last_step < (run_interval if running else walk_interval):
		return
	var stream := _sound(surface() + ("_rennen" if running else "_gehen"))
	if stream == null:
		return
	last_step = now
	var player := run if running else walk
	if player.stream != stream: # nur beim Wechsel des Bodens, sonst bräche es den vorigen Schritt ab
		player.stream = stream
	player.volume_db = volume_db
	player.play()


# Worauf Domowoi steht. Bisher gibt es nur Gras, alles andere (Weg, Moos am Sumpf, Brett) ist "" und bleibt still.
func surface() -> String:
	return "gras" if Karte.is_grass(global_position) else ""


func _sound(key: String) -> AudioStreamRandomizer:
	if not sounds.has(key):
		var r := AudioStreamRandomizer.new()
		r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		r.random_pitch_semitones = pitch_semitones
		for i in range(1, VARIANTS + 1):
			var path := DIR + "%s_%02d.wav" % [key, i]
			if ResourceLoader.exists(path):
				r.add_stream(-1, load(path))
		sounds[key] = r if r.streams_count > 0 else null
	return sounds[key]
