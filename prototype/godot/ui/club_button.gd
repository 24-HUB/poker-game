extends Button

const Palette = preload("res://ui/palette.gd")
@export var primary := false
@export var subtle_border := false


func _ready():
	var edge := Palette.LINE if subtle_border else Palette.BLUE
	var normal := Palette.BLUE if primary else Palette.IVORY
	var hover := Palette.HOVER if primary else Palette.SOFT
	var ink := Palette.IVORY if primary else Palette.INK
	add_theme_color_override("font_focus_color", Palette.BLUE if subtle_border else ink)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var fill := normal if state == "normal" else hover
		if "pressed" in state:
			fill = hover.darkened(0.12)
		add_theme_stylebox_override(state, Palette.box(fill, edge, 9))
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		add_theme_color_override(key, Palette.BLUE if subtle_border else ink)
	add_theme_stylebox_override("disabled", Palette.box(Palette.SOFT, Palette.LINE, 9))
	add_theme_color_override("font_disabled_color", Palette.MUTED)
	var ring := Palette.box(Color.TRANSPARENT, Palette.INK, 12)
	ring.shadow_size = 0
	ring.set_expand_margin_all(4)
	add_theme_stylebox_override("focus", ring)
	add_theme_font_size_override("font_size", 18)


func present(caption: String, locked := false, pending := false):
	text = "Waiting…" if pending else caption
	disabled = locked or pending
