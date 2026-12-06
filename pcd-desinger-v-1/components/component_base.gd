extends Node2D
class_name Base_component

@onready var sprite: Sprite2D = $Sprite2D
const atlas := preload("res://components/component_atlas.tres")
@export var component_data: Component
var voltage: float = 0.0
var current: float = 0.0
var stored_voltage: float = 0.0
var stored_current: float = 0.0
var power: float = 0.0
var is_powered: bool = false
var connected_components: Array[Base_component] = []
var is_closed: bool = true
var _is_being_held: bool = false
var is_burnt: bool = false
var _glow_overlay: Sprite2D = null
var is_ghost: bool = false
var rotation_steps: int = 0
const TOUCH_RADIUS: float = 6.0 

var pcb_position: Vector2
var pcb_rotation_steps: int = 0
var sch_position: Vector2
var sch_rotation_steps: int = 0
var _designator_label: Label = null

func _ready():
	if not component_data:
		push_error("No component_data assigned to %s" % name)
		return
	
	pcb_position = position
	pcb_rotation_steps = rotation_steps
	sch_position = position
	sch_rotation_steps = rotation_steps
	
	_setup_glow_overlay()
	_setup_designator_label()
	Global.view_mode_changed.connect(_on_view_mode_changed)
	_apply_view_transform(Global.current_view == Global.ViewMode.SCHEMATIC)
	
	if component_data.component_type == Component.type.switch:
		var s_type = component_data.get("switch_type") if "switch_type" in component_data else "Toggle"
		if s_type == "PushButton":
			is_closed = false
	
	update_visuals()
	if not is_ghost:
		add_to_group("circuit_components")
		update_all_circuits.call_deferred(get_tree())

func _setup_glow_overlay() -> void:
	if not component_data or not ("color" in component_data):
		return
	_glow_overlay = Sprite2D.new()
	_glow_overlay.name = "GlowOverlay"
	var glow_texture = atlas.duplicate()
	var top_height = max(1.0, floor(component_data.footprint.y * 0.5))
	glow_texture.region = Rect2(component_data.atlas_coords, Vector2(component_data.footprint.x, top_height))
	_glow_overlay.texture = glow_texture
	_glow_overlay.centered = false
	_glow_overlay.offset = - Vector2(component_data.pin_offset)
	_glow_overlay.visible = false
	add_child(_glow_overlay)

func burn_out() -> void:
	is_burnt = true
	is_powered = false
	update_visuals()

func _input(event: InputEvent) -> void:
	if _is_being_held and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			handle_switch_release()
			update_all_circuits(get_tree())

func handle_switch_press() -> void:
	if not component_data or component_data.component_type != Component.type.switch:
		return

	var s_type = component_data.get("switch_type") if "switch_type" in component_data else "Toggle"
	
	if s_type == "PushButton":
		is_closed = true
		_is_being_held = true
	else:
		is_closed = not is_closed
		
	update_visuals()
	update_all_circuits(get_tree())

func handle_switch_release() -> void:
	if not component_data or component_data.component_type != Component.type.switch:
		return

	var s_type = component_data.get("switch_type") if "switch_type" in component_data else "Toggle"
	
	if s_type == "PushButton":
		is_closed = false
		_is_being_held = false
		update_visuals()

func toggle_state() -> void:
	handle_switch_press()

func is_conducting(entered_pin_index: int = -1) -> bool:
	if not component_data:
		return true

	if component_data.component_type == Component.type.switch:
		return is_closed

	return true

func update_visuals() -> void:
	if not is_instance_valid(sprite):
		return
	if is_burnt:
		sprite.modulate = Color(0.15, 0.15, 0.15)
		if is_instance_valid(_glow_overlay):
			_glow_overlay.visible = false
		return
	if component_data and component_data.component_type == Component.type.switch:
		sprite.modulate = Color(1.0, 1.0, 1.0) if is_closed else Color(0.5, 0.5, 0.5)
	elif component_data and component_data.component_type == Component.type.led:
		var brightness: float = clampf(current / 0.010, 0.0, 1.0)
		is_powered = brightness > 0.02
		var body_shade: float = lerpf(0.45, 1.35, brightness)
		sprite.modulate = Color(body_shade, body_shade, body_shade, 1.0)
		if is_instance_valid(_glow_overlay):
			_glow_overlay.visible = is_powered
			var led_col: Color = component_data.color if ("color" in component_data) else Color.RED
			_glow_overlay.modulate = Color(led_col.r * 1.5, led_col.g * 1.5, led_col.b * 1.5, brightness)
	else:
		sprite.self_modulate = Color(1.0, 1.0, 1.0)
		sprite.modulate = Color(1.0, 1.0, 1.0)

