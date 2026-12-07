class_name WebTests
extends RefCounted
## Headless checks for the web build's networking (docs/WEB.md): the
## WebSocket transport, how join addresses become URLs, and the dedicated
## server that browsers join. These use the real Game code over a real
## loopback socket.

const GameScript := preload("res://app/game.gd")
const TEST_PORT := 19003

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_join_addresses_become_urls()
	_a_browser_joins_a_dedicated_server()
	_the_touch_stick_walks()


func _join_addresses_become_urls() -> void:
	var p: int = GameScript.PORT
	_check.call(GameScript.ws_url("10.0.0.5") == "ws://10.0.0.5:%d" % p, "a bare address gets ws:// and the game's port")
	_check.call(GameScript.ws_url("pit.example:8080") == "ws://pit.example:8080", "an address with a port keeps it")
	_check.call(GameScript.ws_url("wss://pit.example/play") == "wss://pit.example/play", "a full URL is used as is")
	_check.call(GameScript.ws_url("", "pit.example", true) == "wss://pit.example/ws",
		"in a browser, no address means the page's own server: wss://.../ws through the proxy from an https page")
	_check.call(GameScript.ws_url("", "pit.example", false) == "ws://pit.example:%d" % p, "and ws:// from an http page")


func _a_browser_joins_a_dedicated_server() -> void:
	var server: Node = GameScript.new()
	server.world_name = "web_test_server"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(server.save_path()))
	var err: Error = server.start_server(TEST_PORT, 7)
	_check.call(err == OK and server.mode == "server", "a dedicated server opens a WebSocket port")
	_check.call(server.client == null and not server.host.world.accounts.has("host"), "and has no player of its own")

	var guest: Node = GameScript.new()
	err = guest.join("ws://127.0.0.1:%d/ws" % TEST_PORT, "Wren", "scout")
	_check.call(err == OK and guest.mode == "join", "a joiner connects by ws:// URL (with the proxy's /ws path)")
	_pump([server, guest], func(): return not guest.client.zone.is_empty())
	_check.call(not guest.client.zone.is_empty() and not guest.client.mine.is_empty(),
		"over WebSocket the joiner logs in and gets the zone picture")
	_check.call(server.host.world.accounts.has("Wren"), "the server keeps the joiner's account")

	var key: String = guest.client.key
	_check.call(key != "" and String(server.host.world.accounts.Wren.get("key", "")) == key,
		"the joiner is given a key for their account")
	_check.call(GameScript.load_key("ws://127.0.0.1:%d/ws" % TEST_PORT, "Wren") == key, "and their console keeps it")

	# The connection drops (a phone sleeps): the game redials by itself and
	# comes back as the same player, even before the server notices.
	var ids: Array = guest.client.mine.duplicate()
	var old: Client = guest.client
	guest._net.close()
	_pump([server, guest], func(): return guest.client != old and guest.client.in_world())
	_check.call(guest.client != old and guest.client.in_world() and guest.client.mine == ids,
		"a dropped joiner reconnects as themselves")
	_check.call(server.host.clients.values().filter(func(c): return c.name == "Wren").size() == 1,
		"and the server holds one connection for them, not two")

	var thief: Node = GameScript.new()
	thief.join("ws://127.0.0.1:%d" % TEST_PORT, "Wren", "scout")
	thief._join.url = "unused"  # no saved key for this one
	_pump([server, thief], func(): return thief.client.refused != "")
	_check.call(thief.client.refused != "" and guest.client.in_world(),
		"someone else can't take a name without its key")

	var cheeky: Node = GameScript.new()
	cheeky.join("ws://127.0.0.1:%d" % TEST_PORT, "Host", "scout")
	_pump([server, cheeky], func(): return cheeky.client.refused != "")
	_check.call(cheeky.client.refused != "" and not server.host.world.accounts.has("Host"),
		"nobody can log in as the host's own account")

	for g in [cheeky, thief, guest, server]:
		g.stop()
		g.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://web_test_server.world"))


## Drives Game's frame loop on each instance until `done` or ~3 s pass.
func _pump(games: Array, done: Callable) -> void:
	for i in 300:
		for g in games:
			g._physics_process(1.0 / 30.0)
		if done.call():
			return
		OS.delay_msec(10)


func _the_touch_stick_walks() -> void:
	var st := TouchStick.new()
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = Vector2(100, 100)
	st._gui_input(down)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(100 + TouchStick.RADIUS * 2, 100)
	st._gui_input(drag)
	_check.call(st.vector.is_equal_approx(Vector2(1, 0)), "dragging past the rim walks at full speed that way")
	drag.position = Vector2(102, 101)
	st._gui_input(drag)
	_check.call(st.vector == Vector2.ZERO, "a thumb near the centre stands still")
	drag.index = 1
	drag.position = Vector2(100, 300)
	st._gui_input(drag)
	_check.call(st.vector == Vector2.ZERO, "another finger doesn't steer it")
	down.pressed = false
	st._gui_input(down)
	_check.call(st._finger == -1 and st.vector == Vector2.ZERO, "lifting the thumb stops")
	st.free()
