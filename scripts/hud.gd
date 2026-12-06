extends CanvasLayer

@onready var bar: ProgressBar = $StaminaBar
@onready var health_bar: ProgressBar = $HealthBar
@onready var boss_bar: ProgressBar = $BossBar
@onready var boss_name: Label = $BossName
@onready var message: Label = $Message


func bind_stamina(stamina: Stamina) -> void:
	stamina.changed.connect(_on_stamina_changed)
	stamina.exhausted.connect(_on_stamina_exhausted)
	_on_stamina_changed(stamina.current, stamina.max_stamina)


func _on_stamina_changed(current: float, maximum: float) -> void:
	bar.max_value = maximum
	bar.value = current


func _on_stamina_exhausted() -> void:
	# короткая красная вспышка при опустошении
	bar.modulate = Color(1.0, 0.4, 0.4)
	var tween := create_tween()
	tween.tween_property(bar, "modulate", Color.WHITE, 0.4)


# ---------------------------------------------------------------- здоровье

func bind_health(health: Health) -> void:
	health.changed.connect(_on_health_changed)
	_on_health_changed(health.current, health.max_health)


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current


# ---------------------------------------------------------------- босс

func bind_boss(boss: Boss) -> void:
	boss_name.text = boss.boss_name
	_on_boss_health_changed(boss.health.current, boss.health.max_health)
	boss.aggroed.connect(_on_boss_aggroed)
	boss.health.changed.connect(_on_boss_health_changed)
	boss.died.connect(_on_boss_died)


func _on_boss_aggroed() -> void:
	boss_bar.visible = true
	boss_name.visible = true


func _on_boss_health_changed(current: float, maximum: float) -> void:
	boss_bar.max_value = maximum
	boss_bar.value = current


func _on_boss_died() -> void:
	boss_bar.visible = false
	boss_name.visible = false


# ---------------------------------------------------------------- сообщения

func show_message(text: String, color: Color = Color.WHITE) -> void:
	message.text = text
	message.add_theme_color_override("font_color", color)
	message.visible = text != ""
