extends Node2D

const History = preload("res://hand_history.gd")
const Collection = preload("res://collection.gd")
const Art = preload("res://club_art.gd")
const Palette = preload("res://ui/palette.gd")
const Field = preload("res://ui/field.tscn")
const ClubButton = preload("res://ui/club_button.tscn")
const Portrait = preload("res://ui/portrait.tscn")
const Card = preload("res://ui/playing_card.tscn")
const Table = preload("res://table.tscn")
const LiveTable = preload("res://live_table.tscn")
const LiveView = preload("res://live_table.gd")
const DEMO_ROOM = "CLUB08"

@onready var session = $Session
@onready var canvas = $Canvas
var compact := false
var screen := ""
var busy := false
var motion: Tween
var content: Node2D
var email
var password
var room
var submit
var feedback: Label
var table
var room_title := "Tea Party"
var fan: Array[Node2D] = []
var transport
var live := {}
var managing := false
var turn_button: Button
var history: History
var recap_visit: History
var recap := {}
var recap_details := false
var collection
var wallet := {}
var wallet_visit := 0
var wallet_loading := false
var pull_client
var pulls := {}
var cosmetics := {}
var result_index := 0
var reveal_pending := false
var resize_callback


func _ready():
	if OS.has_feature("web"):
		var browser = JavaScriptBridge.get_interface("window")
		if browser.document.getElementById("canvas").hasAttribute("data-fixed-buffer"):
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
			get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
			resize_callback = JavaScriptBridge.create_callback(resize_browser)
			browser.addEventListener("resize", resize_callback)
			resize_browser([])
	if ResourceLoader.exists("res://cosmetics/catalogue.gd"):
		cosmetics = load("res://cosmetics/catalogue.gd").TEXTURES
	get_viewport().size_changed.connect(layout)
	layout()
	if session.connected:
		restore()
	else:
		page("login")


func _exit_tree():
	if resize_callback:
		JavaScriptBridge.get_interface("window").removeEventListener("resize", resize_callback)


func resize_browser(_args):
	var browser = JavaScriptBridge.get_interface("window")
	var surface = browser.document.getElementById("canvas")
	get_window().content_scale_size = Vector2i(surface.clientWidth, surface.clientHeight)


func layout():
	var viewport := get_viewport_rect().size
	var small := viewport.x < viewport.y
	var design := Vector2(360,640) if small else Vector2(1280,720)
	canvas.scale = Vector2.ONE * minf(viewport.x / design.x, viewport.y / design.y)
	canvas.position = (viewport - design * canvas.scale) / 2
	if compact != small:
		compact = small
		if screen != "" and canvas.visible:
			page(screen, false)


func page(next: String, animate := true):
	turn_button = null
	var values := {}
	if screen == next:
		for child in content.get_children():
			if child.has_node("Input"):
				values[child.caption] = child.get_node("Input").text
	if motion:
		motion.kill()
	for child in canvas.get_children():
		# Finish dispatching the current touch before freeing its target.
		child.hide()
		child.queue_free()
	if next != "history":
		history = null
	if next != "results":
		recap_visit = null
		recap = {}
		recap_details = false
	if next != "collection":
		collection = null
	if next != "tickets" and screen == "tickets":
		wallet_visit += 1
		wallet = {}
	if next != "pulls" and pull_client:
		pull_client.close()
		pull_client = null
		pulls.clear()
	screen = next
	fan.clear()
	var art := Art.new()
	art.compact = compact
	art.login = screen in ["login", "restore"]
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	canvas.add_child(art)
	content = Node2D.new()
	canvas.add_child(content)
	if art.login:
		login()
	else:
		lobby()
	for child in content.get_children():
		if child.has_node("Input") and values.has(child.caption):
			child.get_node("Input").text = values[child.caption]
	if animate and not session.reduced_motion:
		content.modulate.a = 0
		content.position.y = 15
		art.reveal = 0
		motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_property(content, "modulate:a", 1.0, 0.18)
		motion.tween_property(content, "position:y", 0.0, 0.24)
		motion.tween_property(art, "reveal", 1.0, 0.65)
		for card in fan:
			var target := card.position
			var angle := card.rotation
			card.position = Vector2(518, 557)
			card.rotation = 0
			motion.tween_property(card, "position", target, 0.38).set_delay(0.12)
			motion.tween_property(card, "rotation", angle, 0.38).set_delay(0.12)


func place(node: Control, desktop: Rect2, mobile: Rect2):
	var rect := mobile if compact else desktop
	node.position = rect.position
	node.size = rect.size
	content.add_child(node)


func text_line(value: String, y: int, sy: int, points := 19, small := 15, color := Palette.INK) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", small if compact else points)
	item.add_theme_color_override("font_color", color)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.clip_text = true
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var auth := screen in ["login", "restore"]
	place(item, Rect2(630 if auth else 253,y,430 if auth else 530,points+14), Rect2(18,sy,324,small+12))
	return item


func button(title: String, desktop: Rect2, mobile: Rect2, callback: Callable, primary := false, points := 18, small := 16):
	var item = ClubButton.instantiate()
	item.primary = primary
	item.text = title
	item.pressed.connect(callback)
	place(item, desktop, mobile)
	item.add_theme_font_size_override("font_size", small if compact else points)
	item.disabled = busy
	return item


func field(title: String, placeholder: String, secret: bool, y: int, sy: int):
	var item = Field.instantiate()
	item.caption = title
	item.secret = secret
	item.placeholder = placeholder
	var x := 660 if screen == "login" else 304
	place(item, Rect2(x,y,370 if screen == "login" else 428,108), Rect2(34,sy,292,108))
	item.set_feedback("", busy)
	item.edited.connect(func(_value): item.set_feedback())
	return item


func login():
	if screen == "restore":
		text_line("Checking session" if busy else "Session unavailable", 281,218,30,23)
		feedback = text_line("",337,275,17,14,Palette.DANGER)
		if not busy:
			button("Retry", Rect2(660,405,370,56), Rect2(34,340,292,54), restore, true)
		return
	text_line("Sign in", 181,140,38,30)
	text_line("Enter your account details" if session.connected else "Local demo   /   Use the sample account", 239,185,17,14,Palette.MUTED)
	email = field("Email", "name@example.com", false, 286,230)
	password = field("Password", "Your password", true, 398,338)
	email.get_node("Input").virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	email.submitted.connect(func(_value): password.get_node("Input").grab_focus())
	password.submitted.connect(func(_value): sign_in())
	submit = button("Sign in", Rect2(660,532,370,58), Rect2(34,473,292,54), sign_in, true,22,19)
	submit.present("Sign in", busy, busy)
	feedback = text_line("",496,439,16,14,Palette.DANGER)
	if not session.connected:
		email.get_node("Input").text = session.DEMO_EMAIL
		password.get_node("Input").text = session.DEMO_PASSWORD
		text_line("alice@example.test   /   teatime", 607,541,16,15,Palette.MUTED)


