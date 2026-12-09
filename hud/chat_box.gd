extends HBoxContainer
class_name ChatBox

@onready var chat_name: Label = $Name
@onready var content: Label = $Content


func _ready() -> void:
	content.autowrap_mode = TextServer.AUTOWRAP_WORD
