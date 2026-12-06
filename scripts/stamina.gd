class_name Stamina
extends Node
 
signal changed(current: float, maximum: float)
signal exhausted
 
@export var max_stamina: float = 100.0
@export var regen_rate: float = 35.0        # единиц в секунду
@export var regen_delay: float = 0.6        # пауза после обычной траты, с
@export var exhausted_delay: float = 1.2    # пауза после опустошения, с
 
var current: float
var _delay_left: float = 0.0
 
func _ready() -> void:
	current = max_stamina
	changed.emit(current, max_stamina)
 
func _process(delta: float) -> void:
	if _delay_left > 0.0:
		_delay_left -= delta
		return
	if current < max_stamina:
		current = minf(current + regen_rate * delta, max_stamina)
		changed.emit(current, max_stamina)
 
# Можно ли начать действие. min_required > 0 нужно для спринта (см. раздел 6).
func can_spend(min_required: float = 0.0) -> bool:
	return current > min_required
 
# Разовая трата (удар, перекат). Возвращает false, если стамины нет совсем.
func spend(amount: float) -> bool:
	if current <= 0.0:
		return false
	current = maxf(current - amount, 0.0)
	if current <= 0.0:
		_delay_left = exhausted_delay
		exhausted.emit()
	else:
		_delay_left = regen_delay
	changed.emit(current, max_stamina)
	return true
 
# Непрерывная трата (спринт): amount в секунду, вызывать каждый кадр.
func drain(per_second: float, delta: float) -> void:
	spend(per_second * delta)
