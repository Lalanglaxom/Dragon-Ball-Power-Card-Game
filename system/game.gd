extends Node3D
class_name Game


@onready var cards_holder: Node3D = $CardsHolder
@onready var draw_pile_pos: Node3D = $PilePos/DrawPilePos
@onready var player_grave: Node3D = $PilePos/PlayerGrave
@onready var opponent_grave: Node3D = $PilePos/OpponentGrave
@onready var special_pos: Node3D = $PilePos/SpecialPos

const CARDS_DATABASE := "res://cards/cards_database.json"
const PILE_CARD_STEP := 0.005 # Thin vertical offset per stacked card in the deck
const CARD_3D = preload("uid://bktr32a4r1ojo")

var draw_pile: Array[Card3D] = []

func _ready() -> void:
	update_cards_field_height(null)
	generate_drawpile()

func generate_drawpile() -> void:
	# 1. Read and parse cards_database.json
	var file := FileAccess.open(CARDS_DATABASE, FileAccess.READ)
	if file == null:
		push_error("Failed to open cards database: " + CARDS_DATABASE)
		return

	var parsed = JSON.parse_string(file.get_as_text())
	file.close()

	if not (parsed is Array):
		push_error("Invalid JSON format in " + CARDS_DATABASE)
		return

	# 2. Filter out special cards (is_special == true)
	var valid_entries: Array = []
	for entry in parsed:
		#if entry is Dictionary and not bool(entry.get("is_special", false)):
		valid_entries.append(entry)

	# 3. Shuffle the deck
	valid_entries.shuffle()

	# 4. Instantiate Card3D nodes at draw_pile_pos
	draw_pile.clear()
	for i in valid_entries.size():
		var entry: Dictionary = valid_entries[i]
		var card_res : CardData = load(entry["path"]) as CardData
		if card_res == null:
			push_warning("Could not load CardData at: " + str(entry["path"]))
			continue
			
		var card_node := CARD_3D.instantiate() as Card3D
		cards_holder.add_child(card_node)
		card_node.state = card_node.State.ONPILE
		card_node.facing = card_node.Facing.FACEDOWN
		card_node.data = card_res
		
		# Position at draw_pile_pos with a tiny vertical stack step and face-down rotation
		card_node.global_position = draw_pile_pos.global_position + Vector3(0.0, i * PILE_CARD_STEP, 0.0)

		draw_pile.append(card_node)


func update_cards_field_height(card_on_top: Card3D = null) -> void:
	if card_on_top != null:
		cards_holder.move_child(card_on_top, -1)

	var step := 0
	for child in cards_holder.get_children():
		if child is Card3D:
			if child.state != child.State.ONFIELD:
				continue
				
			child.y_pos_on_field = 0.01 + (step * 0.005)
			step += 1
