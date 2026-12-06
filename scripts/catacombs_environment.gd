extends Node2D
## Рисует готовую карту катакомб и строит коллизии стен по её тайлам.

const TILE_SIZE := 16
const WALL_MEAN_LIMIT := 50.0
const WALL_RED_BIAS := 2.5

@onready var map_sprite: Sprite2D = $Map
@onready var collision_root: StaticBody2D = $WallCollisions


func _ready() -> void:
	_build_wall_collisions()


func _build_wall_collisions() -> void:
	var image := map_sprite.texture.get_image()
	if image == null:
		push_error("Не удалось прочитать текстуру карты катакомб")
		return

	var columns := int(image.get_width() / TILE_SIZE)
	var rows := int(image.get_height() / TILE_SIZE)

	# Каждый ряд объединяем в длинные прямоугольники — так коллизий меньше,
	# чем при создании отдельного CollisionShape2D на каждый пиксель/тайл.
	for y in range(rows):
		var run_start := -1
		for x in range(columns + 1):
			var is_wall := false
			if x < columns:
				is_wall = _is_wall_tile(image, x, y)

			if is_wall and run_start == -1:
				run_start = x
			elif not is_wall and run_start != -1:
				_add_wall_rect(run_start, y, x - run_start)
				run_start = -1


func _is_wall_tile(image: Image, tile_x: int, tile_y: int) -> bool:
	var total := 0.0
	var red_total := 0.0
	var green_total := 0.0
	var samples := 0

	# 4x4 равномерных проб на тайл: отсекаем серый каменный пол,
	# синие участки и коричневые стены.
	for sy in range(4):
		for sx in range(4):
			var px := tile_x * TILE_SIZE + 2 + sx * 4
			var py := tile_y * TILE_SIZE + 2 + sy * 4
			var c := image.get_pixel(px, py)
			red_total += c.r * 255.0
			green_total += c.g * 255.0
			total += (c.r + c.g + c.b) * 85.0
			samples += 1

	var mean := total / samples
	var red_bias := (red_total - green_total) / samples
	return mean < WALL_MEAN_LIMIT and red_bias > WALL_RED_BIAS


func _add_wall_rect(tile_x: int, tile_y: int, tile_width: int) -> void:
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(tile_width * TILE_SIZE, TILE_SIZE)
	shape_node.shape = shape
	shape_node.position = Vector2(
		(tile_x + tile_width * 0.5) * TILE_SIZE,
		(tile_y + 0.5) * TILE_SIZE
	)
	collision_root.add_child(shape_node)
