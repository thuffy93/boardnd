# Homeland study: what the decomp says about its design

Studied 2026-12-05 from ~/homeland_decomp (source, docs, translation tables).
**Reference only.** We borrow structure and ideas; never code, text, art,
names, places or characters. Evidence keys: `scripts.tsv:<id>` (translated
script), `game.tsv` / `code.tsv` (string tables), or a source path. Claims
marked *(inferred)* were not directly confirmed.

## 1. The big picture

Homeland is a **persistent, player-hosted story world**. One console is the
world (the God), up to 35 Questers live in it (18 offline), and the world
keeps running while people come and go. Almost every system serves that:
shared quest state, catch-up news, avatars that stay behind, safety nets so
one person leaving can't break things for everyone else.

## 2. World

- **One big world per Homeland**: 326 maps (`MAP_MAX 0x146`,
  SZoneManager.cpp). Hierarchy: region > area > zone. About 75 overworld areas
  (towns, plains, roads, caves) and about 100 hand-made dungeon floors
  (8-floor labyrinth, 10-floor tower, mines).
- **Story state swaps whole maps**: e.g. a spring and the same spring dried
  up, a field and the same field gone dark, a festival version of a city.
- **Zones stream on demand**: they load when someone enters, sleep when
  empty, and are evicted oldest-first. At most 36 are loaded and 5 update
  per frame, round-robin.
- **Travel:**
  - lamps in the hub that open once you've visited a town's altar, and can close again;
  - warp to a bonded friend (costs POW);
  - return-to-town / escape, allowed per map.
- **Hub ("Park")**: who's online, preset help requests, the lost-property
  keeper, hiring allies, the world-status board.
- **Weather/time of day:** no evidence in the code *(inferred absent)*.
  World-scale change is scripted ("the world fell into a deep sleep",
  darkness spreading), not simulated.

## 3. Story: incidents on a stage graph

- **Incidents are the unit of story**: about 30 arcs, each a numbered step chain
  ending in Done or **Failed**. Steps can be optional. Arcs are grouped as
  Main, One-shot or Other. NPC "requests" are steps inside arcs.
- **The world moves through stages (BOX0 to BOX4).** Each stage state is named
  by the incident threads still live (e.g. `BOX2A_Lost_Junk`), so **unsolved
  incidents carry forward and mix with new ones**. Some outcomes fork later
  stages. Players see "The flow of the world has changed!" `scripts.tsv:14754`
- **A world ends on one of about 14 "big incident" endings** (classic,
  a monster-clan takeover, turf war, prison break, darkness, and others), so
  each hosted world is one telling. Replaying and solving incidents you
  missed "opens up a different history". `scripts.tsv:00086`, `13603`
- The solo campaign is a linear 10-chapter story through the same regions
  *(chapter split inferred)*. Online and replay worlds use the stage graph.
- **Rumours** are NPC barks that point at real hidden places. A **news
  board** sums up the world in one line per active state, plus an event log,
  so people who drop in catch up.
- **Valuables** (key items) go to a lost-property keeper if their holder
  leaves or loses them, so one player can't soft-lock everyone.
- **Citizen dialogue** is gated by story state.
- **Multiplayer cutscenes**: players queue to join; the one talking drives the
  scene, bystanders watch, and pages auto-advance by text length. A zone
  can lock during a scene.
- **Judgement**: an all-seeing higher power scores your deeds into Clear
  Points at the ending. Retrying after a fall costs points.

## 4. God (the host player)

- **Three views**: world map (area tiles with player counts), dungeon map
  (floor tiles), and a zone detail view (where Miracles are aimed).
  **The map fills in only as Questers explore it**, and God can only descend
  where Questers are. God follows Questers rather than possessing anyone.
