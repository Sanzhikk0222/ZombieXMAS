extends RefCounted

const CELL := Vector2(226, 196)
const ORIGIN := Vector2(113, 174)
const FRAMES := 16
const COLUMNS := 4
const CLIPS := {
	"hero": ["idle", "walk", "idle_red", "walk_red", "idle_laser", "walk_laser",
		"idle_gift", "walk_gift", "idle_bell", "walk_bell", "shovel", "red_fire", "red_reload",
		"gift_throw", "bell_ring", "stumble", "laser", "heal", "wall", "switch0_red", "switch1_laser", "switch2_red"],
	"elf": ["idle", "walk", "throw"],
	"deer": ["idle", "walk", "ram"],
	"nut": ["idle", "walk", "bite"],
	"santa": ["idle", "walk", "snowball", "ice", "gift"],
}
const LOOPING := {
	"hero": ["idle", "walk", "idle_red", "walk_red", "idle_laser", "walk_laser", "idle_gift", "walk_gift", "idle_bell", "walk_bell"],
	"elf": ["idle", "walk"], "deer": ["idle", "walk"], "nut": ["idle", "walk"], "santa": ["idle", "walk"],
}

var atlases: Dictionary = {}
var sprite_frames_cache: Dictionary = {}


func _init() -> void:
	for actor in CLIPS:
		var actions: Dictionary = {}
		for clip in CLIPS[actor]:
			actions[clip] = load("res://art/animations/%s_%s.png" % [actor, clip])
		atlases[actor] = actions


func sprite_frames_for(actor: String) -> SpriteFrames:
	if sprite_frames_cache.has(actor):
		return sprite_frames_cache[actor]
	var sprite_frames := SpriteFrames.new()
	sprite_frames.clear_all()
	for clip in CLIPS[actor]:
		var clip_name := StringName(clip)
		sprite_frames.add_animation(clip_name)
		sprite_frames.set_animation_speed(clip_name, 16.0)
		sprite_frames.set_animation_loop(clip_name, clip in LOOPING[actor])
		var atlas: Texture2D = atlases[actor][clip]
		for frame_index in FRAMES:
			var frame := AtlasTexture.new()
			frame.atlas = atlas
			frame.region = Rect2(Vector2(frame_index % COLUMNS, floori(float(frame_index) / COLUMNS)) * CELL, CELL)
			frame.filter_clip = true
			sprite_frames.add_frame(clip_name, frame)
	sprite_frames_cache[actor] = sprite_frames
	return sprite_frames
