# The Pit: a brainrot storybook on the Homeland engine

> **2026-12-07:** docs/DESIGN.md is now the design of record: how troubles,
> dungeons, God, persistence and DMT fit together, and the order of work.
> This file keeps the details of what's built (the dive, items, art).

Status: direction set 2026-12-06. This supersedes FOUNDATION.md's design
layer. Classes, stats, techniques, turn-based fights, stages and incidents
are leaving the live loop, and their code is being cleaned out. What we keep
from Homeland is its world model: a God-hosted persistent world, places that
load when someone is in them, hand-holding, rescue and lost property, and
the host as God. Provenance is unchanged: ideas only from the decomp, never
its code, art, text or names. No real meme IP either: every character is
our own.

## The loop

1. Hold hands with friends in town.
2. Dive into a dungeon: generated Mystery Dungeon-style floors.
3. Grab junk by walking over it. It's carried, and at risk.
4. Monsters bonk you down, and half your carried loot spills. Friends help
   you up.
5. Stay too long and the floor collapses in waves toward the way out.
   Whatever stands on a crumbled tile falls to the next floor, loot and
   all. Off the bottom is the abyss: you wake in town and your pack is left
   behind for a rescue.
6. Climb out and everything you carried is banked.

Built: game/core/zone.gd (junk, bonks), collapse.gd, god.gd; tests in
test/pit_tests.gd.

## God

The host plays the dungeon. God earns chaos from drama, not cruelty:

| Event | Chaos |
|---|---|
| Close escape mid-collapse | up to +15 |
| Fall survived | +5 per floor |
| Rescue | +10 |
| Banked haul | +10% of it |
| Grab | +1 |
| Bonk | +1 |
| Wipe | +2 |

Chaos is spent on miracles: Golden Bait, Wake the Dead, Marked, Blessed
Junk, Shake and Brace. God's screen is a live map of the floor (G).

## Theme: a picture book that lost the plot

A cozy storybook world. The narrator starts sweet and comes apart the
deeper you go:

- 1F: "Once upon a time, a brave little toaster went downstairs."
- 3F: "the toaster is in the walls now. we don't talk about it."

- **Floors are chapters:** a page-turn transition and a chapter title card.
- **Characters:** object-head critters, a body with a dumb thing for a head
  (a toaster, a teapot, a boot, a cabbage). All original.
- **Monsters:** bedtime things gone wrong: sock goblins, a shushing
  librarian ghost, a teddy that's too big, the Lamp that Watches.

## The story so far (in the game now)

The first chapter is written in the storybook voice over the engine's
existing story (internal ids unchanged; see content/world_def.gd).

- **Crumbwick**, the hub. Money is **Crumbs**. Grandpa Bulb (a lightbulb)
  gives the main quest; Mrs. Cabbage gossips; the Friend Hall hires
  Toastlings, Cabbages and Teapots; the Lost & Found keeps fallen packs;
  the Nap Mat gets you back on your feet.
- **The Great Night-Light** (main): it went out on Night-Light Hill, at the
  end of the Bedtime Road, so the bedtime things get ideas. Bring it
  **Glow Juice**: from the Lamp that Watches (its bridge toll), Auntie
  Teapot in the Bedtime Marsh, or the Bubble Miller.
- **The Bubble Mill:** rubber ducks jam the stream; no bubbles, ruined baths.
- **The Toybox Hills:** forgotten toys won't sleep because the Bandit Crow
  stole the **Lullaby Box**. Too-Big Teddy is up and about.
- **Little Boot Is Lost** (request): down the Pit, on 3F.
- **The Pit's monsters:** Too-Big Teddy (lurks), Sock Goblin (wanders),
  Shushing Ghost (watches, calls friends), Dust Bunny (runs).
- **Chapters:** the engine's stages are shown as chapters; trouble left
  alone gets worse as the pages turn. Endings are "The End: ...".
