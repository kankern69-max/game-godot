extends Node2D

const dotDistance: int = 8
const boardSize: Vector2i = Vector2i(640, 400)
const boardOffset: Vector2 = Vector2((1920 - 640) * 0.5, (1080 - 400) * 0.5)
const halfStep: float = dotDistance * 0.5

@export var component_scene: PackedScene = preload("res://components/component_base.tscn")

var placing: bool = false
var erasing: bool = false
var multimeter_active: bool = false
var ghost: Base_component = null
var pcb_occupied: Dictionary = {}
var sch_occupied: Dictionary = {}
var occupied: Dictionary:
	get:
		return sch_occupied if Global.current_view == Global.ViewMode.SCHEMATIC else pcb_occupied
var placed_components: Array[Base_component] = []
var current_rotation_steps: int = 0

var selected_component: Base_component = null
var dragging_component: bool = false
var drag_has_moved: bool = false
var drag_start_mouse: Vector2 = Vector2.ZERO
var drag_origin_pos: Vector2 = Vector2.ZERO
var drag_origin_cell: Vector2i = Vector2i.ZERO
var drag_old_cells: Array[Vector2i] = []


func _ready() -> void:
	add_to_group("components_manager")
	Global.toolChanged.connect(_on_tool_changed)
	Global.view_mode_changed.connect(func(_is_sch): queue_redraw())


func _on_tool_changed(toolName: String) -> void:
	erasing = toolName == "ERASE"
	multimeter_active = toolName == "MULTIMETER"
	if toolName == "PLACE" and Global.selected_component:
		select_component(null)
		_start_placing()
	else:
		_cancel_placing()
	queue_redraw()


func select_component(comp: Base_component) -> void:
	if selected_component == comp:
		queue_redraw()
		return
	selected_component = comp
	if is_instance_valid(selected_component):
		get_tree().call_group("cables_manager", "clear_selected_cable")
	queue_redraw()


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
		elif is_instance_valid(selected_component):
			_rotate_placed_component(selected_component)
		else:
			var hovered := _find_component_at(get_global_mouse_position())
			if is_instance_valid(hovered):
				_rotate_placed_component(hovered)
		return

	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_DELETE or event.keycode == KEY_BACKSPACE):
		if is_instance_valid(selected_component) and not placing:
			var to_remove := selected_component
			select_component(null)
			remove_component(to_remove)
			if erasing:
				Global.toolChanged.emit("FREE")
			return

	if placing:
		if event is InputEventMouseMotion:
			_update_ghost_position()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				_try_place()
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				Global.selected_component = null
				Global.toolChanged.emit("FREE")
				get_viewport().set_input_as_handled()
		return

	if erasing:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mousePos = to_local(get_global_mouse_position())
			_erase_component_at(mousePos)
		return

	if multimeter_active:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var global_mouse := get_global_mouse_position()
		if event.pressed:
			var hit := _find_component_at(global_mouse)
			if is_instance_valid(hit):
				select_component(hit)
				_begin_dragging_component(hit, to_local(global_mouse))
			else:
				select_component(null)
		elif dragging_component:
			_finish_dragging_component()

	elif event is InputEventMouseMotion and dragging_component and is_instance_valid(selected_component):
		var local_mouse := to_local(get_global_mouse_position())
		if not drag_has_moved and local_mouse.distance_to(drag_start_mouse) >= 4.0:
			drag_has_moved = true
		if drag_has_moved:
			var pinSize := _get_footprint(selected_component)
			var snapped := _snap_to_grid(local_mouse, pinSize)
			var target_cell := _to_cell(snapped)
			if _cell_free(target_cell, pinSize):
				selected_component.position = snapped
				queue_redraw()


func _begin_dragging_component(comp: Base_component, local_mouse: Vector2) -> void:
	dragging_component = true
	drag_has_moved = false
	drag_start_mouse = local_mouse
	drag_origin_pos = comp.position
	drag_origin_cell = _to_cell(comp.position)
	drag_old_cells.clear()
	for cell in occupied.keys().duplicate():
		if occupied[cell] == comp:
			drag_old_cells.append(cell)
			occupied.erase(cell)


