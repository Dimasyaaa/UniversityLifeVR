extends StaticBody3D
## Синхронизирует озвучку преподавателя, слайды проектора и конспект на доске.

const Quiz = preload("res://scripts/lecture_hall/lecture_quiz.gd")
const KNOWLEDGE_PER_ANSWER := 2
const LECTURE_ENERGY_COST := 3
const ATTENTION_QUEST := &"lecture_attention"
const ATTENTION_PASS_EVENT := &"lecture_attention_passed"
const ATTENTION_MIN_CORRECT := 3

const LESSON: Array[Dictionary] = [
	{
		"title": "Какой квадрат светлее?",
		"example": "Код обоих квадратов — #808080",
		"board": "Одновременный контраст\nФон меняет восприятие\nЦвет квадратов одинаков",
		"demo": true,
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_01.wav"),
	},
	{
		"title": "Опыт Максвелла",
		"body": "1861 год\nТомас Саттон\nКлетчатая лента",
		"example": "Три проекции → цветное изображение",
		"board": "Снимки через фильтры\nКрасный, зелёный, синий\nСвет складывается",
		"illustration": "Ribbon",
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_02.wav"),
		"question": {
			"prompt": "Кто сфотографировал клетчатую ленту для опыта Максвелла?",
			"answers": ["Исаак Ньютон", "Томас Саттон", "Джеймс Клерк Максвелл"],
			"correct": 1,
		},
	},
	{
		"title": "Как экран создаёт цвет",
		"body": "R — красный\nG — зелёный\nB — синий",
		"example": "Красный + зелёный свет = жёлтый",
		"board": "Red · Green · Blue\nНа экране — субпиксели\nСвет складывается",
		"illustration": "Subpixels",
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_03.wav"),
		"question": {
			"prompt": "Какой цвет даёт красный свет, если добавить зелёный?",
			"answers": ["Белый", "Жёлтый", "Синий"],
			"correct": 1,
		},
	},
	{
		"title": "Где используют RGB?",
		"body": "Экраны и фотографии\nСайты и игры\nsRGB задаёт смысл кодов",
		"example": "1996 · HP и Microsoft предложили sRGB",
		"board": "RGB — модель цвета\nsRGB — стандарт RGB\n#808080 = (128, 128, 128)",
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_04.wav"),
	},
	{
		"title": "Зачем делить на 255?",
		"body": "C — исходный код канала\nc — значение от 0 до 1\nc = C / 255",
		"example": "128 / 255 ≈ 0,502",
		"board": "Шаг 1. Шкала 0–1\nC = 128 → c ≈ 0,502\nГотовим каналы к расчёту",
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_05.wav"),
	},
	{
		"title": "Относительная яркость",
		"body": "L = 0,2126 Rлин\n+ 0,7152 Gлин + 0,0722 Bлин\nКаналы уже в линейной шкале",
		"example": "Для серого #808080 яркость L ≈ 0,216",
		"board": "Шаг 2. Считаем яркость\n0 — чёрный, 1 — белый\nВклад зелёного больше",
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_06.wav"),
		"question": {
			"prompt": "Какой канал даёт самый большой вклад в относительную яркость?",
			"answers": ["Красный", "Синий", "Зелёный"],
			"correct": 2,
		},
	},
	{
		"title": "Как посчитать контраст?",
		"body": "K = (L₁ + 0,05) / (L₂ + 0,05)\nL₁ — яркость светлого цвета\nL₂ — яркость тёмного цвета",
		"example": "Чёрный и белый дают 21:1",
		"board": "Шаг 3. Контраст K\nОдинаковая яркость → 1:1\nЧёрный и белый → 21:1",
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_07.wav"),
		"question": {
			"prompt": "Какой коэффициент контраста у чёрного и белого?",
			"answers": ["1:1", "4,5:1", "21:1"],
			"correct": 2,
		},
	},
	{
		"title": "Зачем нужен WCAG?",
		"body": "Web Content Accessibility\nGuidelines\nРекомендации по доступности",
		"example": "WCAG 2.2 · обычный текст AA ≥ 4,5:1",
		"board": "Проверка текста на сайте\nСравниваем K с порогом\nОбычный текст: от 4,5:1",
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_08.wav"),
	},
	{
		"title": "Один текст, два фона",
		"example": "Обычный текст · порог AA 4,5:1",
		"board": "Текст #3B3B3B\n1,35:1 — не хватает\n8,33:1 — достаточно",
		"text_demo": true,
		"contrast_results": true,
		"narration": preload("res://scenes/locations/lecture_hall/audio/slide_09.wav"),
		"question": {
			"prompt": "Какой минимальный контраст нужен для обычного текста по WCAG AA?",
			"answers": ["4,5:1", "1:1", "3:1"],
			"correct": 0,
		},
	},
]

@export var seating_path: NodePath
@export var board_path: NodePath
@export var board_title_path: NodePath
@export var projection_path: NodePath
@export var quiz_screen_path: NodePath

@onready var _narration: AudioStreamPlayer3D = $Head/Mouth/Narration
@onready var _end_bell: AudioStreamPlayer3D = $EndBell
@onready var _arm: Node3D = $GestureArm
@onready var _head: Node3D = $Head

var _board: Label3D
var _board_title: Label3D
var _projection: Node3D
var _quiz_screen: XRToolsViewport2DIn3D
var _quiz: Quiz
var _topic_index: int = -1
var _gesture: Tween
var _correct_answers := 0
var _questions_shown := 0


