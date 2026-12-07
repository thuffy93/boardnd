extends Node
## Autoload "Game": wires a Host and a Client together and runs the beat.
##
## - Solo: a Host and this console's Client in the same process, joined by
##   an in-memory link. Same code path as networked play.
## - Hosting: as solo, plus a server so friends can join the world.
## - Joining: only a Client, talking to someone else's host.
## - Server (`start_server`, app/server.tscn): only a Host, no player of its
##   own, so browsers can join a world that runs somewhere else.
##
## Transport: ENet (UDP) between native builds by default; WebSocket (TCP,
## same port number) in the browser, on a dedicated server, with `--ws`, or
## when the address is a ws:// or wss:// URL. Browsers can't use ENet and
## can't host (docs/WEB.md).
##
## The presentation (World) only sees the Client: `zone` and `story` are its
## mirrors, `request()` goes through it, and `events` carries what the host
## said. Like Homeland's host the world is saved while it runs.

signal events(evs: Array)
signal status(text: String)

const TICK := 1.0 / Zone.TICK_RATE
const PORT := 9003  # Homeland's world host listened on 9003 too
const LOCAL := 1  # the host's own client id
const SAVE_EVERY := 60.0
const INTERP_DELAY := 3.0  # ticks (100 ms) that a joiner draws others in the past

var host: Host
var client: Client
var autoplay := false
var mode := ""  # "", solo, host, join, server
var world_name := "world"
var _net: MultiplayerPeer  # ENet or WebSocket: both carry the same messages
const KEYS_PATH := "user://keys.cfg"
const RECONNECT_WAITS := [1.0, 2.0, 4.0, 8.0, 15.0]  # seconds before each retry
var _join := {}  # address, name, sheets, url, tries: what a reconnect repeats
var _next: Client  # the Client a reconnect logs in with, until its zone arrives
var _next_evs: Array = []
var _retry_in := -1.0
var _acc := 0.0
var _save_acc := 0.0
var _ping_acc := 0.0

var zone: Dictionary:
	get: return client.zone if client else {}
var story: Dictionary:
	get: return client.story if client else {}
var mine: Array:
	get: return client.mine if client else []


func _ready() -> void:
	autoplay = OS.get_cmdline_user_args().has("--autoplay")
	get_tree().auto_accept_quit = false
	status.connect(func(t): print("[net] ", t))


## True in a browser build: no ENet, no hosting, WebSocket only.
static func is_web() -> bool:
	return OS.has_feature("web")


## Whether this console talks WebSocket rather than ENet.
static func uses_ws() -> bool:
	return is_web() or OS.get_cmdline_user_args().has("--ws")


## Where a join goes over WebSocket. A full ws:// or wss:// URL is used as
## is. A bare address gets the game's port. In a browser, an empty address
## means the server the page came from: from an https page that's
## wss://<host>/ws, through the TLS proxy (deploy/Caddyfile); from an http
## page (local testing), ws://<host>:9003 straight to the game server.
static func ws_url(address: String, web_host := "", web_https := false) -> String:
	address = address.strip_edges()
	if address.contains("://"):
		return address
	if address == "":
		address = web_host if web_host != "" else "localhost"
		if web_https:
			return "wss://%s/ws" % address
	var scheme := "wss" if web_https else "ws"
	return "%s://%s" % [scheme, address if address.contains(":") else "%s:%d" % [address, PORT]]


## The page's own host and whether it is https (browser builds only).
static func _page() -> Array:
	if not is_web():
		return ["", false]
	var host_name = JavaScriptBridge.eval("location.hostname", true)
	var https = JavaScriptBridge.eval("location.protocol", true)
	return [String(host_name) if host_name != null else "", String(https) == "https:"]


## Opens a listening peer: WebSocket (optionally with TLS) or ENet.
func _listen(ws: bool, port := PORT, tls: TLSOptions = null) -> Error:
	var err: Error
	if ws:
		var p := WebSocketMultiplayerPeer.new()
		err = p.create_server(port, "*", tls)
		_net = p
	else:
		var p := ENetMultiplayerPeer.new()
		err = p.create_server(port, 8)
		_net = p
	if err != OK:
		_net = null
		return err
	_net.peer_connected.connect(func(id): if host: host.connect_client(id))
	_net.peer_disconnected.connect(func(id): if host: host.disconnect_client(id))
	return OK


