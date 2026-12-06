class_name Player
extends CharacterBody2D

signal died

enum State { IDLE, MOVE, ROLL, ATTACK, HURT, DEAD }

@export var max_speed: float = 100.0
@export var acceleration: float = 300.0
@export var friction: float = 600.0
@export var sprint_multiplier: float = 1.6
@export var turn_speed: float = 3.5   # рад/с; 0 = мгновенный поворот
@export var sprint_cost: float = 15.0   # стамина в секунду

@export var roll_cost: float = 25.0
@export var roll_duration: float = 0.45
@export var roll_speed_start: float = 240.0
@export var roll_speed_end: float = 80.0
@export var iframe_start: float = 0.05
@export var iframe_end: float = 0.30
@export var standing_roll_backwards: bool = false

@export_group("Attack")
@export var attack_cost: float = 20.0
@export var attack_damage: float = 25.0
@export var attack_windup: float = 0.20      # замах, с
@export var attack_active: float = 0.10      # окно удара, с
@export var attack_recovery: float = 0.20    # восстановление, с (из него можно уйти в перекат)
@export var attack_anim_hit_time: float = 0.47  # через сколько с (в исходной анимации) кадр удара
@export var attack_lunge: float = 70.0       # шаг вперёд во время удара
@export var attack_move_mult: float = 0.35   # скорость движения во время атаки

@export_group("Damage")
@export var hurt_iframes: float = 0.6        # неуязвимость после получения урона
@export var hurt_stun: float = 0.25
@export var hurt_knockback: float = 170.0

var state: State = State.IDLE
var facing_dir: Vector2 = Vector2.RIGHT  # куда повёрнут персонаж сейчас
var move_dir: Vector2 = Vector2.ZERO     # куда нажаты клавиши

var _sprint_locked: bool = false
var _roll_time: float = 0.0
var _roll_dir: Vector2 = Vector2.RIGHT
var _attack_time: float = 0.0
var _attack_hits: Array = []
var _hurt_time_left: float = 0.0
var _hurt_stun_left: float = 0.0

@onready var visual: Node2D = $Visual
@onready var stamina: Stamina = $Stamina
@onready var health: Health = $Health
@onready var sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D
@onready var attack_area: AttackArea = $Visual/AttackArea


func _ready() -> void:
	add_to_group("player")
	_ensure_input_actions()
	stamina.exhausted.connect(func(): _sprint_locked = true)


# Действие "attack" регистрируется здесь: ЛКМ и клавиша J.
# Если захочешь, можно перенести в Project Settings -> Input Map.
func _ensure_input_actions() -> void:
	if InputMap.has_action("attack"):
		return
	InputMap.add_action("attack")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mouse)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	InputMap.action_add_event("attack", key)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		move_and_slide()
		return

	move_dir = Input.get_vector(
		"move_left", "move_right", "move_up", "move_down")

	if not Input.is_action_pressed("sprint"):
		_sprint_locked = false

	_hurt_time_left = maxf(_hurt_time_left - delta, 0.0)

	match state:
		State.IDLE, State.MOVE:
			_update_facing(delta)
			_handle_movement(delta)
			if Input.is_action_just_pressed("roll"):
				_try_start_roll()
			elif Input.is_action_just_pressed("attack"):
				_try_start_attack()
		State.ROLL:
			_handle_roll(delta)
		State.ATTACK:
			_handle_attack(delta)
		State.HURT:
			_handle_hurt(delta)

	move_and_slide()
	_update_animation()

	# временная отладка: полупрозрачность во время неуязвимости (перекат / после удара)
	visual.modulate.a = 0.5 if (is_invulnerable() or _hurt_time_left > 0.0) else 1.0


func _update_facing(delta: float) -> void:
	var to_mouse := get_global_mouse_position() - visual.global_position
	if to_mouse.length_squared() > 16.0:
		var target_angle := to_mouse.angle()
		if turn_speed <= 0.0:
			visual.rotation = target_angle
		else:
			visual.rotation = rotate_toward(
				visual.rotation, target_angle, turn_speed * delta)
	facing_dir = Vector2.from_angle(visual.rotation)


func _handle_movement(delta: float) -> void:
	if move_dir != Vector2.ZERO:
		if !$Walk.playing:
			$Walk.play()
		var speed := max_speed
		if Input.is_action_pressed("sprint") and not _sprint_locked \
				and stamina.can_spend():
			speed *= sprint_multiplier
			stamina.drain(sprint_cost, delta)
		velocity = velocity.move_toward(move_dir * speed, acceleration * delta)
		state = State.MOVE
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		if velocity.is_zero_approx():
			state = State.IDLE


# ---------------------------------------------------------------- перекат

func _try_start_roll() -> void:
	# false = стамины нет совсем; иначе перекат идёт и при остатке меньше цены
	if not stamina.spend(roll_cost):
		return
	if move_dir != Vector2.ZERO:
		_roll_dir = move_dir.normalized()
	else:
		_roll_dir = -facing_dir if standing_roll_backwards else facing_dir
	_roll_time = 0.0
	state = State.ROLL
	sprite.stop()   # чтобы анимация переката всегда начиналась с первого кадра
	if !$Roll.playing:
		$Roll.play()
	visual.rotation = _roll_dir.angle()
	facing_dir = _roll_dir
	velocity = _roll_dir * roll_speed_start


