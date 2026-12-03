extends Node2D

@onready var readout_label: Label = $ReadoutLabel
@onready var body_sprite: Sprite2D = $Sprite2D
@onready var red_probe: Node2D = $RedProbe
@onready var black_probe: Node2D = $BlackProbe

var is_active: bool = false
var red_pos: Vector2 = Vector2.ZERO
var black_pos: Vector2 = Vector2.ZERO
var red_placed: bool = false
var black_placed: bool = false

func _ready() -> void:
	Global.toolChanged.connect(_on_tool_changed)
	_move_probes_to_world.call_deferred()
	_set_active(false)

func _move_probes_to_world() -> void:
	var board := get_tree().get_first_node_in_group("pcb_board")
	if board:
		red_probe.reparent(board, false)
		black_probe.reparent(board, false)
		red_probe.z_index = 20
		black_probe.z_index = 20

func _on_tool_changed(tool_name: String) -> void:
	_set_active(tool_name == "MULTIMETER")

func _set_active(active: bool) -> void:
	is_active = active
	body_sprite.modulate = Color(1.15, 1.15, 1.15) if active else Color(0.85, 0.85, 0.85)
	red_probe.visible = active and red_placed
	black_probe.visible = active and black_placed
	if active:
		_update_reading()

func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return

	if event is InputEventMouseButton and event.pressed:
		var world_mouse = get_viewport().get_canvas_transform().affine_inverse() * event.position
		var snapped := _snap_to_board_grid(world_mouse)

		if event.button_index == MOUSE_BUTTON_LEFT:
			red_pos = snapped
			red_placed = true
			red_probe.global_position = red_pos
			red_probe.visible = true
			_update_reading()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			black_pos = snapped
			black_placed = true
			black_probe.global_position = black_pos
			black_probe.visible = true
			_update_reading()
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not is_active:
		return
	_update_reading()

func _update_reading() -> void:
	if not red_placed or not black_placed:
		readout_label.text = "--- V"
		return

	var red_sample := CircuitSolver.get_voltage_at_point(get_tree(), red_pos)
	var black_sample := CircuitSolver.get_voltage_at_point(get_tree(), black_pos)

	if not red_sample["connected"] or not black_sample["connected"]:
		readout_label.text = "0 V (Open)"
		return

	var delta_v: float = red_sample["voltage"] - black_sample["voltage"]
	if absf(delta_v) < 0.001:
		delta_v = 0.0
	readout_label.text = "%.2f V" % delta_v

func _snap_to_board_grid(global_pos: Vector2) -> Vector2:
	var board := get_tree().get_first_node_in_group("pcb_board")
	if not board:
		return global_pos
	var dot_dist: float = board.dotDistance
	var half: float = dot_dist * 0.5
	var offset: Vector2 = board.boardOffset
	var local := global_pos - offset
	var sx := floorf(local.x / dot_dist) * dot_dist + half
	var sy := floorf(local.y / dot_dist) * dot_dist + half
	return offset + Vector2(sx, sy)

func _on_multimeter_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_active:
			Global.toolChanged.emit("FREE")
		else:
			Global.toolChanged.emit("MULTIMETER")
		get_viewport().set_input_as_handled()