func restore():
	busy = true
	page("restore")
	var error = await session.restore()
	busy = false
	if error:
		page("restore", false)
		feedback.text = error
	else:
		open_lobby()


func sign_in():
	if busy:
		return
	var address: String = email.get_node("Input").text.strip_edges()
	var secret: String = password.get_node("Input").text
	var parts := address.split("@")
	var valid := parts.size() == 2 and not parts[0].is_empty() and not address.contains(" ")
	if valid:
		valid = parts[1].contains(".") and not parts[1].begins_with(".") and not parts[1].ends_with(".")
	email.set_feedback("" if valid else "Enter a valid email address.")
	password.set_feedback("Enter your password." if secret.is_empty() else "")
	feedback.text = ""
	if not valid or secret.is_empty():
		return
	busy = true
	email.set_feedback("", true)
	password.set_feedback("", true)
	password.get_node("Input").clear()
	submit.present("Sign in", true, true)
	var error = await session.sign_in(address, secret)
	busy = false
	if error:
		feedback.text = error
		email.set_feedback()
		password.set_feedback()
		submit.present("Sign in")
	else:
		open_lobby()


func open_lobby():
	if session.display_name.is_empty():
		page("login")
	elif session.live_rooms:
		live = {"status": "waiting", "message": "Connecting…", "room": null}
		page("live")
		var window = JavaScriptBridge.get_interface("window")
		if JavaScriptBridge.get_interface("openClubRooms"):
			transport = window.openClubRooms(session.account_id)
		else:
			feedback.text = "Room client missing. Reload the page."
	else:
		page("lobby")


func _process(_delta):
	if turn_button:
		update_turn_button()
	if pull_client and not busy:
		var change: String = pull_client.read()
		if not change.is_empty():
			pulls = JSON.parse_string(change)
			result_index = 0
			reveal_pending = pulls.status == "receipt" and not session.reduced_motion
			page("pulls", false)
	if not transport or busy:
		return
	var update: String = transport.read()
	if update.is_empty():
		return
	var previous_results = live.get("results")
	live = JSON.parse_string(update)
	# Room and history navigation can present this same snapshot again.
	var now := Time.get_ticks_msec()
	live.turn_at = -1 if live.turnMs < 0 else now + int(live.turnMs)
	live.transition_at = -1 if live.transitionMs < 0 else now + int(live.transitionMs)
	if history and live.status == "ready" and history.matches(session.account_id, history_scope()) and (live.game or previous_results):
		page("history", false)
		return
	if live.game and not managing:
		# A new session can start while the previous history request is in flight.
		if history or screen == "results":
			page("live", false)
		open_table()
		return
	if not live.game:
		managing = false
		if table:
			table.hide()
			table.queue_free()
			table = null
			canvas.show()
	if live.status == "ready" and live.get("results") and (not previous_results or screen == "results"):
		page("results", false)
		return
	if screen in ["collection", "pulls", "tickets"] and live.status == "ready" and not live.room:
		return
	if screen in ["create", "join"] and live.status == "ready" and not live.room:
		feedback.text = live.message
		return
	page("bots" if screen == "bots" and live.room and can_manage_bots(live.room) else "live", false)


func open_table():
	turn_button = null
	managing = false
	canvas.hide()
	if not table:
		table = LiveTable.instantiate()
		add_child(table)
		table.room_requested.connect(leave_table_view.bind(false))
		table.history_requested.connect(leave_table_view.bind(true))
		table.action_requested.connect(func(kind, total): transport.play("game:action", kind, total))
	table.show()
	table.present(live, session.account_id)


func leave_table_view(review_hands: bool):
	managing = true
	table.hide()
	canvas.show()
	if review_hands:
		open_history()
	else:
		page("live", false)


func sign_out():
	if busy:
		return
	busy = true
	page(screen, false)
	feedback.text = "Signing out…"
	var error = await session.sign_out()
	busy = false
	if not error and transport:
		transport.close()
		transport = null
		live.clear()
		managing = false
		if table:
			table.queue_free()
			table = null
	if error and collection and collection.saving:
		open_collection("Sign-out failed. Check your equipment.")
		return
	if error and screen == "tickets":
		open_wallet()
		feedback.text = error
		return
	page(screen if error else "login")
	feedback.text = error


func open_wallet():
	wallet_visit += 1
	var visit := wallet_visit
	var owner: String = session.account_id
	wallet = {}
	wallet_loading = true
	page("tickets", false)
	var data: Dictionary = await session.get_data("/api/wallet")
	if visit != wallet_visit or busy:
		return
	if valid_wallet(data):
		var identity: Dictionary = await session.get_data("/api/me")
		if visit != wallet_visit or busy:
			return
		if not owner.is_empty() and owner == session.account_id and owner == identity.get("accountId"):
			wallet = data
	wallet_loading = false
	page("tickets", false)


func valid_wallet(data: Dictionary) -> bool:
	for field in ["balance", "earnedToday", "dailyCap", "remainingToday", "revision"]:
		var n = data.get(field)
		if not (n is float or n is int) or n < 0 or n > 9007199254740991 or n != floor(n):
			return false
	var date = data.get("utcDate")
	if not date is String or not date.match("????-??-??"):
		return false
	var digits: String = date.replace("-", "")
	if digits.length() != 8 or not digits.is_valid_int() or digits.begins_with("-") or digits.begins_with("+"):
		return false
	var month := int(date.substr(5, 2))
	var day := int(date.right(2))
	if month < 1 or month > 12 or day < 1 or day > 31:
		return false
	var stamp := Time.get_unix_time_from_datetime_string(date.left(7) + "-01T00:00:00")
	if Time.get_date_string_from_unix_time(stamp + (day - 1) * 86400) != date:
		return false
	return data.remainingToday == maxi(0, int(data.dailyCap) - int(data.earnedToday))


func show_wallet():
	feedback = text_line("",617,528,16,14,Palette.DANGER)
	var home := "live" if session.live_rooms else "lobby"
	button("Back to lobby", Rect2(390,538,256,54), Rect2(64,578,232,48), page.bind(home))
	text_line("Ticket wallet",97,76,30,24)
	if wallet_loading:
		text_line("Loading tickets…",280,260,21,16,Palette.MUTED)
		return
	if wallet.is_empty():
		text_line("Wallet unavailable",243,213,25,19,Palette.DANGER)
		text_line("Retry or sign in again.",286,252,18,15,Palette.MUTED)
		button("Retry",Rect2(390,354,256,54),Rect2(64,320,232,48),open_wallet,true)
		return
	text_line("%d tickets" % wallet.balance,149,123,38,30,Palette.BLUE)
	text_line("%d of %d earned   ·   %s UTC" % [wallet.earnedToday, wallet.dailyCap, wallet.utcDate],
		215,181,18,14)
	var meter := ProgressBar.new()
	meter.show_percentage = false
	meter.max_value = maxf(1, wallet.dailyCap)
	meter.value = wallet.earnedToday
	meter.add_theme_stylebox_override("background", Palette.box(Palette.SOFT, Palette.LINE, 6))
	meter.add_theme_stylebox_override("fill", Palette.box(Palette.BLUE, Palette.BLUE, 6))
	place(meter, Rect2(332,258,372,13), Rect2(40,218,280,12))
	var remaining := "%d more to earn today" % wallet.remainingToday if wallet.remainingToday else "Daily limit reached"
	text_line(remaining,283,241,19,16,Palette.BLUE)
	text_line("Finish a hand with friends",339,297,21,18)
	text_line("Act manually for 1 ticket. Folds count.",377,334,17,14,Palette.MUTED)
	text_line("Gain chips in that hand for 1 extra ticket.",406,363,17,14,Palette.MUTED)
	text_line("The limit resets at midnight UTC.",435,392,17,14,Palette.MUTED)
	button("Refresh",Rect2(390,478,256,46),Rect2(64,451,232,48),open_wallet)


