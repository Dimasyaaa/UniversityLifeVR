extends PanelContainer
## Показывает один вопрос и принимает первый ответ до истечения времени.

signal answered(correct: bool)
signal finished

const ANSWER_SECONDS := 15.0
const FEEDBACK_SECONDS := 1.25
const CORRECT_COLOR := Color(0.65, 0.72, 0.61)
const INCORRECT_COLOR := Color(0.78, 0.63, 0.59)

@onready var _question: Label = $Content/Question
@onready var _status: Label = $Content/Status
@onready var _buttons: Array[Button] = [$Content/Answer1, $Content/Answer2, $Content/Answer3]
@onready var _timer: Timer = $AnswerTimer

var _correct_index: int
var _accepting_answer := false


func _ready() -> void:
	for index in _buttons.size():
		_buttons[index].pressed.connect(submit_answer.bind(index))
	_timer.timeout.connect(submit_answer.bind(-1))
	set_process(false)


func show_question(question: Dictionary) -> void:
	_question.text = question["prompt"]
	_correct_index = question["correct"]
	for index in _buttons.size():
		_buttons[index].text = "%d. %s" % [index + 1, question["answers"][index]]
		_buttons[index].remove_theme_stylebox_override(&"disabled")
		_buttons[index].remove_theme_color_override(&"font_disabled_color")
		_buttons[index].disabled = false
	_accepting_answer = true
	_timer.start(ANSWER_SECONDS)
	_update_countdown()
	set_process(true)


func submit_answer(index: int) -> void:
	if not _accepting_answer:
		return
	_accepting_answer = false
	_timer.stop()
	set_process(false)
	for button in _buttons:
		button.disabled = true
	var correct := index == _correct_index
	if index >= 0:
		var selected := _buttons[index]
		var style := selected.get_theme_stylebox(&"disabled").duplicate() as StyleBoxFlat
		style.bg_color = CORRECT_COLOR if correct else INCORRECT_COLOR
		selected.add_theme_stylebox_override(&"disabled", style)
		selected.add_theme_color_override(&"font_disabled_color", selected.get_theme_color(&"font_color"))
	if correct:
		_status.text = "Верно"
	elif index < 0:
		_status.text = "Время вышло"
	else:
		_status.text = "Ответ неверный"
	answered.emit(correct)
	await get_tree().create_timer(FEEDBACK_SECONDS).timeout
	finished.emit()


func _process(_delta: float) -> void:
	_update_countdown()


func _update_countdown() -> void:
	_status.text = "Осталось %d сек." % ceili(_timer.time_left)
