extends RefCounted

# One instance per visit. Never expose an incomplete inventory as a default
# selection: equipped IDs can resolve on the last page.
const DEFAULTS := {"avatar": "Alice", "cardBack": "Club default"}
const PAGE_SIZE := 4
var loading := true
var failed := false
var balance: int
var items := {}
var equipped := {}
var offset := 0
var owner := ""
var selections := {}
var saving := false
var notice := ""
var warning := false


func read_data(get_request: Callable, path: String) -> Dictionary:
	var response: Dictionary = await get_request.call(path)
	var body = response.get("body")
	if response.get("status") == 200 and body is Dictionary and body.get("error", true) == null and body.get("data") is Dictionary:
		return body.data
	return {}


func load_account(get_request: Callable, account_id: String):
	owner = account_id
	failed = not await read_account(get_request)
	loading = false


func read_account(get_request: Callable) -> bool:
	var wallet := await read_data(get_request, "/api/wallet")
	var amount = wallet.get("balance")
	if not (amount is float or amount is int) or amount < 0 or amount > 9007199254740991 or amount != floor(amount):
		return false
	balance = int(amount)
	var path := "/api/collection"
	var cursors := {}
	var equipment := {}
	while true:
		var data := await read_data(get_request, path)
		if not data.get("items") is Array or not data.get("equipment") is Dictionary or not data.has("nextCursor"):
			return false
		if not cursors.is_empty() and equipment != data.equipment:
			return false
		equipment = data.equipment
		for entry in data.items:
			if not entry is Dictionary or not entry.get("item") is Dictionary:
				return false
			var item: Dictionary = entry.item
			if not valid_id(item.get("id")) or items.has(item.id) or not DEFAULTS.has(item.get("slot")):
				return false
			if not item.get("name") is String or item.name.strip_edges().is_empty() or item.get("rarity") not in ["R", "SR", "SSR"]:
				return false
			items[item.id] = item
		var cursor = data.nextCursor
		if cursor == null:
			break
		if not valid_id(cursor) or cursors.has(cursor) or data.items.is_empty():
			return false
		cursors[cursor] = true
		path = "/api/collection?after=" + cursor.uri_encode()
	if not apply_equipment(equipment):
		return false
	# Neither payload carries an account ID. Check the browser cookie again
	# before publishing in case another tab changed the session.
	var identity := await read_data(get_request, "/api/me")
	return identity.get("accountId") == owner


func can_equip(slot: String, id) -> bool:
	if loading or failed or saving or not selections.has(slot) or selections[slot].itemId == id:
		return false
	return id == null or (items.has(id) and items[id].slot == slot)


func apply_equipment(equipment: Dictionary) -> bool:
	var names := {}
	for slot in DEFAULTS:
		var selection = equipment.get(slot)
		if not selection is Dictionary or not selection.has("itemId"):
			return false
		var revision = selection.get("revision")
		if not (revision is int or revision is float) or revision < 0 or revision > 9007199254740991 or revision != floor(revision):
			return false
		var id = selection.itemId
		if id == null:
			names[slot] = DEFAULTS[slot]
		elif id is String and items.has(id) and items[id].slot == slot:
			names[slot] = items[id].name
		else:
			return false
	selections = equipment
	equipped = names
	return true


func valid_id(value) -> bool:
	return value is String and not value.is_empty() and value.length() <= 128 and ("_" + value.replace("-", "_")).is_valid_ascii_identifier()