func open_collection(notice := ""):
	var visit = Collection.new()
	visit.notice = notice
	visit.warning = not notice.is_empty()
	var owner: String = session.account_id
	collection = visit
	page("collection")
	await visit.load_account(collection_request.bind(visit), owner)
	if active_visit(visit):
		page("collection", false)


func collection_request(path: String, visit) -> Dictionary:
	if not active_visit(visit):
		return {}
	return await session.get_data(path)


func active_visit(visit) -> bool:
	return session.connected and collection == visit and session.account_id == visit.owner and not busy


func verify_owner(visit) -> bool:
	var identity := await collection_request("/api/me", visit)
	if not active_visit(visit):
		return false
	if identity.get("accountId") != visit.owner:
		visit.saving = false
		visit.failed = true
		page("collection", false)
		return false
	return true


func equip(visit, slot: String, id):
	if not active_visit(visit) or not visit.can_equip(slot, id):
		return
	var revision := int(visit.selections[slot].revision)
	visit.saving = true
	visit.notice = "Saving…"
	visit.warning = false
	page("collection", false)
	# The browser cookie may have changed since opening the collection.
	if not await verify_owner(visit):
		return
	var result = await session.request("/api/equipment/" + slot,
		JSON.stringify({"itemId": id, "expectedRevision": revision}), HTTPClient.METHOD_PUT)
	if not active_visit(visit):
		return
	var body = result.get("body", {})
	var data = body.get("data")
	if result.get("status") == 200 and body.get("error", true) == null and data is Dictionary:
		if not await verify_owner(visit):
			return
		if visit.apply_equipment(data) and data[slot].itemId == id and data[slot].revision == revision + 1:
			visit.saving = false
			visit.notice = "Saved. Applies next hand."
			page("collection", false)
			return
	# A lost reply may have committed. Only refresh reads, never replay a PUT.
	var error = body.get("error")
	if result.get("status") == 409 or (error is Dictionary and error.get("code") == "REVISION_CONFLICT"):
		open_collection("Equipment changed. Review and retry.")
	elif result.get("status") == 403:
		open_collection("Change denied. Check your collection.")
	else:
		open_collection("Save unconfirmed. Check before retrying.")


func turn_page(direction: int):
	collection.offset += direction * Collection.PAGE_SIZE
	page("collection", false)


func cosmetic_texture(item: Dictionary) -> Texture2D:
	var id = item.get("id")
	var slot = item.get("slot")
	if not id is String or slot not in ["avatar", "cardBack"] or not id.ends_with("-" + slot):
		return null
	return cosmetics.get(id)


