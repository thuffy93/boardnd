# Hybrid study: retuning Homeland into a Mystery Dungeon game

Status: **partly carried forward (2026-12-06).** The user moved boardnd to
a simpler loop: hold hands, dive, grab silly loot, and get out before the
floor collapses. That loop still draws on Mystery Dungeon. Read this study
as the source of those genre elements, not as a full description of the
current game.

The user confirmed these Mystery Dungeon elements carry forward:
- generated floors and stairs (§7, `core/floor_gen.gd`);
- faint and rescue: your pack stays where you fell, and a friend can
  bring it home (§5, §7);
- the town base and job board;
- banked loot versus loot you're carrying, which is at risk until you get
  out.

The pivot, as the parallel session described it, drops turn-based ring
combat, and stages and incidents.

Lessons that still hold:
- Hunger was tried and removed (§5 Q2): don't add a survival meter the
  fiction doesn't set up.
- One rule set everywhere (§3): a place should feel different through
  its properties, never through different controls.
- A clock pushes players to beeline for the exit, so rewards need to sit
  off the shortest path (§5 Q2). This matters even more for a collapse
  timer.

The rest is the original draft (revised twice on 2026-12-06, the second
time with research).

**The approach.** Don't add a Mystery Dungeon layer next to Homeland.
Instead, retune Homeland's own mechanics until play feels like a
rescue-team dungeon crawler in the style of the Pokémon Mystery Dungeon
(PMD) spin-offs. We take genre conventions only: a team base, a job board,
generated floors. We take no species, type chart, names,
quiz or art, and as before nothing from Homeland beyond ideas. Claims about
Homeland cite HOMELAND_STUDY.md. Judgements are marked *(opinion)*.

## 1. What makes a PMD-style game feel the way it does

