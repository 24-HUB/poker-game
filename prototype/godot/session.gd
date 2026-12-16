extends Node

# Standalone builds have no proxy. Only an explicitly configured web host
# can opt in to the existing same-origin HttpOnly session.
const DEMO_EMAIL := "alice@example.test"
const DEMO_PASSWORD := "teatime"
const UNAVAILABLE := "Server unavailable. Please retry."
var connected := false
var live_rooms := false
var account_id := ""
var origin := ""
var display_name := ""
var reduced_motion := false


func _ready():
	if not OS.has_feature("web"):
		return
	var window = JavaScriptBridge.get_interface("window")
	reduced_motion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
	connected = window.document.documentElement.getAttribute("data-club-auth") == "same-origin"
	if connected:
		origin = window.location.origin
		live_rooms = window.document.documentElement.getAttribute("data-club-rooms") == "same-origin"


func request(path: String, body := "", method := HTTPClient.METHOD_GET) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 20
	http.max_redirects = 0
	var headers := PackedStringArray(["Accept: application/json", "Cache-Control: no-store"])
	if not body.is_empty():
		headers.append("Content-Type: application/json")
	if http.request(origin + path, headers, method, body) != OK:
		http.queue_free()
		return {"status": 0}
	var response = await http.request_completed
	http.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS:
		return {"status": 0}
	var json := JSON.new()
	var data = {}
	if json.parse(response[3].get_string_from_utf8()) == OK and json.data is Dictionary:
		data = json.data
	return {"status": response[1], "body": data}


func get_data(path: String) -> Dictionary:
	var response := await request(path)
	var body = response.get("body")
	if response.get("status") == 200 and body is Dictionary and body.get("error", true) == null and body.get("data") is Dictionary:
		return body.data
	return {}


func restore() -> String:
	var result := await request("/api/me")
	if result.status == 401:
		account_id = ""
		display_name = ""
		return ""
	if result.status == 200:
		var identity = result.body.get("data")
		if identity is Dictionary and result.body.get("error", true) == null and identity.get("accountId") is String and identity.get("displayName") is String:
			account_id = identity.accountId
			display_name = identity.displayName
			if not display_name.is_empty():
				return ""
	return UNAVAILABLE


func sign_in(email: String, password: String) -> String:
	if not connected:
		if email != DEMO_EMAIL or password != DEMO_PASSWORD:
			return "Use the sample account below."
		display_name = "Alice"
		return ""
	var result := await request("/api/auth/sign-in/email", JSON.stringify({"email": email, "password": password}), HTTPClient.METHOD_POST)
	match result.status:
		401: return "Email or password did not match."
		403:
			if result.body.get("code") == "EMAIL_NOT_VERIFIED":
				return "Verify your email before signing in."
			return "Sign-in was blocked."
		429: return "Too many attempts. Try again later."
	if result.status < 200 or result.status >= 300:
		return UNAVAILABLE
	var error := await restore()
	return error if not display_name.is_empty() else UNAVAILABLE


func sign_out() -> String:
	if connected:
		var result := await request("/api/auth/sign-out", "{}", HTTPClient.METHOD_POST)
		if result.status < 200 or result.status >= 300:
			return "Sign-out failed. Please retry."
	account_id = ""
	display_name = ""
	return ""