func preview(texture: Texture2D, desktop: Rect2, mobile: Rect2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(art, desktop, mobile)
	return art


func show_collection():
	feedback = text_line("",617,528,16,14,Palette.DANGER)
	var home := "live" if session.live_rooms else "lobby"
	var back_button = button("Back to lobby", Rect2(390,538,256,54), Rect2(64,578,232,48), page.bind(home))
	back_button.disabled = busy or collection.saving
	text_line("Collection",97,76,30,24)
	if collection.loading:
		text_line("Loading tickets and cosmetics…",280,260,21,16,Palette.MUTED)
		return
	if collection.failed:
		text_line("Collection unavailable",243,213,25,19,Palette.DANGER)
		text_line("Retry or sign in again.",286,252,18,15,Palette.MUTED)
		button("Retry", Rect2(390,354,256,54), Rect2(64,320,232,48), open_collection, true)
		return
	text_line("%d tickets" % collection.balance,148,115,20,17,Palette.BLUE)
	for index in 2:
		var slot := "avatar" if index == 0 else "cardBack"
		var title := "Avatar" if index == 0 else "Card back"
		var name_text: String = collection.equipped[slot].trim_suffix(" Card Back")
		var label := text_line(title + "   ·   " + name_text,183+50*index,150+50*index,18,14)
		label.size.x = 222 if compact else 358
		var reset = button("Default", Rect2(626,177+50*index,128,44), Rect2(246,142+50*index,96,44),
			equip.bind(collection, slot, null), false,17,14)
		reset.tooltip_text = "Restore " + Collection.DEFAULTS[slot]
		reset.disabled = busy or not collection.can_equip(slot, null)
	var count: int = collection.items.size()
	var first: int = collection.offset
	var end := mini(first + Collection.PAGE_SIZE, count)
	if count == 0:
		text_line("No cosmetics owned yet.",345,334,20,16,Palette.MUTED)
	else:
		text_line("Owned   ·   %d–%d of %d" % [first + 1, end, count],274,241,17,15,Palette.BLUE)
	var items: Array = collection.items.values()
	for i in range(first, end):
		var item = items[i]
		var slot := "Avatar" if item.slot == "avatar" else "Card back"
		var row := i - first
		var texture := cosmetic_texture(item)
		if texture:
			preview(texture, Rect2(265,305+46*row,38,38), Rect2(18,280+50*row,36,36))
		var title: String = item.name.trim_suffix(" Card Back")
		if compact and texture:
			var name_label := text_line(title,0,277+50*row,17,14)
			var details := text_line("%s   ·   %s" % [slot, item.rarity],0,297+50*row,17,12,Palette.MUTED)
			for part in [name_label, details]:
				part.position.x = 62
				part.size.x = 178
				part.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		else:
			var label := text_line("%s   ·   %s   ·   %s" % [slot, item.rarity, title],
				309+46*row,285+50*row,17,13)
			label.size.x = 222 if compact else 358
			if texture:
				label.position.x = 315
				label.size.x = 302
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var selected: bool = collection.selections[item.slot].itemId == item.id
		var action = button("Equipped" if selected else "Equip", Rect2(626,302+46*row,128,44),
			Rect2(246,276+50*row,96,44), equip.bind(collection, item.slot, item.id), not selected,17,14)
		action.tooltip_text = item.name
		action.disabled = busy or selected or collection.saving
	if first > 0:
		button("Previous", Rect2(239,538,136,54), Rect2(24,479,146,44), turn_page.bind(-1))
	if end < count:
		button("Next", Rect2(661,538,136,54), Rect2(190,479,146,44), turn_page.bind(1))
	feedback.text = collection.notice
	if not collection.warning:
		feedback.add_theme_color_override("font_color", Palette.BLUE)


func open_pulls():
	pulls = {"status": "missing"}
	if OS.has_feature("web") and JavaScriptBridge.get_interface("openClubPulls"):
		pull_client = JavaScriptBridge.get_interface("window").openClubPulls(session.account_id)
		pulls.status = "loading"
	page("pulls")


func pull_action(action):
	if not busy and pull_client:
		pull_client.act(action)


func select_result(index: int):
	if busy or screen != "pulls" or pulls.status != "receipt" or index == result_index:
		return
	result_index = index
	page("pulls", false)
	content.get_node("Result%d" % index).grab_focus()


func show_receipt():
	var results: Array = pulls.results
	var multiple := results.size() > 1
	var reward: Dictionary = results[result_index]
	var texture := cosmetic_texture(reward.item)
	var state := "Duplicate" if reward.duplicate else "New"
	var caption := "%s   ·   %s" % [reward.rarity, state]
	if multiple:
		caption = "%d of %d   /   %s" % [result_index + 1, results.size(), caption]
	text_line("%d tickets spent" % pulls.cost,143,115,20,16,Palette.BLUE)
	var art := preview(texture,
		Rect2(451,186,134,134) if multiple else Rect2(428,190,180,180),
		Rect2(126,151,108,108) if multiple else Rect2(92,164,176,176))
	if not texture:
		text_line("Art unavailable",235 if multiple else 260,190 if multiple else 235,18,14,Palette.MUTED)
	text_line(reward.item.name,323 if multiple else 373,260 if multiple else 348,22,17)
	text_line(caption,356 if multiple else 408,291 if multiple else 382,16,14,
		Palette.MUTED if reward.duplicate else Palette.BLUE)
	if reveal_pending:
		reveal_pending = false
		art.pivot_offset = art.size / 2
		var reveal := art.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		reveal.tween_property(art, "scale", Vector2.ONE, 0.42).from(Vector2(0.6, 0.6))
		reveal.tween_property(art, "modulate:a", 1.0, 0.25).from(0.0)
	if not multiple:
		return
	for i in results.size():
		var draw: Dictionary = results[i]
		var icon := cosmetic_texture(draw.item)
		var choice = button("" if icon else str(i + 1), Rect2(251+i*54,394,48,48),
			Rect2(38+(i%5)*59,325+floori(i/5.0)*57,48,48), select_result.bind(i), i == result_index)
		choice.name = "Result%d" % i
		choice.tooltip_text = "%d. %s · %s · %s" % [i+1, draw.item.name, draw.rarity, "Duplicate" if draw.duplicate else "New"]
		choice.icon = icon
		choice.expand_icon = true
		choice.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


func show_pulls():
	feedback = text_line("",617,528,16,14,Palette.DANGER)
	var home := "live" if session.live_rooms else "lobby"
	button("Back to lobby", Rect2(390,538,256,54), Rect2(64,578,232,48), page.bind(home))
	text_line("Cosmetic pulls",97,76,30,24)
	var action := Rect2(368,462,300,54)
	var small := Rect2(40,448,280,50)
	match pulls.status:
		"ready":
			text_line(pulls.name,149,122,23,19)
			text_line("%d tickets available" % pulls.balance,190,159,20,17,Palette.BLUE)
			var odds = pulls.weights
			text_line("R %d%%    /    SR %d%%    /    SSR %d%%" % [odds.R, odds.SR, odds.SSR],247,214,19,16)
			text_line("Guaranteed SR+ by pull %d, SSR by %d" % [pulls.guarantees.sr, pulls.guarantees.ssr],281,248,17,14)
			text_line("Unowned SSR items come first.",316,282,17,14,Palette.MUTED)
			text_line("Duplicates give no extra item or refund.",349,314,17,14,Palette.MUTED)
			for i in 2:
				var count := 1 if i == 0 else 10
				var price = pulls.prices.single if i == 0 else pulls.prices.ten
				var buy = button("Open %d  /  %d tickets" % [count, price], Rect2(279+i*248,418,230,58),
					Rect2(40,378+i*64,280,52), pull_action.bind(count), i == 0,18,16)
				buy.disabled = busy or pulls.balance < price
			if pulls.balance < min(pulls.prices.single, pulls.prices.ten):
				feedback.text = "Play poker to earn more tickets."
		"receipt":
			show_receipt()
			button("Continue",action,small,pull_action.bind("finish"),true)
		"pending":
			text_line("Unconfirmed pull × %d" % pulls.count,234,208,23,19)
			text_line("Check for a receipt, then retry if missing.",291,263,17,14)
			text_line("The same request can only charge once.",325,296,17,14)
			button("Recover pull",action,small,pull_action.bind("recover"),true)
		"failed":
			text_line(pulls.get("message","Unavailable. Check your sign-in."),264,232,19,14,Palette.DANGER)
			button("Refresh",action,small,pull_action.bind("retry"),true)
		"storage", "missing":
			text_line("Pulls unavailable",236,212,23,19,Palette.DANGER)
			text_line("Enable session storage and reload.",287,257,18,15)
		_:
			text_line("Checking your account…",280,260,21,16,Palette.MUTED)


func lobby():
	button("Sign out", Rect2(1117,21,132,48), Rect2(246,14,104,44), sign_out, false,17,14)
	if session.connected:
		if screen == "results":
			show_results()
			return
		if screen == "history":
			show_history()
			return
		if screen == "tickets":
			show_wallet()
			return
		if screen == "pulls":
			show_pulls()
			return
		if screen == "collection":
			show_collection()
			return
		if screen in ["lobby", "live"] and (not session.live_rooms or (live.status == "ready" and not live.room)):
			button("Collection", Rect2(20,231,170,56), Rect2(6,578,112,48), open_collection, false,17,14)
			button("Tickets", Rect2(20,158,170,56), Rect2(124,578,104,48), open_wallet, false,17,14)
			button("Cosmetic pulls", Rect2(20,304,170,56), Rect2(234,578,120,48), open_pulls, false,17,14)
		if session.live_rooms:
			live_lobby()
			return
	else:
		var tickets = button("Sample: 25", Rect2(930,21,150,48), Rect2(221,94,119,44), page.bind("tickets"), false,17,14)
		quiet_button(tickets)
		var links := ["lobby", "collection", "pulls"]
		for i in 3:
			var link = button(["Lobby","Collection","Cosmetic pulls"][i], Rect2(20,158+i*73,170,56),
				Rect2(6+i*114,578,112,48), page.bind(links[i]), screen == links[i],17,13)
			if screen != links[i]:
				quiet_button(link)
	var portrait = Portrait.instantiate()
	portrait.index = 5
	portrait.radius = 23
	portrait.position = Vector2(46,116) if compact else Vector2(879,45)
	content.add_child(portrait)
	var greeting := text_line("Welcome, " + session.display_name, 147,103,19,14,Palette.MUTED)
	if compact:
		greeting.position.x = 82
		greeting.size.x = 134
		greeting.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	feedback = text_line("",636,516,16,14,Palette.DANGER)
	match screen:
		"lobby":
			text_line("Play with friends", 192,165,49,30)
			text_line("Private table   /   Local preview", 262,213,18,15,Palette.MUTED)
			button("+   Create Room", Rect2(288,320,460,70), Rect2(24,269,312,64), page.bind("create"), true,25,21)
			button("Join Room", Rect2(288,406,460,66), Rect2(24,349,312,62), page.bind("join"), false,24,20)
			if not compact:
				for side in [-1, 1]:
					var card = Card.instantiate()
					card.position = Vector2(518 + side * 162, 557)
					card.scale = Vector2.ONE * 0.56
					card.rotation = side * 0.27
					card.set_face("A", 2 if side < 0 else 0)
					fan.append(card)
					content.add_child(card)
			button("Practice hand", Rect2(400,531,236,56), Rect2(64,451,232,50), play, false,19,16)
		"create", "join":
			var creating := screen == "create"
			text_line("Create Room" if creating else "Join Room",196,169,38,29)
			text_line("Local preview   /   No multiplayer",260,222,17,15,Palette.MUTED)
			room = field("Room name" if creating else "Demo room code", "Tea Party" if creating else DEMO_ROOM, false, 315,266)
			room.get_node("Input").max_length = 24
			if creating:
				room.get_node("Input").text = "Tea Party"
			room.submitted.connect(func(_value): enter_room())
			button("Create demo room" if creating else "Join demo room", Rect2(304,439,428,62), Rect2(34,390,292,53), enter_room,true,22,17)
			back()
		"room":
			text_line(room_title,201,170,36,24)
			text_line("Demo room   /   " + DEMO_ROOM,266,225,18,16,Palette.MUTED)
			text_line("You and five simulated players",330,280,22,17)
			text_line("Blinds 10 / 20    ·    No ticket rewards",374,325,17,15,Palette.MUTED)
			button("Start hand", Rect2(304,439,428,62), Rect2(34,390,292,53), play,true,22,18)
			back()
		"collection":
			text_line("Sample collection",196,167,38,28)
			var alice = Portrait.instantiate()
			alice.index = 5
			alice.radius = 64
			alice.position = Vector2(180,307) if compact else Vector2(518,360)
			content.add_child(alice)
			text_line("Alice   /   Default portrait",453,402,19,16)
			back()
		"pulls", "tickets":
			text_line("Cosmetic pulls" if screen == "pulls" else "Tickets",196,170,38,28)
			text_line("25 sample tickets",290,244,24,20,Palette.BLUE)
			text_line("Earn tickets by completing hands with friends.",356,305,18,14)
			text_line("Demo hands do not earn or spend tickets.",398,350,17,14,Palette.MUTED)
			back()


static func session_start_stack(players: Array) -> int:
	# Membership is fixed and all chips remain in the equal-stack session.
	if players.size() < 2:
		return -1
	var total := 0
	for player in players:
		total += int(player.stack)
	if total <= 0 or total % players.size() != 0:
		return -1
	@warning_ignore("integer_division")
	return total / players.size()


func standings_row(row: int, player: String, place: String, chips: String, net: String, color: Color):
	var edges := [24,145,194,254,336] if compact else [296,472,535,624,740]
	draw_result_row(row, [player, place, chips, net], edges, color)


func show_results():
	var result: Dictionary = live.results
	feedback = text_line("",635,588,17,14,Palette.DANGER)
	if recap_details:
		show_recap_details()
		return
	text_line("Final standings",99,78,30,24)
	var reasons := {
		"HOST_ENDED": "The host ended the session",
		"ONE_FUNDED": "One player has chips left",
		"NO_FUNDED_HUMANS": "Only bots have chips left",
		"ABANDONED": "All players disconnected",
		"RESTARTED": "The server restarted",
	}
	text_line(reasons.get(result.reason, "Session complete"),149,119,19,15,Palette.MUTED)
	var start := session_start_stack(result.participants)
	standings_row(-1, "Player", "Place", "Chips", "Net chips", Palette.MUTED)
	var place_number := 0
	var previous_stack := -1
	for i in result.participants.size():
		var player: Dictionary = result.participants[i]
		if player.stack != previous_stack:
			place_number = i + 1
			previous_stack = int(player.stack)
		var title: String = "You" if player.accountId == session.account_id else player.displayName
		var stack := int(player.stack)
		var net := "—" if start < 0 else ("0" if stack == start else "%+d" % (stack - start))
		standings_row(i, title, "#%d" % place_number, str(stack), net, Palette.BLUE if player.leader else Palette.INK)
	var practice: bool = result.mode == "practice"
	text_line("Practice · No tickets" if practice else "Chips reset next session",435,388,18,14,Palette.MUTED)
	button("Hand history", Rect2(292,511,218,52), Rect2(22,475,152,48), open_history)
	button("Room", Rect2(526,511,218,52), Rect2(186,475,152,48), page.bind("live", false), true)
	if recap:
		text_line(recap.summary,583,538,18,14,Palette.BLUE)
		if recap.has("solo"):
			button("Details", Rect2(409,624,218,46), Rect2(104,574,152,44), toggle_recap, false,17,15)
	elif recap_visit and recap_visit.loading:
		text_line("Loading your recap…",583,538,18,14,Palette.MUTED)
	else:
		button("Retry recap" if recap_visit else "Session recap", Rect2(409,577,218,46),
			Rect2(104,536,152,44), load_recap, false,17,15)
		if recap_visit:
			feedback.text = "Session recap unavailable."


func toggle_recap():
	recap_details = not recap_details
	page("results", false)


func show_highlight(row: int, title: String, highlight: Dictionary, edges: Array):
	draw_result_row(row, [title, "" if highlight else "None"], edges, Palette.INK)
	if not highlight:
		return
	var desktop := Rect2(537,216 + row * 31,203,46)
	var mobile := Rect2(190,173 + row * 30,146,44)
	var link = button("", desktop, mobile, open_history.bind(highlight), false,17,14)
	link.text = "Hand %d · %+d" % [highlight.number, highlight.net]


func show_recap_details():
	text_line("Your session",99,78,30,24)
	text_line(recap.summary,149,119,19,14,Palette.BLUE)
	var edges := [24,186,336] if compact else [296,520,740]
	# Leave the desktop divider above the navigation buttons clear.
	var first := 0 if compact else -1
	draw_result_row(first, ["Sole wins", str(recap.solo)], edges, Palette.INK)
	draw_result_row(first + 1, ["Wins with others", str(recap.shared)], edges, Palette.INK)
	show_highlight(first + 3, "Biggest chip gain", recap.gain, edges)
	show_highlight(first + 5, "Biggest chip loss", recap.loss, edges)
	if recap.has("participation"):
		draw_result_row(first + 7, ["Participation tickets", str(recap.participation)], edges, Palette.INK)
		draw_result_row(first + 8, ["Bonus tickets", str(recap.bonus)], edges, Palette.INK)
	else:
		text_line(recap.reward,440,392,18,14,Palette.MUTED)
	button("Hand history", Rect2(292,511,218,52), Rect2(22,475,152,48), open_history)
	button("Standings", Rect2(526,511,218,52), Rect2(186,475,152,48), toggle_recap, true)


func load_recap():
	var visit := History.new(session.account_id, live.results)
	recap_visit = visit
	visit.loading = true
	page("results", false)
	while true:
		var data: Dictionary = await session.get_data(visit.path())
		if recap_visit != visit:
			return
		var previous_count := visit.hands.size()
		if not visit.matches(session.account_id, live.get("results")) or not visit.append_page(data):
			break
		if previous_count and visit.hands.size() == previous_count:
			break
		if not visit.before:
			var identity: Dictionary = await session.get_data("/api/me")
			if recap_visit != visit:
				return
			if identity.get("accountId") == visit.owner and visit.matches(session.account_id, live.get("results")):
				recap = visit.session_recap(live.results.get("mode") == "practice")
			break
	visit.hands.clear()
	visit.loading = false
	page("results", false)


func history_scope():
	return live.get("results") if live.get("results") else live.room


func open_history(highlight := {}):
	history = History.new(session.account_id, history_scope())
	history.highlight = highlight
	load_history()


func load_history(refresh := false):
	var visit := history
	visit.loading = true
	page("history", false)
	var data: Dictionary = await session.get_data(visit.path(refresh))
	if history != visit:
		return
	var identity: Dictionary = await session.get_data("/api/me")
	if history != visit:
		return
	visit.loading = false
	if identity.get("accountId") != visit.owner or not visit.matches(session.account_id, history_scope()):
		visit.hands.clear()
		visit.before = 0
		visit.latest_result = 0
		visit.refresh_failed = false
		visit.failed = true
	else:
		visit.failed = not visit.append_page(data, refresh)
		visit.refresh_failed = refresh and visit.failed
	page("history", false)


func select_hand(offset: int):
	if history.index + offset == history.hands.size():
		load_history()
	else:
		history.index += offset
		page("history", false)


func return_to_table():
	page("live", false)
	open_table()


func select_pot(index: int):
	history.pot_index = index
	page("history", false)


func show_pot(hand: Dictionary, names: Dictionary):
	var index: int = history.pot_index
	var pots: Array = hand.presentation.pots
	var pot: Dictionary = pots[index]
	var title := "Main pot" if index == 0 else "Side pot %d" % index
	text_line("Hand %d   ·   %s   ·   %d chips" % [hand.handNumber, title, pot.amount],149,119,19,15,Palette.MUTED)
	var awards := {}
	for award in pot.payouts:
		awards[award.accountId] = awards.get(award.accountId, 0) + int(award.amount)
	history_row(-1, "Player", "Eligible", "Paid", Palette.MUTED)
	for i in hand.finalStacks.size():
		var id: String = hand.finalStacks[i].accountId
		var eligible: bool = id in pot.eligibleAccountIds
		var paid: int = awards.get(id, 0)
		history_row(i, names.get(id, "Player"), "Yes" if eligible else "No", str(paid), Palette.BLUE if paid else Palette.INK)
	if index == 0 and not hand.presentation.uncalledReturns.is_empty():
		var refund: Dictionary = hand.presentation.uncalledReturns[0]
		text_line("Uncalled · %d returned to %s" % [refund.amount, names.get(refund.accountId, "Player")],424,378,18,14,Palette.BLUE)
	var prev = button("Previous", Rect2(292,479,142,48), Rect2(22,437,98,46), select_pot.bind(index-1), false,17,14)
	prev.disabled = busy or index == 0
	button("Summary", Rect2(448,479,142,48), Rect2(131,437,98,46), select_pot.bind(-1), true,17,14)
	var more = button("Next pot", Rect2(604,479,140,48), Rect2(240,437,98,46), select_pot.bind(index+1), false,17,14)
	more.disabled = busy or index+1 >= pots.size()


func toggle_cards():
	history.showing_cards = not history.showing_cards
	page("history", false)


func select_winner(index: int):
	history.winner_index = index
	page("history", false)


func show_winner(hand: Dictionary, names: Dictionary, pages: Array):
	const Live = preload("res://live_table.gd")
	var index: int = history.winner_index
	var entry: Dictionary = pages[index]
	var ranking: Dictionary = entry.ranking
	var pot := "Main pot" if entry.pot == 0 else "Side pot %d" % entry.pot
	text_line("Best five",99,78,30,24)
	text_line("Hand %d   ·   %s   ·   %d of %d" % [hand.handNumber, pot, index+1, pages.size()],145,118,18,14,Palette.MUTED)
	var player: String = names[ranking.accountId]
	var limit := 14 if compact else 22
	if player.length() > limit:
		player = player.left(limit-1) + "…"
	text_line("%s   ·   %s%d chips" % [player, "Split · " if entry.split else "", entry.amount],
		179,154,21,16,Palette.BLUE)
	text_line(ranking.handName,217,190,24,18)
	var kickers := PackedStringArray()
	var plays_board := true
	for i in 5:
		var value = ranking.bestFive[i]
		var made: bool = value in ranking.combinationCards
		var board: bool = value in hand.presentation.board
		var code := int(value)
		plays_board = plays_board and board
		if not made:
			kickers.append(Live.RANKS[code % 13])
		var face = Card.instantiate()
		content.add_child(face)
		face.set_face(Live.RANKS[code % 13], Live.SUITS_BY_ID[floori(code / 13.0)], made)
		face.scale = Vector2.ONE * (0.56 if compact else 0.78)
		face.position = Vector2(180 + (i-2)*64,282) if compact else Vector2(518 + (i-2)*90,323)
		var source := text_line("Board" if board else "Hole",382,326,15,13,Palette.MUTED)
		source.position.x = face.position.x - 30
		source.size.x = 60
	var note := "Plays the board · No hole cards used" if plays_board else "All five cards form the hand"
	if not kickers.is_empty():
		note = ("Board kickers · " if plays_board else "Kickers break ties · ") + ", ".join(kickers)
	text_line(note,423,373,18,14,Palette.BLUE)
	var prev = button("Previous", Rect2(292,479,142,48), Rect2(22,437,98,46), select_winner.bind(index-1), false,17,14)
	prev.disabled = busy or index == 0
	button("Cards", Rect2(448,479,142,48), Rect2(131,437,98,46), select_winner.bind(-1), true,17,14)
	var more = button("Next", Rect2(604,479,140,48), Rect2(240,437,98,46), select_winner.bind(index+1), false,17,14)
	more.disabled = busy or index+1 >= pages.size()


func show_outcome(hand: Dictionary, names: Dictionary, outcome: Dictionary):
	var pages := history.winning_hands(hand)
	if history.winner_index >= 0:
		show_winner(hand, names, pages)
		return
	if not pages.is_empty():
		button("Best five", Rect2(638,98,106,46), Rect2(265,74,74,42), select_winner.bind(0), true,17,14)
	text_line(outcome.title,99,78,30,24)
	text_line("Hand %d   ·   %s" % [hand.handNumber, outcome.board],149,119,19,15,Palette.MUTED)
	history_row(-1, "Player", "Cards", "Result", Palette.MUTED, true)
	for i in hand.finalStacks.size():
		var id: String = hand.finalStacks[i].accountId
		var row: Dictionary = outcome.rows[id]
		var winner: bool = id in hand.winners
		var title: String = ("Won · " if winner and hand.presentation.outcomeReason == "showdown" else "") + names.get(id, "Player")
		history_row(i, title, row.cards, row.result, Palette.BLUE if winner else Palette.INK, true)
	button("Summary", Rect2(409,479,218,48), Rect2(104,437,152,46), toggle_cards, true)


static func return_caption(state: Dictionary, account_id: String, now: int) -> String:
	if state.status != "ready" or not LiveView.has_control(state) or not LiveView.is_turn(state.game, account_id):
		return "Back to table"
	if state.turn_at < 0:
		return "Your turn"
	if now >= state.turn_at:
		return "Back to table"
	return "Your turn · %ds" % ceili((state.turn_at - now) / 1000.0)


func update_turn_button():
	turn_button.text = return_caption(live, session.account_id, Time.get_ticks_msec())


func table_link(desktop: Rect2, mobile: Rect2, callback: Callable):
	turn_button = button("", desktop, mobile, callback, true)
	update_turn_button()


func show_history():
	if live.game:
		var result := LiveView.current_result(live.game)
		if result and result.sessionId == history.session_id:
			history.latest_result = maxi(history.latest_result, int(result.handNumber))
	feedback = text_line("",635,588,17,14,Palette.DANGER)
	if not history.showing_cards:
		text_line("Pot details" if history.pot_index >= 0 else "Hand history",99,78,30,24)
	button("Room", Rect2(292,555,218,52), Rect2(22,518,152,48), page.bind("live", false))
	if live.get("results"):
		button("Standings", Rect2(526,555,218,52), Rect2(186,518,152,48), page.bind("results", false), true)
	else:
		table_link(Rect2(526,555,218,52), Rect2(186,518,152,48), return_to_table)
	if history.loading:
		text_line("Loading completed hands…",285,255,21,16,Palette.MUTED)
		return
	if history.hands.is_empty():
		var notice := "New result available" if history.latest_result else "No completed hands yet"
		var action := "New hand" if history.latest_result else "Refresh"
		text_line("History unavailable" if history.failed else notice,241,205,24,19)
		button("Retry" if history.failed else action, Rect2(409,310,218,48), Rect2(104,268,152,46), load_history.bind(true), true)
		return
	var hand: Dictionary = history.hands[history.index]
	var names := {}
	var detail: Dictionary = hand.get("presentation", {})
	var source: Dictionary = live.game if live.game else live.results
	for player in detail.get("participants", source.participants):
		names[player.accountId] = player.displayName
	names[history.owner] = "You"
	if history.pot_index >= 0:
		show_pot(hand, names)
		return
	var outcome: Dictionary = history.outcome(hand)
	if history.showing_cards:
		show_outcome(hand, names, outcome)
		return
	var cards = button("Cards", Rect2(638,98,106,46), Rect2(265,74,74,42), toggle_cards, false,17,14)
	cards.disabled = busy or outcome.is_empty()
	text_line("Hand %d   ·   %s UTC" % [hand.handNumber, hand.completedAt.left(16).replace("T"," ")],
		149,119,19,15,Palette.MUTED)
	var paid := {}
	for payout in hand.payouts:
		paid[payout.accountId] = int(payout.amount)
	var invested := {}
	for entry in hand.contributions:
		invested[entry.accountId] = int(entry.amount)
	history_row(-1, "Player", "Net chips", "Stack", Palette.MUTED)
	for i in hand.finalStacks.size():
		var stack = hand.finalStacks[i]
		var id: String = stack.accountId
		var winner: bool = id in hand.winners
		var player: String = names.get(id, "Player")
		var net := "%+d" % (paid[id] - invested[id])
		history_row(i, ("Won · " if winner else "") + player, net, str(int(stack.amount)), Palette.BLUE if winner else Palette.INK)
	text_line(preload("res://live_table.gd").committed_reward_text(hand, history.owner),424,378,18,14,Palette.BLUE)
	var newer = button("Newer", Rect2(292,479,106,48), Rect2(22,437,74,46), select_hand.bind(-1), false,17,14)
	newer.disabled = busy or history.index == 0
	var pots = button("Pots", Rect2(408,479,106,48), Rect2(103,437,74,46), select_pot.bind(0), false,17,14)
	pots.disabled = busy or not history.has_pots(hand)
	var has_new: bool = history.latest_result > history.hands[0].handNumber
	var refresh_text := "Retry" if history.refresh_failed else ("New hand" if has_new else "Refresh")
	# Apply the caption after the compact font so it doesn't expand into Older.
	var refresh = button("", Rect2(524,479,106,48), Rect2(184,437,74,46), load_history.bind(true),
		has_new or history.refresh_failed, 17, 13 if has_new else 14)
	refresh.text = refresh_text
	var at_end: bool = history.index + 1 == history.hands.size()
	var retry: bool = at_end and history.failed and not history.refresh_failed
	if history.refresh_failed:
		feedback.text = "Couldn't refresh. Showing loaded hands."
	elif retry:
		feedback.text = "Older hands unavailable. Try again."
	var older = button("Retry" if retry else "Older", Rect2(640,479,106,48), Rect2(265,437,74,46),
		select_hand.bind(1), retry,17,14)
	older.disabled = busy or (at_end and not history.before)


func history_row(row: int, player: String, change: String, stack: String, color: Color, cards := false):
	var edges := [24,173,260,336] if compact else [296,506,630,740]
	if cards:
		edges = [24,116,172,336] if compact else [296,448,522,740]
	draw_result_row(row, [player, change, stack], edges, color, cards)


func draw_result_row(row: int, values: Array, edges: Array, color: Color, cards := false):
	for i in values.size():
		var cell := text_line(values[i], 223+row*31, 182+row*30, 18,14,color)
		if cards and row >= 0:
			cell.position.y = (180 if compact else 222) + row * (41 if compact else 42)
			cell.size.y = 41
			if i == 2:
				cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cell.add_theme_font_size_override("font_size", 13 if compact else 16)
				cell.add_theme_constant_override("line_spacing", 0)
		cell.position.x = edges[i]
		cell.size.x = edges[i+1] - edges[i] - (10 if cards and i == 1 else 0)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT



func live_lobby():
	feedback = text_line(live.message,621,531,17,14,Palette.BLUE)
	if live.status != "ready":
		text_line("Private rooms",216,163,38,29)
		if live.status == "retry":
			button("Reconnect", Rect2(304,344,428,62), Rect2(34,307,292,53), func(): transport.connect(), true)
		return
	if live.room:
		live_room(live.room)
		return
	text_line("Welcome, " + session.display_name,147,103,19,14,Palette.MUTED)
	if screen == "live":
		text_line("Play with friends",202,165,44,30)
		text_line("Private rooms   /   Online",265,217,18,15,Palette.BLUE)
		button("+   Create Room", Rect2(288,320,460,70), Rect2(24,269,312,64), page.bind("create"), true,25,21)
		button("Join Room", Rect2(288,406,460,66), Rect2(24,349,312,62), page.bind("join"), false,24,20)
		return
	var creating := screen == "create"
	var title := "Create Room" if creating else "Join Room"
	text_line(title,196,169,38,29)
	room = field("Room name" if creating else "Invite code", "Tea Party" if creating else "Paste your private code", false, 290,232)
	room.get_node("Input").max_length = 24 if creating else 512
	room.submitted.connect(func(_value): enter_room())
	button(title, Rect2(304,416,428,62), Rect2(34,352,292,53), enter_room,true,22,17)
	button("Back to lobby", Rect2(390,507,256,54), Rect2(64,432,232,50), page.bind("live"))


func can_manage_bots(view: Dictionary) -> bool:
	return view.phase == "waiting" and view.control.isController and view.hostAccountId == session.account_id


func live_room(view: Dictionary):
	text_line(view.title,143,105,31,23)
	var waiting: bool = view.phase == "waiting"
	var controller: bool = view.control.isController
	var subtitle := "Choose an open seat" if waiting else "Game in progress"
	var editing := screen == "bots" and can_manage_bots(view)
	if live.game and view.sessionId:
		button("Hand history", Rect2(409,188,218,46), Rect2(104,142,152,44), open_history, false,18,15)
	elif live.get("results") and can_manage_bots(view):
		button("Done" if editing else "Manage bots", Rect2(292,188,218,46), Rect2(22,142,152,44),
			page.bind("live" if editing else "bots", false), editing,18,15)
		button("Standings", Rect2(526,188,218,46), Rect2(186,142,152,44), page.bind("results", false), false,18,15)
	elif live.get("results"):
		button("Standings", Rect2(409,188,218,46), Rect2(104,142,152,44), page.bind("results", false), false,18,15)
	elif can_manage_bots(view):
		button("Done" if editing else "Manage bots", Rect2(409,188,218,46), Rect2(104,142,152,44),
			page.bind("live" if editing else "bots", false), editing,18,15)
	else:
		text_line(subtitle if controller else "Watching from this tab",197,150,18,15,Palette.MUTED)
	var seats := {}
	var bots := {}
	for player in view.members:
		if player.seat != null:
			seats[int(player.seat)] = player.displayName + ("" if player.get("connected", true) else " (away)")
	for bot in view.get("bots", []):
		seats[int(bot.seat)] = bot.displayName
		bots[int(bot.seat)] = bot.botId
	if waiting and not bots.is_empty() and live.message.is_empty():
		feedback.text = "Practice with bots earns no tickets."
	for i in 6:
		var col := i % 2
		var row := floori(i / 2.0)
		var label: String = seats.get(i, "Seat " + str(i + 1))
		var action := send_room.bind("takeSeat", str(i))
		if editing and bots.has(i):
			label = "Remove " + label
			action = send_room.bind("removeBot", bots[i])
		elif editing and not seats.has(i):
			label = "+ Bot in seat " + str(i + 1)
			action = send_room.bind("addBot", str(i))
		var seat = button(label, Rect2(292+col*234,245+row*68,218,54),
			Rect2(22+col*164,194+row*59,152,47), action, false,18,14)
		seat.clip_text = true
		seat.disabled = busy or not controller or not waiting or (seats.has(i) and not (editing and bots.has(i)))
	var center := Rect2(390,468,256,52)
	var small := Rect2(64,387,232,47)
	if not controller:
		button("Use this tab", center, small, send_room.bind("claimControl"), true)
	elif view.hostAccountId == session.account_id and waiting:
		if live.invite:
			button("Copy invite", Rect2(292,468,218,52), Rect2(22,387,152,47), func(): transport.copy(), true)
			button("New invite", Rect2(526,468,218,52), Rect2(186,387,152,47), send_room.bind("rotateInvite"))
		else:
			button("New invite", center, small, send_room.bind("rotateInvite"), true)
	elif view.hostAccountId == session.account_id and live.game:
		var ending: bool = live.game.sessionPhase == "ending"
		var finish = button("Ending after hand" if ending else "End after this hand", center, small,
			func(): transport.play("session:end", "", 0))
		finish.disabled = busy or ending
	if controller:
		button("Leave room", Rect2(292,545,218,52), Rect2(22,455,152,48), send_room.bind("leave"))
	if live.game:
		table_link(Rect2(526,545,218,52), Rect2(186,455,152,48), open_table)
	elif waiting and controller and view.hostAccountId == session.account_id:
		var start = button("Start game" if bots.is_empty() else "Start practice", Rect2(526,545,218,52), Rect2(186,455,152,48),
			func(): transport.play("session:start", "", 0), true)
		start.disabled = busy or seats.size() < 2


func send_room(action: String, value := ""):
	if not busy and live.status == "ready":
		transport.command(action, value)


func quiet_button(item: Button):
	item.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	item.add_theme_color_override("font_color", Palette.BLUE)


func back():
	button("Back to lobby", Rect2(390,533,256,54), Rect2(64,457,232,50), page.bind("lobby"))


func enter_room():
	var value: String = room.get_node("Input").text.strip_edges()
	if session.live_rooms:
		if value.is_empty():
			room.set_feedback("Enter a room name." if screen == "create" else "Enter an invite code.")
		else:
			send_room(screen, value)
		return
	if screen == "create" and value.is_empty():
		room.set_feedback("Enter a room name.")
		return
	if screen == "join" and value.to_upper() != DEMO_ROOM:
		room.set_feedback("Use demo code " + DEMO_ROOM + ".")
		return
	room_title = value if screen == "create" else "Tea Party"
	page("room")


func play():
	canvas.hide()
	table = Table.instantiate()
	table.show_lobby_link = true
	add_child(table)
	var exit_button = ClubButton.instantiate()
	exit_button.text = "Lobby"
	table.add_child(exit_button)
	var position_exit := func():
		exit_button.size = Vector2(84, 44) if table.phone else Vector2(112, 46)
		exit_button.position = Vector2(10, 8) if table.phone else Vector2(584, 16)
		exit_button.add_theme_font_size_override("font_size", 15)
	position_exit.call()
	get_viewport().size_changed.connect(position_exit)
	exit_button.pressed.connect(func():
		get_viewport().size_changed.disconnect(position_exit)
		table.queue_free()
		table = null
		canvas.show()
		layout()
		page("lobby")
	)
