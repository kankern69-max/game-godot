extends Control

var _retro_btn_styles: Dictionary = {}

func _ready() -> void:
	for btn_name in ["Start", "Quit", "Credits"]:
		var btn := get_node_or_null(btn_name) as Button
		if btn:
			_retro_btn_styles[btn_name] = {
				"normal": btn.get_theme_stylebox("normal"),
				"hover": btn.get_theme_stylebox("hover"),
				"pressed": btn.get_theme_stylebox("pressed"),
			}

	Global.theme_changed.connect(_apply_theme)
	_apply_theme()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F1 or event.keycode == KEY_F1:
			Global.cycle_theme()
			get_viewport().set_input_as_handled()

func _draw() -> void:
	var a := Global.get_active_theme()
	draw_rect(Rect2(Vector2.ZERO, size), a["bg"])

func _apply_theme() -> void:
	queue_redraw()
	var is_retro := Global.current_theme_name == "retro"
	var a := Global.get_active_theme()

	if is_retro:
		for btn_name in ["Start", "Quit", "Credits"]:
			var btn := get_node_or_null(btn_name) as Button
			if btn and _retro_btn_styles.has(btn_name):
				var orig: Dictionary = _retro_btn_styles[btn_name]
				btn.add_theme_stylebox_override("normal", orig["normal"])
				btn.add_theme_stylebox_override("hover", orig["hover"])
				btn.add_theme_stylebox_override("pressed", orig["pressed"])
				btn.remove_theme_color_override("font_color")
				btn.remove_theme_color_override("font_hover_color")
				btn.remove_theme_color_override("font_pressed_color")
		return

	var normal := Global.make_box(a["menu_btn"], a["menu_btn_border"], 2, 10)
	var hover := Global.make_box(a["menu_btn_hover"], a["menu_btn_border"], 2, 10)
	var pressed := Global.make_box(a["menu_btn_pressed"], a["menu_btn_border"], 2, 10)

	for btn_name in ["Start", "Quit", "Credits"]:
		var btn := get_node_or_null(btn_name) as Button
		if btn:
			btn.add_theme_stylebox_override("normal", normal)
			btn.add_theme_stylebox_override("hover", hover)
			btn.add_theme_stylebox_override("pressed", pressed)
			btn.add_theme_color_override("font_color", a["menu_btn_font"])
			btn.add_theme_color_override("font_hover_color", a["menu_btn_font"])
			btn.add_theme_color_override("font_pressed_color", a["menu_btn_font"])

func _on_start_pressed() -> void:
	if has_node("klikkerdeklik"):
		await $Klikkerdeklik.finished
		
	if get_tree():
		get_tree().call_deferred("change_scene_to_file", "res://ui/SaveMenu.tscn")
		
		
func _on_credits_pressed() -> void:
	if has_node("Klikkerdeklik"):
		$Klikkerdeklik.play()
		
func _on_quit_pressed() -> void:
		if has_node("Klikkerdeklik"):
			$Klikkerdeklik.play()
			get_tree().quit()
