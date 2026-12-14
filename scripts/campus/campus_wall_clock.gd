extends Node3D
## Настенные часы отображают то же игровое время, что и наручные.

@onready var _hour_hand: Node3D = $HourHand
@onready var _minute_hand: Node3D = $MinuteHand


func _ready() -> void:
	TimeManager.time_changed.connect(_on_time_changed)
	_on_time_changed(TimeManager.get_total_minutes())


func _on_time_changed(total_minutes: int) -> void:
	_hour_hand.rotation.z = -TAU * float(total_minutes % 720) / 720.0
	_minute_hand.rotation.z = -TAU * float(total_minutes % 60) / 60.0
