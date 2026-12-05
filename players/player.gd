extends Node
class_name Player

@export var id: int

@export var drag_height: float = 0.5
@export var follow_speed: float = 40.0
var is_dragging_card: bool = false
var dragged_card: Card3D = null
var drag_plane: Plane = Plane(Vector3.UP, 0.5)

var card_is_hover: Card3D = null
var card_is_focus: Card3D = null

@onready var hud: HUD = $CanvasLayer


func _ready() -> void:
	drag_plane = Plane(Vector3.UP, drag_height)
	hud.player = self


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if is_dragging_card and dragged_card:
				dragged_card.switch_state(Card3D.State.ONFIELD)
				dragged_card = null
				is_dragging_card = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if card_is_hover and not is_dragging_card:
				hud.toggle_field_card_options(true)
				card_is_focus = card_is_hover
			
			if not card_is_hover:
				hud.toggle_field_card_options(false)
				card_is_focus = null
		
		elif event.button_index == MOUSE_BUTTON_LEFT:
			hud.toggle_field_card_options(false)
			card_is_focus = null
			
			if card_is_hover:
				dragged_card = card_is_hover
				is_dragging_card = true


func _process(delta: float) -> void:
	_handle_drag_card(delta)
	
	if card_is_hover and not is_dragging_card:
		hud.toggle_preview_card(true)
	else:
		hud.toggle_preview_card(false)
		

func _handle_drag_card(delta: float):
	if not is_dragging_card or not dragged_card:
		return

	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera:
		return

	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(mouse_pos)

	var target_pos: Variant = drag_plane.intersects_ray(ray_origin, ray_dir)
	if target_pos != null:
		dragged_card.global_position = dragged_card.global_position.lerp(target_pos, follow_speed * delta)


#func set_player_group(index: int):
	#add_to_group("p" + str(index))
#
#
#func update_player_card() -> void:
	#for card in hand_cards:
		#player_piles.set_card_pile(card, player_piles.Piles.hand_pile)
		#change_parent(card)
#
	#for card in grave_cards:
		#player_piles.set_card_pile(card, player_piles.Piles.grave_pile)
#
#
#func change_parent(card: CardUI) -> void:
	#var temp_card = card
	#card.get_parent().remove_child(card)
	#player_piles.add_child(card)


func _on_flip_button_pressed() -> void:
	if card_is_focus:
		card_is_focus.flip()
		hud.toggle_field_card_options(false)


func _on_switch_button_pressed() -> void:
	if card_is_focus:
		card_is_focus.switch_side()
		hud.toggle_field_card_options(false)


func _on_down_form_button_pressed() -> void:
	pass # Replace with function body.


func _on_up_form_button_pressed() -> void:
	pass # Replace with function body.
