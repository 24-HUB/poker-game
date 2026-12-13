extends VBoxContainer

signal edited(value: String)
signal submitted(value: String)

const Palette = preload("res://ui/palette.gd")
@export var caption := "Name"
@export var hint := ""
@export var placeholder := ""
@export var secret := false


func _ready():
	$Caption.text = caption
	$Caption.add_theme_color_override("font_color", Palette.INK)
	$Input.placeholder_text = placeholder
	$Input.secret = secret
	$Input.accessibility_name = caption
	$Input.text_changed.connect(edited.emit)
	$Input.text_submitted.connect(submitted.emit)
	$Input.add_theme_color_override("font_color", Palette.INK)
	$Input.add_theme_color_override("font_placeholder_color", Palette.MUTED)
	$Input.add_theme_color_override("font_uneditable_color", Palette.MUTED)
	$Input.add_theme_color_override("caret_color", Palette.BLUE)
	var focus := Palette.box(Color.TRANSPARENT, Palette.BLUE)
	focus.shadow_size = 0
	$Input.add_theme_stylebox_override("focus", focus)
	set_feedback()


func set_feedback(error := "", read_only := false):
	var edge := Palette.LINE if error.is_empty() else Palette.DANGER
	var style := Palette.box(Palette.SOFT if read_only else Palette.IVORY, edge)
	style.content_margin_left = 12
	style.content_margin_right = 12
	$Input.add_theme_stylebox_override("normal", style)
	$Input.add_theme_stylebox_override("read_only", style)
	$Input.editable = not read_only
	$Hint.text = hint if error.is_empty() else error
	$Hint.add_theme_color_override("font_color", Palette.MUTED if error.is_empty() else edge)
	$Input.accessibility_description = $Hint.text
