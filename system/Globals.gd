extends Node

var Players: Dictionary = {} # Format: { peer_id (int): player_name (String) }
var full_pile :Array[Card3D] = []
var expected_players = 2

const CARDS_DATABASE := "res://cards/cards_database.json"
const CARDS_ROOT := "res://cards/"

func find_card_by_name(card_name: String) -> Card3D:
	for card in full_pile:
		if is_instance_valid(card) and card.name == card_name:
			return card
	return null
