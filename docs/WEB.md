# Playing in a browser (web build)

Decided 2026-12-06. The Pit should open from a link on desktop and phone
browsers, the way viral vibe-coded games do: no install, no store. The
same build serves both. Native apps can come later. Godot facts here are
from the 4.7 "Exporting for the Web" docs.

## What the browser allows

- **Renderer:** Compatibility (WebGL 2) only. The project's `.web` renderer
  override already defaults to `gl_compatibility`, and `game/run.sh`
  already plays in Compatibility on WSL, so the web look is the one we test.
- **Threads:** off (`variant/thread_support=false`). Since 4.3 that's the
  default, it needs no special server headers, it suits itch.io, Poki and
  CrazyGames, and it behaves on iOS.
- **Network:** no ENet, UDP or TCP. Only WebSocket, WebRTC and HTTP. **A
  browser can't host.** Background tabs, and phone screens that lock, pause
  the game and can drop the connection.
- **Saves:** `user://` lives in IndexedDB, and private browsing doesn't
  keep it. The host saves the world, so in practice this only covers
  settings.
- **Audio:** browsers start sound only after the first tap or key. The
  title screen needs a tap anyway.

## How the game handles it

- **Transport** (`app/game.gd`): one `MultiplayerPeer`, ENet or
  WebSocket, carrying the same messages. WebSocket is used:
  - in a browser;
  - on the dedicated server;
  - with `--ws`;
  - when a join address is a `ws://` or `wss://` URL.
  Otherwise native builds keep ENet. Both use port 9003 (ENet on UDP,
  WebSocket on TCP).
- **Join addresses** (`Game.ws_url`): a bare address gets `ws://` and port
  9003. In a browser, an empty address means the server the page came
  from:
  - from an https page: `wss://<host>/ws`, through the TLS proxy;
  - from an http page (local testing): `ws://<host>:9003`.
- **Browser title screen:**
  - "Play online" joins the page's server;
  - "Play alone" plays solo;
  - "Another server" is optional, for joining somewhere else;
  - there's no Host button.
  A fresh browser gets a random name (like "Tansy75") so strangers don't
  collide. Afterwards the console remembers the last name used.
- **Account keys:** the host gives each new guest account a random key, and
  only that player's console receives it. It's stored in `user://keys.cfg`,
  per server and name. Without the key, nobody else can log in under that
  name.
- **Reconnect:** if the connection drops while you're in the world (a phone
  sleeps, a tab is hidden), the game redials after 1, 2, 4, 8 and 15
  seconds. It logs in with the key, and that replaces the old connection
  even if the server hasn't noticed it's gone. The last picture stays on
  screen until the zone comes back. After five failures it returns to the
  title screen.
- **Touch:** on touch screens, a drag stick sits bottom-left
  (`ui/touch_stick.gd`). Tap-to-walk and the Act, Menu, Switch and Journal
  buttons were already there.
- **Hosting from a browser** falls back to playing solo, with a toast
  explaining why.
- **Dedicated server** (`app/server.tscn`, `Game.start_server`): a host
  with no player of its own, serving WebSocket. A remote guest can't log
  in as the account named `host`.

  ```
  npm run godot:server -- --port=9003 --world=pit [--seed=N]
                          [--tls-cert=fullchain.pem --tls-key=privkey.pem]
  ```

  An https page can only reach `wss://`, so a public server needs a TLS
  proxy in front of plain `ws://` (the deploy kit below), or its own
  certificate.
- **Export:** the `Web` preset in `game/export_presets.cfg` (committed: it
  holds no secrets). `npm run godot:web` builds into `dist/web/`, and
  `npm run godot:web-serve` serves it at http://localhost:8060 for a
  quick test. Godot's 4.7.2 export templates must be installed under
  `~/.local/share/godot/export_templates/4.7.2.stable/`. The editor's
  Export dialog can download them.
- **Tests:** `game/test/web_tests.gd` covers:
  - URL handling;
  - a real loopback check: a dedicated server, a WebSocket joiner (through
    the `/ws` path) that gets the zone picture, its key, a dropped
    connection that reconnects as the same player, a stranger refused the
    name, and the reserved `host` name;
  - the touch stick.
- **Checked in a browser** (headless Chromium, emulating an 844×390 touch
  phone): the title screen, "Play online" joining a local dedicated
  server, and the stick walking the character.

## Deploying (deploy/)

One box with Docker:
1. Build the web files: `npm run godot:web`, into `dist/web/`.
2. Point a domain at the box.
3. Run `PIT_DOMAIN=pit.example.com docker compose -f deploy/docker-compose.yml up -d --build`.

That starts two services:
- **game:** the dedicated server (`deploy/Dockerfile`, Godot 4.7.2
  headless, world `pit`), with saves on a volume;
- **caddy:** automatic HTTPS, the web build at `/`, and `/ws` proxied to
  the game.

The game can also go on itch.io while the server runs elsewhere. In that
case players need the server's address in "Another server" (as
`wss://<domain>/ws`); a later change could bake a default server address
into the build.

## God on a dedicated server

God is a seat a connected player takes. A listen host holds it itself. On
a dedicated server, press G to claim it; the first to claim it gets it,
and it frees up when they log off. Start the server with `--god=name` to
reserve it for one player (their account key guards the name). The host
sends the seat holder a view of the floor it watches six times a second
(`godView`, built by `God.view`), and casts go through the host
(`{"t": "god", "do": "cast"}`), so chaos and miracles stay host-side.

## Still to do

1. **A real host:** pick a domain and a box, then run the deploy kit.
2. **Phone polish:**
   - the keyboard help line at the top ("WASD/click...") still shows on
     phones, and should change or hide;
   - the title panel is sized for desktop.
3. **Load size:** the web build is about 27 MB gzipped (the engine is about
   10 MB of that, the game data about 17 MB). Trimming unused models
   would help phones.
