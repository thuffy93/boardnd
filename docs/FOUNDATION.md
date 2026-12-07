# Foundation: Homeland first, design open

Status: adopted 2026-12-05. The game is being re-founded on Homeland's
systems (structure and ideas only; see HOMELAND_STUDY.md and the provenance
rule there). The earlier design layer (the Mouse Guard-style sheet, weather
exposure, the 7-day festival clock, camping, the lamplighter theme, the dice
session and the TypeScript prototype) was removed; it is in git history.
Content is a neutral placeholder world (`game/content/world_def.gd`) until
the game's own design replaces it. Design direction past the foundation is
deliberately open.

## What the foundation is

| Homeland system | In the build |
|---|---|
| **Five stats**: Life, POW, Power, Speed, Wisdom | `WorldDef.CLASSES` base + rate per level; `Growth.stats`; `Zone.derive` adds gear |
| **Classes with fixed growth** (Homeland's mascots), no points to spend | fighter / scout / mage placeholders; Exp table scaled per class |
| **Techniques cost POW**, learned at set levels: combos, area hits, heals, revives, status attacks, spells from Wisdom | `WorldDef.TECHNIQUES`; `Zone._technique`, `_quester_hit`; fight ring / own ring → Technique ring |
| **Mechanical statuses**: poison, sleep, paralysis, blind, silence | `WorldDef.STATUSES`; `Zone._add_status`, `_tick_status`; wards on gear |
| **Bind-on-proximity fights, one action = one turn**, monster answers its target and newcomers, others by Speed | `Zone._respond`, `reply_chance` (curve from the study). Our addition: the parry ring |
| **Falling**: lie down until revived (technique, item, or a hand up that costs the fallen Exp); a whole-party fall sends you home for half your coin | `Zone._finish_act` revive, `_wipe` |
| **Coin per player**, full coin drop to every player near a kill, Exp split by sqrt(party) | `WorldState.add_bol`, `Zone._spoils` |
| **Weapon / shield / accessory** slots, 12-slot bag, valuables to sell | `core/items.gd` |
| **Incidents** as step chains ending done or failed; rumours; notice board | `WorldDef.INCIDENTS`, `TALKS`; `WorldState._progress` |
| **Stages advance as incidents resolve** (no clock); incidents left open fail at their fail_stage; the ending reflects the outcomes | `WorldState._advance`, `WorldDef.ending` |
| **Hub with lamps** that open once a place's altar is lit | town `lamp` (warp, needs `altarLit`) |
| **Monster movement modes**: lurk, wander, watch (keep a distance), run (keep away); fight; give up and return home | `Zone._tick_monster`, `_wake`, `_step`, `_wander`; per-monster `move`/`aggro`/`roam`/`keep`/`leash` |
| **Calling allies** into a fight | `call` radius; `Zone._wake` emits `callAllies` |
| **Weighted spawn events** per place, rolled when a zone opens | map `spawns` + `WorldDef.GROUPS`; `Zone._spawn` |
| **Rest at a healer** | town `healer` (`action: "rest"`) |
| **Hand-holding chains** (consensual; head first, up to `CHAIN_MAX`). Rank = others standing in the chain here: max Life ×(1+`CHAIN_LIFE`·rank^0.6), max POW ×(1+`CHAIN_POW`·rank), Life/POW keep their share. Linked swings drain POW (free when empty). Each class lends a technique; wards cover the chain. Members trail the one ahead, the fallen are towed, the chain travels and warps together, logging off lets go | `WorldState.chains`/`link`/`unlink`; `Zone._link`, `_unlink`, `_restack`, `link_cost`, `chain_wards`, `_chain_owners`; requests `link`/`unlink`; rings: Join hands / Take hand / Let go; `test/chain_tests.gd` |
| **House-sitters** (others' characters left in the world) | stand-in: the hiring hall (`{hire: class}`), up to `PARTY_MAX`, dismissable |
| **Persistent hosted world**, zones, accounts, scenes, menus, floating text, audio slots | below |

## Dungeon floors (prototype, 2026-12-06)

The Mystery Dungeon hybrid is being prototyped on this foundation (see
docs/HYBRID_STUDY.md §3 and §7). **The rules are the same everywhere.**
Caves differ only as places:
- generated floors (`core/floor_gen.gd`) and stairs;
- POW that doesn't regenerate underground;
- a floor clock;
- a faint that leaves your pack for a rescue.

The lost-property keeper and rescue requests live in the world state.

## Not built yet (Homeland foundation still to come)

1. **Hand-holding, the rest**: group puzzles (things that need N holding
   hands), the friend book (bonds, warp to a friend), chain-only travel.
2. **God mode**: the host's own role. A map that fills in as players
   explore, Miracles paid with POW earned from players' kills, tied to the
   active incident.
3. **Whole-map variants** by story state (today only things appear/vanish).
4. **Real house-sitters** (logged-off players' characters stay recruitable)
   and a **lost-property** keeper for key items.
5. Word-list chat, the mascot/class roster at Homeland's breadth (220
   techniques, 370 items is Homeland's scale, not a target).

## Engine: host, zones and clients (adopted 2026-12-05)

Modelled on Homeland's split (structure only, no code): a world **Host**
(`game/net/host.gd`) and player **Clients** (`game/net/client.gd`), both
transport-agnostic. `Game` (autoload) joins them in memory for solo play and
over ENet (port 9003) for hosting/joining, so every mode runs the same path.

- **Zone manager.** Zones open when someone enters, update while occupied
  (at most 5 per host step, round-robin, as Homeland's SZoneManager does),
  sleep when empty, and are evicted after two minutes empty.
- **Owners.** Characters carry an `owner`; `Zone.enter/leave` move one player's
  characters in and out. Talk, scenes and travel are per player; a hire
  appears to everyone in the zone like an arrival.
- **Validation.** The host only accepts requests after login, for your own
  characters, in the zone you stand in (Homeland's host checks the same).
- **Visibility.** A client hears events and per-tick deltas only for its own
  zone. A full snapshot on arrival, then changed fields only. Your own
  reported movement is never echoed back.
- **Requests.** Non-move requests carry an id; a character can't send another
  until the host acks (Homeland's WaitMessage state). Moves are sent only
  when they change.
- **Accounts and saving.** `world.accounts[name] = {sheets, bol, map, x, z}`;
  the host saves `user://world.world` every 60 s and on quit (versioned,
  `var_to_str`). Returning players bring nothing; a new player brings one
  level-1 character of the class they picked.
- **Dev:** `-- --host`, `-- --join=ADDR --name=N --class=C`.

## Engine: scenes, menus, items, growth, sound (adopted 2026-12-05)

Second slice of engine pieces modelled on Homeland's structure (no code,
assets or text borrowed). Content using them is placeholder until the
redesign.

- **Scenes** (`core/scene.gd`, data in `WorldDef.SCENES`). Host-run command
  lists: `say` (with balloon markup), `wait`, `camera`, `fade`, `music`,
  `sfx`, `ops`, `if`. A scene belongs to one player: their characters only
  accept `page`/`skip` while it runs; everyone in the zone sees its balloons;
  camera/fade/music events carry the owner. Speech waits on the owner's
  page (10-tick debounce) or moves on after 900 ticks a page. Skip still
  applies every `ops`. Triggers: map `scenes: [{on: "enter", scene, once, if}]`
  and the `{scene: id}` op.
- **Balloon markup** (`ui/balloon.gd`): `{s:N}` letters/second, `{w:N}`
  pause frames, `▼` wait-for-press page, `■` clear-and-continue, `★` hold.
  Typing blips skip punctuation; talk balloons hide 3 s after finishing.
- **Rings are the interface** (decided 2026-12-06; `ui/menu_stack.gd`,
  `ring_menu.gd`, `list_menu.gd`, `input_repeat.gd`; built in
  `world/commands.gd`). Everything you do in the world, fights included,
  is chosen on a ring. Only walking happens without one.
  - **Act** (E/Enter/Space, pad A, the Act touch button, or a tap on
    something) opens a ring around what's in front of you:
    - a person: no ring, you just talk;
    - a thing: Use, Read, Rest, Travel or Search, plus Look;
    - an obstacle: Break;
    - a monster: Fight, or Look (reads its mood: lurking, wandering,
      watching, skittish);
    - a friend: Give, Technique, Item, or Lead (one of yours);
    - a fallen friend: Help up, Technique, Item.
    Tapping something out of reach walks you up to it first. With nothing
    in front of you, Act opens your own ring.
  - **Your ring** (R, right click, pad X, the Menu touch button): Backpack,
    Technique, Gear, Status, Journal, Chat, Options.
  - **The fight ring** stays up around you for the whole fight: Attack,
    Technique, Guard, Item, Help up (with a fallen friend in reach), Flee.
    It rebuilds itself every frame (what you can afford, "Attack again!"
    on a combo beat). When a blow winds up at you it swings to Guard by
    itself, so the same confirm press parries; it swings back after.
  - Techniques, items and who-to-use-it-on are rings too. Backpack, gear
    and status are lists. Rows show the item text and what wearing it would
    change; item ring: Use, Equip, Give, Throw away.
  - **Input.** Taps and clicks choose directly; a tap off the ring backs out
    (the fight ring ignores that); a right click is cancel. Keys and
    D-pad/A/B drive the top menu. The stack ignores the press that opened a
    menu until it's released, and repeat fires at 0, 10, then every 3 frames.
- **Items** (`core/items.gd`, `WorldDef.ITEMS`). 12-slot bag; weapon/shield/
  charm slots; consumables (Life, POW, cures, revive); valuables (can't be
  thrown away, sold to a merchant). Gear adds stats (life/pow/power/speed/
  wisdom/def) or changes play: `parry` (window multiplier), `exp` (Exp
  multiplier), `ward` (statuses it keeps off). Using an item in a fight is a
  timed action the foe may answer. Giving works between any characters
  within 3 units (other players too).
  Loot things (`action: "loot"`, once-flag) and monster `drops`.
- **Growth** (`core/growth.gd`, `WorldDef.CLASSES`). Fixed per-class growth,
  no points; `exp_for(L) = mult·12·(L−1)^1.7`, cap 50. Foes give `exp`
  split by √(characters within 16 units); incidents give 40 to the finishing
  party. A hand up costs the fallen a tenth of their level's span and can
  drop a level. `Zone.derive()` recomputes numbers from level + gear.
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
- **Dev**: `-- --demo-menus=S [--demo-shot=PATH]` skips the scene, opens the villager's ring and (optionally) screenshots it.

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
  to the window. Only shown within 40 m of the controlled character.
- **Options** (`app/settings.gd`, `ui/options_menu.gd`, `user://settings.cfg`):
  music and effects volume (Music/Effects audio buses), text speed (scales
  balloon typing and `{s:N}`), fight zoom (camera zoom and cut-in), and
  fullscreen. From the title and the field ring.
- **Real audio** replaces the synthesized placeholders by name: see
  `game/audio/README.md`.
- **Dev**: `-- --demo-polish=S` shows stacked floating text, then options.
