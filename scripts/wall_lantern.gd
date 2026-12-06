class_name WallLantern
extends Node2D
## Настенный фонарь: анимированный спрайт (всегда яркий, без затемнения)
## и тёплый PointLight2D с живым мерцанием. Свет стоит на полу перед фонарём
## и отбрасывает тени от стен (у тайлов стен есть окклюдеры, см. level.gd).
##
## Фонарь нарисован «на стене к югу от него»; для других сторон Level
## просто поворачивает всю ноду.

@export var light_color: Color = Color(1.0, 0.62, 0.28)
@export var base_energy: float = 1.15
@export var light_radius: float = 180.0     ## радиус света в пикселях
@export_range(0.0, 0.5) var flicker_amount: float = 0.16
@export var flicker_speed: float = 6.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var light: PointLight2D = $Light

var _seed: float = 0.0
var _base_position: Vector2
var _base_scale: float = 1.0


func _ready() -> void:
	_seed = randf() * 100.0
	_base_position = light.position
	light.color = light_color
	light.energy = base_energy
	# texture_scale = диаметр света / размер текстуры
	_base_scale = light_radius * 2.0 / float(light.texture.get_width())
	light.texture_scale = _base_scale
	# у соседних фонарей пламя не должно двигаться синхронно
	sprite.play("burn")
	sprite.frame = randi() % sprite.sprite_frames.get_frame_count("burn")
	sprite.speed_scale = randf_range(0.85, 1.15)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0 * flicker_speed + _seed
	# сумма нескольких синусов с разными частотами выглядит как неровное пламя
	var n := sin(t) * 0.5 + sin(t * 2.3 + 1.7) * 0.3 + sin(t * 5.1 + 0.4) * 0.2
	light.energy = base_energy * (1.0 + n * flicker_amount)
	light.texture_scale = _base_scale * (1.0 + n * flicker_amount * 0.35)
	light.position = _base_position + Vector2(sin(t * 1.7), cos(t * 2.1)) * 1.2
