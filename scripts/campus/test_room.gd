extends Node3D
## Одна тестовая комната для всех ещё не подключённых модулей.

const Player = preload("res://scripts/player/player.gd")

@onready var _title: Label3D = $DestinationTitle
var _return_requested: bool = false


func _enter_tree() -> void:
	SceneManager.location_loaded.connect(_on_location_loaded)
	SceneManager.transition_failed.connect(_on_transition_failed)


func _exit_tree() -> void:
	SceneManager.location_loaded.disconnect(_on_location_loaded)
	SceneManager.transition_failed.disconnect(_on_transition_failed)


func _ready() -> void:
	if SceneManager.get_current_location() == self:
		_refresh_title()


func _on_location_loaded(_location_id: StringName) -> void:
	if SceneManager.get_current_location() == self:
		_refresh_title()


func _refresh_title() -> void:
	var context: Dictionary = SceneManager.get_location_context()
	_title.text = context.get("display_name", "Тестовая комната")


## VRGrab вызывает этот метод через физический ExitHandle.
func interact() -> void:
	if SceneManager.get_current_location() != self or SceneManager.is_transitioning() or SaveManager.is_loading():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera is XRCamera3D:
		return
	var player: Player = camera.get_parent().get_parent() as Player
	if not is_instance_valid(player) or not player.is_movement_enabled():
		return
	var context: Dictionary = SceneManager.get_location_context()
	var source: StringName = context.get("source_location", &"campus")
	var spawn: StringName = context.get("return_spawn", &"Spawn_Default")
	_return_requested = SceneManager.change_location(source, spawn)
	if not _return_requested:
		_notify("Возвращение недоступно.")


func _on_transition_failed(_location_id: StringName, _reason: String) -> void:
	if _return_requested and is_node_ready():
		_return_requested = false
		_notify("Не удалось вернуться.")


func _notify(message: String) -> void:
	var main: Node = get_tree().current_scene
	if not is_instance_valid(main):
		return
	var notifications: Node = main.get_node_or_null("Notifications")
	if is_instance_valid(notifications):
		notifications.call("show_message", "Кампус", message)
