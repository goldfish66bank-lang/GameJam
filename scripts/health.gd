class_name Health
extends Node
## Здоровье. Вешается нодой-ребёнком на игрока, врагов и босса.

signal changed(current: float, maximum: float)
signal damaged(amount: float)
signal died

@export var max_health: float = 100.0

var current: float = 0.0


func _ready() -> void:
	current = max_health
	changed.emit(current, max_health)


func take_damage(amount: float) -> void:
	if current <= 0.0:
		return
	current = maxf(current - amount, 0.0)
	damaged.emit(amount)
	changed.emit(current, max_health)
	if current <= 0.0:
		died.emit()


func heal(amount: float) -> void:
	if current <= 0.0:
		return
	current = minf(current + amount, max_health)
	changed.emit(current, max_health)


func is_dead() -> bool:
	return current <= 0.0
