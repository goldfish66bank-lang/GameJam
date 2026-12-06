class_name Enemy
extends CharacterBody2D
## Базовый враг: спит, пока игрок не подойдёт, потом преследует и бьёт.
## У каждой атаки есть замах (подсвечивается жёлтым + красная зона), удар и восстановление.
## Босс (boss.gd) наследуется отсюда и переопределяет _choose_attack().

signal aggroed
signal died

enum State { IDLE, CHASE, ATTACK, STAGGER, DEAD }
enum AtkPhase { WINDUP, ACTIVE, RECOVER }


## Описание одной атаки.
class AttackData:
	var id: String = ""
	var windup: float = 0.5      # замах (враг предупреждает игрока)
	var active: float = 0.1      # окно, пока зона бьёт
	var recover: float = 0.5     # восстановление (враг уязвим)
	var damage: float = 10.0
	var lunge: float = 0.0       # скорость рывка вперёд во время удара
	var track: float = 0.7       # какую долю замаха враг следит за игроком (0..1)
	var area: AttackArea = null
	var anim: String = "attack"      # какая анимация играет
	var anim_hit_time: float = 0.4   # через сколько с (в исходной анимации) кадр удара
	var anim_speed: float = 1.0      # множитель скорости анимации удара (для покадровых атак босса)


const TELEGRAPH_COLOR := Color(1.0, 0.95, 0.35)

@export_group("Movement")
@export var move_speed: float = 55.0
@export var acceleration: float = 500.0
@export var friction: float = 700.0
@export var aggro_range: float = 220.0
@export var stop_distance: float = 40.0

@export_group("Attack")
@export var attack_range: float = 52.0
@export var attack_damage: float = 15.0
@export var attack_windup: float = 0.55
@export var attack_active: float = 0.12
@export var attack_recover: float = 0.7
@export var attack_lunge: float = 160.0
@export var attack_cooldown: float = 0.8

@export_group("Defense")
@export var can_stagger: bool = true
@export var stagger_time: float = 0.35
@export var knockback_force: float = 140.0
@export var draw_health_bar: bool = true

var state: State = State.IDLE
var hitbox: AttackArea = null

var _target: Node2D = null
var _cooldown_left: float = 0.0
var _atk: AttackData = null
var _atk_phase: AtkPhase = AtkPhase.WINDUP
var _phase_time: float = 0.0
var _atk_dir: Vector2 = Vector2.RIGHT
var _atk_hits: Array = []
var _stagger_left: float = 0.0
var _invulnerable: bool = false
var _base_color: Color = Color.WHITE
var _flash_tween: Tween = null
var _areas: Array[AttackArea] = []

@onready var health: Health = $Health
@onready var pivot: Node2D = $Pivot
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("enemies")
	_base_color = sprite.modulate
	for child in pivot.get_children():
		if child is AttackArea:
			_areas.append(child)
	hitbox = pivot.get_node_or_null("Hitbox") as AttackArea
	health.changed.connect(_on_health_changed)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_target = _find_target()

	match state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack(delta)
		State.STAGGER:
			_process_stagger(delta)

	move_and_slide()
	sprite.rotation = pivot.rotation   # спрайты нарисованы «лицом вправо»
	_update_move_anim()


# ---------------------------------------------------------------- поведение

func _find_target() -> Node2D:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return null
	if p.has_method("is_alive") and not p.call("is_alive"):
		return null
	return p


func _play_anim(anim_name: String, speed: float = 1.0, restart: bool = false) -> void:
	if not sprite.sprite_frames.has_animation(anim_name):
		return
	if restart:
		sprite.stop()
	sprite.play(anim_name)
	sprite.speed_scale = speed


func _update_move_anim() -> void:
	if state == State.IDLE:
		_play_anim("idle")
	elif state == State.CHASE:
		_play_anim("walk" if velocity.length() > 8.0 else "idle")


