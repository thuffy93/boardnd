# Console design: tabletop depth, console feel

Status: adopted 2026-12-04. Supersedes the dice-forward play loop in DESIGN.md
for the Godot build. The TS rules core (and its Godot port in `game/core/`
session/dice/conflict) is kept as reference but no longer drives play.

## The principle

Tabletop depth lives in the **numbers and the choices**, never in a dice
tray. The player plays the world in real time; the sheet decides how well.

| Tabletop thing         | How it reaches the player | In the build |
|------------------------|---------------------------|--------------|
| Weather tests          | **Implicit**: exposure builds while you stand in the storm; shelters drain it. Tired, then Sick, arrive on their own. | `Zone._tick_quester` exposure |
| Gust "twists"          | **Diegetic**: the trees roar (warning), then the wind shoves you back. Read it, then dash shelter to shelter. | `RoadDef.STORM` warn/gust cycle |
| Obstacle tests         | **Authored + stat-gated**: a scout (Scout 2+ / Pathfinder 3+) finds the gap; anyone else hacks through the thorns. No roll. | `_interact` bramble |
| Social conflict        | **Explicit choice, stat-decided**: choose what to say; who speaks (their Heart, Lore, Brawn) decides if it lands. No roll. | `RoadDef.TOAD_TALK` |
| Fight conflict         | **Homeland's hybrid** (revised 2026-12-05 after the decomp study): come close and you are *bound* into the fight on the open map. Each action (Attack, Technique, Steady, Flee, help a friend up) is a turn; then the monster may answer. It always answers its target and newcomers; others by a Speed curve taken from Homeland. Nobody waits for anyone. Our addition: its wind-up is a closing ring, and guarding as it turns gold **parries** (no damage, it reels, you riposte). Techniques cost Wild; Double Strike has a beat bonus. | `Zone._respond`, `_parry`, `RoadDef.TECHNIQUES` |
| Conditions             | **Indirect**: Tired = slower moves and recovery; Hurt = HP cap at 75%; Sick = weaker hits; Angry = can't help others up. | `Zone.move_speed`, `max_hp`… |
| Helping                | **Social / spatial**: stand by a downed friend and hold E. Companions do it too. | revive act |
| Players' Turn / camp   | **Explicit, short**: one pick each at the Waystone fire (cure a condition, or journal for an Ember). | `Hud.open_camp` |
| Failure                | **Forgiving**: a wiped party wakes by the home lanterns, Hurt. Nobody dies on the road. | `Zone._wipe` |

## Architecture borrowed from Homeland's engine (structure only)

- **One host runs the zone** (`core/zone.gd`) at 30 ticks a second. Solo play
  hosts locally (`app/game.gd`); a networked host replaces only that node.
- **Clients report their own positions**; the host trusts them, but refuses
  moves while a creature is busy (attacking, acting, flinching, down).
- **Fights are turn-per-action on the open map** (see HOMELAND_STUDY.md section 6).
- **Actions are requests.** The host starts a timed state: wind-up, then the
  hit frame (resolved then, against wherever everyone *is*), then recovery. It
  sends back `swing`, `windup`, `hit`, `miss`, `whiff`, `guardBroken`,
  `downed`, `condition`… events. The client only performs them.
- **Creature kinds**: quester, monster, npc, object (the bramble takes hits).
- **Companions are driven like other players' consoles**: through the same
  request API, never by touching state.
- Deterministic: same seed + same requests = same fight (tested).

## The open world (adopted 2026-12-05)

The game is no longer one road walked out and back. Following Homeland's
world structure (ideas only):

- **Many places joined by exits** (`content/vale_def.gd` MAPS): the Hollow
  hub, the Old Root Road, Waystone Rise, Brookmill, Barrow Hills, the
  Mirewood. Each is its own zone; walking into an exit travels.
- **Incidents, not a route**: the Dark Road, the Silent Mill, Bones on the
  Hill. Steps complete in whatever order the party manages, and most have
  several solutions (lamp oil from Gravel, Nettle or Hob; the grave-lantern
  by Heart, Lore, Bol or a fight).
- **Rumours and a notice board**: people point at real places; doing a step
  also teaches you about an incident you hadn't heard of.
- **The world moves on** (`core/vale.gd`): sleeping ends the day; stages turn
  on days 3, 5 and 7, and trouble left alone grows (a second skeleton, a
  stormier road, the mill lost on day 5, the dead on the road). On day 8 the
  Festival of Lamps arrives and the ending reflects what you solved.
- **Lantern travel**: a relit Waystone links to the Hollow's lantern tree.
- A wipe costs a day: the party wakes at the inn, Hurt.

## Still to come

- Keeper (God) play: watch from above and spend Keeper POW on miracles (drop
  supplies, call the wind, send a creature) for a human or AI Keeper.
