extends Node3D
## Кулер выдаёт один стакан воды за раз.

const CupScene = preload("res://scenes/locations/campus/campus_water_cup.tscn")
const Player = preload("res://scripts/player/player.gd")

var _cup: RigidBody3D
var _dispensing: bool = false

@onready var _cup_spawn: Marker3D = $CupSpawn
@onready var _stream: MeshInstance3D = $WaterStream
@onready var _water_sound: AudioStreamPlayer3D = $WaterSound


func is_access_allowed() -> bool:
	var location: Node3D = SceneManager.get_current_location()
	if not is_instance_valid(location) or not location.is_ancestor_of(self):
		return false
	if SceneManager.is_transitioning() or SaveManager.is_loading() or _dispensing:
		return false
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera is XRCamera3D:
		return false
	var player: Player = camera.get_parent().get_parent() as Player
	return (
		is_instance_valid(player) and player.is_movement_enabled()
		and (not is_instance_valid(_cup) or not _cup.has_meta("grabbed_by"))
	)


func interact() -> void:
	if not is_access_allowed():
		return
	_dispensing = true
	_dispense.call_deferred()


func _dispense() -> void:
	if is_instance_valid(_cup):
		_cup.queue_free()
	_cup = CupScene.instantiate() as RigidBody3D
	add_child(_cup)
	_cup.global_transform = _cup_spawn.global_transform
	_stream.show()
	_water_sound.play()
	await get_tree().create_timer(0.65, false).timeout
	_water_sound.stop()
	if not is_instance_valid(_cup):
		_stream.hide()
		_dispensing = false
		return
	_stream.hide()
	_cup.call("fill")
	_dispensing = false
