extends CanvasLayer
class_name HUD

@onready var card_field_option: HBoxContainer = $CardFieldOption

# Preview Card
@onready var card_preview: VBoxContainer = $CardPreview
@onready var preview_image: TextureRect = $CardPreview/PreviewImage
@onready var desc_text: RichTextLabel = $CardPreview/Panel/DescText
@onready var race_text: RichTextLabel = $CardPreview/Panel2/RaceText

@onready var view_face_down: CheckButton = $ViewFaceDown
var _current_preview_data: CardData = null

@onready var zone_option: HBoxContainer = $ZoneOption

@onready var chat_zone: VBoxContainer = $ChatZone
@onready var chat_input: LineEdit = $ChatZone/ChatInput
const CHAT_BOX = preload("uid://bkbm581jmpsx8")

var player: Player


func _ready() -> void:
	desc_text.bbcode_enabled = true
	race_text.bbcode_enabled = true
	
	chat_input.hide()
	for child in chat_zone.get_children():
		if child is LineEdit:
			continue
			
		child.queue_free()
		
	chat_input.text_submitted.connect(_on_chat_submitted)


func _on_chat_submitted(new_text: String) -> void:
	if not new_text.strip_edges().is_empty():
		add_chat_content.rpc(player.player_name, new_text)
	chat_input.hide()
	chat_input.clear()
	chat_input.release_focus()


@rpc("any_peer","call_local","reliable")
func add_chat_content(sender_name: String, content: String):
	var box = CHAT_BOX.instantiate() as ChatBox
	chat_zone.add_child(box)
	box.chat_name.text = sender_name + ":"
	box.content.text = content
	
	var sender_id := multiplayer.get_remote_sender_id()
	# When using "call_local", get_remote_sender_id() returns 0 for the local caller
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()

	# Peer ID 1 is always the Host/Server; anyone else is a Client
	if sender_id != 1:
		box.chat_name.label_settings = box.chat_name.label_settings.duplicate()
		box.chat_name.label_settings.font_color = Color.RED
	
	# Keep chat_input at the very bottom of chat_zone
	chat_zone.move_child(chat_input, -1)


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


func toggle_preview_card(val: bool):
	if val:
		card_preview.show()
	else:
		card_preview.hide()


func format_rich_text(raw_text: String) -> String:
	var result := raw_text

	# Sort keys longest-first so multi-word phrases (e.g. "Trung lập") replace before shorter words
	var keys := HoeUtils.KEYWORD_COLORS.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())

	for phrase in keys:
		if result.contains(phrase):
			var hex: String = HoeUtils.KEYWORD_COLORS[phrase].to_html(false)
			var colored := "[color=#%s]%s[/color]" % [hex, phrase]
			result = result.replace(phrase, colored)

	return result


func set_preview_info(data: CardData) -> void:
	if data == null or data == _current_preview_data:
		return

	_current_preview_data = data
	preview_image.texture = data.preview_texture
	desc_text.text = format_rich_text(str(data.desc))
	race_text.text = format_rich_text(str(data.race) + " - " + str(data.ki) + " - " + str(data.moral))


func toggle_field_zone_options(val: bool):
	if val:
		zone_option.show()
		var camera: Camera3D = get_viewport().get_camera_3d()
		if not camera:
			return

		var mouse_pos: Vector2 = get_viewport().get_mouse_position()
		zone_option.position = mouse_pos
		zone_option.position.x = zone_option.position.x + 10
	else:
		zone_option.hide()
