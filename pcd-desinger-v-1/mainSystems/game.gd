extends Node2D

var dotDistance: int = 8
const windowSize: Vector2i = Vector2i(1920, 1080)
var boardSize: Vector2i = Vector2i(640, 400)
var boardOffset: Vector2 = Vector2((1920 - 640) * 0.5, (1080 - 400) * 0.5)


func _ready() -> void:
	add_to_group("pcb_board")
	Global.theme_changed.connect(_apply_current_theme)
	_apply_current_theme()
	
	if has_node("FadeOverlay"):
		var FadeOverlay = $FadeOverlay
		FadeOverlay.visible = true
		FadeOverlay.modulate.a = 1.0
		
		var tween = create_tween()
		tween.tween_property(FadeOverlay, "modulate:a", 0.0, 1.5)\
			.set_trans(Tween.TRANS_QUINT)\
			.set_ease(Tween.EASE_IN_OUT)
		
		await tween.finished
		FadeOverlay.queue_free()

func _apply_current_theme() -> void:
	var a := Global.get_active_theme()
	var ui_root = get_node_or_null("UI/Control")
	if ui_root:
		if not ui_root.theme:
			ui_root.theme = Theme.new()
		var t: Theme = ui_root.theme
		var bw: int = a["border_width"]
		var r: int = a["radius"]
		var dr: int = a["drawer_radius"]

		var panel_box := Global.make_box(a["panel"], a["panel_border"], bw, r, a["shadow"])
		var btn_box := Global.make_box(a["btn"], a["btn_border"], bw, max(r - 1, 0), false, 4)
		var btn_pressed := Global.make_box(a["btn_pressed"], a["btn_border"], bw, max(r - 1, 0), false, 4)

		t.set_stylebox("panel", "Panel", panel_box)
		t.set_stylebox("panel", "PanelContainer", panel_box)
		t.set_stylebox("normal", "Button", btn_box)
		t.set_stylebox("hover", "Button", btn_box)
		t.set_stylebox("pressed", "Button", btn_pressed)
		t.set_color("font_color", "Label", a["font"])
		t.set_color("font_color", "Button", a["font"])

		var comp_ui = ui_root.get_node_or_null("ComponentUI")
		if comp_ui:
			var comp_box := Global.make_box(a["comp"], a["comp_border"], bw, dr)
			comp_box.corner_radius_top_left = 0
			var comp_tab := Global.make_box(a["comp"], a["comp_border"], bw, dr)
			comp_tab.corner_radius_top_right = 0
			comp_tab.corner_radius_bottom_right = 0
			comp_ui.add_theme_stylebox_override("panel", comp_box)
			comp_ui.get_node("tab").add_theme_stylebox_override("panel", comp_tab)

		var order_ui = ui_root.get_node_or_null("OrderUI")
		if order_ui:
			var order_box := Global.make_box(a["order"], a["order_border"], bw, dr)
			var order_tab := Global.make_box(a["order"], a["order_border"], bw, dr)
			order_tab.corner_radius_top_right = 0
			order_tab.corner_radius_bottom_right = 0
			order_ui.add_theme_stylebox_override("panel", order_box)
			order_ui.get_node("tab").add_theme_stylebox_override("panel", order_tab)

		var tool_ui = ui_root.get_node_or_null("ToolUI")
		if tool_ui:
			var vbox = tool_ui.get_child(0)
			for slot in vbox.get_children():
				var icon := slot.get_node_or_null("TextureRect") as TextureRect
				if icon:
					icon.modulate = a["icon"]
			var swatch_box := Global.make_box(Global.CableColor, a["swatch_border"], 8, a["swatch_radius"])
			tool_ui.get_node("color").add_theme_stylebox_override("panel", swatch_box)
			if tool_ui.has_method("refresh_swatch"):
				tool_ui.refresh_swatch()

	queue_redraw()

func expand_board(percentage: float = 0.10) -> void:
	boardSize = Vector2i(round(boardSize.x * (1.0 + percentage)), round(boardSize.y * (1.0 + percentage)))
	boardOffset = Vector2((windowSize.x - boardSize.x) * 0.5, (windowSize.y - boardSize.y) * 0.5)
	get_tree().call_group("cables_manager", "update_board_dimensions", boardSize, boardOffset)
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F11 or event.keycode == KEY_F11:
			toggle_fullscreen()
		elif event.physical_keycode == KEY_TAB or event.keycode == KEY_TAB:
			Global.cycle_theme()
			get_viewport().set_input_as_handled()

func toggle_fullscreen() -> void:
	var current_mode = DisplayServer.window_get_mode()
	if current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _draw() -> void:
	var a := Global.get_active_theme()
	var boardRect := Rect2(boardOffset, Vector2(boardSize))
	var halfStep = dotDistance * 0.5
	
	draw_rect(Rect2(Vector2.ZERO, Vector2(windowSize)), a["bg"])
	draw_rect(boardRect, a["board"])
	draw_rect(boardRect, a["board_border"], false, 1.0)
	
	if a["show_grid"]:
		for x in range(0, boardSize.x + 1, dotDistance):
			draw_line(boardOffset + Vector2(x, 0), boardOffset + Vector2(x, boardSize.y), a["grid"], 1.0)
		for y in range(0, boardSize.y + 1, dotDistance):
			draw_line(boardOffset + Vector2(0, y), boardOffset + Vector2(boardSize.x, y), a["grid"], 1.0)
	
	for x in range(0, boardSize.x, dotDistance):
		for y in range(0, boardSize.y, dotDistance):
			var dot_pos := boardOffset + Vector2(x + halfStep - 0.5, y + halfStep - 0.5)
			draw_rect(Rect2(dot_pos, Vector2(1, 1)), a["dot"])
