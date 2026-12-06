extends RefCounted

const CELL := Vector2(226, 196)
const ORIGIN := Vector2(113, 174)
const FRAMES := 16
const COLUMNS := 4
const CLIPS := {
	"hero": ["idle", "walk", "idle_red", "walk_red", "idle_laser", "walk_laser",
		"idle_gift", "walk_gift", "idle_bell", "walk_bell", "shovel", "red_fire", "reload_precise",
		"gift_throw", "bell_ring", "stumble", "collapse", "bandage", "laser", "heal", "wall", "switch0_red", "switch1_laser", "switch2_red"],
	"elf": ["idle", "walk", "throw"],
	"deer": ["idle", "walk", "ram"],
	"nut": ["idle", "walk", "bite"],
	"santa": ["idle", "walk", "snowball", "ice"],
}

var atlases: Dictionary = {}


func _init() -> void:
	for actor in CLIPS:
		var actions: Dictionary = {}
		for clip in CLIPS[actor]:
			actions[clip] = load("res://art/animations/%s_%s.png" % [actor, clip])
		atlases[actor] = actions


func paint(canvas: Node2D, actor: String, clip: String, at: Vector2, size: float,
		facing: float, progress: float, tint: Color) -> void:
	var frame := clampi(floori(progress * FRAMES), 0, FRAMES - 1)
	var region := Rect2(Vector2(frame % COLUMNS, floori(float(frame) / COLUMNS)) * CELL, CELL)
	canvas.draw_set_transform(at, 0, Vector2(size * facing, size))
	canvas.draw_texture_rect_region(atlases[actor][clip], Rect2(-ORIGIN, CELL), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)
