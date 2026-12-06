extends Node2D

const SNOWMAN := "snowman"
const SANTA := "santa"
const FROST := Color("#8edde8")
const GOLD := Color("#ffd591")
const PORTAL := Color("#bd9df7")
const ATTACKS := {
	SNOWMAN: ["rush", "stomp", "shards"],
	SANTA: ["comets", "gale", "summon"],
}
const LENGTH := {"rush": 1.22, "stomp": 1.38, "shards": 1.21, "comets": 1.82, "gale": 1.63, "summon": 2.46}

var game
var pending_snowmen := PackedVector2Array()
var effects: Array[Dictionary] = []


func wind_up(enemy) -> void:
	var order: Array = ATTACKS[enemy.kind]
	enemy.clip = "shards" if enemy.obstruction != null else order[enemy.attack_index % order.size()]
	if enemy.clip == "summon" and enemy.summoned_pair:
		enemy.attack_index += 1
		enemy.clip = "comets"
	enemy.attack_index += 1
	enemy.duration = LENGTH[enemy.clip]
	enemy.marks.clear()
	var origin: Vector2 = enemy.at
	var forward: Vector2 = origin.direction_to(enemy.goal)
	if forward.is_zero_approx():
		forward = Vector2.RIGHT
	match enemy.clip:
		"rush":
			var finish := origin + forward * clampf(origin.distance_to(enemy.goal) + 38.0, 112, 245)
			var hit: Dictionary = game.terrain_between(origin, finish)
			if not hit.is_empty():
				finish = hit.position - forward * 23.0
			enemy.marks.append(finish)
		"comets":
			for i in [-1,0,1]:
				enemy.marks.append(enemy.goal + forward.orthogonal() * (86.0 * i) + forward * (32.0 * abs(i)))
		"summon":
			find_portals(enemy, origin, forward)


func find_portals(enemy, origin: Vector2, forward: Vector2) -> void:
	var shape := PhysicsShapeQueryParameters2D.new()
	var feet := CircleShape2D.new()
	feet.radius = 24.0
	shape.shape = feet
	shape.collision_mask = 9
	var world := get_world_2d().direct_space_state
	for side in [-1, 1]:
		var found := false
		for radius in [114.0, 157.0, 197.0]:
			for index in 12:
				var swing := 0.0 if index == 0 else TAU * ceili(index * 0.5) / 12.0 * (1 if index % 2 else -1)
				var point: Vector2 = origin + forward.rotated(side * 1.12 + swing) * radius
				if point.distance_to(game.hero.position) < 58.0 or not game.ARENA.grow(-28).has_point(point):
					continue
				if not enemy.marks.is_empty() and point.distance_to(enemy.marks[0]) < 68.0:
					continue
				shape.transform = Transform2D(0.0, point)
				if world.intersect_shape(shape, 1).is_empty():
					enemy.marks.append(point)
					found = true
					break
			if found:
				break

func advance(enemy, delta: float) -> void:
	enemy.elapsed += delta
	var progress: float = enemy.elapsed / enemy.duration
	if enemy.clip == "rush" and progress >= 0.57 and progress < 0.92:
		var before: Vector2 = enemy.at
		game.move_body(enemy.body, before.direction_to(enemy.marks[0]) * minf(560.0 * delta, before.distance_to(enemy.marks[0])))
		if not enemy.struck and game.hits_segment(game.hero.position, before, enemy.at, 37.0):
			enemy.struck = true
			game.damage_player(14.0)
	elif enemy.clip != "rush" and not enemy.struck and progress >= 0.69:
		enemy.struck = true
		resolve(enemy)
	if progress >= 1.0:
		enemy.clip = ""
		enemy.cooldown = 0.92 if enemy.kind == SANTA else 0.74
		enemy.obstruction = null


func resolve(enemy) -> void:
	if enemy.obstruction != null and enemy.obstruction.health > 0.0:
		game.damage_wall(enemy.obstruction, 18.0)
		return
	match enemy.clip:
		"stomp":
			strike_ground(enemy.at, 99.0, 15.0, FROST)
		"shards":
			throw_fan(enemy.at, enemy.goal, 3, 0.17, 335.0, 9.0)
		"comets":
			for at in enemy.marks:
				strike_ground(at, 52.0, 21.0, GOLD)
		"gale":
			throw_fan(enemy.at, enemy.goal, 7, 0.14, 350.0, 15.0)
			spawn_effect(enemy.at, 75.0, FROST, "impact")
		"summon":
			if enemy.marks.size() == 2:
				enemy.summoned_pair = true
				for at in enemy.marks:
					pending_snowmen.append(at)
					spawn_effect(at, 55.0, PORTAL, "portal")


