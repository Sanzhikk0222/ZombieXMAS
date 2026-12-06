extends Node2D

const STEPS := [
	preload("res://art/audio/characters/step_snow_1.ogg"),
	preload("res://art/audio/characters/step_snow_2.ogg"),
	preload("res://art/audio/characters/step_snow_3.ogg"),
]
const MONSTERS := [preload("res://art/audio/zombie-1.wav"), preload("res://art/audio/zombie-3.wav")]
const HERO := {
	"barricade": preload("res://art/audio/characters/barricade_place.ogg"),
	"snowball": preload("res://art/audio/characters/shoot_snowball.ogg"),
	"shovel": preload("res://art/audio/characters/shovel_hit.ogg"),
	"medkit": preload("res://art/audio/characters/medkit.ogg"),
	"hurt": preload("res://art/audio/characters/hero_hurt.ogg"),
}
const ENEMIES := {
	"elf": {
		"attack": preload("res://art/audio/characters/elf_attack.ogg"),
		"hurt": preload("res://art/audio/characters/elf_hurt.ogg"),
		"death": preload("res://art/audio/characters/elf_death.ogg"),
	},
	"nut": {
		"attack": preload("res://art/audio/characters/nut_attack.ogg"),
		"hurt": preload("res://art/audio/characters/nut_hurt.ogg"),
		"death": preload("res://art/audio/characters/nut_death.ogg"),
	},
	"santa": {
		"attack": preload("res://art/audio/characters/santa_attack.ogg"),
		"ice": preload("res://art/audio/characters/santa_ice.ogg"),
		"hurt": preload("res://art/audio/characters/santa_hurt.ogg"),
		"death": preload("res://art/audio/characters/santa_death.ogg"),
	},
}

var steps := AudioStreamPlayer.new()
var voices := AudioStreamPlayer2D.new()
var step_index := 0
var voice_index := 0
var recent_step := 0


func _ready() -> void:
	steps.volume_db = -27.0
	add_child(steps)
	voices.volume_db = -26.0
	voices.max_distance = 420.0
	add_child(voices)


func footstep() -> void:
	var now := Time.get_ticks_msec()
	if now - recent_step < 155 or DisplayServer.get_name() == "headless":
		return
	recent_step = now
	steps.stream = STEPS[step_index]
	steps.pitch_scale = 0.94 + 0.035 * step_index
	step_index = (step_index + 1) % STEPS.size()
	steps.play()


func zombie(at: Vector2) -> void:
	if DisplayServer.get_name() == "headless":
		return
	voices.position = at
	voices.stream = MONSTERS[voice_index]
	voices.pitch_scale = 0.92 if voice_index == 0 else 1.05
	voice_index = (voice_index + 1) % MONSTERS.size()
	voices.play()


func hero_effect(kind: String, at: Vector2) -> void:
	var stream: AudioStream = HERO.get(kind)
	if stream != null:
		play_effect(stream, at, -23.0)


func enemy_attack(kind: String, clip: String, at: Vector2) -> void:
	var actor_sounds: Dictionary = ENEMIES.get(kind, {})
	var sound_key := "ice" if kind == "santa" and clip in ["gale", "shards"] else "attack"
	var stream: AudioStream = actor_sounds.get(sound_key)
	if stream != null:
		play_effect(stream, at, -25.0)


func enemy_hurt(kind: String, at: Vector2) -> void:
	var actor_sounds: Dictionary = ENEMIES.get(kind, {})
	var stream: AudioStream = actor_sounds.get("hurt")
	if stream != null:
		play_effect(stream, at, -26.0)


func enemy_death(kind: String, at: Vector2) -> void:
	var actor_sounds: Dictionary = ENEMIES.get(kind, {})
	var stream: AudioStream = actor_sounds.get("death")
	if stream != null:
		play_effect(stream, at, -25.0)


func play_effect(stream: AudioStream, at: Vector2, volume: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.volume_db = volume
	player.max_distance = 480.0
	player.position = at
	add_child(player)
	player.finished.connect(player.queue_free, CONNECT_ONE_SHOT)
	player.play()
