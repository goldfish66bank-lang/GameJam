class_name AttackArea
extends Area2D
## Зона удара. Бьёт всех, кто в ней стоит и умеет take_hit(damage, from_pos) -> bool.
## Заодно рисует себя полупрозрачным: красный = замах (telegraph), светлый = удар.

enum Fx { NONE, TELEGRAPH, ACTIVE }

@export var telegraph_color: Color = Color(1.0, 0.25, 0.1, 0.18)
@export var active_color: Color = Color(1.0, 0.9, 0.7, 0.45)

var _fx: Fx = Fx.NONE


func _ready() -> void:
	# Зоны ударов рисуются без освещения: телеграф должен быть виден и в темноте.
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func set_fx(mode: Fx) -> void:
	if mode == _fx:
		return
	_fx = mode
	queue_redraw()


## Вызывать каждый кадр, пока удар «активен». already - список тех, кого уже ударили
## в этом взмахе (чтобы не бить одну цель по 10 раз).
func apply_hits(damage: float, source: Node2D, already: Array) -> void:
	for body in get_overlapping_bodies():
		if body in already:
			continue
		if body.has_method("take_hit") and body.call("take_hit", damage, source.global_position):
			already.append(body)


func _draw() -> void:
	if _fx == Fx.NONE:
		return
	var color := telegraph_color if _fx == Fx.TELEGRAPH else active_color
	for child in get_children():
		var cs := child as CollisionShape2D
		if cs == null or cs.shape == null:
			continue
		draw_set_transform(cs.position, cs.rotation)
		var rect := cs.shape as RectangleShape2D
		var circle := cs.shape as CircleShape2D
		if rect != null:
			draw_rect(Rect2(-rect.size * 0.5, rect.size), color)
		elif circle != null:
			draw_circle(Vector2.ZERO, circle.radius, color)
	draw_set_transform(Vector2.ZERO, 0.0)