func strike_ground(at: Vector2, radius: float, damage: float, tint: Color) -> void:
	spawn_effect(at, radius, tint, "impact")
	if game.hero.position.distance_squared_to(at) <= radius * radius and game.terrain_between(at, game.hero.position).is_empty():
		game.damage_player(damage)


func throw_fan(origin: Vector2, target: Vector2, count: int, angle: float, speed: float, damage: float) -> void:
	var direction := origin.direction_to(target)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	for index in count:
		var point := origin + direction.rotated((index - (count - 1) * 0.5) * angle) * 200.0
		game.fire_shot(origin, point, speed, damage, true, 10.0)


func spawn_effect(at: Vector2, radius: float, tint: Color, kind: String) -> void:
	effects.append({"at": at, "radius": radius, "tint": tint, "time": 0.76, "kind": kind})


func tick(delta: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		effects[index].time -= delta
		if effects[index].time <= 0.0:
			effects.remove_at(index)
	for at in pending_snowmen:
		var minion = game.spawn_enemy(SNOWMAN, at)
		minion.max_health = 19
		minion.health = 19
		minion.cooldown = 1.45
	pending_snowmen.clear()
	queue_redraw()


func clear() -> void:
	pending_snowmen.clear()
	effects.clear()
	queue_redraw()


func draw_warning(canvas: Node2D, enemy) -> void:
	var moving: bool = enemy.clip == "rush"
	var p: float = clampf(enemy.elapsed / enemy.duration, 0, 1)
	if moving and p < 0.57:
		var last: Vector2 = enemy.marks[0]
		canvas.draw_line(enemy.at, last, Color(FROST, 0.17), 66.0, true)
		canvas.draw_dashed_line(enemy.at, last, FROST, 3.0, 12.0)
	elif enemy.clip == "stomp" and not enemy.struck:
		warning_circle(canvas, enemy.at, 99.0, p / 0.69, FROST)
	elif enemy.clip == "comets" and not enemy.struck:
		for at in enemy.marks:
			warning_circle(canvas, at, 52.0, p / 0.69, GOLD)
			var comet: Vector2 = at - Vector2(78, 199) * (1.0 - p / 0.69)
			canvas.draw_line(comet - Vector2(27, 68), comet, Color(GOLD, 0.49), 6.0, true)
			canvas.draw_circle(comet, 8.0, GOLD, true, -1, true)
	elif enemy.clip == "gale" and not enemy.struck:
		var center: Vector2 = enemy.at
		var heading: Vector2 = center.direction_to(enemy.goal)
		for side in [-1,1]:
			canvas.draw_dashed_line(center, center + heading.rotated(0.42 * side) * 250.0, Color(FROST, 0.66), 2.0, 10.0)
	elif enemy.clip == "summon" and not enemy.struck:
		for at in enemy.marks:
			warning_circle(canvas, at, 45.0, p / 0.69, PORTAL)
			canvas.draw_arc(at, 32.0, game.clock * 2.7, game.clock * 2.7 + TAU * 0.72, 34, PORTAL, 3.0, true)
			for index in 7:
				var spark := Vector2.from_angle(game.clock * -2.5 + TAU * index / 7) * 35.0
				canvas.draw_circle(at + spark, 2.7, GOLD, true, -1, true)


func warning_circle(canvas: Node2D, at: Vector2, radius: float, progress: float, tint: Color) -> void:
	canvas.draw_circle(at, radius, Color(tint, 0.16), true, -1, true)
	canvas.draw_arc(at, radius, 0, TAU, 48, Color(tint, 0.7), 2.0, true)
	canvas.draw_arc(at, radius - 5, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0, 1), 42, tint, 3.5, true)


func _draw() -> void:
	for effect in effects:
		var life: float = effect.time / 0.76
		var at: Vector2 = effect.at
		var radius: float = effect.radius * lerpf(0.55, 1.20, 1.0 - life)
		var tint: Color = effect.tint
		draw_arc(at, radius, 0, TAU, 56, Color(tint, life), 3.0, true)
		if effect.kind == "portal":
			draw_arc(at, radius * 0.73, game.clock * 3, game.clock * 3 + TAU * 0.85, 41, Color(GOLD, life), 2.0, true)
		for index in 13:
			var vector := Vector2.from_angle(index * TAU / 13.0)
			var tip := at + vector * radius
			draw_line(tip.move_toward(at, 17.0 * life), tip, Color(tint, life * 0.85), 2.0, true)