1. **You are a creature with a partner.** You form a team, and the team
   is your identity. *(We don't take this one; see §5 Q1.)*
2. **A base town and a job board.** You take requests (rescue someone on
   floor N, fetch an item, escort a client), dive, come back, get paid, and
   gain rank.
3. **Generated dungeons**, several floors deep, with stairs. The floors
   change on every visit.
4. **A team of up to 4 that follows the leader.** Allies act on their own
   by set tactics.
5. **Recruiting.** A beaten foe sometimes asks to join, and your roster
   grows. *(Not taken: allies come from players, house-sitters and hires,
   as in Homeland.)*
6. **A handful of moves with limited uses.** Moves are learned by level
   and you choose which few to carry.
7. **Belly.** You get hungry as you walk and eat to keep going. *(Not
   taken: tried and removed, see §5 Q2.)*
8. **Fainting costs money and items, but levels stay.** Friends can rescue
   you so you keep them.
9. **Turn-based on a grid.** Nothing happens until you act.

## 2. Homeland already has most of this

Each row is an existing mechanic, the tweak it needs, and the PMD element
that results.

| # | Homeland mechanic (built?) | Tweak | PMD element |
|---|---|---|---|
| 1 | Mascots: a body or tribe with a trait, fixed growth (classes built) | **Unchanged.** You play a mascot: a body with a trait and fixed growth, as Homeland does | Who you play (Homeland's answer) |
| 2 | Hiring hall standing in for house-sitters (built) | Unchanged, then real house-sitters: absent players' mascots fill team slots. **No monster recruiting** | Your team, made of people |
| 3 | Lead one of yours (built) | Followers trail the leader and take a tactic from a ring: Follow / Go after foes / Hold | Leader and allies |
| 4 | Hand-holding chain: travels together, can't leave the fallen (not built) | Players who link up form one team, take the stairs together and share the team cap of 4 | A co-op team |
| 5 | **Bind on proximity; each action is a turn; monsters answer by Speed; nobody waits for anyone** (built) | **Unchanged** (§3: one rule set everywhere) | Turn-based fights, multiplayer-safe |
| 6 | Techniques cost POW, learned at set levels (built) | Carry 4 techniques, which fills a 4-slot ring. Swap them in town | A few moves with limited uses |
| 7 | POW, the technique resource (built) | **Built:** underground, POW doesn't regenerate, so what you bring down is what you have. Supplies restore it. (Walking costs and starving were tried and removed.) | Attrition, in place of a belly |
| 8 | Incidents, rumours, notice board (built) | Incidents also **generate requests**: rescue X on floor 4 of the Marsh caves, deliver a cure, escort a client. Main incidents stay the story and still move the stages | Job board and rank |
| 9 | Hub lamps opened by an altar (built) | The lamps become dungeon entrances that open as the story goes on | Dungeon select |
| 10 | Homeland's multi-floor labyrinth, tower and mines; zones that open and close (zones built) | A floor is a zone generated from a seed when it opens. Stairs are an exit to the next floor's zone | Generated floors |
| 11 | Weighted spawn events per place (built) | Floor spawn tables, with a "monster house" spawn event and floor items | Floor contents |
| 12 | Calling allies; lurk, wander, watch, run, return (built) | Unchanged. These already read as dungeon AI | Monster behaviour |
| 13 | A whole-party wipe sends you home and halves your coin (built) | You also lose the bag, but not gear. Valuables go to lost property | Fainting costs |
| 14 | House-sitters and help requests ("I'm lost") (not built) | A fallen team posts a **rescue request**. Another player's team, or later an absent player's house-sitters, dives to revive them, and nothing is lost | Rescue |
| 15 | A hand up costs Exp; revive items; mechanical statuses (built) | Unchanged | Reviver items, statuses |
| 16 | God's map fills in as players explore; lure, evil chest (not built) | The host or director gets a floor map plus monster houses and trap chests | Floor map and traps |

So **about 11 of the 16 are changes to systems we've already built**. The
genuinely new pieces are:
- a floor-layout generator (rooms, corridors, walls);
- request generation;
- stairs, traps and floor items;
- ally tactics.

## 3. One rule set everywhere (decided 2026-12-06)

**Decision: Homeland's rules apply everywhere, caves included.** The user
asked whether the cave should keep the normal rules. The answer was yes:
walking and fighting are what players do every second, so they shouldn't
change when you take the stairs. Homeland itself used one rule set for both
its overworld and its dungeons. So:

- **Movement:** you walk freely and monsters move in real time,
  underground as everywhere else.
- **Fights:** you're bound at 3 units, each action is a turn, and monsters
  answer by Speed, with the parry ring.
- **Turns:** there are no step-turns (monsters moving only when you move)
  and no grid snapping. This option was prototyped briefly and then
  dropped.

Homeland's response rule is still what makes multiplayer turns work: each
player's action is a turn for that player, and nobody waits for anyone.

**The dungeon feel comes from the place, not the controls:**
- generated floors and stairs;
- caches and the setback room;
- no POW regeneration, with walking spending it;
- the floor clock;
- the faint-and-rescue rules.

These read as "this place is dangerous". You don't have to learn a new way
to play. Row 5 of the table in §2 and grid question Q3 in §5 are settled
by this decision.

## 4. What it costs in the engine

- **Floor generator** (`core/floor_gen.gd`): rooms and corridors, seeded by
  `core/rng.gd`, output as a map definition (rooms, walls, exits, things).
  Collision has to handle walls; today a map is a single `bounds`
  rectangle. *This is the largest single job.*
- **Zone changes:**
  - bind at sight range in dungeon maps;
  - steps as actions while bound;
  - a monster answer can be "move", not only "attack";
  - ally tactics;
  - house-sitters from absent players (already on the foundation list).
- **World state:** requests generated by incidents, rank,
  and rescue requests.
- **Content:** floor spawn tables, food, a trap kind or two, stairs.

Unchanged:
- accounts, saving and netcode;
- rings, scenes, items and bag;
- growth, statuses, techniques, stages;
- the zone manager, HUD, audio and floating text.

## 5. Questions, with what the research says

The research is in `reports/Mystery dungeon hybrid design research.md`,
with notes under `research_notes/`. **Its central finding:** build the game
around the faint-and-rescue loop. The other questions are tuning that keeps
that loop fair and readable. Each answer below is a leaning for the user to
decide on.

1. **Who do you play? Decided (2026-12-06): Homeland's answer, for now.**
   You play a mascot, a body or class with its own trait and fixed growth.
   Each player has one per world. There is no monster recruiting. Your
   team is made of:
   - other players;
   - house-sitters (absent players' mascots);
   - hires from the hall.

   Different mascot traits still give the team distinct roles. Role-gated
   shortcuts (a wall only a strong mascot can break, a gap only a nimble
   one can cross) make the choice matter.
2. **Is POW the belly? Decided (2026-12-06): no hunger at all.** The belly
   was built (walking spent POW, and at 0 you starved) and then removed.
   The user's reason: starving doesn't make sense in our game. Homeland
   has no hunger, and nothing in the fiction sets it up. Merging it into
   POW also made walking eat the technique resource, so a dive's tension
   was about step counts rather than fights.

   What remains:
   - **POW doesn't regenerate underground.** It's still used only for
     techniques, and supplies restore it. This is tabletop-style attrition.
   - **A per-floor clock.** The longer the team stays, the more monsters
     come. The clock never throws the team out.

   This is the research's fallback, and it's what Dungeon Crawl Stone Soup
   did when it removed food and kept a floor clock.

   Tabletop warns that a clock makes players beeline for the stairs, so
   rewards have to sit off the shortest path.
3. **Grid:** walk freely while nothing is near. Once a monster binds you,
   steps snap to an implicit grid, so distance and line of sight read like
   tiles.
4. **Fainting cost.** Lose:
   - the bag, except a 1–2 slot safe pouch;
   - half the coin *carried into the dungeon*.

   Keep:
   - gear and levels;
   - banked coin;
   - valuables, which go to lost property.

   Each player loses only their own things, even in a team wipe. The
   original "halve all coin" was the riskiest part of the first proposal,
   because it can wipe out weeks of saved coin. That is the loss the DayZ
   players in the survey resented most.
5. **Floors:** generated, with hand-made set-piece rooms and hand-made
   story and boss floors. The generator must guarantee:
   - a path to the stairs;
   - at least one loop (jaquaying);
   - one setback room and one reward room per floor (five-room dungeon);
   - a second way past anything that could block the team.

   Set pieces (a monster house, a vault, the rescue target's room) are
   placed by weighted odds that rise when none has appeared for a while.
6. **The overworld:** keep Homeland's open zones. A West Marches-style
   world, with a town base, player-chosen expeditions and rotating parties,
   is the closest tabletop match. After a wipe, the trip back to a dungeon
   entrance must be short. Koster's lesson from EverQuest is that travel
   time turns a recovery run into a chore.

### The rescue loop rules (researched)

- A fallen team can post up to about 3 rescue requests per dive. A request
  expires after a few in-world days, and an expired request falls back to
  the normal penalty, never a worse one.
- The rescuer dives a fresh version of the same floor with their own bag at
  risk. The revive spot is made dangerous on purpose.
- Rescuers keep no loot. They get rank, a thank-you gift picked by the
  rescued player, and a visible "rescued by" credit in the chronicle.
- A fallen player gets one chance to go back for their own bag. House-
  sitters of absent players can do rescues.
- Every faint shows a recap of what happened, and the recap blames no one.
  Speed-based replies and the idle-pressure timeout must not cause deaths
  the player can't explain.
- Hard line, whatever the monetization:
  - no real money to revive, recover, insure or expand storage;
  - no losses that grow while a player is offline;
  - alerts to offline friends are opt-in;
  - the faint rules are shown before every dive.
- Host presets for fainting cost and the rescue window are chosen
  when the world is made and shown to everyone who joins. This is
  tabletop's session zero, translated.

## 6. First prototype (reordered by the research)

Build a three-floor generated cave off the Grave Hills with 6–10 fights per
dive. It has:
- binds at sight range, with steps snapped to the grid while bound;
- a 4-slot technique ring;
- the POW steps-left readout and the floor clock;
- one job-board request;
- a death recap, rescue requests and a self-recovery run.

Test solo first. Then test with two players, the second acting as the
rescuer. Measure:
- whether players can say why they fainted;
- how long it takes from a wipe to the next dive;
- whether a monster bound by two players feels unfair to either of them.

House-sitters come after the prototype. They are on the foundation list
and double as rescuers.

## 7. Prototype status (built 2026-12-06)

What's in the build, under Homeland's rules (§3):

- **The Hollow Cave**, entered from the west edge of the Grave Hills.
  - It has three floors, generated by `core/floor_gen.gd` and set up in
    `WorldDef.MAPS` cave1–3.
  - Each floor is rebuilt from a new seed whenever its zone opens.
  - The generator guarantees:
    - a walkable start;
    - a reachable stairs room and things;
    - a loop;
    - one cache (the reward room);
    - one crowded setback room.
  - Floor 3 is the bottom and has a monster by the stairs.
  - The host sends the generated layout to clients with the zone picture.
- **Attrition:** underground, POW doesn't regenerate. Trail Bread
  restores 20 POW; caches have some, and the merchant sells it for 4 Bol.
  (A walking cost and starving were built, then removed: §5 Q2.)
- **The floor clock** (`Zone._clock`):
  - after 3 minutes on a floor (180 s), you get a warning;
  - then every 60/50/40 s on floors 1/2/3, a group arrives already
    hunting you, from the spawn point farthest from you.
- **The faint rule underground** (`Zone._wipe`, `_leave_pack`):
  - banked coin is safe, and gear stays on;
  - coin found in the cave is *carried* and only banks when you walk out
    alive;
  - on a wipe, each player's bag and carried coin are left in a pack where
    they fell, and a rescue request goes on the notice board;
  - valuables go to the lost-property keeper in town;
  - wipes above ground keep Homeland's half-coin rule;
  - every wipe prints a recap of the last blows.
- **Rescue** (`Zone._pick_up_pack`, `_place_packs`, `_reclaim`):
  - Your own pack: everything goes back in your bag, with the coin carried
    again.
  - A friend who finds it keeps nothing. It goes to the lost-property
    keeper (Lost Property, in town) for you, and the news credits the
    rescuer, who also gets a rescue count.
  - A rebuilt floor shows each waiting pack in a room full of monsters.
  - Requests lapse after 20 minutes of host time (`RESCUE_TICKS`).
- **A job-board request:** "Lost in the Hollow Cave". The farmhand waits on
  floor 3, and you report back to the elder. Requests (`kind: "request"`)
  don't move the world's stage or count toward its ending.
- **Dev flags:**
  - `-- --demo-cave=S [--floor=cave3]` jumps into the cave;
  - `--demo-faint=S` makes the party fall there.
- **Tests:** `test/dungeon_tests.gd`.

Not built yet:
- the 1–2 slot safe pouch;
- the rescuer's thank-you gift;
- a 4-slot technique ring;
- house-sitters doing rescues;
- host presets for fainting cost and the rescue window;
- real cave art.

The tuning numbers (clock times, pack expiry) are
first guesses waiting for a playtest.
