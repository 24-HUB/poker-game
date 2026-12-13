extends Control

signal selected(action: int, total: int)
signal replay_requested
enum Action { FOLD, CALL, RAISE }

@onready var buttons := [$Fold, $Call, $Raise]
var call_cost := 0
var locked := false
var pending := false
var available := [true, true, true]


func _ready():
	for i in buttons.size():
		buttons[i].pressed.connect(submit.bind(i))
	$Replay.pressed.connect(func(): replay_requested.emit())
	$Stepper.changed.connect(func(_value): refresh())
	layout(false)


func layout(compact: bool):
	var width := 116 if compact else 278
	var dimensions := Vector2(112, 50) if compact else Vector2(262, 58)
	for i in buttons.size():
		buttons[i].position = Vector2(width * i, 0)
		buttons[i].add_theme_font_size_override("font_size", 14 if compact else 22)
		buttons[i].size = dimensions
	$Replay.position = $Call.position
	$Replay.add_theme_font_size_override("font_size", 14 if compact else 22)
	$Replay.size = dimensions
	$Stepper.position = Vector2(179, -59) if compact else Vector2(840, 7)
	$Stepper/Amount.add_theme_font_size_override("font_size", 16 if compact else 20)


func begin(cost: int, low: int, high: int, increment: int, initial: int, can_fold := true, can_call := true):
	call_cost = cost
	available = [can_fold, can_call, high >= low and high > 0]
	$Stepper.configure(low, high, increment, initial)
	$Replay.hide()
	set_locked(false)


func set_locked(disabled: bool, waiting := false):
	locked = disabled or waiting
	pending = waiting
	refresh()


func refresh():
	var captions := ["Fold", "Check" if call_cost == 0 else "Call %d" % call_cost,
		"Raise to %d" % $Stepper.value if call_cost else "Bet %d" % $Stepper.value]
	for i in buttons.size():
		buttons[i].visible = available[i] and not $Replay.visible
		buttons[i].present(captions[i], locked, pending)
	$Stepper.visible = $Raise.visible
	$Stepper.locked = locked or not $Raise.visible
	$Stepper.refresh()


func submit(i: int):
	if locked or not buttons[i].visible:
		return
	$Stepper.commit()
	selected.emit(i, $Stepper.value if i == Action.RAISE else 0)


func finish():
	$Replay.show()
	set_locked(true)
	$Replay.grab_focus()