- More monsters with distinct telegraphs; skills as special moves (Healer's
  mend, Scout's dash) on the same request/state path.
- Networking: the event and request shapes are already the wire format.

## Engine: host, zones and clients (adopted 2026-12-05)

Modelled on Homeland's split (structure only, no code): a world **Host**
(`game/net/host.gd`) and player **Clients** (`game/net/client.gd`), both
transport-agnostic. `Game` (autoload) joins them in memory for solo play and
over ENet (port 9003) for hosting/joining, so every mode runs the same path.

- **Zone manager.** Zones open when someone enters, update while occupied
  (at most 5 per host step, round-robin, as Homeland's SZoneManager does),
  sleep when empty, and are evicted after two minutes empty.
- **Owners.** Questers carry an `owner`; `Zone.enter/leave` move one player's
  Questers in and out. Talk, camp, travel and sleep are per player.
- **Validation.** The host only accepts requests after login, for your own
  Questers, in the zone you stand in (Homeland's host checks the same).
- **Visibility.** A client hears events and per-tick deltas only for its own
  zone. A full snapshot on arrival, then changed fields only. Your own
  reported movement is never echoed back.
- **Requests.** Non-move requests carry an id; a Quester can't send another
  until the host acks (Homeland's WaitMessage state). Moves are sent only
  when they change.
- **Night.** The day turns only when every connected player is asleep; then
  every zone is rebuilt and everyone wakes where they slept.
- **Accounts and saving.** `vale.accounts[name] = {sheets, map, x, z}`; the
  host saves `user://vale.world` every 60 s and on quit (versioned,
  `var_to_str`). Returning players bring nothing; new guests bring one
  character from `content/guests.json`.
- **Dev:** `-- --host`, `-- --join=ADDR --name=N --calling=C`.

## Engine: scenes, menus, items, growth, sound (adopted 2026-12-05)

Second slice of engine pieces modelled on Homeland's structure (no code,
assets or text borrowed). Content using them is placeholder until the
redesign.

- **Scenes** (`core/scene.gd`, data in `ValeDef.SCENES`). Host-run command
  lists: `say` (with balloon markup), `wait`, `camera`, `fade`, `music`,
  `sfx`, `ops`, `if`. A scene belongs to one player: their Questers only
  accept `page`/`skip` while it runs; everyone in the zone sees its balloons;
  camera/fade/music events carry the owner. Speech waits on the owner's
  page (10-tick debounce) or moves on after 900 ticks a page. Skip still
  applies every `ops`. Triggers: map `scenes: [{on: "enter", scene, once, if}]`
  and the `{scene: id}` op.
- **Balloon markup** (`ui/balloon.gd`): `{s:N}` letters/second, `{w:N}`
  pause frames, `▼` wait-for-press page, `■` clear-and-continue, `★` hold.
  Typing blips skip punctuation; talk balloons hide 3 s after finishing.
- **Menus** (`ui/menu_stack.gd`, `ring_menu.gd`, `list_menu.gd`,
  `input_repeat.gd`; built in `world/commands.gd`). A stack where the top
  menu owns input; the press that opened a menu is ignored until released;
  repeat fires at 0, 10, then every 3 frames. R / right click opens the
  ring: fight ring (Attack, Technique, Guard, Item, Flee) or field ring
  (Backpack, Gear, Status, Journal, Chat). Backpack rows show the item text
  and what wearing it would change; item ring: Use, Equip, Give, Throw away.
- **Items** (`core/items.gd`, `ValeDef.ITEMS`). 12-slot bag; weapon/shield/
  charm slots; consumables; valuables (can't be thrown away, sold at
  Nettle). Gear changes play: `parry` (window multiplier), `exp` (Exp
  multiplier), `shelter` (weather exposure multiplier), plus atk/dmg/def/
  spd/life. Using an item in a fight is a timed action the foe may answer.
  Giving works between any Questers within 3 units (other players too).
  Loot things (`action: "loot"`, once-flag) and monster `drops`.
- **Growth** (`core/growth.gd`, `ValeDef.GROWTH`). Fixed per-calling rows,
  no points; `exp_for(L) = mult·12·(L−1)^1.7`, cap 20. Foes give `exp`
  split by √(Questers within 16 units); incidents give 30 to the finishing
  party. A wipe costs a quarter of the current level's span and can drop a
  level. `Zone.derive()` recomputes numbers from level + gear.
- **HUD**: gauges whose length grows with max health, a chip that drains
  after 0.4 s; an Exp bar; the level-up window merges gains for 50 frames
  then holds 90.
- **Audio** (`app/audio.gd` autoload, `app/synth.gd`, `app/sfx_ledger.gd`,
  `app/sound.gd` static front). Two music channels with 2 s crossfades;
  slots field/battle/danger/event chosen per player (only your own fight
  brings battle music), scene `music` overrides, jingles duck the music. A
  16-player effect pool; the same effect within ±1 frame merges, keeping
  the louder. All sound is synthesized placeholder until real audio exists.
- **Client travel**: events and deltas for the destination zone are held
  while the screen fades and played on arrival.
- **Dev**: `-- --demo-menus=S` skips the scene and opens the ring and bag.

## Engine: smoothing, floating text, options, real assets (adopted 2026-12-05)

- **Movement smoothing** (`net/interp.gd`). The client keeps 20 position
  samples per remote creature, stamped with the host tick, and draws them
  3 ticks (100 ms) in the past, blending between samples; past the newest
  it extrapolates up to 4 ticks unless the step was a teleport (> 1.5 per
  tick). The client's host clock advances per frame and eases toward each
  delta's tick (snaps if 15+ off). Solo play uses no delay; a listening host
  smooths its guests; a joiner smooths everyone else.
- **Floating text** (`ui/float_lines.gd` rules, `ui/float_layer.gd`
  drawing): 3 lines per creature, 18 px push easing 2 px/frame, 120-frame
  life fading over the last 100 at 0.8 alpha, damage numbers pop 28→18 px
  over 8 frames on a dark box. Sizes are Homeland's 480-line pixels, scaled
  to the window. Only shown within 40 m of the controlled Quester.
- **Options** (`app/settings.gd`, `ui/options_menu.gd`, `user://settings.cfg`):
  music and effects volume (Music/Effects audio buses), text speed (scales
  balloon typing and `{s:N}`), fight zoom (camera zoom and cut-in), and
  fullscreen. From the title and the field ring.
- **Real audio** replaces the synthesized placeholders by name: see
  `game/audio/README.md`.
- **Dev**: `-- --demo-polish=S` shows stacked floating text, then options.
