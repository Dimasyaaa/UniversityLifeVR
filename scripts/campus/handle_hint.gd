extends StaticBody3D
## Подсветка доступной ручки при приближении тела общего VR-игрока.

const Player = preload("res://scripts/player/player.gd")

@export var handle_mesh_path: NodePath
@export var highlight_color: Color = Color(0.94, 0.83, 0.58)
@export_range(0.5, 2.0, 0.1) var proximity_distance: float = 1.3

@onready var _mesh: MeshInstance3D = get_node(handle_mesh_path) as MeshInstance3D
var _original_override: Material
var _highlight_material: StandardMaterial3D
var _target: Node
var _highlighted: bool = false


func _ready() -> void:
	_target = get_parent()
	while is_instance_valid(_target) and not _target.has_method("interact"):
		_target = _target.get_parent()
	_original_override = _mesh.material_override
	var base: StandardMaterial3D = _mesh.get_active_material(0) as StandardMaterial3D
	if base == null:
		set_physics_process(false)
		return
	# Копия только для этой ручки: остальные металлические детали не меняются.
	_highlight_material = base.duplicate() as StandardMaterial3D
	_highlight_material.albedo_color = base.albedo_color.lerp(highlight_color, 0.55)
	_highlight_material.emission_enabled = true
	_highlight_material.emission = highlight_color
	_highlight_material.emission_energy_multiplier = 0.65


func _physics_process(_delta: float) -> void:
	var location: Node3D = SceneManager.get_current_location()
	if not is_instance_valid(location) or not location.is_ancestor_of(self) or SceneManager.is_transitioning() or SaveManager.is_loading():
		_set_highlight(false)
		return
	if not is_instance_valid(_target) or (_target.has_method("is_access_allowed") and not _target.call("is_access_allowed")):
		_set_highlight(false)
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera is XRCamera3D:
		_set_highlight(false)
		return
	var player: Player = camera.get_parent().get_parent() as Player
	if not is_instance_valid(player) or not player.is_movement_enabled():
		_set_highlight(false)
		return
	# Капсула общего игрока учитывает горизонтальное смещение головы в XR.
	var body_offset: Vector3 = to_local(player.body_collision.global_position)
	var distance: float = Vector2(body_offset.x, body_offset.z).length()
	var limit: float = proximity_distance + (0.1 if _highlighted else 0.0)
	# Не подсвечиваем ручку через стену с обратной стороны.
	_set_highlight(body_offset.z >= 0.0 and absf(body_offset.y) < 1.5 and distance <= limit)


func _set_highlight(enabled: bool) -> void:
	if _highlighted == enabled:
		return
	_highlighted = enabled
	_mesh.material_override = _highlight_material if enabled else _original_override