func _handle_roll(delta: float) -> void:
	_roll_time += delta
	var t := clampf(_roll_time / roll_duration, 0.0, 1.0)
	velocity = _roll_dir * lerpf(roll_speed_start, roll_speed_end, t)
	if _roll_time >= roll_duration:
		# по желанию: сразу вернуть взгляд на курсор, не дожидаясь turn_speed
		# visual.rotation = (get_global_mouse_position() - visual.global_position).angle()
		state = State.MOVE if move_dir != Vector2.ZERO else State.IDLE


func is_invulnerable() -> bool:
	return state == State.ROLL \
			and _roll_time >= iframe_start and _roll_time <= iframe_end


# ---------------------------------------------------------------- атака

func _try_start_attack() -> void:
	if not stamina.spend(attack_cost):
		return
	# удар сразу летит туда, куда указывает курсор (без плавного поворота)
	var to_mouse := get_global_mouse_position() - visual.global_position
	if to_mouse.length_squared() > 16.0:
		visual.rotation = to_mouse.angle()
	facing_dir = Vector2.from_angle(visual.rotation)
	_attack_time = 0.0
	_attack_hits.clear()
	state = State.ATTACK
	# кадр удара в анимации попадает ровно в конец замаха
	sprite.stop()
	if !$Hit.playing:
		$Hit.play()
	sprite.play("attack")
	sprite.speed_scale = attack_anim_hit_time / maxf(attack_windup, 0.01)


func _handle_attack(delta: float) -> void:
	_attack_time += delta
	var active_end := attack_windup + attack_active
	var total := active_end + attack_recovery
	var in_active := _attack_time >= attack_windup and _attack_time < active_end

	# перекат отменяет восстановление после удара (как в соулсах)
	if _attack_time >= active_end and Input.is_action_just_pressed("roll"):
		attack_area.set_fx(AttackArea.Fx.NONE)
		_try_start_roll()
		if state == State.ROLL:
			return

	attack_area.set_fx(AttackArea.Fx.ACTIVE if in_active else AttackArea.Fx.NONE)
	if in_active:
		attack_area.apply_hits(attack_damage, self, _attack_hits)
		velocity = facing_dir * attack_lunge
	else:
		velocity = velocity.move_toward(
			move_dir * max_speed * attack_move_mult, acceleration * delta)

	if _attack_time >= total:
		attack_area.set_fx(AttackArea.Fx.NONE)
		state = State.MOVE if move_dir != Vector2.ZERO else State.IDLE


# ---------------------------------------------------------------- урон и смерть

func is_alive() -> bool:
	return state != State.DEAD


# Возвращает true, если удар прошёл (false - увернулись или ещё неуязвимы).
func take_hit(damage: float, from_pos: Vector2) -> bool:
	if state == State.DEAD or is_invulnerable() or _hurt_time_left > 0.0:
		return false
	health.take_damage(damage)
	if health.is_dead():
		_die()
		return true
	_hurt_time_left = hurt_iframes
	_hurt_stun_left = hurt_stun
	attack_area.set_fx(AttackArea.Fx.NONE)
	velocity = (global_position - from_pos).normalized() * hurt_knockback
	state = State.HURT
	sprite.stop()
	if !$TaleDamage.playing:
		$TaleDamage.play()
	sprite.play("hurt")
	sprite.speed_scale = 1.0
	return true


func _handle_hurt(delta: float) -> void:
	_hurt_stun_left -= delta
	velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	if _hurt_stun_left <= 0.0:
		state = State.MOVE if move_dir != Vector2.ZERO else State.IDLE


func _die() -> void:
	state = State.DEAD
	velocity = Vector2.ZERO
	attack_area.set_fx(AttackArea.Fx.NONE)
	if !$Die.playing:
		$Die.play()
	sprite.stop()
	sprite.play("death")
	sprite.speed_scale = 1.0
	visual.modulate = Color.WHITE
	died.emit()


func _update_animation() -> void:
	# ATTACK, HURT и DEAD запускают свою анимацию один раз при входе в состояние
	match state:
		State.ROLL:
			# анимация "roll" по желанию; если её нет, играет walk
			if sprite.sprite_frames.has_animation("roll"):
				sprite.play("roll")
				# растягиваем анимацию ровно на длительность переката
				var frames := sprite.sprite_frames.get_frame_count("roll")
				var fps := sprite.sprite_frames.get_animation_speed("roll")
				sprite.speed_scale = frames / (fps * maxf(roll_duration, 0.05))
			else:
				sprite.play("walk")
				sprite.speed_scale = 1.0
		State.MOVE:
			sprite.play("walk")
			# ходьба спиной вперёд: проигрываем анимацию в обратную сторону
			sprite.speed_scale = -1.0 if move_dir.dot(facing_dir) < -0.3 else 1.0
		State.IDLE:
			sprite.play("idle")
			sprite.speed_scale = 1.0