func contains_point(global_point: Vector2) -> bool:
	if not component_data:
		return global_position.distance_to(global_point) < 12.0
	
	var fp = Vector2(component_data.footprint)
	var offset = Vector2(component_data.pin_offset)
	var local_pos = to_local(global_point)
	var rect = Rect2(-offset, fp)
	return rect.has_point(local_pos)

func get_pin_positions_global() -> Array[Vector2]:
	var pins: Array[Vector2] = []
	if not component_data:
		pins.append(global_position)
		return pins

	if Global.current_view == Global.ViewMode.SCHEMATIC and _has_custom_schematic_symbol():
		var pin0: Vector2 = component_data.symbol_pin_offsets[0] if component_data.symbol_pin_offsets.size() > 0 else Vector2.ZERO
		for pin_off in component_data.symbol_pin_offsets:
			pins.append(to_global(pin_off - pin0))
		return pins

	var fp = Vector2(component_data.footprint)
	var offset = Vector2(component_data.pin_offset)
	var pin_y: float = fp.y * 0.5
	if fp.y > fp.x or component_data is Diode or component_data.component_type == Component.type.diode:
		pin_y = fp.y

	pins.append(to_global(Vector2(0.0, pin_y) - offset))
	pins.append(to_global(Vector2(fp.x, pin_y) - offset))
	return pins

func _get_resistance() -> float:
	if not component_data:
		return 0.0
	if component_data is Resistor or "resistance" in component_data:
		return component_data.resistance
	if component_data is Battery or "internal_resistance" in component_data:
		return component_data.internal_resistance
	return 0.0

func update_simulation() -> void:
	power = voltage * current
	is_powered = (voltage > 0.0) or (current > 0.0)
	update_visuals()

static func update_all_circuits(tree: SceneTree) -> void:
	if not tree:
		return
	var problems := CircuitSolver.run(tree)
	if Global.current_mode == Global.MODE.SCIENCE:
		var guard := 0
		while not problems.is_empty() and guard < 5:
			for comp in problems.keys():
				comp.burn_out()
			problems = CircuitSolver.run(tree)
			guard += 1

static func _get_line_from_cable(cable: Node) -> Line2D:
	if cable is Line2D:
		return cable as Line2D
	elif cable.has_node("Line2D"):
		return cable.get_node("Line2D") as Line2D
	return null

static func _set_cable_powered(cable: Node, powered: bool, v: float = 5.0, i: float = 1.0):
	if "voltage" in cable:
		cable.voltage = v if powered else 0.0
	if "current" in cable:
		cable.current = i if powered else 0.0
	if "power" in cable:
		cable.power = (v * i) if powered else 0.0
	if "is_powered" in cable:
		cable.is_powered = powered

	if cable.has_method("set_powered"):
		cable.call("set_powered", powered)
	if cable.has_method("update_visuals"):
		cable.call("update_visuals")

func rotate_component() -> void:
	rotation_steps = (rotation_steps + 1) % 4
	rotation = rotation_steps * (PI * 0.5)
	if is_instance_valid(_glow_overlay):
		_glow_overlay.rotation = 0

func _setup_designator_label() -> void:
	_designator_label = Label.new()
	_designator_label.add_theme_font_size_override("font_size", 14)
	_designator_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_designator_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_designator_label.visible = false
	
	var ui_layer := get_tree().root.find_child("UI", true, false)
	if ui_layer is CanvasLayer:
		ui_layer.add_child(_designator_label)
	else:
		add_child(_designator_label)

func _on_view_mode_changed(is_schematic: bool) -> void:
	if is_schematic:
		pcb_position = position
		pcb_rotation_steps = rotation_steps
	else:
		sch_position = position
		sch_rotation_steps = rotation_steps
	
	_apply_view_transform(is_schematic)

func _apply_view_transform(is_schematic: bool) -> void:
	position = sch_position if is_schematic else pcb_position
	rotation_steps = sch_rotation_steps if is_schematic else pcb_rotation_steps
	rotation = rotation_steps * (PI * 0.5)
	
	var texture = atlas.duplicate()
	if is_schematic and _has_custom_schematic_symbol():
		texture.region = Rect2(component_data.symbol_atlas_coords, component_data.symbol_size)
		var pin0: Vector2 = component_data.symbol_pin_offsets[0] if component_data.symbol_pin_offsets.size() > 0 else Vector2.ZERO
		sprite.offset = -pin0
	else:
		texture.region = Rect2(component_data.atlas_coords, component_data.footprint)
		sprite.offset = -Vector2(component_data.pin_offset)
	
	if is_instance_valid(_designator_label):
		_designator_label.text = component_data.component_name
		_designator_label.visible = is_schematic
	
	sprite.visible = true
	sprite.texture = texture
	sprite.centered = false
	if is_instance_valid(_glow_overlay):
		_glow_overlay.visible = false
	queue_redraw()

