extends Node2D

@onready var hero: Node2D = $"../Level/Hero"

const SECRETS := [
	[Vector2(254, 830), "Ноутбук · Christmas Hackathon", 0],
	[Vector2(1414, 363), "Открытка · Привет из Караганды!", 1],
]
const FONT := 15


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	for secret in SECRETS:
		var spot: Vector2 = secret[0]
		draw_set_transform(spot)
		if secret[2] == 0:
			draw_rect(Rect2(-14,-15,28,11), Color("#243447"))
			draw_rect(Rect2(-12,-13,24,8), Color("#81d0bc"))
			draw_rect(Rect2(-8,-11,15,2), Color("#d5f5cf"))
			draw_rect(Rect2(-16,-4,32,6), Color("#576979"))
			draw_rect(Rect2(-12,-4,24,2), Color("#b4cad4"))
			draw_rect(Rect2(-4,-1,8,2), Color("#dae3d8"))
		else:
			draw_rect(Rect2(-13,-12,27,15), Color("#3c4654"))
			draw_rect(Rect2(-11,-10,23,11), Color("#73aeb9"))
			draw_rect(Rect2(-11,-1,23,3), Color("#e5c486"))
			draw_rect(Rect2(-8,-8,7,2), Color("#fbdda0"))
			draw_rect(Rect2(7,-9,3,3), Color("#f6ead2"))
		draw_set_transform(Vector2.ZERO)
		if spot.distance_squared_to(hero.position) < 70.0 * 70.0:
			var font := ThemeDB.fallback_font
			var title: String = tr(str(secret[1]))
			var center := spot - Vector2(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x * 0.5, 26.0)
			draw_string_outline(font, center, title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, 5, Color("#182335"))
			draw_string(font, center, title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, Color("#ffdda5"))
