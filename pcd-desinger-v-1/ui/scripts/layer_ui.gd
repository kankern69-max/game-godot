extends Panel

@onready var colorLabel: Label = $Label

var colors: Array[Color] = [
	Color(0.92, 0.16, 0.16, 1.0),
	Color(0.14, 0.48, 0.96, 1.0),
	Color(0.94, 0.62, 0.04, 1.0),
	Color(0.06, 0.76, 0.72, 1.0),
	Color(0.68, 0.24, 0.92, 1.0),
	Color(0.95, 0.38, 0.10, 1.0),
	Color(0.46, 0.52, 0.60, 1.0),
	Color(0.92, 0.26, 0.68, 1.0),
	Color(0.64, 0.36, 0.16, 1.0),
]

var current_color_index: int = 0

func _ready() -> void:
	_on_color_selected(0)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_PAGEUP:
			_on_color_selected(posmod(current_color_index - 1, colors.size()))
		elif event.keycode == KEY_PAGEDOWN:
			_on_color_selected(posmod(current_color_index + 1, colors.size()))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_on_color_selected(posmod(current_color_index + 1, colors.size()))
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_on_color_selected(posmod(current_color_index - 1, colors.size()))
			accept_event()

func _on_color_selected(index: int) -> void:
	current_color_index = index
	colorLabel.text = "layer: %s" % current_color_index
	Global.CableColor = colors[current_color_index]
	refresh_swatch()

func refresh_swatch() -> void:
	var base := get_theme_stylebox("panel") as StyleBoxFlat
	if base:
		var stylebox := base.duplicate() as StyleBoxFlat
		stylebox.bg_color = colors[current_color_index]
		add_theme_stylebox_override("panel", stylebox)