func _has_custom_schematic_symbol() -> bool:
	return component_data != null and ("use_custom_symbol_sprite" in component_data) and component_data.use_custom_symbol_sprite

func _process(_delta: float) -> void:
	if not is_instance_valid(_designator_label) or not _designator_label.visible:
		return
	
	var cam_zoom: float = get_viewport().get_canvas_transform().get_scale().x
	
	var scaled_font_size: int = clampi(int(round(5.0 * cam_zoom)), 5, 14)
	_designator_label.add_theme_font_size_override("font_size", scaled_font_size)
	
	var sym_size := Vector2(component_data.symbol_size) if _has_custom_schematic_symbol() else Vector2(component_data.footprint)
	var half_h := (sym_size.x * 0.5) if (rotation_steps % 2 == 1) else (sym_size.y * 0.5)
	var world_anchor: Vector2 = global_position + Vector2(0.0, -half_h - 1.5)
	
	var screen_anchor: Vector2 = get_viewport().get_canvas_transform() * world_anchor
	_designator_label.reset_size()
	_designator_label.position = screen_anchor - Vector2(_designator_label.size.x * 0.5, _designator_label.size.y)
	
	var col := Color(0.85, 0.35, 0.35) if Global.current_theme_name == "kicad_dark" else (
		Color(0.10, 0.20, 0.55) if Global.current_theme_name == "retro" else Color(0.55, 0.0, 0.0)
	)
	_designator_label.add_theme_color_override("font_color", col)

func _exit_tree() -> void:
	if is_instance_valid(_designator_label):
		_designator_label.queue_free()

static func step_reactive_components(tree: SceneTree, dt: float) -> void:
	var changed := false
	for comp in tree.get_nodes_in_group("circuit_components"):
		if not is_instance_valid(comp) or comp.is_ghost or not comp.component_data:
			continue
		var data = comp.component_data
		
		if data is Capacitor or data.component_type == Component.type.capacitor:
			var c_farads: float = maxf(data.capacitance * 1e-9, 1e-12)
			var sim_dt: float = dt * 25.0
			var v_target: float = comp.voltage
			var r_series: float = maxf(dt / c_farads, 50.0)
			var i_cap: float = (v_target - comp.stored_voltage) / r_series
			var next_v: float = comp.stored_voltage + (i_cap * sim_dt) / c_farads
			
			if absf(next_v - comp.stored_voltage) > 0.001:
				comp.stored_voltage = next_v
				comp.current = absf(i_cap)
				comp.is_powered = absf(comp.stored_voltage) > 0.1
				changed = true
				
			if data.get("polarized") == true and comp.stored_voltage < -0.5:
				pass

		elif data is Inductor or data.component_type == Component.type.inductor:
			var l_henries: float = maxf(data.inductance * 1e-6, 1e-9)
			var sim_dt: float = dt * 25.0
			var r_dc: float = maxf(data.resistance, 1.0)
			var i_target: float = comp.voltage / r_dc
			var tau: float = maxf(l_henries / r_dc, 0.05)
			var next_i: float = lerpf(comp.stored_current, i_target, clampf(sim_dt / tau, 0.0, 1.0))
			
			if absf(next_i - comp.stored_current) > 0.0005:
				comp.stored_current = next_i
				comp.current = absf(next_i)
				comp.is_powered = comp.current > 0.01
				changed = true

	if changed:
		Base_component.update_all_circuits(tree)

func get_selection_rect_global() -> Rect2:
	if not component_data:
		return Rect2(global_position - Vector2(4, 4), Vector2(8, 8))

	var size: Vector2 = sprite.texture.get_size() if (is_instance_valid(sprite) and sprite.texture) else Vector2(component_data.footprint)
	var off: Vector2 = -sprite.offset if is_instance_valid(sprite) else Vector2(component_data.pin_offset)

	var corners := [
		to_global(-off),
		to_global(Vector2(size.x, 0.0) - off),
		to_global(Vector2(0.0, size.y) - off),
		to_global(size - off)
	]
	var min_pt = corners[0]
	var max_pt = corners[0]
	for p in corners:
		min_pt = min_pt.min(p)
		max_pt = max_pt.max(p)
	return Rect2(min_pt, max_pt - min_pt)