func _finish_dragging_component() -> void:
	dragging_component = false
	if not is_instance_valid(selected_component):
		return

	if not drag_has_moved:
		for cell in drag_old_cells:
			occupied[cell] = selected_component
		if selected_component.has_method("toggle_state"):
			selected_component.toggle_state()
		queue_redraw()
		return

	var new_cell := _to_cell(selected_component.position)
	var fp := _get_footprint(selected_component)
	if _cell_free(new_cell, fp):
		_mark_occupied(new_cell, fp, selected_component)
		if Global.current_view == Global.ViewMode.SCHEMATIC:
			selected_component.sch_position = selected_component.position
		else:
			selected_component.pcb_position = selected_component.position
		Base_component.update_all_circuits.call_deferred(get_tree())
		get_tree().call_group("cables_manager", "queue_redraw")
	else:
		selected_component.position = drag_origin_pos
		for cell in drag_old_cells:
			occupied[cell] = selected_component
	queue_redraw()


func _find_component_at(global_pos: Vector2) -> Base_component:
	var local_pos := to_local(global_pos)
	var cell := _to_cell(local_pos)
	if occupied.has(cell) and is_instance_valid(occupied[cell]) and not occupied[cell].is_ghost:
		return occupied[cell]

	for i in range(placed_components.size() - 1, -1, -1):
		var comp := placed_components[i]
		if is_instance_valid(comp) and not comp.is_ghost and comp.contains_point(global_pos):
			return comp
	return null


func _draw() -> void:
	if not is_instance_valid(selected_component) or selected_component.is_queued_for_deletion() or selected_component.is_ghost:
		return

	var rect: Rect2 = selected_component.get_selection_rect_global()
	var local_rect := Rect2(to_local(rect.position), rect.size)
	var is_light_theme := Global.current_theme_name == "kicad_light" or Global.current_theme_name == "retro"
	var outline_color := Color(0.0, 0.0, 0.0, 0.9) if is_light_theme else Color(1.0, 1.0, 1.0, 0.9)
	var cam_zoom: float = maxf(get_viewport().get_canvas_transform().get_scale().x, 0.1)

	draw_rect(local_rect, Color(outline_color.r, outline_color.g, outline_color.b, 0.08), true)
	draw_rect(local_rect, outline_color, false, 1.0 / cam_zoom)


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
		if Global.current_view == Global.ViewMode.SCHEMATIC:
			comp.sch_rotation_steps = new_steps
		else:
			comp.pcb_rotation_steps = new_steps
		Base_component.update_all_circuits.call_deferred(get_tree())
		get_tree().call_group("cables_manager", "queue_redraw")
		queue_redraw()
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
	if _cell_free(cell, pinSize) and _can_afford(ghost.component_data):
		ghost.modulate = Color(1, 1, 1, 0.5)
	else:
		ghost.modulate = Color(1, 0.3, 0.3, 0.5)

func _try_place() -> void:
	if not is_instance_valid(ghost):
		return
		
	var cell = _to_cell(ghost.position)
	var pinSize = _get_footprint(ghost)
	if not _cell_free(cell, pinSize) or not _can_afford(ghost.component_data):
		return
	
	if Global.current_mode != Global.MODE.SANDBOX:
		Global.money -= _get_component_price(ghost.component_data)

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
	if comp == selected_component:
		selected_component = null
	if comp not in placed_components:
		return
	if Global.current_mode != Global.MODE.SANDBOX and comp.component_data:
		Global.money += _get_component_price(comp.component_data)
	for cell in occupied.keys().duplicate():
		if occupied[cell] == comp:
			occupied.erase(cell)
	placed_components.erase(comp)
	comp.queue_free()
	Global.componentPlaced.emit()
	Base_component.update_all_circuits.call_deferred(get_tree())
	get_tree().call_group("cables_manager", "queue_redraw")
	queue_redraw()

func _erase_component_at(pos: Vector2) -> void:
	var localPos = pos - boardOffset
	var clamped_x = clampf(localPos.x, 0, boardSize.x)
	var clamped_y = clampf(localPos.y, 0, boardSize.y)
	var cell := Vector2i(int(clamped_x / dotDistance), int(clamped_y / dotDistance))
	if occupied.has(cell):
		remove_component(occupied[cell])


func _snap_to_grid(pos: Vector2, _footprint: Vector2i) -> Vector2:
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

func _get_component_price(data: Component) -> float:
	if not data:
		return 0.0
	if "price" in data:
		return float(data.price)
	if "cost" in data:
		return float(data.cost)
	return 0.0

func _can_afford(data: Component) -> bool:
	if Global.current_mode == Global.MODE.SANDBOX:
		return true
	return Global.money >= _get_component_price(data)
