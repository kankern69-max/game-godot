extends Node

signal order_activated(order: OrderResource)
signal order_completed(order: OrderResource)
signal orders_changed

var all_orders: Dictionary = {
	"tutorial_1": preload("res://orders/order_types/tutorial_1.tres"),
	"tutorial_2": preload("res://orders/order_types/tutorial_2.tres"),
	"and_gate": preload("res://orders/order_types/and_gate.tres"),
}
var unlocked_orders: Array[OrderResource] = []

const MAX_ORDERS: int = 10
const MIN_ORDERS: int = 1
const SPAWN_INTERVAL: float = 8.0
const BUYERS: Array[String] = ["Mentor", "person 1", "person 2", "person 3"]
var generated_orders: Array[OrderResource] = []

var active_order: OrderResource

func _ready():
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.timeout.connect(_check_orders)
	add_child(timer)
	timer.start()
	
	var spawn_timer := Timer.new()
	spawn_timer.wait_time = SPAWN_INTERVAL
	spawn_timer.timeout.connect(generate_order)
	add_child(spawn_timer)
	spawn_timer.start()

	start_tutorial.call_deferred()

func start_tutorial() -> void:
	if active_order != null or not generated_orders.is_empty():
		return
	var tut1: OrderResource = all_orders["tutorial_1"].duplicate()
	tut1.buyer_number = 0
	tut1.buyer_name = "Mentor"
	generated_orders.append(tut1)
	orders_changed.emit()
	activate(tut1)

func unlock_order(order_id: String) -> void:
	var order: OrderResource = all_orders.get(order_id, null)
	if order == null or unlocked_orders.has(order):
		return
	unlocked_orders.append(order)
	generate_order()

func activate(order: OrderResource) -> void:
	if active_order != null or not generated_orders.has(order):
		return
	
	active_order = order
	order_activated.emit(order)

func _check_orders() -> void:
	if active_order == null:
		return
	if Global.current_view != Global.ViewMode.PCB:
		return
	var comps := get_tree().get_nodes_in_group("circuit_components")
	if not active_order.is_coplete(comps):
		return
	if not _pcb_matches_schematic():
		return
	_complete(active_order)

func _pcb_matches_schematic() -> bool:
	if CircuitSolver.schematic_pin_nets.is_empty():
		return false
	for comp in CircuitSolver.schematic_pin_nets.keys():
		if not is_instance_valid(comp) or comp.is_queued_for_deletion():
			continue
		var sch_nets: Array = CircuitSolver.schematic_pin_nets[comp]
		var pcb_nets: Array = CircuitSolver.last_pin_nets.get(comp, [])
		if pcb_nets.size() < sch_nets.size():
			return false
		for other_comp in CircuitSolver.schematic_pin_nets.keys():
			if not is_instance_valid(other_comp) or other_comp.is_queued_for_deletion():
				continue
			var other_sch: Array = CircuitSolver.schematic_pin_nets[other_comp]
			var other_pcb: Array = CircuitSolver.last_pin_nets.get(other_comp, [])
			for i in sch_nets.size():
				if sch_nets[i] < 0:
					continue
				for j in other_sch.size():
					if sch_nets[i] == other_sch[j]:
						if pcb_nets[i] < 0 or pcb_nets[i] != other_pcb[j]:
							return false
	return true

func _complete(order: OrderResource) -> void:
	Global.money += order.reward_money
	Global.reaserch_points += order.reward_points
	var next_id := order.next_order_id
	generated_orders.erase(order)
	active_order = null
	order_completed.emit(order)
	orders_changed.emit()

	if next_id != "" and all_orders.has(next_id):
		var next_tut: OrderResource = all_orders[next_id].duplicate()
		next_tut.buyer_number = 0
		next_tut.buyer_name = "Mentor"
		generated_orders.append(next_tut)
		orders_changed.emit()
		activate(next_tut)
	elif order.is_tutorial:
		unlock_order("and_gate")
	else:
		generate_order()

func generate_order() -> void:
	if generated_orders.size() >= MAX_ORDERS or unlocked_orders.is_empty():
		return
	var order: OrderResource = unlocked_orders.pick_random().duplicate()
	order.buyer_number = randi_range(1, BUYERS.size() - 1)
	order.buyer_name = BUYERS[order.buyer_number]
	generated_orders.append(order)
	orders_changed.emit()