## Runs a world with no player of its own: a dedicated server that
## browsers (and native builds with --ws) join. TLS needs a certificate and
## key (`--tls-cert=`, `--tls-key=`) so https pages can reach it as wss://.
func start_server(port := PORT, seed := -1, tls: TLSOptions = null) -> Error:
	stop()
	host = Host.load_from(save_path())
	if host == null:
		host = Host.new_world(seed if seed >= 0 else randi())
	var err := _listen(true, port, tls)
	if err != OK:
		status.emit("Couldn't open port %d (%s)." % [port, error_string(err)])
		host = null
		return err
	mode = "server"
	status.emit("Serving %s on port %d." % ["wss" if tls else "ws", port])
	return OK


func save_path(name := world_name) -> String:
	return "user://%s.world" % name


func has_save(name := world_name) -> bool:
	return FileAccess.file_exists(save_path(name))


## Starts (or continues) a world on this console. `listen` opens it to
## others. A new player starts with one character of class `cls`.
func start_world(fresh: bool, listen := false, seed := -1, cls := "fighter", char_name := "") -> Error:
	stop()
	host = null if fresh else Host.load_from(save_path())
	if host == null:
		host = Host.new_world(seed if seed >= 0 else randi())
	mode = "host" if listen else "solo"
	if listen and is_web():
		status.emit("A browser can't host: playing on your own.")
		mode = "solo"
	elif listen:
		var err := _listen(uses_ws())
		if err != OK:
			status.emit("Couldn't open port %d (%s)." % [PORT, error_string(err)])
			mode = "solo"
		else:
			status.emit("Hosting on port %d." % PORT)
	client = Client.new()
	# Guests' moves reach a listening host over the network: smooth those.
	client.delay = INTERP_DELAY if mode == "host" else 0.0
	host.connect_client(LOCAL)
	host.god_cid = LOCAL  # a listen host plays God over its own world
	var party: Array = [] if host.world.accounts.has("host") else \
		[WorldDef.new_character("hero", char_name if char_name != "" else WorldDef.CLASSES[cls].name, cls)]
	client.login("host", party)
	_flush()
	return OK


## Joins someone else's world. The account key this console was given for
## that name on that host (if any) goes with the login.
func join(address: String, player_name: String, cls: String) -> Error:
	stop()
	var guest := WorldDef.new_character("hero", player_name, cls if WorldDef.CLASSES.has(cls) else "fighter")
	_join = {"address": address, "name": player_name, "sheets": [guest], "tries": 0}
	remember_name(player_name)
	var err := _dial()
	if err != OK:
		_join = {}
		return err
	mode = "join"
	client = Client.new()
	client.delay = INTERP_DELAY
	return OK


## Opens the connection for `_join` and logs in once it's up. On a
## reconnect the login goes to a fresh Client (`_next`) while the old one
## keeps the last picture on screen; it takes over once the zone arrives.
func _dial() -> Error:
	var err: Error
	var address: String = _join.address
	if uses_ws() or address.contains("://"):
		var page := _page()
		address = ws_url(address, page[0], page[1])
		var p := WebSocketMultiplayerPeer.new()
		err = p.create_client(address)
		_net = p
	else:
		var p := ENetMultiplayerPeer.new()
		err = p.create_client(address, PORT)
		_net = p
	if err != OK:
		_net = null
		return err
	_join.url = address
	_net.peer_connected.connect(func(_id):
		var c: Client = _next if _next else client
		c.login(_join.name, _join.sheets, load_key(_join.url, _join.name))
		status.emit("Connected. Entering the world..." if _next == null else "Back in. Finding your place..."))
	status.emit("Connecting to %s..." % address)
	return OK


## The connection is gone (or never came up). In the world, try again a
## few times, waiting longer each time: a phone that slept or a tab that
## was hidden comes back as itself. Otherwise give up and say so.
func _dropped() -> void:
	if _net:
		_net.close()
	_net = null
	var was_in := client != null and (client.in_world() or _next != null)
	if was_in and int(_join.tries) < RECONNECT_WAITS.size():
		_retry_in = RECONNECT_WAITS[int(_join.tries)]
		_join.tries = int(_join.tries) + 1
		if _next == null:
			status.emit("Lost the connection. Reconnecting...")
		return
	_next = null
	_retry_in = -1.0
	status.emit("Lost the connection to the host." if was_in else "Couldn't reach the host.")
	events.emit([{"t": "disconnected"}])


func _redial() -> void:
	_next = Client.new()
	_next.delay = INTERP_DELAY
	_next_evs = []
	if _dial() != OK:
		_dropped()


