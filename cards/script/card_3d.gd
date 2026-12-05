@tool
extends Area3D
class_name Card3D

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

enum Facing {FACEUP, FACEDOWN}
@export var facing: Facing = Facing.FACEUP

enum State {ONFIELD, INGRAVE, ONHAND, DRAG, ONPILE}
@export var state: State = State.ONFIELD

enum Side {ALLY, ENEMY, NEUTRAL}
@export var side = Side.ALLY

var is_dragged: bool = false

@onready var power_label: Label3D = $PowerLabel
@onready var age_label: Label3D = $AgeLabel

var y_pos_on_field: float = 0.0

func _ready() -> void:
	player = get_tree().get_nodes_in_group("Player")[0]


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	
	if facing == Facing.FACEUP:
		toggle_label(true)
		texture_holder.rotation_degrees.z = lerp(
			texture_holder.rotation_degrees.z, 0.0, 8 * delta)
	elif facing == Facing.FACEDOWN:
		toggle_label(false)
		texture_holder.rotation_degrees.z = lerp(
			texture_holder.rotation_degrees.z, 180.0, 8 * delta)
	
	if side == Side.ALLY:
		texture_holder.rotation_degrees.y = lerp(
			texture_holder.rotation_degrees.y, 0.0, 20 * delta)
		power_label.position.z = -0.9
		age_label.position.z = -0.8
	elif side == Side.ENEMY:
		texture_holder.rotation_degrees.y = lerp(
			texture_holder.rotation_degrees.y, 180.0, 20 * delta)
		power_label.position.z = 0.9
		age_label.position.z = 0.8
		
	if state == State.ONPILE:
		return
	
	if state == State.ONFIELD:
		position.y = lerp(position.y, y_pos_on_field, min(20.0 * delta, 1.0))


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


func flip():
	if facing == Facing.FACEUP:
		facing = Facing.FACEDOWN
		toggle_label(false)
		anim_player.play("jump")

	elif facing == Facing.FACEDOWN:
		facing = Facing.FACEUP
		toggle_label(true)
		anim_player.play("jump")


func switch_state(new_state: State):
	state = new_state
	update_follow_state()


func choose_side(new_side: Card3D.Side):
	side = new_side
	update_follow_side()


func switch_side():
	if side == Side.ALLY:
		side = Side.ENEMY
	elif side == Side.ENEMY:
		side = Side.ALLY

func update_follow_state():
	if state == State.DRAG:
		is_dragged = true

func update_follow_side():
	if side == Side.ALLY:
		pass



func _on_mouse_entered() -> void:
	player.card_is_hover = self
	player.hud.set_preview_info(data)

func _on_mouse_exited() -> void:
	player.card_is_hover = null
