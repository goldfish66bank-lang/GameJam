class_name Boss
extends Enemy
## Босс «Бессмертный Страж». Не оглушается от ударов (super armor).
## Атаки: взмах (slash), рывок (charge), удар по земле (slam, со 2-й фазы).
## На 50% здоровья впадает в ярость: быстрее ходит, чаще бьёт, добавляется slam и комбо.

@export var boss_name: String = "Бессмертный Страж"
@export var phase2_threshold: float = 0.5
@export var phase2_color: Color = Color(1.5, 0.65, 0.65)
@export var slash_damage: float = 20.0
@export var charge_damage: float = 28.0
@export var slam_damage: float = 32.0

var _phase2: bool = false
var _last_attack: String = ""
var _chained: bool = false

@onready var slash_area: AttackArea = $Pivot/SlashArea
@onready var charge_area: AttackArea = $Pivot/ChargeArea
@onready var slam_area: AttackArea = $Pivot/SlamArea
@onready var aura: PointLight2D = $Aura   # тёмно-красное свечение вокруг босса


func _ready() -> void:
	super._ready()
	add_to_group("boss")


func _choose_attack(dist: float) -> Enemy.AttackData:
	var options: Array[String] = []
	if dist <= 100.0:
		options.append("slash")
		if _phase2:
			options.append("slam")
	elif dist >= 160.0 and dist <= 420.0:
		options.append("charge")
	if options.is_empty():
		return null
	# не повторять одну и ту же атаку подряд, если есть выбор
	if options.size() > 1:
		options.erase(_last_attack)
	var pick: String = options[randi() % options.size()]
	_last_attack = pick
	match pick:
		"slash":
			return _make_slash(1.0)
		"slam":
			return _make_slam()
		_:
			return _make_charge()


func _speed_factor() -> float:
	return 0.75 if _phase2 else 1.0


func _make_slash(speed: float) -> Enemy.AttackData:
	var k := _speed_factor() * speed
	var a := _make_attack("slash", 0.55 * k, 0.14, 0.45 * k, slash_damage, 220.0, slash_area, 0.6, 0.47)
	a.anim_speed = 1.0 / k
	return a


func _make_charge() -> Enemy.AttackData:
	var k := _speed_factor()
	var a := _make_attack("charge", 0.85 * k, 0.55, 1.1, charge_damage, 430.0, charge_area, 0.8, 0.47)
	a.anim_speed = 1.0 / k
	return a


func _make_slam() -> Enemy.AttackData:
	var k := _speed_factor()
	var a := _make_attack("slam", 1.0 * k, 0.15, 1.0, slam_damage, 0.0, slam_area, 0.0, 0.47)
	a.anim_speed = 1.0 / k
	return a


# ---------------------------------------------------------------- анимации атак
# У каждой атаки покадровые анимации по фазам (см. animations/boss.tres):
#   <id>_windup  -> растягивается ровно на длительность замаха (последний кадр = момент удара)
#   <id>_strike  -> играет с началом активной фазы и дальше, пока идёт восстановление
#   <id>_recover -> необязательная: если есть, включается в начале восстановления
# Если нужной анимации нет, _play_anim() её просто пропускает.
func _on_attack_phase(phase: Enemy.AtkPhase) -> void:
	if _atk == null:
		return
	match phase:
		Enemy.AtkPhase.WINDUP:
			var anim := _atk.id + "_windup"
			_play_anim(anim, _anim_length(anim) / maxf(_atk.windup, 0.01), true)
		Enemy.AtkPhase.ACTIVE:
			_play_anim(_atk.id + "_strike", _atk.anim_speed, true)
		Enemy.AtkPhase.RECOVER:
			_play_anim(_atk.id + "_recover", _atk.anim_speed, true)


## Длительность анимации в секундах при скорости 1.0.
func _anim_length(anim: String) -> float:
	var frames := sprite.sprite_frames
	if not frames.has_animation(anim):
		return 0.0
	var total := 0.0
	for i in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / maxf(frames.get_animation_speed(anim), 0.01)


# Во 2-й фазе после взмаха с шансом 50% сразу идёт второй, быстрее.
func _on_attack_finished(done: Enemy.AttackData) -> void:
	if done != null and done.id == "slash" and _phase2 and not _chained and randf() < 0.5:
		_chained = true
		_begin_attack(_make_slash(0.65))
	else:
		_chained = false


func _on_health_changed(current: float, maximum: float) -> void:
	super(current, maximum)
	if not _phase2 and current > 0.0 and current <= maximum * phase2_threshold:
		_enter_phase2()


func _enter_phase2() -> void:
	_phase2 = true
	_cancel_attack()
	state = State.STAGGER       # короткий рёв: босс стоит и неуязвим
	_stagger_left = 1.0
	_invulnerable = true
	velocity = Vector2.ZERO
	move_speed *= 1.3
	attack_cooldown *= 0.6
	_play_anim("idle", 1.0, true)
	_base_color = phase2_color
	sprite.modulate = _base_color
	var tween := create_tween()
	tween.tween_property(sprite, "scale", sprite.scale * 1.2, 0.25)
	tween.tween_property(sprite, "scale", sprite.scale, 0.25)
	# ярость: аура разгорается и становится больше
	var glow := create_tween().set_parallel(true)
	glow.tween_property(aura, "energy", aura.energy * 1.7, 0.5)
	glow.tween_property(aura, "texture_scale", aura.texture_scale * 1.3, 0.5)


func _die() -> void:
	super._die()
	create_tween().tween_property(aura, "energy", 0.0, 1.2)   # свет гаснет вместе с боссом
