@tool
extends Area3D
class_name Card3D


signal on_state_changed(card: Card3D)
signal on_card_flipped(card: Card3D)

var player: Player

@export var data: CardData:
	set(value):
		data = value
		if is_node_ready():
			init(data)

@onready var front: Sprite3D = $CardTexture/Front
@onready var back: Sprite3D = $CardTexture/Back
@onready var texture_holder: Node3D = $CardTexture


@onready var anim_player: AnimationPlayer = $AnimationPlayer
var flip_tween: Tween

enum Facing {FACEUP, FACEDOWN}
@export var facing: Facing = Facing.FACEUP

enum State {ONFIELD, INGRAVE, ONHAND, DRAG, ONPILE}
@export var state: State = State.ONFIELD

enum Side {P1, P2, NEUTRAL}
@export var side = Side.P1

@onready var power_label: Label3D = $PowerLabel
@onready var age_label: Label3D = $AgeLabel

@onready var zone_ray_cast: RayCast3D = $ZoneRayCast
var zone_belong: Zone = null
var zone_target: Zone = null
var y_pos_on_field: float = 0.0

var _drag_sync_timer: float = 0.0
var _last_sent_pos: Vector3 = Vector3.ZERO
const DRAG_SYNC_INTERVAL := 0.05 # 20 updates per second
var _drag_tween: Tween

func _ready() -> void:
	player = get_tree().get_nodes_in_group("Player")[0]


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var z_weight := clampf(8.0 * delta, 0.0, 1.0)
	if facing == Facing.FACEUP:
		toggle_label(true)
		texture_holder.rotation_degrees.z = clampf(
			lerp(texture_holder.rotation_degrees.z, 0.0, z_weight), 0.0, 180.0)
	elif facing == Facing.FACEDOWN:
		toggle_label(false)
		texture_holder.rotation_degrees.z = clampf(
			lerp(texture_holder.rotation_degrees.z, 180.0, z_weight), 0.0, 180.0)

	if state != State.ONPILE:
		var y_weight := clampf(20.0 * delta, 0.0, 1.0)
		if side == Side.P1:
			texture_holder.rotation_degrees.y = clampf(
				lerp(texture_holder.rotation_degrees.y, 0.0, y_weight), 0.0, 180.0)
			power_label.position.z = clampf(-0.9, -0.9, 0.9)
			age_label.position.z = clampf(-0.8, -0.8, 0.8)
		else:
			texture_holder.rotation_degrees.y = clampf(
				lerp(texture_holder.rotation_degrees.y, 180.0, y_weight), 0.0, 180.0)
			power_label.position.z = clampf(0.9, -0.9, 0.9)
			age_label.position.z = clampf(0.8, -0.8, 0.8)

	if state == State.ONFIELD:
		var pos_y_weight := clampf(20.0 * delta, 0.0, 1.0)
		position.y = clampf(
			lerp(position.y, y_pos_on_field, pos_y_weight), 0.0, maxf(y_pos_on_field, 0.01))


func _physics_process(delta: float) -> void:
	zone_ray_cast.force_raycast_update()
	if state == State.DRAG:
		if zone_ray_cast.is_colliding():
			var hit := zone_ray_cast.get_collider() as Zone
			zone_target = hit
			if zone_target:
				zone_target.on_ray_enter()
		else:
			if zone_target:
				zone_target.on_ray_exit()
				zone_target = null
				
	else:
		if zone_target:
			zone_target.on_ray_exit()
			zone_target = null
	
	if state == State.DRAG and is_multiplayer_authority():
		#_drag_sync_timer += delta
		#if _drag_sync_timer >= 0.05 and \
			#global_position.distance_squared_to(_last_sent_pos) > 0.01:
			#_drag_sync_timer = 0.0
			#_last_sent_pos = global_position
		sync_position_drag.rpc(global_position)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func sync_position_drag(target_pos: Vector3) -> void:
	global_position = target_pos


func init(new_data: CardData) -> void:
	if data == null:
		front.texture = null
		power_label.hide()
		age_label.hide()
		return
		
		
	front.texture = new_data.preview_texture
	var power_val = new_data.get("power")
	if power_val != null:
		power_label.show()
		if int(power_val) >= 9999999:
			power_label.text = "∞"
		else:
			power_label.text = str(power_val)
	else:
		power_label.hide()

	var age_val = new_data.get("age")
	if age_val != null:
		age_label.show()
		_set_age_label(age_val)
	else:
		age_label.hide()


func _format_power():
	pass


func _set_age_label(val: int) -> void:
	age_label.text = str(val)
	if val < 2:
		age_label.modulate = Color("#ff5658") # Red/pink
	else:
		age_label.modulate = Color("#7eff5e") # Lime green


func toggle_label(val: bool):
	if state == State.INGRAVE:
		power_label.hide()
		age_label.hide()
		return
	
	if data is FauxData or data is EffectData:
		power_label.hide()
		age_label.hide()
		return
	
	if val:
		if data is BattlerData:
			power_label.show()
			age_label.show()
		elif data is EnvData:
			age_label.hide()
		return
	
	power_label.hide()
	age_label.hide()


func add_age(val: int):
	data.age += val


@rpc("any_peer","call_local","reliable")
func flip() -> void:
	if facing == Facing.FACEUP:
		facing = Facing.FACEDOWN
		toggle_label(false)
	elif facing == Facing.FACEDOWN:
		facing = Facing.FACEUP
		toggle_label(true)
	
	on_card_flipped.emit(self)
	play_jump_tween()


func play_jump_tween() -> void:
	if flip_tween and flip_tween.is_valid():
		flip_tween.kill()

	var start_y := y_pos_on_field if state == State.ONFIELD else position.y
	var jump_height := 1.0 # Adjust height in 3D units

	flip_tween = create_tween()
	# Move up (decelerate at the peak)
	flip_tween.tween_property(self, "position:y", start_y + jump_height, 0.15)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Move back down (accelerate onto the table)
	flip_tween.tween_property(self, "position:y", start_y, 0.55)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func switch_state(new_state: State):
	state = new_state
	on_state_changed.emit(self)
	update_follow_state()


func choose_side(new_side: Card3D.Side):
	side = new_side
	update_follow_side()


func switch_side():
	if side == Side.P1:
		side = Side.P2
	elif side == Side.P2:
		side = Side.P1

func update_follow_state():
	if state == State.ONFIELD:
		pass


func update_follow_side():
	if side == Side.P1:
		pass


func set_to_zone(zone: Zone) -> void:
	if not is_multiplayer_authority():
		return
	if zone == null:
		return

	# 1. Reparent locally right now
	apply_zone(zone)

	# 2. Send the reparent through Playground (which never changes node path!)
	var game := get_tree().current_scene
	if game and game.has_method("broadcast_card_zone"):
		game.broadcast_card_zone(name, zone.get_path())


func apply_zone(zone: Zone) -> void:
	zone_belong = zone

	if get_parent() != zone:
		reparent(zone)

	match zone_belong.zone_type:
		Zone.ZoneType.GRAVE:
			switch_state(State.INGRAVE)
		Zone.ZoneType.PILE:
			switch_state(State.ONPILE)
		Zone.ZoneType.FIELD:
			switch_state(State.ONFIELD)

	var game := get_tree().current_scene
	if game and game.has_method("update_cards_height"):
		game.update_cards_height(self)
	

func _on_mouse_entered() -> void:
	player.card_is_hover = self
	player.hud.set_preview_info(data)

func _on_mouse_exited() -> void:
	player.card_is_hover = null
