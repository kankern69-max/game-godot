extends Panel

@onready var theme_opt: OptionButton = $"VBoxContainer/Display & Visuals/Theme/OptionButton"
@onready var fullscreen_cb: CheckBox = $"VBoxContainer/Display & Visuals/Window/OptionButton"
@onready var volume_slider: HSlider = $VBoxContainer/Audio/Master/HSlider
@onready var autosave_cb: CheckBox = $"VBoxContainer/Gameplay & Controls/Autosave/OptionButton"
@onready var controls_btn: Button = $"VBoxContainer/Gameplay & Controls/Controls/OptionButton"
@onready var close_btn: Button = $Button

const THEME_KEYS: Array[String] = ["retro", "kicad_dark", "kicad_light"]

func _ready() -> void:
	close_btn.pressed.connect(hide)
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05

	_sync_controls()

	theme_opt.item_selected.connect(_on_theme_selected)
	fullscreen_cb.toggled.connect(_on_fullscreen_toggled)
	volume_slider.value_changed.connect(_on_volume_changed)
	autosave_cb.toggled.connect(_on_autosave_toggled)
	controls_btn.pressed.connect(_on_edit_controls_pressed)

	Global.theme_changed.connect(_on_global_theme_changed)
	_apply_theme()

func _sync_controls() -> void:
	var idx := THEME_KEYS.find(Global.current_theme_name)
	theme_opt.selected = max(idx, 0)
	fullscreen_cb.button_pressed = Global.is_fullscreen
	volume_slider.value = Global.master_volume
	autosave_cb.button_pressed = Global.autosave_setting

func _on_global_theme_changed() -> void:
	var idx := THEME_KEYS.find(Global.current_theme_name)
	if idx != -1:
		theme_opt.selected = idx
	_apply_theme()

func _apply_theme() -> void:
	var a := Global.get_active_theme()
	var bw: int = a["border_width"]
	var r: int = a["radius"]

	if not theme:
		theme = Theme.new()

	var panel_box := Global.make_box(a["panel"], a["panel_border"], bw, r, a["shadow"])
	var btn_box := Global.make_box(a["btn"], a["btn_border"], bw, max(r - 1, 0), false, 6)
	var btn_pressed := Global.make_box(a["btn_pressed"], a["btn_border"], bw, max(r - 1, 0), false, 6)

	add_theme_stylebox_override("panel", panel_box)
	theme.set_stylebox("panel", "Panel", panel_box)
	theme.set_stylebox("panel", "PopupMenu", panel_box)

	for type_name in ["Button", "OptionButton", "CheckBox"]:
		theme.set_stylebox("normal", type_name, btn_box)
		theme.set_stylebox("hover", type_name, btn_box)
		theme.set_stylebox("pressed", type_name, btn_pressed)
		theme.set_color("font_color", type_name, a["font"])
		theme.set_color("font_hover_color", type_name, a["font"])
		theme.set_color("font_pressed_color", type_name, a["font"])

	theme.set_color("font_color", "Label", a["font"])
	theme.set_color("font_color", "PopupMenu", a["font"])

	for div_path in [
		"VBoxContainer/ColorRect",
		"VBoxContainer/Audio/ColorRect2",
		"VBoxContainer/Gameplay & Controls/ColorRect2"
	]:
		var div := get_node_or_null(div_path) as ColorRect
		if div:
			div.color = a["panel_border"]
	
	var slider_bg := Global.make_box(a["btn_pressed"], a["btn_border"], 1, max(r, 2))
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	var slider_fill := Global.make_box(a["comp"], a["comp_border"], 1, max(r, 2))
	theme.set_stylebox("slider", "HSlider", slider_bg)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	
func _on_theme_selected(index: int) -> void:
	if index >= 0 and index < THEME_KEYS.size():
		Global.current_theme_name = THEME_KEYS[index]
		Savegame.save_settings()

func _on_fullscreen_toggled(toggled_on: bool) -> void:
	Global.is_fullscreen = toggled_on
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if toggled_on else DisplayServer.WINDOW_MODE_WINDOWED
	)
	Savegame.save_settings()

func _on_volume_changed(value: float) -> void:
	Global.master_volume = value
	AudioServer.set_bus_volume_db(0, linear_to_db(value))
	AudioServer.set_bus_mute(0, value <= 0.001)
	Savegame.save_settings()

func _on_autosave_toggled(toggled_on: bool) -> void:
	Global.autosave_setting = toggled_on
	Savegame.autosave_enabled = toggled_on
	Savegame.save_settings()

func _on_edit_controls_pressed() -> void:
	print("Open controls remapping menu")