func _ready() -> void:
	if seating_path.is_empty() or board_path.is_empty() or projection_path.is_empty() or quiz_screen_path.is_empty():
		return
	var seating: Node = get_node(seating_path)
	_board = get_node(board_path) as Label3D
	_board_title = get_node_or_null(board_title_path) as Label3D
	_projection = get_node(projection_path) as Node3D
	_quiz_screen = get_node(quiz_screen_path) as XRToolsViewport2DIn3D
	_quiz = _quiz_screen.get_scene_instance() as Quiz
	seating.seat_occupied.connect(_on_seat_occupied)
	_narration.finished.connect(_on_narration_finished)
	_quiz.answered.connect(_on_answered)
	_quiz.finished.connect(_on_quiz_finished)


func _on_seat_occupied(_chair: Node3D) -> void:
	if _topic_index < 0:
		QuestManager.give_quest(ATTENTION_QUEST)
		_advance_lesson()


func _on_narration_finished() -> void:
	var question: Dictionary = LESSON[_topic_index].get("question", {})
	if question.is_empty():
		_advance_lesson()
		return
	_questions_shown += 1
	var camera := get_viewport().get_camera_3d()
	if camera:
		var forward := -camera.global_basis.z
		forward.y = 0.0
		if forward.length_squared() < 0.001:
			forward = Vector3.FORWARD
		forward = forward.normalized()
		_quiz_screen.global_basis = Basis.looking_at(forward)
		_quiz_screen.global_position = camera.global_position + forward * 0.98 - Vector3.UP * 0.13
	_quiz_screen.show()
	_quiz_screen.enabled = true
	_quiz.show_question(question)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_instance_valid(_quiz_screen) or not _quiz_screen.visible:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var answer := int(event.physical_keycode) - KEY_1
	if answer >= 0 and answer < 3:
		get_viewport().set_input_as_handled()
		_quiz.submit_answer(answer)


func _on_answered(correct: bool) -> void:
	if correct:
		_correct_answers += 1
		GameStateManager.change_stat(&"knowledge", KNOWLEDGE_PER_ANSWER)


func _on_quiz_finished() -> void:
	_quiz_screen.enabled = false
	_quiz_screen.hide()
	_advance_lesson()


func _advance_lesson() -> void:
	if _topic_index >= LESSON.size():
		return
	_topic_index += 1
	if _topic_index == LESSON.size():
		GameStateManager.change_stat(&"energy", -LECTURE_ENERGY_COST)
		_projection.hide()
		if _board_title:
			_board_title.text = "ПЕРЕРЫВ"
		_board.text = "Верных ответов: %d из %d\nВыход через дверь" % [_correct_answers, _questions_shown]
		_end_bell.play()
		_rest_pose()
		if _correct_answers >= ATTENTION_MIN_CORRECT:
			QuestManager.notify_event(ATTENTION_PASS_EVENT)
		return
	var topic: Dictionary = LESSON[_topic_index]
	_show_topic(topic)
	_narration.stream = topic["narration"]
	_narration.play()
	_play_gesture()


func _show_topic(topic: Dictionary) -> void:
	var title: Label3D = _projection.get_node("Title")
	var body: Label3D = _projection.get_node("Body")
	var example: Label3D = _projection.get_node("Example/Text")
	var demo: Node3D = _projection.get_node("ColorDemo")
	var illustrations: Node3D = _projection.get_node("Illustrations")
	_board.text = topic["board"]
	title.text = topic["title"]
	body.text = topic.get("body", "")
	example.text = topic.get("example", "")
	example.get_parent().visible = not example.text.is_empty()
	var text_demo: bool = topic.get("text_demo", false)
	demo.visible = topic.get("demo", false) or text_demo
	demo.get_node("LeftSample").visible = not text_demo
	demo.get_node("RightSample").visible = not text_demo
	demo.get_node("LeftText").visible = text_demo
	demo.get_node("RightText").visible = text_demo
	var show_results: bool = topic.get("contrast_results", false)
	demo.get_node("LeftRatio").visible = show_results
	demo.get_node("RightRatio").visible = show_results
	body.visible = not demo.visible
	var illustration_name: String = topic.get("illustration", "")
	body.position.x = 0.0 if illustration_name.is_empty() else -1.04
	for illustration: Sprite3D in illustrations.get_children():
		illustration.visible = illustration.name == illustration_name


func _play_gesture() -> void:
	_rest_pose()
	_gesture = create_tween().set_trans(Tween.TRANS_SINE)
	_gesture.set_parallel(true)
	_gesture.tween_property(_arm, "rotation_degrees", Vector3(-46, 0, 26), 0.36)
	_gesture.tween_property(_head, "rotation_degrees:x", 6.0, 0.32)
	_gesture.chain().tween_interval(0.45)
	_gesture.chain().tween_property(_arm, "rotation_degrees", Vector3(-8, 0, 12), 0.45)
	_gesture.parallel().tween_property(_head, "rotation_degrees:x", 0.0, 0.38)


func _rest_pose() -> void:
	if _gesture != null and _gesture.is_running():
		_gesture.kill()
	_arm.rotation_degrees = Vector3(-8, 0, 12)
	_head.rotation_degrees.x = 0.0
