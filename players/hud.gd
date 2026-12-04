extends CanvasLayer
class_name HUD

@onready var card_field_option: HBoxContainer = $CardFieldOption

# Preview Card
@onready var preview_image: TextureRect = $CardPreview/PreviewImage
@onready var preview_text: RichTextLabel = $CardPreview/Panel/PreviewText


var player: Player


func _ready() -> void:
	pass


func toggle_field_card_options(val: bool):
	if val:
		card_field_option.show()
		var camera: Camera3D = get_viewport().get_camera_3d()
		if not camera:
			return

		var mouse_pos: Vector2 = get_viewport().get_mouse_position()
		card_field_option.position = mouse_pos
		card_field_option.position.x = card_field_option.position.x + 10
	else:
		card_field_option.hide()
