extends Node
class_name Player

@export var id: int
@export var player_name: String

@export var drag_height: float = 0.5
@export var follow_speed: float = 40.0
var is_dragging_card: bool = false
var dragged_card: Card3D = null
var drag_plane: Plane = Plane(Vector3.UP, 0.5)

var card_is_hover: Card3D = null
var card_is_focus: Card3D = null

var zone_is_hover: Zone = null
var zone_is_focus: Zone = null

@onready var hud: HUD = $CanvasLayer

@onready var game: Game = $".."

@export var side = Card3D.Side.P1

func _ready() -> void:
	drag_plane = Plane(Vector3.UP, drag_height)
	hud.player = self
	
	var auth_id := multiplayer.get_unique_id()
	player_name = Globals.Players.get(auth_id, "Người Moi")
	
	if not multiplayer.is_server():
		side = Card3D.Side.P2


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if is_dragging_card and dragged_card:
				if dragged_card.zone_target:
					dragged_card.set_to_zone(dragged_card.zone_target)
				else:
					dragged_card.set_to_zone(game.field_zone)
				game.update_cards_height(dragged_card)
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
				
			if card_is_hover and is_dragging_card:
				card_is_hover.switch_side()
			
			if zone_is_hover and not is_dragging_card:
				hud.toggle_field_zone_options(true)
				zone_is_focus = zone_is_hover
			
			if not zone_is_hover:
				hud.toggle_field_zone_options(false)
				zone_is_focus = null
				
		elif event.button_index == MOUSE_BUTTON_LEFT:
			hud.toggle_field_card_options(false)
			hud.toggle_field_zone_options(false)
			card_is_focus = null
			zone_is_focus = null
			hud.clear()
			
			if card_is_hover:
				claim_card(card_is_hover)
				dragged_card = card_is_hover
				is_dragging_card = true
				
				var old_state = card_is_hover.state
				if old_state == Card3D.State.ONPILE:
					card_is_hover.side = side
				card_is_hover.switch_state(Card3D.State.DRAG)
					
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			hud.chat_input.show()
			hud.chat_input.grab_focus()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_handle_drag_card(delta)
	
	if check_preview_able():
		hud.toggle_preview_card(true)
	else:
		hud.toggle_preview_card(false)


# Called locally by player.gd the instant the player clicks a card:
func claim_card(card: Card3D) -> void:
	request_card_authority.rpc_id(1, card.name)


# 1. Any player -> Host (ID 1)
@rpc("any_peer", "call_local", "reliable")
func request_card_authority(card_name: String) -> void:
	if not multiplayer.is_server():
		return

	var requester_id := multiplayer.get_remote_sender_id()
	if requester_id == 0:
		requester_id = multiplayer.get_unique_id() # Host is 1, never 0!
	set_card_authority.rpc(card_name, requester_id)


# 2. Host -> Both Screens: Transfer ownership so the clicker's Synchronizer broadcasts
@rpc("authority", "call_local", "reliable")
func set_card_authority(card_name: String, new_owner_id: int) -> void:
	if new_owner_id <= 0:
		push_error("Blocked invalid authority ID: " + str(new_owner_id))
		return
		
	var card := Globals.find_card_by_name(card_name)
	if card == null:
		return

	# Setting authority on Card3D automatically updates its child MultiplayerSynchronizer
	card.set_multiplayer_authority(new_owner_id)


func check_preview_able() -> bool:
	if !card_is_hover or is_dragging_card:
		return false
		
	
	if card_is_hover.state == Card3D.State.ONPILE:
		return false
	
	if card_is_hover.facing == card_is_hover.Facing.FACEDOWN \
	and card_is_hover.side != side:
		return false
	
	if hud.view_face_down.button_pressed == false\
		and card_is_hover.facing == card_is_hover.Facing.FACEDOWN:
		return false
		
	return true
	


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


#func set_message(val: String = ""):
	#if val == "":
		#message.show()
	#
	#await get_tree().create_timer(2).timeout
	#message.hide()


func _on_flip_button_pressed() -> void:
	if card_is_focus:
		claim_card(card_is_focus)
		card_is_focus.flip.rpc()
		hud.toggle_field_card_options(false)


func _on_down_form_button_pressed() -> void:
	pass # Replace with function body.


func _on_up_form_button_pressed() -> void:
	pass # Replace with function body.


func _on_neutral_button_pressed() -> void:
	if card_is_focus:
		card_is_focus.choose_side(card_is_focus.Side.NEUTRAL)
		hud.toggle_field_card_options(false)


func _on_view_face_down_pressed() -> void:
	pass # Replace with function body.


func _on_flip_zone_button_pressed() -> void:
	zone_is_focus.flip()
	hud.toggle_field_zone_options(false)


func _on_shuffle_zone_button_pressed() -> void:
	zone_is_focus.shuffle()
	hud.toggle_field_zone_options(false)


func _on_menu_button_pressed() -> void:
	get_tree().change_scene_to_file("res://system/main_menu.tscn")


func _on_spawn_button_pressed() -> void:
	hud.results_box.show()
