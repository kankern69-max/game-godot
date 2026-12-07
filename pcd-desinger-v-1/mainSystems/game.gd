extends Node2D

var dotDistance: int = 8
const windowSize: Vector2i = Vector2i(1920, 1080)
var boardSize: Vector2i = Vector2i(640, 400)
var boardOffset: Vector2 = Vector2((1920 - 640) * 0.5, (1080 - 400) * 0.5)

var _note_font: Font = null

func _ready() -> void:
	add_to_group("pcb_board")
	
	Global.theme_changed.connect(_apply_current_theme)
	Global.view_mode_changed.connect(func(_is_sch): queue_redraw())
	
	_apply_current_theme()
	
	if not Global.pending_load.is_empty():
		Savegame.apply_pending_load.call_deferred()
	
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
	
	if Orders:
		Orders.order_activated.connect(func(_o): queue_redraw())
		Orders.order_completed.connect(func(_o): queue_redraw())
		Orders.orders_changed.connect(queue_redraw)
		var note_timer := Timer.new()
		note_timer.wait_time = 0.4
		note_timer.timeout.connect(queue_redraw)
		add_child(note_timer)
		note_timer.start()
	
	Global.money_changed.connect(func(_m): _update_currency_labels())
	Global.research_points_changed.connect(func(_rp): _update_currency_labels())
	_update_currency_labels()
	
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

		var color_swatch = ui_root.get_node_or_null("LayerUI")
		if color_swatch:
			var swatch_box := Global.make_box(Global.CableColor, a["swatch_border"], 8, a["swatch_radius"])
			color_swatch.add_theme_stylebox_override("panel", swatch_box)
			if color_swatch.has_method("refresh_swatch"):
				color_swatch.refresh_swatch()

	queue_redraw()

