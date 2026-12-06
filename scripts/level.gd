class_name Level
extends Node2D
## Собирает уровень из текстового плана (scripts/catacombs_map.gd).
## Пол и стены — два TileMapLayer. Тайл стены подбирается автоматически
## по соседним клеткам (подсвеченные края со стороны пола, светящиеся уголки).
## Коллизия (физический слой 1 "world") есть только у стен, которые касаются пола.

const TILE_SIZE := 32
const FLOORS_TEXTURE: Texture2D = preload("res://textures/tiles/floors_tileset.png")
const WALLS_TEXTURE: Texture2D = preload("res://textures/tiles/walls_tileset.png")
const SOURCE_FLOORS := 0
const SOURCE_WALLS := 1
const WALL_CHAR := "#"
const ARENA_CHAR := "r"   # красный кирпич = арена босса

## Фонари. Расставляются автоматически по ровным участкам стен, обращённым к полу.
const LANTERN_SCENE: PackedScene = preload("res://scenes/wall_lantern.tscn")
const LANTERN_SPACING := 5.0          # минимум клеток между фонарями
const LANTERN_SPACING_ARENA := 4.0    # на арене босса фонарей больше
const LANTERN_ARENA_COLOR := Color(1.0, 0.42, 0.24)
const LANTERN_ARENA_ENERGY := 1.3
## Направление к полу и поворот спрайта (фонарь нарисован на стене с полом к югу).
const LANTERN_DIRS := [
	[Vector2i(0, 1), 0.0],
	[Vector2i(1, 0), -90.0],
	[Vector2i(-1, 0), 90.0],
	[Vector2i(0, -1), 180.0],
]

## Общая яркость уровня без источников света. Чем темнее, тем сильнее видны фонари.
@export var ambient_color: Color = Color(0.36, 0.37, 0.50)

## Символ карты -> координаты тайла в floors_tileset.png.
const FLOOR_TILES := {
	"0": Vector2i(0, 0),
	"1": Vector2i(1, 0),
	"2": Vector2i(2, 0),
	"3": Vector2i(3, 0),
	"4": Vector2i(4, 0),  # треснувший камень
	"m": Vector2i(0, 1),  # мох
	"w": Vector2i(1, 1),  # вода
	"d": Vector2i(2, 1),  # земля
	"r": Vector2i(3, 1),  # красный кирпич
}

## Стороны, где рядом пол (для стены). Диагональ учитывается, только если
## обе соседние стороны — стена (тогда рисуется светящийся уголок).
const BIT_N := 1
const BIT_E := 2
const BIT_S := 4
const BIT_W := 8
const BIT_NE := 16
const BIT_SE := 32
const BIT_SW := 64
const BIT_NW := 128

