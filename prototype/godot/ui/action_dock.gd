extends Control

signal selected(action: int, total: int)
signal replay_requested
enum Action { FOLD, CALL, RAISE }

@onready var buttons := [$Fold, $Call, $Raise]
var call_cost := 0
var current_bet := 0
var pot_after_call := 0
var presets: Array[Button] = []
var locked := false
var pending := false
var available := [true, true, true]


func _ready():
	for i in buttons.size():
		buttons[i].pressed.connect(submit.bind(i))
	$Replay.pressed.connect(func(): replay_requested.emit())
	$Stepper.changed.connect(func(_value): refresh())
	layout(false)


func enable_presets():
	var names := ["Minimum", "Half pot", "Pot", "Maximum"]
	for i in names.size():
		var item = preload("res://ui/club_button.tscn").instantiate()
		item.text = ["Min", "½ pot", "Pot", "Max"][i]
		item.accessibility_name = names[i]
		item.tooltip_text = names[i]
		item.subtle_border = true
		item.pressed.connect(select_preset.bind(i))
		add_child(item)
		presets.append(item)


func select_preset(index: int):
	if locked or not available[Action.RAISE] or not is_visible_in_tree():
		return
	var low: int = $Stepper.minimum
	var high: int = $Stepper.maximum
	var step: int = $Stepper.step
	# A pot raise adds the price of calling before sizing the raise.
	var targets := [low, current_bet + floori(pot_after_call / 2.0), current_bet + pot_after_call, high]
	var total := clampi(targets[index], low, high)
	$Stepper.set_amount(total - (total - low) % step)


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
	if compact and not presets.is_empty():
		$Stepper.position = Vector2(93, -54)
	for i in presets.size():
		var item := presets[i]
		item.add_theme_font_size_override("font_size", 12 if compact else 16)
		item.position = Vector2([0,47,253,300][i], -54) if compact else Vector2(766+i*63, -52)
		item.size = Vector2(44 if compact else 58, 44)
	$Stepper/Amount.add_theme_font_size_override("font_size", 16 if compact else 20)


func begin(cost: int, low: int, high: int, increment: int, initial: int, can_fold := true, can_call := true, bet := -1, pot := 0):
	call_cost = cost
	current_bet = cost if bet < 0 else bet
	pot_after_call = pot + cost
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
		"Raise to %d" % $Stepper.value if current_bet else "Bet %d" % $Stepper.value]
	for i in buttons.size():
		buttons[i].visible = available[i] and not $Replay.visible
		buttons[i].present(captions[i], locked, pending)
	for item in presets:
		item.visible = $Raise.visible and $Stepper.minimum < $Stepper.maximum
		item.disabled = locked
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
