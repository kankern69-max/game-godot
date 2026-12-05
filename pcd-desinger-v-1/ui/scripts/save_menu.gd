extends Control

@onready var bg_rect: ColorRect = $ColorRect
@onready var slots_container: VBoxContainer = $CenterContainer/ScrollContainer/VBoxContainer

func _ready() -> void:
	Savegame.refresh_slots()
	var slot_nodes := slots_container.get_children()
	for i in range(slot_nodes.size()):
		_populate_slot(i, slot_nodes[i])
	
	Global.theme_changed.connect(_apply_theme)
	_apply_theme()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB or event.keycode == KEY_TAB:
			Global.cycle_theme()
			get_viewport().set_input_as_handled()

func _apply_theme() -> void:
	var a := Global.get_active_theme()
	bg_rect.color = a["bg"]

	if not theme:
		theme = Theme.new()

	var card_radius: int = 0 if Global.current_theme_name == "retro" else 12
	var card_box := Global.make_box(a["panel"], a["panel_border"], a["border_width"], card_radius, a["shadow"])
	theme.set_stylebox("panel", "Panel", card_box)
	theme.set_color("font_color", "Label", a["font"])

func _populate_slot(slot: int, card: Control) -> void:
	var has_box: Control = card.get_node("ContainsSave")
	var new_box: Control = card.get_node("CreateNew")
	var info: Dictionary = Global.save_games[slot]
	var has_save: bool = info.get("exists", false)
	
	has_box.visible = has_save
	new_box.visible = not has_save
	if not has_save:
		return
		
	has_box.get_node("SaveName").text = info.get("name", "Slot %d" % (slot + 1))
	has_box.get_node("SaveTime").text = _format_real_date(info.get("timestamp", 0))
	has_box.get_node("MoneyInSave").text = "$%.0f" % info.get("money", 0.0)
	has_box.get_node("GameMode").text = "Gamemode: " + str(info.get("mode"))

func _handle_slot_click(event: InputEvent, slot: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Global.save_games[slot].get("exists", false):
			Savegame.load_game(slot)
		else:
			Savegame.start_new_game(slot)

func _format_real_date(unix_time: int) -> String:
	var bias_minutes: int = Time.get_time_zone_from_system().get("bias", 0)
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(unix_time + bias_minutes * 60)
	return "%02d-%02d-%04d  %02d:%02d" % [dt.day, dt.month, dt.year, dt.hour, dt.minute]

func _on_savegame_gui_input(event: InputEvent) -> void:
	_handle_slot_click(event, 0)

func _on_savegame_2_gui_input(event: InputEvent) -> void:
	_handle_slot_click(event, 1)

func _on_savegame_3_gui_input(event: InputEvent) -> void:
	_handle_slot_click(event, 2)

func _on_savegame_4_gui_input(event: InputEvent) -> void:
	_handle_slot_click(event, 3)

func _on_savegame_5_gui_input(event: InputEvent) -> void:
	_handle_slot_click(event, 4)