## Маска соседей -> тайлы в walls_tileset.png (47 вариантов + заливка).
const WALL_TILES := {
	0: [Vector2i(6, 5), Vector2i(7, 5), Vector2i(0, 6), Vector2i(1, 6)],  # нет пола рядом (заливка, 4 варианта)
	1: [Vector2i(7, 3)],  # N
	2: [Vector2i(2, 5)],  # E
	3: [Vector2i(2, 3)],  # N+E
	4: [Vector2i(4, 4)],  # S
	5: [Vector2i(7, 1)],  # N+S
	6: [Vector2i(2, 4)],  # E+S
	7: [Vector2i(5, 1)],  # N+E+S
	8: [Vector2i(4, 1)],  # W
	9: [Vector2i(2, 1)],  # N+W
	10: [Vector2i(6, 0)],  # E+W
	11: [Vector2i(5, 0)],  # N+E+W
	12: [Vector2i(4, 0)],  # S+W
	13: [Vector2i(2, 0)],  # N+S+W
	14: [Vector2i(1, 0)],  # E+S+W
	15: [Vector2i(0, 0)],  # N+E+S+W
	16: [Vector2i(5, 5)],  # NE
	20: [Vector2i(3, 4)],  # S+NE
	24: [Vector2i(3, 1)],  # W+NE
	28: [Vector2i(3, 0)],  # S+W+NE
	32: [Vector2i(4, 5)],  # SE
	33: [Vector2i(4, 3)],  # N+SE
	40: [Vector2i(1, 1)],  # W+SE
	41: [Vector2i(7, 0)],  # N+W+SE
	48: [Vector2i(3, 5)],  # NE+SE
	56: [Vector2i(0, 1)],  # W+NE+SE
	64: [Vector2i(1, 5)],  # SW
	65: [Vector2i(7, 2)],  # N+SW
	66: [Vector2i(5, 4)],  # E+SW
	67: [Vector2i(2, 2)],  # N+E+SW
	80: [Vector2i(0, 5)],  # NE+SW
	96: [Vector2i(7, 4)],  # SE+SW
	97: [Vector2i(4, 2)],  # N+SE+SW
	112: [Vector2i(6, 4)],  # NE+SE+SW
	128: [Vector2i(1, 4)],  # NW
	130: [Vector2i(3, 3)],  # E+NW
	132: [Vector2i(1, 2)],  # S+NW
	134: [Vector2i(6, 1)],  # E+S+NW
	144: [Vector2i(0, 4)],  # NE+NW
	148: [Vector2i(0, 2)],  # S+NE+NW
	160: [Vector2i(6, 3)],  # SE+NW
	176: [Vector2i(5, 3)],  # NE+SE+NW
	192: [Vector2i(1, 3)],  # SW+NW
	194: [Vector2i(3, 2)],  # E+SW+NW
	208: [Vector2i(0, 3)],  # NE+SW+NW
	224: [Vector2i(6, 2)],  # SE+SW+NW
	240: [Vector2i(5, 2)],  # NE+SE+SW+NW
}

## Размер уровня в пикселях (для лимитов камеры).
var world_rect := Rect2()
var floor_layer: TileMapLayer
var wall_layer: TileMapLayer


func _ready() -> void:
	z_index = -10  # уровень всегда под персонажами
	var tile_set := _make_tile_set()
	floor_layer = _make_layer("Floor", tile_set)
	wall_layer = _make_layer("Walls", tile_set)
	_fill_layers()
	var rows: Array = CatacombsMap.ROWS
	var first_row: String = rows[0]
	world_rect = Rect2(Vector2.ZERO, Vector2(first_row.length(), rows.size()) * TILE_SIZE)
	_setup_lighting()
	_place_lanterns()


## Затемняет весь уровень; видно только то, что освещено фонарями и игроком.
func _setup_lighting() -> void:
	var darkness := CanvasModulate.new()
	darkness.name = "Darkness"
	darkness.color = ambient_color
	add_child(darkness)


# ---------------------------------------------------------------- фонари

func _place_lanterns() -> void:
	var rows: Array = CatacombsMap.ROWS
	var placed: Array = []   # [клетка: Vector2, минимальная дистанция: float]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if _is_floor(x, y):
				continue
			# для разнообразия пропускаем примерно каждую шестую клетку
			if posmod((x * 73856093) ^ (y * 19349663), 6) == 0:
				continue
			for d in LANTERN_DIRS:
				var dir: Vector2i = d[0]
				if not _lantern_spot_ok(Vector2i(x, y), dir):
					continue
				var arena := _tile_char(x + dir.x, y + dir.y) == ARENA_CHAR
				var spacing := LANTERN_SPACING_ARENA if arena else LANTERN_SPACING
				if _lantern_far_enough(Vector2(x, y), spacing, placed):
					placed.append([Vector2(x, y), spacing])
					_spawn_lantern(Vector2i(x, y), dir, d[1], arena)
				break


## Стена ровная (по бокам и сзади тоже стена), а перед ней — ровный участок пола.
func _lantern_spot_ok(cell: Vector2i, dir: Vector2i) -> bool:
	var side := Vector2i(-dir.y, dir.x)
	return _floor_at(cell + dir) and _floor_at(cell + dir + side) and _floor_at(cell + dir - side) \
			and not _floor_at(cell + side) and not _floor_at(cell - side) \
			and not _floor_at(cell - dir)


func _lantern_far_enough(cell: Vector2, spacing: float, placed: Array) -> bool:
	for p in placed:
		if cell.distance_to(p[0]) < maxf(spacing, p[1]):
			return false
	return true


