extends Node
## Dedicated server entry (docs/WEB.md): runs the world with no player of
## its own, for browsers to join over WebSocket.
##   godot --headless --path game res://app/server.tscn -- [--port=9003]
##       [--seed=N] [--world=name] [--tls-cert=cert.crt --tls-key=key.key]
##       [--god=name]  (only this player may take the God seat; default:
##                      whoever claims it first)
## Without TLS it serves ws://, which works from http pages and native
## builds. Pages served over https need wss://, so give it a certificate.


func _ready() -> void:
	var port := Game.PORT
	var seed := -1
	var cert := ""
	var key := ""
	var god := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed = int(a.get_slice("=", 1))
		elif a.begins_with("--world="):
			Game.world_name = a.get_slice("=", 1)
		elif a.begins_with("--tls-cert="):
			cert = a.get_slice("=", 1)
		elif a.begins_with("--tls-key="):
			key = a.get_slice("=", 1)
		elif a.begins_with("--god="):
			god = a.get_slice("=", 1)
	var tls: TLSOptions = null
	if cert != "" or key != "":
		var c := X509Certificate.new()
		var k := CryptoKey.new()
		if c.load(cert) != OK or k.load(key) != OK:
			printerr("[server] couldn't read the TLS certificate or key")
			get_tree().quit(1)
			return
		tls = TLSOptions.server(k, c)
	if Game.start_server(port, seed, tls) != OK:
		get_tree().quit(1)
		return
	Game.host.god_name = god
