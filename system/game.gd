extends Node3D
class_name Game


@onready var cards_holder: Node3D = $CardsHolder

@onready var draw_pile_zone: Zone = $CardsHolder/DrawPileZone
@onready var grave_zone: Zone = $CardsHolder/GraveZone
@onready var grave_zone_p2: Zone = $CardsHolder/GraveZoneP2
@onready var field_zone: Zone = $CardsHolder/FieldZone
@onready var win_zone_p_1: Zone = $CardsHolder/WinZoneP1
@onready var win_zone_p_2: Zone = $CardsHolder/WinZoneP2
@onready var shuffle_zone: Zone = $CardsHolder/ShuffleZone

const CARDS_DATABASE := "res://cards/cards_database.json"
const PILE_CARD_STEP := 0.005 # Thin vertical offset per stacked card in the deck
const CARD_3D = preload("uid://bktr32a4r1ojo")

@onready var camera_player: Camera3D = $CamHolder/CameraPlayer
@onready var camera_opp: Camera3D = $CamHolder/CameraOpp

var full_pile: Array[Card3D] = []

func _ready() -> void:
	# Only the Host reads JSON and shuffles!
	if multiplayer.is_server():
		generate_drawpile()
	else:
		camera_opp.current = true

func generate_drawpile() -> void:
	var file := FileAccess.open(CARDS_DATABASE, FileAccess.READ)
	if file == null:
		push_error("Failed to open cards database: " + CARDS_DATABASE)
		return

	var parsed = JSON.parse_string(file.get_as_text())
	file.close()

	if not (parsed is Array):
		push_error("Invalid JSON format in " + CARDS_DATABASE)
		return

	var valid_entries: Array = []
	for entry in parsed:
		valid_entries.append(entry)

	# 1. Host shuffles ONCE
	valid_entries.shuffle()

	# 2. Collect just the file paths into an Array[String] (strings can be sent over RPC!)
	var shuffled_paths: Array[String] = []
	for i in valid_entries.size():
		shuffled_paths.append(str(valid_entries[i]["path"]))

	# 3. Tell BOTH Host and Client ("call_local") to build the exact same deck from those paths
	spawn_draw_pile.rpc(shuffled_paths)


@rpc("authority", "call_local", "reliable")
func spawn_draw_pile(card_paths: Array[String]) -> void:
	full_pile.clear()

	for i in card_paths.size():
		var card_res: CardData = load(card_paths[i]) as CardData
		if card_res == null:
			push_warning("Could not load CardData at: " + card_paths[i])
			continue

		var card_node := CARD_3D.instantiate() as Card3D
		draw_pile_zone.add_child(card_node)
		card_node.name = card_res.resource_path.get_file().get_basename()
		card_node.zone_belong = draw_pile_zone
		card_node.state = card_node.State.ONPILE
		card_node.facing = card_node.Facing.FACEDOWN
		card_node.data = card_res
		if not multiplayer.is_server():
			card_node.side = Card3D.Side.P2
		
		card_node.on_state_changed.connect(set_card_new_state)
		card_node.global_position = draw_pile_zone.global_position + Vector3(0.0, i * PILE_CARD_STEP, 0.0)

		full_pile.append(card_node)
		Globals.full_pile = full_pile


