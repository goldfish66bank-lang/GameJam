extends CanvasLayer
## Окно чтения свитка: затемнение + изображение на весь экран.
## Ставит игру на паузу, пока открыто. Закрывается по E, Esc, Пробелу или клику.

signal closed

var image: Texture2D

var _opened_at_msec: int = 0
var _closing: bool = false
var _root: Control


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS   # работаем, пока игра на паузе
	get_tree().paused = true
	_opened_at_msec = Time.get_ticks_msec()

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var pic := TextureRect.new()
	pic.texture = image
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# поля вокруг картинки; снизу место под подсказку
	pic.anchor_right = 1.0
	pic.anchor_bottom = 1.0
	pic.offset_left = 40.0
	pic.offset_right = -40.0
	pic.offset_top = 24.0
	pic.offset_bottom = -52.0
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(pic)

	var hint := Label.new()
	hint.text = "E / Esc — закрыть"
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.85, 0.78, 0.6))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -40.0
	hint.offset_bottom = -12.0
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(hint)

	# плавное появление (твин работает и на паузе)
	_root.modulate.a = 0.0
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_root, "modulate:a", 1.0, 0.18)


func _input(event: InputEvent) -> void:
	if _closing:
		return
	# небольшая задержка, чтобы то же нажатие E, что открыло свиток, его не закрыло
	if Time.get_ticks_msec() - _opened_at_msec < 200:
		get_viewport().set_input_as_handled()
		return
	var should_close: bool = event.is_action_pressed("interact") \
		or event.is_action_pressed("ui_cancel") \
		or event.is_action_pressed("ui_accept")
	if event is InputEventMouseButton:
		should_close = should_close or (event as InputEventMouseButton).pressed
	if should_close:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	_closing = true
	get_tree().paused = false
	closed.emit()
	queue_free()
