extends SceneTree

var failures := 0
var club


func _initialize():
	run.call_deferred()


func check(ok: bool, description: String):
	if not ok:
		failures += 1
		push_error(description)


func press(title: String):
	for child in club.content.get_children():
		if child is Button and child.text == title and not child.disabled:
			child.pressed.emit()
			return
	check(false, "Missing action " + title)


func capture(name: String):
	if "--capture" not in OS.get_cmdline_user_args():
		return
	await create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	var suffix := "-mobile" if club.compact else ""
	var path := "res://../looking-glass-" + name + suffix + ".png"
	check(root.get_texture().get_image().save_png(path) == OK, "Save preview")


func run():
	club = preload("res://club.tscn").instantiate()
	root.add_child(club)
	check(club.screen == "login" and club.password.get_node("Input").secret, "Masked sign-in")
	await capture("login")
	club.email.get_node("Input").text = "invalid"
	press("Sign in")
	check(club.screen == "login" and not club.email.get_node("Hint").text.is_empty(), "Invalid email")
	club.email.get_node("Input").text = club.session.DEMO_EMAIL
	club.password.get_node("Input").text = "wrong"
	press("Sign in")
	check(club.screen == "login" and club.password.get_node("Input").text.is_empty(), "Rejected sign-in")
	club.password.get_node("Input").text = club.session.DEMO_PASSWORD
	press("Sign in")
	check(club.screen == "lobby", "Demo sign-in")
	await capture("lobby")
	press("Join Room")
	press("Join demo room")
	check(club.screen == "join", "Missing code")
	club.room.get_node("Input").text = "club08"
	press("Join demo room")
	check(club.screen == "room", "Join preview")
	press("Back to lobby")
	press("+   Create Room")
	press("Create demo room")
	press("Start hand")
	check(club.table != null, "Start hand")
	await process_frame
	club.table.get_node("ClubButton").pressed.emit()
	check(club.screen == "lobby" and club.table == null, "Leave table")
	press("Collection")
	press("Cosmetic pulls")
	press("Tickets   25")
	press("Sign out")
	check(club.screen == "login" and club.session.display_name.is_empty(), "Sign out")
	print("Login and lobby failures: ", failures)
	quit(failures)