func update_cards_height(card_on_top: Card3D = null) -> void:
	if card_on_top != null:
		var parent := card_on_top.get_parent()
		if parent in [field_zone, grave_zone, draw_pile_zone]:
			parent.move_child(card_on_top, -1)

	var step := 0
	for child in field_zone.get_children():
		if child is Card3D:
			if child.state != child.State.ONFIELD:
				continue
			child.y_pos_on_field = 0.01 + (step * 0.005)
			step += 1

	step = 0
	for child in draw_pile_zone.get_children():
		if child is Card3D:
			if child.state != child.State.ONPILE:
				continue
			child.y_pos_on_field = 0.01 + (step * 0.005)
			child.position = Vector3(0.0, child.y_pos_on_field, 0.0)
			step += 1
			
	step = 0
	for child in grave_zone.get_children():
		if child is Card3D:
			if child.state != child.State.INGRAVE:
				continue
			child.y_pos_on_field = 0.01 + (step * 0.005)
			child.position = Vector3(0.0, child.y_pos_on_field, 0.0)
			step += 1
	
	step = 0
	for child in grave_zone_p2.get_children():
		if child is Card3D:
			if child.state != child.State.INGRAVE:
				continue
			child.y_pos_on_field = 0.01 + (step * 0.005)
			child.position = Vector3(0.0, child.y_pos_on_field, 0.0)
			step += 1
			
	step = 0
	for child in win_zone_p_1.get_children():
		if child is Card3D:
			if child.state != child.State.INGRAVE:
				continue
			child.y_pos_on_field = 0.01 + (step * 0.005)
			child.position = Vector3(0.0, child.y_pos_on_field, 0.0)
			step += 1
	
	step = 0
	for child in win_zone_p_2.get_children():
		if child is Card3D:
			if child.state != child.State.INGRAVE:
				continue
			child.y_pos_on_field = 0.01 + (step * 0.005)
			child.position = Vector3(0.0, child.y_pos_on_field, 0.0)
			step += 1

			
	step = 0
	for child in shuffle_zone.get_children():
		if child is Card3D:
			if child.state != child.State.INGRAVE:
				continue
			child.y_pos_on_field = 0.01 + (step * 0.005)
			child.position = Vector3(0.0, child.y_pos_on_field, 0.0)
			step += 1


func set_card_new_state(card: Card3D, state: Card3D.State):
	update_cards_height(card)


# Called by Card3D when dropped:
func broadcast_card_zone(card_name: String, zone_path: NodePath) -> void:
	request_card_zone.rpc_id(1, card_name, zone_path)


# 1. Any player -> Host (ID 1)
@rpc("any_peer", "call_local", "reliable")
func request_card_zone(card_name: String, zone_path: NodePath) -> void:
	if not multiplayer.is_server():
		return

	var sender_id := multiplayer.get_remote_sender_id()
	apply_card_zone.rpc(sender_id, card_name, zone_path)


# 2. Host -> Both Screens (skips the sender who already reparented locally)
@rpc("authority", "call_local", "reliable")
func apply_card_zone(sender_id: int, card_name: String, zone_path: NodePath) -> void:
	if multiplayer.get_unique_id() == sender_id:
		return

	var card := Globals.find_card_by_name(card_name)
	var target_zone := get_tree().root.get_node_or_null(zone_path) as Zone
	if card == null or target_zone == null:
		push_warning("Zone sync missing card or zone: " + card_name + " -> " + str(zone_path))
		return

	card.apply_zone(target_zone)


# --- ZONE SHUFFLE SYNC ---
func broadcast_zone_shuffle(zone_path: NodePath, ordered_names: Array[String]) -> void:
	request_zone_shuffle.rpc_id(1, zone_path, ordered_names)


@rpc("any_peer", "call_local", "reliable")
func request_zone_shuffle(zone_path: NodePath, ordered_names: Array[String]) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	apply_zone_shuffle.rpc(sender_id, zone_path, ordered_names)


@rpc("authority", "call_local", "reliable")
func apply_zone_shuffle(sender_id: int, zone_path: NodePath, ordered_names: Array[String]) -> void:
	if multiplayer.get_unique_id() == sender_id:
		return
	var zone := get_tree().root.get_node_or_null(zone_path) as Zone
	if zone:
		zone.apply_card_order(ordered_names)


# --- ZONE FLIP SYNC ---
func broadcast_zone_flip(zone_path: NodePath, target_facing: int) -> void:
	request_zone_flip.rpc_id(1, zone_path, target_facing)


@rpc("any_peer", "call_local", "reliable")
func request_zone_flip(zone_path: NodePath, target_facing: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	apply_zone_flip.rpc(sender_id, zone_path, target_facing)


@rpc("authority", "call_local", "reliable")
func apply_zone_flip(sender_id: int, zone_path: NodePath, target_facing: int) -> void:
	if multiplayer.get_unique_id() == sender_id:
		return
	var zone := get_tree().root.get_node_or_null(zone_path) as Zone
	if zone:
		zone.apply_zone_flip(target_facing)
