extends CardData
class_name BattlerData 

@export var power : int
@export var age : int = 2
@export var upFormCard: BattlerData
@export var downFormCard: BattlerData

func activate_skill():
	print("Use Skill")


func activate_passive():
	print("Use Passive")
