extends Node

var Players: Array[int] = []
var full_pile :Array[Card3D] = []
var expected_players = 2

func find_card_by_name(card_name: String) -> Card3D:
	for card in full_pile:
		if is_instance_valid(card) and card.name == card_name:
			return card
	return null
