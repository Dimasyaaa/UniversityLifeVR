extends StaticBody3D
## Одна дверь кампуса. При отсутствии настоящей локации ведёт в общую TestRoom.

const Player = preload("res://scripts/player/player.gd")

enum AccessRule { ALWAYS, EXAM_TIME }
const EXAM_START_MINUTES: int = 16 * 60
const TEST_LOCATION: StringName = &"test_room"

@export var display_name: String = "Локация"
@export var target_location: StringName = &""
@export var target_spawn: StringName = &"Spawn_Default"
@export var return_spawn: StringName = &""
@export var access_rule: AccessRule = AccessRule.ALWAYS

var _transition_requested: bool = false


func _enter_tree() -> void:
	SceneManager.transition_failed.connect(_on_transition_failed)


func _exit_tree() -> void:
	SceneManager.transition_failed.disconnect(_on_transition_failed)


func _ready() -> void:
	var sign: Label3D = get_node_or_null("Sign") as Label3D
	if is_instance_valid(sign):
		sign.text = display_name


func is_access_allowed() -> bool:
	if target_location == &"":
		return false
	if access_rule == AccessRule.EXAM_TIME:
		return TimeManager.get_total_minutes() >= EXAM_START_MINUTES
	return true


func interact() -> void:
	var campus: Node3D = SceneManager.get_current_location()
	var player: Player = _get_player()
	if not is_instance_valid(campus) or not campus.is_ancestor_of(self):
		return
	if not is_instance_valid(player) or not player.is_movement_enabled():
		return
	if SceneManager.is_transitioning() or SaveManager.is_loading():
		return
	# Допуск проверяем на каждом нажатии, до любого запроса SceneManager.
	if not is_access_allowed():
		if access_rule == AccessRule.EXAM_TIME:
			_notify("Экзамен", "Начало экзамена в 16:00.")
		else:
			_notify("Кампус", "Локация пока не настроена.")
		return
	if not campus.get_node_or_null(NodePath(String(return_spawn))) is Marker3D:
		_notify("Кампус", "Нет точки возврата.")
		return
	var destination: StringName = target_location if SceneManager.has_location(target_location) else TEST_LOCATION
	var spawn: StringName = target_spawn if destination != TEST_LOCATION else &"Spawn_Default"
	var context: Dictionary = {
		"source_location": SceneManager.get_current_location_id(),
		"source_door": StringName(name),
		"destination_id": target_location,
		"display_name": display_name,
		"return_spawn": return_spawn,
	}
	_transition_requested = SceneManager.change_location(destination, spawn, context)
	if not _transition_requested:
		_notify("Кампус", "Переход недоступен.")


func _get_player() -> Player:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera is XRCamera3D:
		return null
	return camera.get_parent().get_parent() as Player


func _on_transition_failed(_location_id: StringName, _reason: String) -> void:
	if _transition_requested and is_node_ready():
		_transition_requested = false
		_notify("Кампус", "Переход не выполнен.")


func _notify(heading: String, message: String) -> void:
	var main: Node = get_tree().current_scene
	if not is_instance_valid(main):
		return
	var notifications: Node = main.get_node_or_null("Notifications")
	if is_instance_valid(notifications):
		notifications.call("show_message", heading, message)
