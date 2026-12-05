extends Area3D
class_name Card3D

var player: Player

@export var data : CardData
@onready var front: Sprite3D = $CardTexture/Front
@onready var back: Sprite3D = $CardTexture/Back
@onready var texture_holder: Node3D = $CardTexture

@onready var anim_player: AnimationPlayer = $AnimationPlayer

enum Status {DEAD, ALIVE, OUTGAME}
@export var status: Status = Status.OUTGAME

enum Facing {FACEUP, FACEDOWN}
@export var facing: Facing = Facing.FACEUP

enum State {ONFIELD, ONHAND, DRAG, FLIPPING}
@export var state: State = State.ONFIELD

enum Side {ALLY, ENEMY, NEUTRAL}
@export var side = Side.ALLY

var is_dragged: bool = false

@onready var power_label: Label3D = $PowerLabel
@onready var age_label: Label3D = $AgeLabel


func _ready() -> void:
	player = get_tree().get_nodes_in_group("Player")[0]


func _process(delta: float) -> void:
	if state == State.ONFIELD:
		position.y = lerp(position.y, 0.0, 20 * delta)
	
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
	
	if facing == Facing.FACEUP:
		texture_holder.rotation_degrees.z = lerp(
			texture_holder.rotation_degrees.z, 0.0, 8 * delta)
	elif facing == Facing.FACEDOWN:
		texture_holder.rotation_degrees.z = lerp(
			texture_holder.rotation_degrees.z, 180.0, 8 * delta)


func init(data: CardData):
	self.data = data
	front.texture = data.preview_texture
	if data.power == 9999999:
		power_label.text = "∞"


func add_age(val: int):
	data.age += val


func flip():
	if state == State.FLIPPING:
		return
		
	if facing == Facing.FACEUP:
		facing = Facing.FACEDOWN
		power_label.hide()
		age_label.hide()
		anim_player.play("jump")

	elif facing == Facing.FACEDOWN:
		facing = Facing.FACEUP
		power_label.show()
		age_label.show()
		anim_player.play("jump")


func switch_state(new_state: State):
	state = new_state
	update_follow_state()

func switch_side():
	if side == Side.ALLY:
		side = Side.ENEMY
	else:
		side = Side.ALLY
		
	update_follow_side()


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
