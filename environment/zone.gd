extends Area3D
class_name Zone

enum ZoneType {GRAVE, PILE, FIELD}
@export var zone_type: ZoneType = ZoneType.PILE

var is_ray_pointing: bool = true
@onready var outline: Sprite3D = $Outline


func on_ray_enter() -> void:
	if zone_type == ZoneType.FIELD:
		return
	
	is_ray_pointing = true
	outline.show()

func on_ray_exit() -> void:
	is_ray_pointing = false
	outline.hide()
