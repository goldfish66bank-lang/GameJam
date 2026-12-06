class_name ScrollPickup
extends Area2D
## Свиток на полу. Подойди (в радиусе зоны) и нажми E — откроется картинка.
## Какая именно — задаётся в инспекторе, поле «Image».

const ReaderScript := preload("res://scripts/scroll_reader.gd")

@export var image: Texture2D
@export var bob_height: float = 2.0    ## амплитуда покачивания, px
@export var bob_speed: float = 2.0

@onready var sprite: Sprite2D = $Sprite
@onready var prompt: Label = $Prompt
@onready var light: PointLight2D = $Light

var _player_inside: bool = false
var _reader_open: bool = false
var _seed: float = 0.0
var _base_y: float = 0.0


func _ready() -> void:
	_ensure_input_action()
	_seed = randf() * 10.0
	_base_y = sprite.position.y
	collision_layer = 0
	collision_mask = 2          # слой "player"
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt.visible = false
	var tex := light.texture
	if tex:
		light.texture_scale = 140.0 / float(tex.get_width())   # радиус света ~70 px


# Действие "interact" (клавиша E). Можно перенести в Project Settings -> Input Map.
static func _ensure_input_action() -> void:
	if InputMap.has_action("interact"):
		return
	InputMap.add_action("interact")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	InputMap.action_add_event("interact", key)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	sprite.position.y = _base_y + sin(t * bob_speed + _seed) * bob_height
	light.energy = 0.75 + sin(t * 3.1 + _seed) * 0.08


func _unhandled_input(event: InputEvent) -> void:
	if _player_inside and not _reader_open and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_open()


func _open() -> void:
	if image == null:
		return
	_reader_open = true
	prompt.visible = false
	var reader: Node = ReaderScript.new()
	reader.image = image
	reader.closed.connect(_on_reader_closed)
	get_tree().current_scene.add_child(reader)


func _on_reader_closed() -> void:
	_reader_open = false
	prompt.visible = _player_inside


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player_inside = true
		prompt.visible = not _reader_open


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_player_inside = false
		prompt.visible = false