## The name this console last joined with; a fresh console gets a random
## one so strangers on a public server don't all arrive as the same person.
static func remembered_name() -> String:
	var cfg := ConfigFile.new()
	cfg.load(KEYS_PATH)
	var n := String(cfg.get_value("me", "name", ""))
	if n == "":
		n = ["Wren", "Moss", "Pip", "Bramble", "Fig", "Sprout", "Nib", "Tansy"].pick_random() + str(randi_range(10, 99))
	return n


static func remember_name(player_name: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(KEYS_PATH)
	cfg.set_value("me", "name", player_name)
	cfg.save(KEYS_PATH)


## Account keys, kept per host and name (user://keys.cfg; IndexedDB in a
## browser).


static func load_key(url: String, player_name: String) -> String:
	var cfg := ConfigFile.new()
	cfg.load(KEYS_PATH)
	return String(cfg.get_value(url, player_name, ""))


static func save_key(url: String, player_name: String, key: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(KEYS_PATH)
	if String(cfg.get_value(url, player_name, "")) == key:
		return
	cfg.set_value(url, player_name, key)
	cfg.save(KEYS_PATH)


func stop() -> void:
	if host and mode != "join":
		host.save_to(save_path())
	if _net:
		_net.close()
	_net = null
	host = null
	client = null
	mode = ""
	_join = {}
	_next = null
	_retry_in = -1.0


## Finishes a trip: the new zone (already sent by the host) takes over.
## Returns what happened there meanwhile, for the World to perform once
## the new place is built.
func arrive() -> Array:
	return client.arrive() if client else []


func request(id: String, req: Dictionary) -> bool:
	if client == null:
		return false
	var sent := client.request(id, req)
	if sent and req.type != "move":
		_flush()
	return sent


func chat(text: String) -> void:
	if client:
		client.chat(text)
		_flush()


func _physics_process(delta: float) -> void:
	if client == null and host == null:
		return
	if client:
		client.advance(delta)
	if _retry_in >= 0.0:
		_retry_in -= delta
		if _retry_in < 0.0:
			_redial()
	if _net:
		_net.poll()
		if mode == "join" and _net and _net.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			_dropped()
		else:
			_receive()
	_acc += delta
	while _acc >= TICK:
		_acc -= TICK
		if host:
			host.step()
		_flush()
	if host:
		_save_acc += delta
		if _save_acc >= SAVE_EVERY:
			_save_acc = 0.0
			host.save_to(save_path())
	if mode == "join" and _next == null and _net:
		_ping_acc += delta
		if _ping_acc > 2.0:
			_ping_acc = 0.0
			client.ping(Time.get_ticks_msec())


## Moves messages along: client -> host, host -> clients (in-memory for this
## console's own client, the network for everyone else).
func _flush() -> void:
	for _i in 4:
		var moved := false
		var sender: Client = _next if _next else client
		if sender and not sender.outbox.is_empty():
			var out := sender.outbox
			sender.outbox = []
			moved = true
			for m in out:
				if host:
					host.receive(LOCAL, m.duplicate(true))
				elif _net:
					_put(1, m)
		if host and not host.outbox.is_empty():
			var out := host.outbox
			host.outbox = []
			moved = true
			var local_evs: Array = []
			for pair in out:
				if pair[0] == LOCAL:
					if client:
						local_evs.append_array(client.receive(pair[1]))
				elif _net:
					_put(pair[0], pair[1])
			_emit(local_evs)
		if not moved:
			break


func _put(peer: int, msg: Dictionary) -> void:
	_net.set_target_peer(peer)
	_net.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	_net.put_packet(var_to_bytes(msg))


func _receive() -> void:
	var evs: Array = []
	while _net.get_available_packet_count() > 0:
		var from := _net.get_packet_peer()
		var msg = bytes_to_var(_net.get_packet())
		if not (msg is Dictionary):
			continue
		if host:
			host.receive(from, msg)
		elif _next:
			_next_evs.append_array(_next.receive(msg))
		elif client:
			evs.append_array(client.receive(msg))
	if _next and _next.refused != "":
		# The host won't have us back (say the name's key changed): stop.
		_join.tries = RECONNECT_WAITS.size()
		status.emit(_next.refused)
		_dropped()
		return
	if _next and _next.in_world():
		# Reconnected: the fresh Client takes over, with what it heard.
		client = _next
		_next = null
		_join.tries = 0
		evs = _next_evs + evs
		_next_evs = []
	if client and client.key != "" and _join.has("url"):
		save_key(_join.url, client.name, client.key)
	_emit(evs)


func _emit(evs: Array) -> void:
	if not evs.is_empty():
		events.emit(evs)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		stop()
		get_tree().quit()
