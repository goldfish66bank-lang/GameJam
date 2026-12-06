extends Node2D

@onready var player: Player = $Player
@onready var hud: CanvasLayer = $HUD
@onready var level: Level = $Level


func _ready() -> void:
	_limit_camera()
	hud.bind_stamina(player.stamina)
	hud.bind_health(player.health)
	player.died.connect(_on_player_died)
	for node in get_tree().get_nodes_in_group("boss"):
		var boss := node as Boss
		hud.bind_boss(boss)
		boss.died.connect(_on_boss_died)


## Камера не выходит за границы уровня.
func _limit_camera() -> void:
	var camera := player.get_node("Camera2D") as Camera2D
	camera.limit_left = int(level.world_rect.position.x)
	camera.limit_top = int(level.world_rect.position.y)
	camera.limit_right = int(level.world_rect.end.x)
	camera.limit_bottom = int(level.world_rect.end.y)


func _on_player_died() -> void:
	hud.show_message("ВЫ ПОГИБЛИ", Color(0.75, 0.1, 0.1))
	await get_tree().create_timer(3.0).timeout
	get_tree().reload_current_scene()


func _on_boss_died() -> void:
	hud.show_message("ВРАГ ПОВЕРЖЕН", Color(0.95, 0.8, 0.3))
