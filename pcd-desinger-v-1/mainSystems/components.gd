extends Node2D

const dotDistance: int = 8
const boardSize: Vector2i = Vector2i(640, 400)
const boardOffset: Vector2 = Vector2((1920 - 640) * 0.5, (1080 - 400) * 0.5)
const halfStep: float = dotDistance * 0.5

@export var component_scene: PackedScene = preload("res://components/component_base.tscn")

var placing: bool = false
var erasing: bool = false
var selecting: bool = false
var ghost: Base_component = null
var pcb_occupied: Dictionary = {}
var sch_occupied: Dictionary = {}
var occupied: Dictionary:
	get:
		return sch_occupied if Global.current_view == Global.ViewMode.SCHEMATIC else pcb_occupied
var placed_components: Array[Base_component] = []
var current_rotation_steps: int = 0


func _ready() -> void:
	Global.toolChanged.connect(_on_tool_changed)

func _on_tool_changed(toolName: String) -> void:
	erasing = toolName == "ERASE"
	selecting = toolName == "SELECT"
	if toolName == "PLACE" and Global.selected_component:
		_start_placing()
	else:
		_cancel_placing()

func _start_placing() -> void:
	_cancel_placing()
	ghost = component_scene.instantiate()
	ghost.component_data = Global.selected_component
	ghost.is_ghost = true
	ghost.rotation_steps = current_rotation_steps
	ghost.rotation = current_rotation_steps * (PI * 0.5)
	ghost.modulate.a = 0.5
	add_child(ghost)
	placing = true

func _cancel_placing() -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	placing = false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		if placing and is_instance_valid(ghost):
			current_rotation_steps = (current_rotation_steps + 1) % 4
			ghost.rotation_steps = current_rotation_steps
			ghost.rotation = current_rotation_steps * (PI * 0.5)
			_update_ghost_position()
		elif selecting:
			var mousePos = to_local(get_global_mouse_position())
			var cell = _to_cell(mousePos)
			if occupied.has(cell):
				_rotate_placed_component(occupied[cell])
		return

	if erasing:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mousePos = to_local(get_global_mouse_position())
			_erase_component_at(mousePos)
		return
	
	if not placing:
		return
	
	if event is InputEventMouseMotion:
		_update_ghost_position()
	
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_try_place()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			Global.selected_component = null
			Global.toolChanged.emit("FREE")

func _rotate_placed_component(comp: Base_component) -> void:
	if not is_instance_valid(comp):
		return
	
	var old_steps: int = comp.rotation_steps
	var new_steps: int = (old_steps + 1) % 4
	var origin_cell := _to_cell(comp.position)
	
	var old_cells: Array[Vector2i] = []
	for cell in occupied.keys().duplicate():
		if occupied[cell] == comp:
			old_cells.append(cell)
			occupied.erase(cell)
	
	comp.rotation_steps = new_steps
	var new_footprint := _get_footprint(comp)
	
	if _cell_free(origin_cell, new_footprint):
		comp.rotation = new_steps * (PI * 0.5)
		_mark_occupied(origin_cell, new_footprint, comp)
		Base_component.update_all_circuits.call_deferred(get_tree())
		get_tree().call_group("cables_manager", "queue_redraw")
	else:
		comp.rotation_steps = old_steps
		for cell in old_cells:
			occupied[cell] = comp

func _update_ghost_position() -> void:
	if not is_instance_valid(ghost):
		return
		
	var mousePos = to_local(get_global_mouse_position())
	var pinSize = _get_footprint(ghost)
	var gridPos = _snap_to_grid(mousePos, pinSize)
	ghost.position = gridPos
	var cell = _to_cell(gridPos)
	if _cell_free(cell, pinSize):
		ghost.modulate = Color(1, 1, 1, 0.5)
	else:
		ghost.modulate = Color(1, 0.3, 0.3, 0.5)

func _try_place() -> void:
	if not is_instance_valid(ghost):
		return
		
	var cell = _to_cell(ghost.position)
	var pinSize = _get_footprint(ghost)
	if not _cell_free(cell, pinSize):
		return
	
	var comp: Base_component = component_scene.instantiate()
	comp.component_data = Global.selected_component
	comp.position = ghost.position
	comp.rotation_steps = current_rotation_steps
	comp.rotation = current_rotation_steps * (PI * 0.5)
	
	self.add_child(comp)
	
	placed_components.append(comp)
	_mark_occupied(cell, _get_footprint(comp), comp)
	
	Global.componentPlaced.emit()
	Base_component.update_all_circuits.call_deferred(get_tree())
	get_tree().call_group("cables_manager", "queue_redraw")

func remove_component(comp: Base_component) -> void:
	if comp not in placed_components:
		return
	for cell in occupied.keys().duplicate():
		if occupied[cell] == comp:
			occupied.erase(cell)
	placed_components.erase(comp)
	comp.queue_free()
	Global.componentPlaced.emit()
	Base_component.update_all_circuits.call_deferred(get_tree())
	get_tree().call_group("cables_manager", "queue_redraw")

func _erase_component_at(pos: Vector2) -> void:
	var localPos = pos - boardOffset
	var clamped_x = clampf(localPos.x, 0, boardSize.x)
	var clamped_y = clampf(localPos.y, 0, boardSize.y)
	var cell := Vector2i(int(clamped_x / dotDistance), int(clamped_y / dotDistance))
	if occupied.has(cell):
		remove_component(occupied[cell])

func _snap_to_grid(pos: Vector2, footprint: Vector2i) -> Vector2:
	var localPos = pos - boardOffset
	var clamped_x = clampf(localPos.x, 0, boardSize.x)
	var clamped_y = clampf(localPos.y, 0, boardSize.y)
	var snapped_x = floor(clamped_x / dotDistance) * dotDistance + halfStep
	var snapped_y = floor(clamped_y / dotDistance) * dotDistance + halfStep - 0.5
	return boardOffset + Vector2(snapped_x, snapped_y)

func _to_cell(worldPos: Vector2) -> Vector2i:
	var localPos = worldPos - boardOffset
	return Vector2i(int(localPos.x / dotDistance), int(localPos.y / dotDistance))

func _footprint_cells(originCell: Vector2i, footprint: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []

	var cellSpan := Vector2i(
		max(1, int(ceil(float(footprint.x) / dotDistance))), 
		max(1, int(ceil(float(footprint.y) / dotDistance)))
	)
	for x in range(cellSpan.x):
		for y in range(cellSpan.y):
			cells.append(originCell + Vector2i(x, y))
	return cells

func _cell_free(originCell: Vector2i, footprint: Vector2i) -> bool:
	for cell in _footprint_cells(originCell, footprint):
		if occupied.has(cell):
			return false
	return true

func _mark_occupied(originCell: Vector2i, footprint: Vector2i, comp: Base_component) -> void:
	for cell in _footprint_cells(originCell, footprint):
		occupied[cell] = comp

func _get_footprint(node: Node) -> Vector2i:
	var fp := Vector2i.ONE
	if is_instance_valid(node) and node.has_method("get_pin_footprint"):
		fp = node.get_pin_footprint()
	elif is_instance_valid(node) and "component_data" in node and node.component_data:
		if "pin_footprint" in node.component_data and node.component_data.pin_footprint != Vector2i.ZERO:
			fp = node.component_data.pin_footprint
		elif "footprint" in node.component_data:
			fp = node.component_data.footprint
			
	var steps: int = node.get("rotation_steps") if "rotation_steps" in node else current_rotation_steps
	if steps % 2 == 1:
		return Vector2i(fp.y, fp.x)
	return fp
