extends Control

signal changed(value: int)
const Palette = preload("res://ui/palette.gd")
var value := 0
var minimum := 0
var maximum := 0
var step := 1
var locked := false


func _ready():
	$Amount.accessibility_name = "Bet or raise amount"
	$Decrease.accessibility_name = "Decrease amount"
	$Increase.accessibility_name = "Increase amount"
	$Decrease.pressed.connect(adjust.bind(-1))
	$Increase.pressed.connect(adjust.bind(1))
	$Amount.text_submitted.connect(func(_text): $Amount.release_focus())
	$Amount.focus_exited.connect(commit)
	$Amount.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	$Amount.add_theme_stylebox_override("focus", Palette.box(Color.TRANSPARENT, Palette.BLUE))
	$Amount.add_theme_color_override("font_color", Palette.INK)
	$Amount.add_theme_color_override("caret_color", Palette.BLUE)
	for button in [$Decrease, $Increase]:
		button.add_theme_font_size_override("font_size", 23)


func configure(low: int, high: int, increment: int, initial: int):
	minimum = low
	maximum = maxi(low, high)
	step = maxi(1, increment)
	value = clampi(initial, minimum, maximum)
	refresh()


func refresh():
	$Amount.text = str(value)
	$Amount.editable = not locked
	$Decrease.disabled = locked or value <= minimum
	$Increase.disabled = locked or value >= maximum


func commit():
	if not locked and $Amount.text.is_valid_int():
		set_amount(int($Amount.text))
	else:
		refresh()


func adjust(direction: int):
	set_amount(value + direction * step)


func set_amount(next: int):
	if locked:
		return
	var previous := value
	value = clampi(next, minimum, maximum)
	refresh()
	if value != previous:
		changed.emit(value)
