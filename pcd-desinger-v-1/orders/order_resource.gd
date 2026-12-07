extends Resource
class_name OrderResource

@export var id: String
@export var title: String
@export_multiline var discription: String
@export var requirements: Array[OrderRequirement] = []
@export var reward_points: int
@export var reward_money: int
@export var is_tutorial: bool = false
@export var next_order_id: String = ""

var buyer_number: int
var buyer_name: String

func is_coplete(components: Array) -> bool:
	for r in requirements:
		if not r.is_met(components):
			return false
	return true