func expand_board(percentage: float = 0.10) -> void:
	boardSize = Vector2i(round(boardSize.x * (1.0 + percentage)), round(boardSize.y * (1.0 + percentage)))
	boardOffset = Vector2((windowSize.x - boardSize.x) * 0.5, (windowSize.y - boardSize.y) * 0.5)
	get_tree().call_group("cables_manager", "update_board_dimensions", boardSize, boardOffset)
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F5 or event.keycode == KEY_F5:
			Global.toggle_view_mode()
			Base_component.update_all_circuits.call_deferred(get_tree())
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
	var halfStep := dotDistance * 0.5
	
	if Global.current_view == Global.ViewMode.SCHEMATIC:
		var sheet_bg: Color
		var outer_bg: Color
		var line_color: Color
		var minor_grid: Color
		var major_grid: Color
		
		match Global.current_theme_name:
			"kicad_dark":
				outer_bg = Color(0.05, 0.06, 0.07)
				sheet_bg = Color(0.09, 0.11, 0.14)
				line_color = Color(0.85, 0.35, 0.35)
				minor_grid = Color(0.15, 0.18, 0.22)
				major_grid = Color(0.22, 0.27, 0.33)
			"retro":
				outer_bg = Color(0.42, 0.42, 0.40)
				sheet_bg = Color(0.94, 0.92, 0.84)
				line_color = Color(0.10, 0.20, 0.55)
				minor_grid = Color(0.84, 0.82, 0.74)
				major_grid = Color(0.72, 0.70, 0.62)
			_: # kicad_light
				outer_bg = Color(0.85, 0.86, 0.88)
				sheet_bg = Color(0.98, 0.98, 0.96)
				line_color = Color(0.55, 0.0, 0.0)
				minor_grid = Color(0.91, 0.91, 0.89)
				major_grid = Color(0.82, 0.82, 0.79)
		
		draw_rect(Rect2(Vector2.ZERO, Vector2(windowSize)), outer_bg)
		draw_rect(boardRect, sheet_bg)
		
		for x in range(0, boardSize.x + 1, dotDistance):
			var is_major := (x % (dotDistance * 5)) == 0
			draw_line(boardOffset + Vector2(x, 0), boardOffset + Vector2(x, boardSize.y), major_grid if is_major else minor_grid, 1.0)
		for y in range(0, boardSize.y + 1, dotDistance):
			var is_major := (y % (dotDistance * 5)) == 0
			draw_line(boardOffset + Vector2(0, y), boardOffset + Vector2(boardSize.x, y), major_grid if is_major else minor_grid, 1.0)
		
		draw_rect(boardRect, line_color, false, 2.0)
		draw_rect(boardRect.grow(-6.0), line_color, false, 1.0)
		
		var tb_size := Vector2(180, 44)
		var tb_pos := boardOffset + Vector2(boardSize) - Vector2(6, 6) - tb_size
		var tb_rect := Rect2(tb_pos, tb_size)
		draw_rect(tb_rect, sheet_bg)
		draw_rect(tb_rect, line_color, false, 1.5)
		draw_line(tb_pos + Vector2(0, 22), tb_pos + Vector2(tb_size.x, 22), line_color, 1.0)
		draw_line(tb_pos + Vector2(115, 22), tb_pos + Vector2(115, tb_size.y), line_color, 1.0)
		
		var font := ThemeDB.fallback_font
		draw_string(font, tb_pos + Vector2(8, 15), "TITLE:  COOL PCB", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, line_color)
		draw_string(font, tb_pos + Vector2(8, 37), "DESIGNER:  YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, line_color)
		draw_string(font, tb_pos + Vector2(122, 37), "REV 1.0", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, line_color)
		_draw_order_scrap_paper()
		return

	draw_rect(Rect2(Vector2.ZERO, Vector2(windowSize)), a["bg"])
	draw_rect(boardRect, a["board"])
	draw_rect(boardRect, a["board_border"], false, 2.0)
	
	if a["show_grid"]:
		for x in range(0, boardSize.x + 1, dotDistance):
			draw_line(boardOffset + Vector2(x, 0), boardOffset + Vector2(x, boardSize.y), a["grid"], 1.0)
		for y in range(0, boardSize.y + 1, dotDistance):
			draw_line(boardOffset + Vector2(0, y), boardOffset + Vector2(boardSize.x, y), a["grid"], 1.0)
	
	for x in range(0, boardSize.x, dotDistance):
		for y in range(0, boardSize.y, dotDistance):
			var dot_pos := boardOffset + Vector2(x + halfStep - 0.5, y + halfStep - 0.5)
			draw_rect(Rect2(dot_pos, Vector2(1, 1)), a["dot"])
			
	for corner in [Vector2(10, 10), Vector2(boardSize.x - 10, 10), Vector2(10, boardSize.y - 10), Vector2(boardSize.x - 10, boardSize.y - 10)]:
		var hole_pos = boardOffset + corner
		draw_circle(hole_pos, 5.0, Color(0.83, 0.69, 0.22))
		draw_circle(hole_pos, 2.5, a["bg"])
	
	_draw_order_scrap_paper()

func _get_note_font() -> Font:
	if _note_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Segoe UI", "Arial", "Helvetica", "Sans-Serif"])
		sf.oversampling = 2.0
		_note_font = sf
	return _note_font

func _draw_order_scrap_paper() -> void:
	if Global.current_mode == Global.MODE.SANDBOX or Orders.active_order == null:
		return

	var order: OrderResource = Orders.active_order
	var font := _get_note_font()
	var pad := 10.0
	var note_w := 230.0
	var max_text_w := note_w - pad * 2.0

	# Theme-aware palette
	var bg_col: Color
	var border_col: Color
	var accent_col: Color
	var title_col: Color
	var body_col: Color
	var divider_col: Color
	var done_col: Color
	var todo_col: Color
	var is_retro := false

	match Global.current_theme_name:
		"kicad_dark":
			bg_col = Color(0.11, 0.13, 0.17, 0.96)
			border_col = Color(0.28, 0.34, 0.44, 1.0)
			accent_col = Color(0.25, 0.65, 0.95, 0.9)
			title_col = Color(0.92, 0.95, 1.0)
			body_col = Color(0.75, 0.80, 0.88)
			divider_col = Color(0.28, 0.34, 0.44, 0.7)
			done_col = Color(0.30, 0.88, 0.48)
			todo_col = Color(0.95, 0.42, 0.42)
		"retro":
			is_retro = true
			bg_col = Color(0.98, 0.95, 0.80, 0.96)
			border_col = Color(0.74, 0.67, 0.48, 1.0)
			accent_col = Color(0.90, 0.88, 0.78, 0.75)
			title_col = Color(0.18, 0.14, 0.10)
			body_col = Color(0.28, 0.23, 0.18)
			divider_col = Color(0.55, 0.48, 0.35, 0.6)
			done_col = Color(0.12, 0.48, 0.18)
			todo_col = Color(0.58, 0.16, 0.16)
		_: # kicad_light
			bg_col = Color(0.98, 0.98, 0.97, 0.97)
			border_col = Color(0.68, 0.71, 0.76, 1.0)
			accent_col = Color(0.15, 0.42, 0.78, 0.9)
			title_col = Color(0.12, 0.15, 0.20)
			body_col = Color(0.26, 0.30, 0.36)
			divider_col = Color(0.72, 0.75, 0.80, 0.8)
			done_col = Color(0.10, 0.52, 0.22)
			todo_col = Color(0.72, 0.16, 0.16)

	var wrapped_lines: Array[String] = []
	for raw_line in order.discription.strip_edges().split("\n"):
		var clean := raw_line.strip_edges()
		if clean == "":
			wrapped_lines.append("")
			continue
		var current := ""
		for word in clean.split(" "):
			var test := word if current == "" else current + " " + word
			if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= max_text_w:
				current = test
			else:
				wrapped_lines.append(current)
				current = word
		if current != "":
			wrapped_lines.append(current)

	var line_h := 13.0
	var header_h := 38.0
	var checklist_h := 14.0 + order.requirements.size() * 15.0
	var note_h := pad * 2.0 + header_h + wrapped_lines.size() * line_h + checklist_h

	var note_pos := Vector2(maxf(boardOffset.x - note_w - 18.0, 12.0), boardOffset.y + 12.0)
	var note_rect := Rect2(note_pos, Vector2(note_w, note_h))

	draw_rect(Rect2(note_pos + Vector2(3, 4), note_rect.size), Color(0, 0, 0, 0.24))
	draw_rect(note_rect, bg_col)
	draw_rect(note_rect, border_col, false, 1.5)

	if is_retro:
		draw_rect(Rect2(note_pos + Vector2(note_w * 0.5 - 24.0, -4.0), Vector2(48.0, 9.0)), accent_col)
	else:
		draw_rect(Rect2(note_pos, Vector2(note_w, 3.0)), accent_col)

	var cursor := note_pos + Vector2(pad, pad + 11.0)

	draw_string(font, cursor, order.title, HORIZONTAL_ALIGNMENT_LEFT, max_text_w, 11, title_col)
	cursor.y += 14.0
	var view_hint := "View: Schematic (F5 = PCB)" if Global.current_view == Global.ViewMode.SCHEMATIC else "View: PCB (F5 = Schematic)"
	draw_string(font, cursor, view_hint, HORIZONTAL_ALIGNMENT_LEFT, max_text_w, 10, accent_col if not is_retro else Color(0.45, 0.32, 0.12))
	cursor.y += 6.0
	draw_line(Vector2(note_pos.x + pad, cursor.y), Vector2(note_pos.x + note_w - pad, cursor.y), divider_col, 1.0)
	cursor.y += 13.0

	for line in wrapped_lines:
		if line != "":
			draw_string(font, cursor, line, HORIZONTAL_ALIGNMENT_LEFT, max_text_w, 10, body_col)
		cursor.y += line_h

	cursor.y += 6.0

	var comps := get_tree().get_nodes_in_group("circuit_components")
	for r in order.requirements:
		var matched: int = mini(r.count_matches(comps), r.count)
		var done: bool = matched >= r.count
		var part_name: String = Component.type.keys()[r.component_type].capitalize()
		var mark := "✓" if done else "•"
		var col := done_col if done else todo_col
		draw_string(font, cursor, "%s %s (%d/%d)" % [mark, part_name, matched, r.count], HORIZONTAL_ALIGNMENT_LEFT, max_text_w, 10, col)
		cursor.y += 15.0

func _update_currency_labels() -> void:
	var money_panel := get_node_or_null("UI/Control/Money")
	var rp_panel := get_node_or_null("UI/Control/research")
	var is_sandbox := Global.current_mode == Global.MODE.SANDBOX

	if money_panel:
		money_panel.visible = not is_sandbox
		var lbl := money_panel.get_node_or_null("Label") as Label
		if lbl:
			lbl.text = "€ %.2f" % Global.money

	if rp_panel:
		rp_panel.visible = not is_sandbox
		var lbl := rp_panel.get_node_or_null("Label") as Label
		if lbl:
			lbl.text = "%d RP" % Global.reaserch_points