func _process_idle(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	if _target != null \
			and global_position.distance_to(_target.global_position) <= aggro_range:
		state = State.CHASE
		aggroed.emit()


func _process_chase(delta: float) -> void:
	if _target == null:
		state = State.IDLE
		return
	var to_target := _target.global_position - global_position
	var dist := to_target.length()
	var dir := to_target.normalized()
	pivot.rotation = dir.angle()

	if _cooldown_left <= 0.0:
		var atk := _choose_attack(dist)
		if atk != null:
			_begin_attack(atk)
			return

	if dist > stop_distance:
		velocity = velocity.move_toward(dir * move_speed, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)


func _process_stagger(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, friction * 1.5 * delta)
	_stagger_left -= delta
	if _stagger_left <= 0.0:
		_invulnerable = false
		_cooldown_left = maxf(_cooldown_left, 0.3)
		state = State.CHASE


# ---------------------------------------------------------------- атаки

## Какую атаку использовать на дистанции dist. null = никакую (продолжать преследование).
## Босс переопределяет этот метод.
func _choose_attack(dist: float) -> AttackData:
	if dist <= attack_range and hitbox != null:
		return _make_attack("slash", attack_windup, attack_active, attack_recover,
				attack_damage, attack_lunge, hitbox)
	return null


func _make_attack(id: String, windup: float, active: float, recover: float,
		damage: float, lunge: float, area: AttackArea, track: float = 0.7,
		anim_hit: float = 0.4) -> AttackData:
	var a := AttackData.new()
	a.id = id
	a.windup = windup
	a.active = active
	a.recover = recover
	a.damage = damage
	a.lunge = lunge
	a.area = area
	a.track = track
	a.anim_hit_time = anim_hit
	return a


## Вызывается, когда атака полностью закончилась (можно продолжить комбо).
func _on_attack_finished(_atk_done: AttackData) -> void:
	pass


func _begin_attack(atk: AttackData) -> void:
	_atk = atk
	_atk_phase = AtkPhase.WINDUP
	_phase_time = 0.0
	_atk_dir = Vector2.from_angle(pivot.rotation)
	_atk_hits.clear()
	state = State.ATTACK
	atk.area.set_fx(AttackArea.Fx.TELEGRAPH)
	_on_attack_phase(AtkPhase.WINDUP)


## Хук: вызывается в начале каждой фазы атаки (замах / удар / восстановление).
## По умолчанию играет одну анимацию на весь замах: кадр удара в ней попадает
## ровно в конец замаха. Босс переопределяет и ставит свою анимацию на каждую фазу.
func _on_attack_phase(phase: AtkPhase) -> void:
	if phase == AtkPhase.WINDUP and _atk != null:
		_play_anim(_atk.anim, _atk.anim_hit_time / maxf(_atk.windup, 0.01), true)
		if !$Hit.playing:
			$Hit.play()


func _process_attack(delta: float) -> void:
	if _atk == null:
		state = State.CHASE
		return
	_phase_time += delta

	match _atk_phase:
		AtkPhase.WINDUP:
			velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
			var t := clampf(_phase_time / maxf(_atk.windup, 0.001), 0.0, 1.0)
			# в начале замаха враг следит за игроком, потом фиксирует направление
			if _target != null and t < _atk.track:
				_atk_dir = (_target.global_position - global_position).normalized()
				pivot.rotation = _atk_dir.angle()
			sprite.modulate = _base_color.lerp(TELEGRAPH_COLOR, t)
			if _phase_time >= _atk.windup:
				_atk_phase = AtkPhase.ACTIVE
				_phase_time = 0.0
				sprite.modulate = _base_color
				_atk.area.set_fx(AttackArea.Fx.ACTIVE)
				_on_attack_phase(AtkPhase.ACTIVE)
		AtkPhase.ACTIVE:
			velocity = _atk_dir * _atk.lunge
			_atk.area.apply_hits(_atk.damage, self, _atk_hits)
			if _phase_time >= _atk.active:
				_atk_phase = AtkPhase.RECOVER
				_phase_time = 0.0
				_atk.area.set_fx(AttackArea.Fx.NONE)
				_on_attack_phase(AtkPhase.RECOVER)
		AtkPhase.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
			if _phase_time >= _atk.recover:
				_finish_attack()


func _finish_attack() -> void:
	var finished := _atk
	_atk = null
	state = State.CHASE
	_cooldown_left = attack_cooldown
	_on_attack_finished(finished)


func _cancel_attack() -> void:
	_atk = null
	_clear_fx()
	sprite.modulate = _base_color


func _clear_fx() -> void:
	for area in _areas:
		area.set_fx(AttackArea.Fx.NONE)


# ---------------------------------------------------------------- урон и смерть

## Возвращает true, если удар прошёл.
func take_hit(damage: float, from_pos: Vector2) -> bool:
	if state == State.DEAD or _invulnerable:
		return false
	health.take_damage(damage)
	_flash()
	if health.is_dead():
		_die()
		return true
	if state == State.IDLE:
		state = State.CHASE
		aggroed.emit()
	if can_stagger:
		_cancel_attack()
		state = State.STAGGER
		_stagger_left = stagger_time
		velocity = (global_position - from_pos).normalized() * knockback_force
		if !$TakeDamage.playing:
			$TakeDamage.play()
		_play_anim("hurt", 1.0, true)
	return true


func _on_health_changed(_current: float, _maximum: float) -> void:
	queue_redraw()


func _flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.self_modulate = Color(2.5, 2.5, 2.5)
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.15)


func _die() -> void:
	state = State.DEAD
	velocity = Vector2.ZERO
	_atk = null
	_clear_fx()
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	queue_redraw()
	died.emit()
	if !$Die.playing:
		$Die.play()
	_play_anim("death", 1.0, true)
	var tween := create_tween()
	tween.tween_interval(1.3)   # пока играет анимация смерти
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(queue_free)


func _draw() -> void:
	if not draw_health_bar or health == null or state == State.DEAD:
		return
	if health.current >= health.max_health:
		return
	var width := 36.0
	var top_left := Vector2(-width * 0.5, -34.0)
	draw_rect(Rect2(top_left, Vector2(width, 4.0)), Color(0.0, 0.0, 0.0, 0.7))
	var ratio := health.current / health.max_health
	draw_rect(Rect2(top_left, Vector2(width * ratio, 4.0)), Color(0.8, 0.15, 0.15))