func _spawn_lantern(cell: Vector2i, dir: Vector2i, rotation_deg: float, arena: bool) -> void:
	var lantern := LANTERN_SCENE.instantiate() as WallLantern
	lantern.position = (Vector2(cell) + Vector2(0.5, 0.5)) * TILE_SIZE
	lantern.rotation_degrees = rotation_deg
	if arena:
		lantern.light_color = LANTERN_ARENA_COLOR
		lantern.base_energy = LANTERN_ARENA_ENERGY
	add_child(lantern)


func _floor_at(cell: Vector2i) -> bool:
	return _is_floor(cell.x, cell.y)


func _tile_char(x: int, y: int) -> String:
	var rows: Array = CatacombsMap.ROWS
	if y < 0 or y >= rows.size():
		return WALL_CHAR
	var row: String = rows[y]
	if x < 0 or x >= row.length():
		return WALL_CHAR
	return row[x]


func _make_layer(layer_name: String, tile_set: TileSet) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	# мелкие чанки: каждый кусок карты затрагивает меньше источников света
	layer.rendering_quadrant_size = 8
	add_child(layer)
	return layer


func _make_tile_set() -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)  # слой "world"
	tile_set.set_physics_layer_collision_mask(0, 0)
	tile_set.add_occlusion_layer()  # стены отбрасывают тени от фонарей и света игрока

	var floors := TileSetAtlasSource.new()
	floors.texture = FLOORS_TEXTURE
	floors.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(floors, SOURCE_FLOORS)
	for coords in FLOOR_TILES.values():
		floors.create_tile(coords)

	var walls := TileSetAtlasSource.new()
	walls.texture = WALLS_TEXTURE
	walls.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(walls, SOURCE_WALLS)
	var half := TILE_SIZE / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	var occluder := OccluderPolygon2D.new()
	occluder.polygon = square
	for key in WALL_TILES:
		for coords in WALL_TILES[key]:
			walls.create_tile(coords)
			if key != 0:  # заливка (key 0) недостижима для игрока — коллизия и тень не нужны
				var data := walls.get_tile_data(coords, 0)
				data.add_collision_polygon(0)
				data.set_collision_polygon_points(0, 0, square)
				data.set_occluder(0, occluder)
	return tile_set


func _fill_layers() -> void:
	var rows: Array = CatacombsMap.ROWS
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch: String = row[x]
			if ch == WALL_CHAR:
				wall_layer.set_cell(Vector2i(x, y), SOURCE_WALLS, _wall_tile(x, y))
			else:
				var coords: Vector2i = FLOOR_TILES.get(ch, FLOOR_TILES["0"])
				floor_layer.set_cell(Vector2i(x, y), SOURCE_FLOORS, coords)


func _is_floor(x: int, y: int) -> bool:
	var rows: Array = CatacombsMap.ROWS
	if y < 0 or y >= rows.size():
		return false
	var row: String = rows[y]
	if x < 0 or x >= row.length():
		return false
	return row[x] != WALL_CHAR


func _wall_tile(x: int, y: int) -> Vector2i:
	var n := _is_floor(x, y - 1)
	var e := _is_floor(x + 1, y)
	var s := _is_floor(x, y + 1)
	var w := _is_floor(x - 1, y)
	var key := 0
	if n:
		key |= BIT_N
	if e:
		key |= BIT_E
	if s:
		key |= BIT_S
	if w:
		key |= BIT_W
	if _is_floor(x + 1, y - 1) and not n and not e:
		key |= BIT_NE
	if _is_floor(x + 1, y + 1) and not s and not e:
		key |= BIT_SE
	if _is_floor(x - 1, y + 1) and not s and not w:
		key |= BIT_SW
	if _is_floor(x - 1, y - 1) and not n and not w:
		key |= BIT_NW
	var variants: Array = WALL_TILES[key]
	# Вариант заливки выбираем по координатам: карта каждый раз выглядит одинаково.
	var index := posmod((x * 73856093) ^ (y * 19349663), variants.size())
	return variants[index]
