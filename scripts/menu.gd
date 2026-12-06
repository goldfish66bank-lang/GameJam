extends Control
## Главное меню: анимированный фон (плавное перетекание кадров),
## кнопки «Играть / Обучение / Выход» и панель с обучением.

const GAME_SCENE := "res://scenes/main.tscn"
const FRAME_COUNT := 9
const FRAME_PATH := "res://textures/menu/menu_%02d.png"
## Сколько секунд длится переход от одного кадра к следующему.
## Больше значение -> анимация медленнее и мягче.
const FRAME_TIME := 0.32

const TUTORIAL_TEXT := """[center][font_size=30][color=#e8c872]ОБУЧЕНИЕ[/color][/font_size][/center]

[color=#e8c872]СЮЖЕТ:[/color]
	В 1716 году отряд Ивана Бухгольца заложил крепость у слияния Иртыша и Оми. Место казалось идеальным, но земля не желала принимать чужаков. Валы оседали за ночь, колья исчезали в грунте, а под речным дном будто слышалось чьё-то дыхание.

Местные старейшины называли это место Сырой Матерью — древней силой, что не ведает ни добра, ни зла. Она принимает всё, что отдаёт ей человек, но никогда не берёт даром.

Годы шли, Омск рос, а вместе с ним под землёй накапливалось забытое: безымянные могилы, замурованные тайны и те, о ком предпочли молчать.

Так под городом появились катакомбы — место, где земля хранит всё, что люди хотели навсегда похоронить.

[color=#e8c872]Управление[/color]
  [b]W A S D[/b] или [b]стрелки[/b] — движение
  [b]Shift[/b] — бег (тратит выносливость)
  [b]Пробел[/b] — перекат (короткая неуязвимость)
  [b]ЛКМ[/b] или [b]J[/b] — удар мечом
  [b]E[/b] — прочитать свиток (подойди к нему вплотную)

[color=#e8c872]Выносливость[/color]
  Бег, перекат и удар тратят зелёную полосу. Когда она пуста, бегать нельзя — дай ей восстановиться.

[color=#e8c872]Здоровье[/color]
  Красная полоса в левом верхнем углу. Если она закончится, ты погибнешь и начнёшь уровень заново.

[color=#e8c872]Свитки[/color]
  В катакомбах лежат свитки. Подойди, нажми E — откроется запись о враге. Пока читаешь, игра стоит на паузе.

[color=#e8c872]Советы[/color]
  • Лови момент: ударил — отступи или откатись, не стой на месте.
  • Перекат даёт неуязвимость в начале движения — используй его против сильных ударов.
  • В катакомбах бродят утопленники, крысы и костяные ползуны. В глубине ждёт босс — его полоса здоровья появится, когда он заметит тебя.

"""

@onready var bg_a: TextureRect = $Backdrop/FrameA
@onready var bg_b: TextureRect = $Backdrop/FrameB
@onready var menu_box: VBoxContainer = $MenuBox
@onready var play_button: Button = $MenuBox/PlayButton
@onready var tutorial_button: Button = $MenuBox/TutorialButton
@onready var quit_button: Button = $MenuBox/QuitButton
@onready var tutorial_panel: PanelContainer = $TutorialPanel
@onready var tutorial_text: RichTextLabel = $TutorialPanel/Margin/VBox/TutorialText
@onready var back_button: Button = $TutorialPanel/Margin/VBox/BackButton

var _frames: Array[Texture2D] = []
var _index: int = 0
var _t: float = 0.0


func _ready() -> void:
	for i in FRAME_COUNT:
		var tex := load(FRAME_PATH % i) as Texture2D
		if tex:
			_frames.append(tex)

	if _frames.size() >= 2:
		bg_a.texture = _frames[0]
		bg_b.texture = _frames[1]
		bg_b.modulate.a = 0.0
	elif _frames.size() == 1:
		bg_a.texture = _frames[0]

	for b: Button in [play_button, tutorial_button, quit_button, back_button]:
		_style_button(b)

	tutorial_text.bbcode_enabled = true
	tutorial_text.text = TUTORIAL_TEXT
	tutorial_panel.add_theme_stylebox_override("panel", _make_style(
		Color(0.05, 0.04, 0.08, 0.92), Color(0.55, 0.42, 0.2), 2))
	tutorial_panel.visible = false

	play_button.pressed.connect(_on_play)
	tutorial_button.pressed.connect(_show_tutorial.bind(true))
	back_button.pressed.connect(_show_tutorial.bind(false))
	quit_button.pressed.connect(func(): get_tree().quit())

	# В браузере выход из игры не имеет смысла.
	quit_button.visible = not OS.has_feature("web")

	play_button.grab_focus()


func _process(delta: float) -> void:
	if _frames.size() < 2:
		return
	_t += delta
	while _t >= FRAME_TIME:
		# Переход завершён: верхний кадр становится нижним, берём следующий.
		_t -= FRAME_TIME
		_index = (_index + 1) % _frames.size()
		bg_a.texture = _frames[_index]
		bg_b.texture = _frames[(_index + 1) % _frames.size()]
	# smoothstep: переход мягко начинается и мягко заканчивается
	bg_b.modulate.a = smoothstep(0.0, 1.0, _t / FRAME_TIME)


func _unhandled_input(event: InputEvent) -> void:
	if tutorial_panel.visible and event.is_action_pressed("ui_cancel"):
		_show_tutorial(false)
		get_viewport().set_input_as_handled()


func _on_play() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _show_tutorial(open: bool) -> void:
	tutorial_panel.visible = open
	menu_box.visible = not open
	if open:
		back_button.grab_focus()
	else:
		tutorial_button.grab_focus()


# ---------------------------------------------------------------- оформление

func _make_style(fill: Color, border: Color, border_w: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(2)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _style_button(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.5))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.9, 0.5))
	b.add_theme_stylebox_override("normal", _make_style(Color(0.06, 0.05, 0.1, 0.75), Color(0.4, 0.3, 0.18)))
	b.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.1, 0.06, 0.9), Color(0.95, 0.65, 0.25), 2))
	b.add_theme_stylebox_override("focus", _make_style(Color(0.18, 0.1, 0.06, 0.9), Color(0.95, 0.65, 0.25), 2))
	b.add_theme_stylebox_override("pressed", _make_style(Color(0.3, 0.14, 0.06, 0.95), Color(1.0, 0.8, 0.4), 2))
