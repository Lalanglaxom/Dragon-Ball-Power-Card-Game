extends CanvasLayer
class_name HUD

#region Constants & Preloads
const CHAT_BOX = preload("uid://bkbm581jmpsx8")
const MAX_MESSAGES := 12
#endregion

#region Node References
# Field & Zone Context Menus
@onready var card_field_option: HBoxContainer = $CardFieldOption
@onready var zone_option: HBoxContainer = $ZoneOption

# Preview Card
@onready var card_preview: VBoxContainer = $CardPreview
@onready var preview_image: TextureRect = $CardPreview/PreviewImage
@onready var desc_text: RichTextLabel = $CardPreview/Panel/DescText
@onready var race_text: RichTextLabel = $CardPreview/Panel2/RaceText
@onready var view_face_down: CheckButton = $ViewFaceDown

# Card Search & Summon
@onready var results_box: VBoxContainer = $"../ResultsVBox"
@onready var search_input: LineEdit = $"../ResultsVBox/SearchInput"

# Chat
@onready var chat_zone: VBoxContainer = $ChatZone
@onready var chat_input: LineEdit = $ChatZone/ChatInput
#endregion

#region State Variables
var player: Player
var _current_preview_data: CardData = null
var _card_buttons: Array[Dictionary] = []
#endregion


#region Lifecycle
func _ready() -> void:
	desc_text.bbcode_enabled = true
	race_text.bbcode_enabled = true

	chat_input.hide()
	for child in chat_zone.get_children():
		if child is LineEdit:
			continue
		child.queue_free()

	chat_input.text_submitted.connect(_on_chat_submitted)

	# Initialize Card Search Buttons
	_build_card_search_buttons()
	search_input.text_changed.connect(_on_search_text_changed)
	search_input.text_submitted.connect(_on_search_submitted)

func clear():
	#results_box.hide()
	chat_input.hide()
	card_field_option.hide()
	zone_option.hide()
#endregion


#region Card Search & Summon
func _build_card_search_buttons() -> void:
	var file := FileAccess.open(Globals.CARDS_DATABASE, FileAccess.READ)
	if file == null:
		push_error("Failed to open cards database: " + Globals.CARDS_DATABASE)
		return

	var parsed = JSON.parse_string(file.get_as_text())
	file.close()

	if not (parsed is Array):
		push_error("Invalid JSON format in " + Globals.CARDS_DATABASE)
		return

	for entry in parsed:
		var raw_path: String = entry if entry is String else str(entry.get("path", ""))
		if raw_path.is_empty():
			continue

		var rel_path := raw_path.trim_prefix(Globals.CARDS_ROOT)

		var display_name := ""
		if entry is Dictionary and entry.has("name"):
			display_name = str(entry["name"])
		else:
			display_name = rel_path.get_file().get_basename().capitalize()

		var btn := Button.new()
		btn.text = display_name
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.visible = false
		btn.pressed.connect(_on_card_choice_pressed.bind(rel_path))
		results_box.add_child(btn)

		_card_buttons.append({
			"button": btn,
			"search_key": display_name.to_lower()
		})


func _on_search_text_changed(query: String) -> void:
	var clean_query := query.strip_edges().to_lower()

	if clean_query.is_empty():
		for item in _card_buttons:
			item["button"].visible = false
		return

	for item in _card_buttons:
		item["button"].visible = clean_query in item["search_key"]


func _on_search_submitted(_text: String) -> void:
	for item in _card_buttons:
		var btn: Button = item["button"]
		if btn.visible:
			btn.pressed.emit()
			return


func _on_card_choice_pressed(rel_path: String) -> void:
	search_input.clear()
	search_input.release_focus()
	_on_search_text_changed("")
	request_summon_card.rpc_id(1, rel_path)


@rpc("any_peer", "call_local", "reliable")
func request_summon_card(rel_path: String) -> void:
	if not multiplayer.is_server():
		return

	var requester_id := multiplayer.get_remote_sender_id()
	if requester_id == 0:
		requester_id = 1

	spawn_summoned_card.rpc(rel_path, requester_id)


@rpc("authority", "call_local", "reliable")
func spawn_summoned_card(rel_path: String, owner_peer_id: int) -> void:
	var card_res := load(Globals.CARDS_ROOT + rel_path) as CardData
	if card_res == null:
		push_warning("Could not load CardData at: " + Globals.CARDS_ROOT + rel_path)
		return

	# Calls your playground's existing spawn helper so _next_card_uid stays synced
	var game_root := player.game
	if game_root != null and game_root.has_method("spawn_card_from_data"):
		var card_node: Card3D = game_root.spawn_card_from_data(card_res, -1, Card3D.Facing.FACEUP)
		if card_node != null:
			card_node.set_multiplayer_authority(owner_peer_id)
#endregion


#region Chat
func _on_chat_submitted(new_text: String) -> void:
	if not new_text.strip_edges().is_empty():
		add_chat_content.rpc(player.player_name, new_text)
	chat_input.hide()
	chat_input.clear()
	chat_input.release_focus()


@rpc("any_peer", "call_local", "reliable", 2)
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
	
	# Count only ChatBox messages (ignore chat_input)
	var messages: Array[ChatBox] = []
	for child in chat_zone.get_children():
		if child is ChatBox:
			messages.append(child)

	# Remove oldest messages from the top if over the limit
	while messages.size() > MAX_MESSAGES:
		var oldest: ChatBox = messages.pop_front()
		chat_zone.remove_child(oldest)
		oldest.queue_free()
#endregion


#region Card Preview & Formatting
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
#endregion


#region Field & Zone Options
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
#endregion