- **The narrator:** cheerful, put-upon, a little unhinged ("BONK! ...
  Nobody is surprised."). God's miracles read as someone turning the pages.

## The world: Homeland's connected map, with Mystery Dungeon floors below

- **Above ground:** hand-made, persistent regions, each one a chapter.
  - Crumbwick (hub town)
  - the Sock Forest
  - the Bathtub Sea
  - Grandma's Attic
  - the Bedtime Marsh

  They are joined by exits, as Homeland's places are. God's changes and the
  server's shared goals reshape them over the world's life; new chapters
  open the way Homeland's stages did.
- **Dungeon entrances in every region:** generated floors themed by their
  region, with its own tiles, monsters and junk table. Where you dive
  decides what you find.
- **The cellars are connected:** deep floors of different dungeons share an
  underworld, and a collapse can drop you into another region's dungeon.
  You climb out somewhere unfamiliar, far from home with your haul.
- **The wilds:** generated outdoor stretches between the hand-made places,
  re-rolled each season. Hubs and landmarks stay put.

## Items: unique instances, ready to mint later

Every piece of loot is an **instance**, not a type. Each field is flat, so
it maps one to one onto a table (an onchain MUD table, an ERC-1155/721
contract's metadata, or just our save):

| Field | Meaning |
|---|---|
| `uid` | unique in its world: world id plus serial |
| `base` | the item kind: name, model, slot, base value |
| `rarity` | 0 Mid · 1 Bussin · 2 Goated · 3 Unhinged · 4 Cursed (names are placeholders) |
| `traits` | 0–2 rolled quirks: Soggy, Haunted, Upside-Down, Glittered, Fell Far, … |
| `world` | the world it was found in |
| `found_by`, `found_on` | first finder, and the floor |
| `fell` | floors fallen while carried |
| `rescued_by` | who brought it home from a lost pack, if anyone |
| `value` | sale value: base × rarity × traits × depth |

- **Rolling:** deeper floors roll higher rarity. Falling with an item can
  add *Fell Far*. Blessed Junk raises the rarity of what's on the floor.
- **Wearables:** slots are head, face, back, hand and aura. Any prop can be
  a head.
- **Risk:** wear your best into a dungeon to show it off. Wiped, it goes
  into your pack, which you or a friend can rescue.
- **Trading:** hold hands in town and offer an item.

### Minting: undecided

A host can edit their own save, so items from home-hosted worlds can be
faked. The options:

1. Only minted items cross between worlds; their value is social.
2. Only official worlds mint.
3. Anyone hosts for fun; only official worlds mint.

MUD (Lattice) fits as the onchain layer for item instances, trades, the
world registry and DMT tips or burns. It won't run the live game at 30
ticks a second, and it doesn't settle trust: something trusted still has to
sign mints. Item instances are designed so any of these options works
later.

DMT (Arbitrum) is optional and kept off the live loop. Never paid dives,
paid odds, or paying in to win a payout. Steam doesn't allow games that
issue crypto or NFTs, so a DMT build and a Steam build would be separate;
that choice is still open.

## Art: pop-up book (leaning A)

- **The leaning: route A.** Paper-cutout characters, monsters and
  wearables (2D sprites, which wearables layer onto) stand in a 3D
  diorama: toon floors, paper grain, ink outlines, pastel light, a page
  turn between floors.
- **Route B:** low-poly 3D with object heads. The fallback.
- **Renderer:** Godot's Compatibility renderer (GL / WebGL2) only, for web,
  phones and low-end machines.
- **Web needs:** a WebSocket or WebRTC transport, and a hosted or relayed
  host.

## Order of work (done through step 4; the rest moved to DESIGN.md §9)

1. Item instances: rarity, traits, history (`core/loot.gd`).
2. Clean out the dead turn-based combat code.
3. A one-floor art test of route A.
4. Retheme the text: narrator, chapter titles, monsters, town.
5. Regions, themed dungeons, connected cellars, wilds.
6. Wearable slots on the cutouts; trading by hand-holding.
