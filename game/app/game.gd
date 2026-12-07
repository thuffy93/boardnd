extends Node
## Autoload "Game": wires a Host and a Client together and runs the beat.
##
## - Solo: a Host and this console's Client in the same process, joined by
##   an in-memory link. Same code path as networked play.
## - Hosting: as solo, plus an ENet server so friends can join the world.
## - Joining: only a Client, talking to someone else's host over ENet.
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
var mode := ""  # "", solo, host, join
var world_name := "world"
var _enet: ENetMultiplayerPeer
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
	if listen:
		_enet = ENetMultiplayerPeer.new()
		var err := _enet.create_server(PORT, 8)
		if err != OK:
			status.emit("Couldn't open port %d (%s)." % [PORT, error_string(err)])
			_enet = null
			mode = "solo"
		else:
			_enet.peer_connected.connect(func(id): host.connect_client(id))
			_enet.peer_disconnected.connect(func(id): host.disconnect_client(id))
			status.emit("Hosting on port %d." % PORT)
	client = Client.new()
	# Guests' moves reach a listening host over the network: smooth those.
	client.delay = INTERP_DELAY if mode == "host" else 0.0
	host.connect_client(LOCAL)
	var party: Array = [] if host.world.accounts.has("host") else \
		[WorldDef.new_character("hero", char_name if char_name != "" else WorldDef.CLASSES[cls].name, cls)]
	client.login("host", party)
	_flush()
	return OK


## Joins someone else's world.
func join(address: String, player_name: String, cls: String) -> Error:
	stop()
	_enet = ENetMultiplayerPeer.new()
	var err := _enet.create_client(address, PORT)
	if err != OK:
		_enet = null
		return err
	mode = "join"
	client = Client.new()
	client.delay = INTERP_DELAY
	var guest := WorldDef.new_character("hero", player_name, cls if WorldDef.CLASSES.has(cls) else "fighter")
	_enet.peer_connected.connect(func(_id):
		client.login(player_name, [guest])
		status.emit("Connected. Entering the world..."))
	_enet.peer_disconnected.connect(func(_id):
		status.emit("Lost the connection to the host.")
		events.emit([{"t": "disconnected"}]))
	status.emit("Connecting to %s..." % address)
	return OK


func stop() -> void:
	if host and mode != "join":
		host.save_to(save_path())
	if _enet:
		_enet.close()
	_enet = null
	host = null
	client = null
	mode = ""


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
	if client == null:
		return
	client.advance(delta)
	if _enet:
		_enet.poll()
		_receive_enet()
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
	if mode == "join":
		_ping_acc += delta
		if _ping_acc > 2.0:
			_ping_acc = 0.0
			client.ping(Time.get_ticks_msec())


## Moves messages along: client -> host, host -> clients (in-memory for this
## console's own client, ENet for everyone else).
func _flush() -> void:
	for _i in 4:
		var moved := false
		if client and not client.outbox.is_empty():
			var out := client.outbox
			client.outbox = []
			moved = true
			for m in out:
				if host:
					host.receive(LOCAL, m.duplicate(true))
				elif _enet:
					_put(1, m)
		if host and not host.outbox.is_empty():
			var out := host.outbox
			host.outbox = []
			moved = true
			var local_evs: Array = []
			for pair in out:
				if pair[0] == LOCAL:
					local_evs.append_array(client.receive(pair[1]))
				elif _enet:
					_put(pair[0], pair[1])
			_emit(local_evs)
		if not moved:
			break


func _put(peer: int, msg: Dictionary) -> void:
	_enet.set_target_peer(peer)
	_enet.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	_enet.put_packet(var_to_bytes(msg))


func _receive_enet() -> void:
	var evs: Array = []
	while _enet.get_available_packet_count() > 0:
		var from := _enet.get_packet_peer()
		var msg = bytes_to_var(_enet.get_packet())
		if not (msg is Dictionary):
			continue
		if host:
			host.receive(from, msg)
		else:
			evs.append_array(client.receive(msg))
	_emit(evs)


func _emit(evs: Array) -> void:
	if not evs.is_empty():
		events.emit(evs)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		stop()
		get_tree().quit()
