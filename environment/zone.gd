@tool
extends Area3D
class_name Zone

enum ZoneType {GRAVE, PILE, FIELD}
@export var zone_type: ZoneType = ZoneType.PILE
var mat: ShaderMaterial

@export var zone_color: Color = Color.WHITE:
	set(value):
		zone_color = value
		if is_node_ready():
			_set_color()

var is_ray_pointing: bool = true
@onready var outline: Sprite3D = $Outline

var player: Player

func _ready() -> void:
	_set_color()
	if Engine.is_editor_hint():
		return
	
	player = get_tree().get_nodes_in_group("Player")[0]
	outline.hide()


func _set_color():
	if not mat:
		mat = outline.material_override as ShaderMaterial
		mat = mat.duplicate()
		outline.material_override = mat
	
	mat.set_shader_parameter("line_color", zone_color)


func on_ray_enter() -> void:
	if zone_type == ZoneType.FIELD:
		return
		
	is_ray_pointing = true
	outline.show()

func on_ray_exit() -> void:
	is_ray_pointing = false
	outline.hide()


func get_cards() -> Array[Card3D]:
	var cards: Array[Card3D] = []
	for child in get_children():
		if child is Card3D:
			cards.append(child)
	return cards


func shuffle() -> void:
	if zone_type == ZoneType.FIELD:
		return

	if get_cards().size() <= 1:
		return

	var shuffle_seed := randi()
	shuffle_with_seed(shuffle_seed)

	var game := get_tree().current_scene
	if game and game.has_method("broadcast_zone_shuffle"):
		game.broadcast_zone_shuffle(get_path(), shuffle_seed)


func shuffle_with_seed(shuffle_seed: int) -> void:
	var cards := get_cards()
	if cards.size() <= 1:
		return

	# Sort by node name first so Host and Client start from the exact same order
	cards.sort_custom(func(a: Card3D, b: Card3D) -> bool: return a.name < b.name)

	var rng := RandomNumberGenerator.new()
	rng.seed = shuffle_seed
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := cards[i]
		cards[i] = cards[j]
		cards[j] = tmp

	var ordered_names: Array[String] = []
	for c in cards:
		ordered_names.append(c.name)

	apply_card_order(ordered_names)


func apply_card_order(ordered_names: Array[String]) -> void:
	for i in ordered_names.size():
		var card := get_node_or_null(ordered_names[i]) as Card3D
		if card == null:
			continue

		card.facing = Card3D.Facing.FACEDOWN
		move_child(card, i)

	# Recalculate stack heights ONCE after all cards are reordered
	var game := get_tree().current_scene
	if game and game.has_method("update_cards_height"):
		game.update_cards_height()


func flip() -> void:
	if zone_type == ZoneType.PILE:
		return

	var cards := get_cards()
	if cards.is_empty():
		return

	# Decide target facing from the top card so the whole pile flips uniformly
	var top_card : Card3D = cards.back()
	var target_facing := Card3D.Facing.FACEDOWN if top_card.facing == Card3D.Facing.FACEUP else Card3D.Facing.FACEUP

	apply_zone_flip(target_facing)

	var game := get_tree().current_scene
	if game and game.has_method("broadcast_zone_flip"):
		game.broadcast_zone_flip(get_path(), target_facing)


func apply_zone_flip(target_facing: int) -> void:
	for card in get_cards():
		if card.facing != target_facing:
			card.flip()


func _on_mouse_entered() -> void:
	player.zone_is_hover = self


func _on_mouse_exited() -> void:
	player.zone_is_hover = null
