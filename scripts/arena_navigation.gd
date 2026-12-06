extends RefCounted

const CELL := 18.0
const MAP_MASK := 1

var grid := AStarGrid2D.new()
var floor_area: Rect2


func build(area: Rect2, space: PhysicsDirectSpaceState2D) -> void:
	floor_area = area
	grid.region = Rect2i(Vector2i.ZERO, Vector2i((area.size / CELL).ceil()))
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = area.position + Vector2.ONE * CELL * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var probe := PhysicsShapeQueryParameters2D.new()
	var feet := CircleShape2D.new()
	feet.radius = 13.0
	probe.shape = feet
	probe.collision_mask = MAP_MASK
	for y in grid.region.size.y:
		for x in grid.region.size.x:
			var cell := Vector2i(x, y)
			probe.transform = Transform2D(0, grid.get_point_position(cell))
			if not space.intersect_shape(probe, 1).is_empty():
				grid.set_point_solid(cell)


func route(start: Vector2, destination: Vector2) -> PackedVector2Array:
	var first := closest_open_cell(start)
	var last := closest_open_cell(destination)
	if not grid.region.has_point(first) or not grid.region.has_point(last):
		return PackedVector2Array()
	return grid.get_point_path(first, last, true)


func closest_open_cell(point: Vector2) -> Vector2i:
	var home := Vector2i(((point - floor_area.position) / CELL).floor())
	var best := Vector2i(-1, -1)
	var nearest := INF
	for y in range(home.y - 2, home.y + 3):
		for x in range(home.x - 2, home.x + 3):
			var candidate := Vector2i(x, y)
			if grid.region.has_point(candidate) and not grid.is_point_solid(candidate):
				var distance := grid.get_point_position(candidate).distance_squared_to(point)
				if distance < nearest:
					nearest = distance
					best = candidate
	return best
