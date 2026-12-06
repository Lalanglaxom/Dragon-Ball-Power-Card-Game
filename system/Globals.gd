extends Node

var Players: Array[int] = []
var full_pile :Array[Card3D] = []


func find_card_by_name(card_name: String) -> Card3D:
	for card in full_pile:
		if is_instance_valid(card) and card.name == card_name:
			return card
	return null