- **Miracles (24 slots, unlocked with Clear Points):**
  - whisper (free);
  - three tiers of lightning, which can hit Questers;
  - lure monsters;
  - summon a monster from the area's current incident;
  - strength boost, heal, revive (cost grows with the target's level);
  - four kinds of treasure chest, one of them evil (capped per zone);
  - eight golems, 100 to 4000 POW;
  - two **once-per-world world-changers** that turn the running world into a
    turf war or a prison break (everyone must be gathered at the hub).
- **Golems and summons only work during an active incident**, so God's
  meddling stays tied to the plot. Nothing can be cast during locked scenes.
- **God POW** comes from Questers' monster kills (exp/3 + 1) and from coins they
  offer through a phone in town. It is capped at 100,000, has no regeneration
  *(inferred)*, and is saved with the world.
- **God earns Clear Points** when the big incident is solved, more for more
  Questers guided. The tutorial says to keep it fun, but God "can even be mean".
- **Social costs:**
  - pausing freezes everyone, with countdowns, and is refused during scenes;
  - destroying the world kicks everyone, forfeits points and blocks
    hosting for about an hour;
  - kicks last until the next pause;
  - God sets a retry penalty;
  - only God can save.
- **No solo God mode**: playing as God needs the network.

## 5. Social systems

- **Hand-holding** is consensual: one player offers, the other takes. It forms
  **chains** with one leader. The chain warps together and can't leave a
  downed member behind.
  - **Holding hands powers you up** (max Life/POW scale with chain size), but
    attacks then **cost POW**.
  - Your hands must be free, so you can't carry things.
  - It's a puzzle key: pulling blocks, dragging objects, chests that need
    N people, a game of tag.
  - A curse status forces hands together.
- **Friend book**: everyone you've held hands with (up to 35). A bond lets
  you warp to that friend and send them private messages.
- **Mascots** are your bodies or classes (about 11 tribes, each with a trait:
  shares power, makes barriers, turns invisible, revives anywhere, disguises).
  There is one mascot per world, and each mascot levels separately.
- **House-sitters**: when you log out, your mascot stays in the world.
  Others can recruit it as an AI companion (up to 4), with owner permissions:
  anyone, bonded friends only, or no one. When you return you may be
  somewhere new.
- **Chat for kids**: messages are built from a word list, plus preset
  broadcast requests ("take me along", "I'm lost"). Shouts reach God too.
- **World modes**: an auto-balanced 5-team turf war (newcomers are auto-bonded to
  their team) and **contagion** events where hand-holding converts other players.
  Some arcs start only if everyone agrees.
- **Leaving a world** loses that world's items and Exp. Persistent at home:
  mascots, cosmetics, Clear Points, unlocked Miracles.

## 6. Characters and combat

- **Stats**: Life, POW (the technique resource), Power, Speed, Wisdom.
  Levels 1-50 with fixed growth per mascot (no point allocation). Exp can
  be lost, and so can levels.
- **Slots**: Weapon / Shield / Accessory (enemies can knock each off), plus
  four cosmetic slots.
- **Combat is not real-time action.** Monsters are visible on the map;
  coming within about 3 units **binds** you into a fight right there, with
  several monsters able to bind you at once. **Each player action is a
  turn** (Attack, Guard, Technique, Item, Flee). Then each bound monster rolls
  to respond, with odds set by Speed difference (about 40% to 95%).
  `SMonster::OnActionTurn`
  The feel comes from timing: multi-hit rhythms, area hits that ripple
  across targets, slow heals (see COMBAT_FEEL.md).
- **About 220 techniques**: physical feats (combos, barrages, guard-breaks,
  sure hits), tricks (steal, disguise as a monster, chest or corpse, vanish,
  push/pull/swap, item fusion/dupe), spell tiers (four elements, heals,
  revive, drain, buffs/debuffs, status, reflect walls).
- **Status effects are mechanical:**
  - fear: you're easier to dodge;
  - confused: random actions and random walking;
  - paralysed or asleep: can't dodge;
  - blind: misses;
  - unseen: monsters skip turns, any hit reveals you;
  - silenced: no spells;
  - **letter-sealed**: spells containing a sealed letter are blocked;
  - poison: 3 per tick, bad poison 20 per tick;
  - panic: may trigger after a big hit.
- **Monsters**: 289 stat entries in about 30 families with variants. Movement
  modes: wander, watch, follow, run away, return. Allies within call range join
  the fight. Tricks: fake death, mimic chests, splitting. Each zone has up to
  16 weighted spawn events, approved by the zone script.
- **Items**: about 370 (weapons that cast spells or change rewards, shields with
  effects, charms, consumables, valuables, about 200 quest items). There is a shared
  economy in which shop stock is world-global. Exp is split as base / sqrt(party);
  everyone gets the full coin drop.
- **Falling**: you lie down and can be revived by spell, item, God or Exp. Going
  home halves your coin and adds to a penalty rate.

## 7. What this means for us

1. **Our combat premise was wrong.** We built action combat "like
   Homeland". Homeland's is *turn-per-action on the open map*, made to feel
   lively by timing. That is closer to the user's original tabletop
   instinct, and to making the tabletop depth (stats, techniques, statuses)
   readable. Decision needed: keep action, adopt Homeland's hybrid, or
   blend them (e.g. hybrid with timing windows).
2. **Story should be incidents on a stage graph**, not a road: step chains
   with fail states, unsolved threads carrying forward, several possible
   endings per world, rumours and a news board, and map variants for state.
   This is the "open world, non-linear" the user asked for, and it is very
   data-driven.
3. **The world is persistent and hosted.** Design for drop-in: shared
   flags, catch-up news, house-sitters, a lost-property safety net.
4. **God has a clear, bounded toolset** that is plot-gated and player-funded.
   A solo AI Keeper would be *new* (Homeland had none), and is a real
   differentiator.
5. **Hand-holding is richer than we thought**: power-up with a POW cost,
   chain travel, puzzle key, consent-based bonds, contagion modes.
6. **Crypto-relevant structures already exist**: player-funded god power
   (offerings), a meta-currency across worlds (Clear Points), cosmetics made
   from it, persistent avatars working in others' worlds (house-sitters), and
   a shared shop economy.

## 8. Second pass (2026-12-07): dungeons, God's economy, persistence

Three read-only passes over the decomp, focused on what the synthesis needs
(docs/DESIGN.md). Evidence keys as above; *(inferred)* where not stated.

### Incidents climax in dungeons
- Most arcs end underground. The jobs are: reach a depth and beat a boss;
  fetch or charge a key item; solve a puzzle (fragments into a crest); rescue
  a lost NPC who gives a key; destroy spawners; escape a tower (a whole-world
  mode). `scripts.tsv:14754` (debug menus listing every incident's steps).
- Story state changes dungeons: guards appear, an army takes a mountain,
  chests appear, a labyrinth goes dark, golems wake. Roaming NPCs move
  between zones as the story advances.
- Dungeon layouts are fixed; spawns are weighted and approved by the zone's
  script.
- Discovery: NPC requests, "heard from" gossip (some steps need three
  sources), world notices, summons, a status board phrased "It seems...",
  rumours in the news, and God's whispers.
- **Non-linear:** several threads are live at once and stage keys stack
  them. One gate has several alternative openers (a festival, a locksmith,
  a freed prisoner). Arcs chain (finishing one starts the next; one counts
  as done when the villain steals the thing). Arcs have per-stage variants.
- **Failure is real and forks the world:** a wrong choice fails an arc; a
  failed repair puts the villains in charge and the finale becomes a prison
  break, with its own failure ending. Others can solve incidents while you're
  offline. Valuables go to lost property so nothing soft-locks.
- 14 endings; the stage branch and earlier outcomes choose which finale is
  open. Regions open by story gates; lamps open by visiting a town's altar.
  No fog of war.

### God's economy
- **Offerings:** a phone in town takes a message plus coins, which become
  God's power. The giver is named in a broadcast and in a 500-line public
  log ("Notices"). The giver gets nothing back but thanks.
- **Clear Points:** Questers are scored on deeds in three praise tiers; a
  retry halves carried coin and adds 5% to a penalty rate (max 50%); the
  payout is score × (100 − penalty)%. God earns points when the big incident
  is solved, more for more Questers guided; a saved "Guided" count is shown
  when browsing worlds. Destroying the world forfeits them.
- Points buy, across worlds: mascots (after an ending teaches the recipe),
  accessories (given at endings), and miracle unlocks (100–600). The two
  world-changers aren't bought; endings grant them.
- Summons, lures and golems work only where an incident is active; a summon
  costs the incident's average monster value; nothing during scenes.
- God's chests are short-lived boxes anyone may open once (3–4 openers),
  rolling an instant effect; one kind always releases a monster.
- No bank. Face-to-face gifting and remote sending of items or coins.

### Persistence and social
- **Per world:** items, coins, levels. **At home, across worlds:** name,
  Clear Points, mascot and accessory unlocks; for God, miracle unlocks and
  the Guided count.
- Cosmetics: Head, Face, Chest, Back; about 60, flavour only, joke items
  included; earned at endings; kept at home.
- Hand-holding keys: doors and chests that count people ("%d more people"),
  pull-blocks, and dragging a heavy washed-up gift to an NPC, one reward per
  person, with a world-wide stock that refills.
- World modes, started by God only with everyone gathered at the hub and
  only before the world goes too far: a turf war (13 camps, diminishing
  points, captured monsters join you) and a contagion (secret offerings at a
  shrine wake a king; the cursed convert others; garlic and the king's
  defeat end it). Shared counters: a festival that needs 10 volunteers.
- Rescue: spend your own Exp to revive a friend; downed players can be
  towed in a chain *(inferred)*; preset "help me" calls reach God too.
