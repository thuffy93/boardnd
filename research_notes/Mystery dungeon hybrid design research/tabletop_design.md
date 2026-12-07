# Tabletop dungeon and encounter design lessons for a digital co-op crawler

Scope: the *structural* principles from tabletop play (D&D, OSR and related) that carry over to a real-time-ish, PMD-style rescue-team crawler built on Homeland mechanics (see docs/HYBRID_STUDY.md). Presentation (sheets, dice, conditions) is deliberately left out, because the user rejected it earlier.

Evidence labels: **[fetched]** means I read the page; **[snippet]** means the claim comes from a search-result summary and the page itself was not read; **[memory]** means unverified recall, and those claims are kept to Gaps and Inferences.

---

## 1. Non-linear floors: Jaquaying, the Five Room Dungeon, and generating floors that aren't linear

### Takeaway
Two complementary tools. Jaquaying (loops, several entrances, several ways up and down between levels, secret routes) gives *spatial* choice. The Five Room Dungeon gives a *pacing* arc (guardian, non-combat challenge, setback, climax, reward). A generator should guarantee loops and alternative routes to the stairs as hard constraints, and use something like the five-room beats for hand-made story or boss floors and for "special room" placement.

### Cited Findings
- Justin Alexander calls the technique "xandering" (originally "Jaquaying") and builds it on Jennell Jaquays' *Caverns of Thracia*. Level 1 has **three separate entrances**, plus two conventional and **eight unconventional or secret paths** down to lower levels. [fetched] — [The Alexandrian, Jaquaying the Dungeon pt 1](https://thealexandrian.net/wordpress/13085/roleplaying-games/jaquaying-the-dungeon-part-1-the-jaquays-dungeon)
- "In a linear dungeon, the pseudo-choices the PCs make will lead them along a pre-designed, railroad-like route." Linear design "can significantly inhibit the players' ability to make meaningful strategic choices." [fetched] — [same](https://thealexandrian.net/wordpress/13085/roleplaying-games/jaquaying-the-dungeon-part-1-the-jaquays-dungeon)
- With a non-linear layout, groups can retreat, circle back, rush ahead, sneak through, or ask locals about secret routes, so "each group is actively making the dungeon their own." Alexander argues a well-connected dungeon is no harder to run than a linear one, since play still comes down to a room's exits. [fetched] — [same](https://thealexandrian.net/wordpress/13085/roleplaying-games/jaquaying-the-dungeon-part-1-the-jaquays-dungeon)
- The technique list (as summarized by commenters and the series): loops; multiple entrances; multiple connections between consecutive levels; *discontinuous* connections that skip levels (e.g. III to V); secret and unusual paths. The fetched portion did not cover sub-levels, midpoint entries or elevation shifts. [fetched, partial] — [The Alexandrian, pt 2](https://thealexandrian.net/wordpress/13085/roleplaying-games/jaquaying-the-dungeon-part-2-jaquays-techniques)
- The Five Room Dungeon, by Johnn Four (Roleplaying Tips, 2002-03), has five rooms: (1) Entrance and Guardian ("a good justification why the location remains intact"); (2) Puzzle or Roleplaying Challenge, a "trial that cannot be solved with steel"; (3) Trick or Setback ("the purpose of this room is to build tension"); (4) Climax / Big Battle ("The Big Show"); (5) Reward / Revelation / Plot Twist. It is based on Campbell's monomyth, "applies to any location with five or so areas", and five is "just a guideline". [fetched] — [Roleplaying Tips, 5 Room Dungeons](https://www.roleplayingtips.com/5-room-dungeons/)
- The Three Clue Rule: "For any conclusion you want the PCs to make, include at least three clues." Alexander extends it to "any chokepoint problem should have at least three solutions". "Permissive clue-finding" means rewarding approaches the GM didn't plan. [fetched] — [The Alexandrian, Three Clue Rule](https://thealexandrian.net/wordpress/1118/roleplaying-games/three-clue-rule)

### Inferences
- **Generator constraints that follow from Jaquaying** (inference): after building a spanning tree of rooms, add extra edges until the room graph has at least 1-2 cycles that contain the start or the stairs. Never let the only path to the stairs run through one corridor. Optionally add a "secret" edge (a breakable wall or hidden passage) and a rare skip link (a pitfall or chute that drops you two floors down). That is PMD's warp tile reinterpreted as Jaquays' discontinuous connection.
- **Loops have a specific co-op value** (inference): they let two players split up and meet again, flank, or let a fleeing ally break line of sight. HYBRID_STUDY §3's proximity binds make this matter, because a loop lets a bound player lead a monster around so that a partner can catch it from behind.
- **Three Clue Rule applied to requests** (inference): the rescue target or request item should be findable in more than one way, e.g. scent trail, an NPC hint, and a sound cue. Any obstacle that blocks progress (locked door, collapsed corridor) needs at least three bypasses: a key item, a technique, or an alternative route. This keeps generated floors from soft-locking.
- **Five rooms as a template for hand-made floors** (inference, on HYBRID_STUDY Q5): use generated filler floors, and give story and boss floors a five-beat structure. Even generated floors can place one "setback" room (a monster house or trap room) and one "reward" room (a treasure dead-end), so that each floor has an arc and isn't uniform. This answers the "samey" complaint directly.
- Recommended answer to Q5 (inference): **generated with hand-made story and boss floors**. Jaquaying is easier to guarantee by hand at key moments. The generator handles volume.

### Gaps
- I did not read Jaquaying parts 3-5 (the full technique list, including elevation, sub-levels and midpoint entries). The URL for pt 2 I fetched may in fact be pt 1's slug, and the content looked identical. The series index is at thealexandrian.net.
- I found no published algorithmic "Jaquays generator" study in this pass. Known digital approaches such as cyclic dungeon generation (Joris Dormans' *Unexplored*) are from memory and uncited here [memory].

---

## 2. Resource attrition and the exploration turn: belly, POW, and clocks

### Takeaway
Classic dungeon crawling runs on a clock. Each unit of time spent costs something: a wandering-monster check, burning light, eaten food. That cost gives every choice (search this room? rest? backtrack?) a price. The "overloaded encounter die" folds every clock into one roll. In a digital crawler, belly or POW drain per step is exactly this clock. It works only if the drain forces real trade-offs and ties to other pressures, not if it is a flat tax.

### Cited Findings
- The overloaded encounter die originated with Brendan S. at Necropraxis (original URL per discussion: necropraxis.com/2014/02/03/overloading-the-encounter-die/; that URL returned 404 in my fetch). It is one die whose faces drive *all* time-based events: wandering encounters, omens or signs of nearby monsters, torches burning out, spell durations ending. A discussant describes it as "an easy to introduce, low maintenance procedure that increases the feeling that the environment is reacting to player actions within a dungeon while exerting pressure on their resources." [fetched] — [RPG Cauldron Blog Book Club 58](https://discourse.rpgcauldron.com/t/blog-book-club-58-overloading-the-encounter-die/3685)
- Further points from the same discussion. One megadungeon variant (Gus L.) rolls it "every single turn". It helps a frequently revisited dungeon stay replayable, and helps the GM "remain surprised". Critiques: some players dislike random resource loss; a d6 is "far too chunky", so use 2d6 with expanded tables where PC activity (noise, stealth) shifts the odds; or simply put creature clues into descriptions. [fetched] — [same](https://discourse.rpgcauldron.com/t/blog-book-club-58-overloading-the-encounter-die/3685)
- Adoption: the die is said to appear in Knave 2e and Cairn 2e, and loosely in Necrotic Gnome (Old-School Essentials) adventures. [snippet] — [RPG Cauldron](https://discourse.rpgcauldron.com/t/blog-book-club-58-overloading-the-encounter-die/3685)
- Dissent: Murkdice dislikes the "full" overloaded die and prefers 2d6 with an encounter on doubles. Hexed Press is "not sure they're a fan". [snippet] — [Murkdice, Tripwire or timer?](https://murkdice.substack.com/p/tripwire-or-timer); [Hexed Press devlog](https://hexedpress.itch.io/ose-dungeoncrawl-cheat-sheet/devlog/810112/on-overloading-the-encounter-check)
- Variants: Prismatic Wasteland overloads the random encounter *table* rather than the die. Another blog uses the overloaded die as a core "peril system". [snippet] — [Prismatic Wasteland](https://www.prismaticwasteland.com/blog/overloading-the-random-encounter-table); [Was It Likely?](https://wasitlikely.blogspot.com/2019/07/the-peril-system-overloaded-encounter.html)
- Angry GM on wandering monsters and refills. Random encounters drain resources only if they give little reward, so he proposes lower XP for wandering kills, and cleared rooms re-filling with lesser threats while the party is away. Together these make each departure from the dungeon costly. Time limits are a weak tool because they push players to the shortest route rather than exploration. [fetched] — [Angry GM, Welcome to the Megadungeon: The Adventuring Day](https://theangrygm.com/welcome-to-the-megadungeon-the-adventuring-day)
- Darkest Dungeon makes the same clock digital: adventuring without food or light raises stress, which leads to Afflictions. [snippet] — [Wikipedia, Darkest Dungeon](https://wikipedia.com/wiki/Darkest_Dungeon). Its designers cite board games, Mordheim and pen-and-paper roleplay as sources. Sigman: "all the tabletop RPG sessions I've played where the psychological elements entered the game." [snippet] — [GamesBeat](https://gamesbeat.com/darkest-dungeon-designers-really-arent-sadists-were-realists/); [Superjump](https://superjumpmagazine.com/exploring-the-darkness-tyler-sigman-talks-about-co-creating-the-darkest-dungeon-games); [GDC postmortem](https://gdcvault.com/play/1023089/contactUs)

### Inferences
- **On Q2, "Is POW the belly?"** (inference): merging hunger and technique fuel into one resource is the digital equivalent of the overloaded die: one meter driven by several kinds of pressure. That is elegant and fits the OSR ethos. The tabletop critique applies, though. Players resent losses they can't foresee or influence, so drain should be **legible and influenced by play** (walking drains slowly, techniques drain fast, eating restores, maybe running drains more). Opaque random drain should be avoided. If they are merged, every technique use is also a step toward starvation. That is a real decision, and it is the point.
- **Avoid the time-limit failure mode** (inference from Angry GM): PMD-style hunger can push players to beeline for the stairs, which kills exploration and makes the non-linear floors pointless. Counter it by putting rewards *off* the shortest path (food rooms, recruitable monsters, request targets in side branches), so attrition is a price for exploring rather than a ban on it.
- **"Omens" are cheap and valuable** (inference): the overloaded die's "sign" result maps well to audio and visual tells of wandering monsters before they arrive (footsteps, a shadow, a monster-house rumble). This gives warning-then-consequence, which is fairer in real time and supports the user's dislike of menu-like play.
- **Floor clocks beyond hunger** (inference): PMD's "wind" that forces you off a floor after too many turns is an encounter clock. A gentler OSR-style version escalates spawn rate and monster rank with time spent on a floor, which matches Angry GM's "refill with lesser threats" idea. Homeland's existing weighted spawn events (HYBRID_STUDY row 11) could take a "time on floor" weight.
- Recommended (inference): try POW-as-belly in the first prototype, because the prototype exists to answer exactly this. Keep a fallback where food restores POW, but POW at 0 only disables techniques and drains Life slowly, as HYBRID_STUDY already suggests.

### Gaps
- I couldn't read the original Necropraxis post, so the exact face table is unverified. From memory [memory], it is roughly: 1 encounter, 2 omen or sign, 3 light or torch depletion, 4 local effect or location shift, 5-6 nothing or spell expiry.
- Goblin Punch, Principia Apocrypha and B/X exploration-turn procedure (10-minute turns, a wandering check every 2 turns on a 1-in-6, torches lasting 6 turns) were not fetched. The B/X numbers are from memory and need verification [memory].

---

## 3. Rest economy and the adventuring day

### Takeaway
Attrition only matters if recovery is gated. In D&D 5e, players can rest after every fight, which causes the "15-minute adventuring day" and collapses the pacing. The tabletop consensus is to keep the *decision* to rest with the players but attach a cost to it, rather than banning rest.

### Cited Findings
- Angry GM: "The players are supposed to think about when to rest. And decide to rest when they think it's the best tactical option." "We can't ban resting. We can't take control of the decision to rest away from the players." His target is "to push through six to eight encounters at a time." He also observes that "Real human beings have inertia. The longer we work at something, the more driven we are to keep working at it." The DMG guidance he cites is 1-2 short rests per adventuring day. [fetched] — [Angry GM, The Adventuring Day](https://theangrygm.com/welcome-to-the-megadungeon-the-adventuring-day)
- Angry GM calls the 15-minute workday "a very OLD criticism about D&D", says it is "a consequence of the attrition-based model and the daily replenishment of resources", and floats charging XP for a long rest. [snippet] — [Ask Angry: Charging XP for Rests](https://theangrygm.com/ask-angry-xp-for-rest-magic-item-levels/)
- Forum consensus fixes: not every fight needs to be a full-strength challenge, and resting should carry risk and reward. [snippet] — [EN World, 15-minute adventuring day threads](https://www.enworld.org/goto/post?id=5589693)

### Inferences
- **Mapping to the hybrid** (inference): a dungeon run *is* an adventuring day, and town is the long rest. PMD already gates recovery (food, Reviver items, no free full heal mid-dungeon). Keep **no free mid-dungeon full rest**. Partial recovery should cost belly or POW. A "rest spot" mid-run could exist, but it should trigger spawns or advance the floor clock (Angry GM's "make resting unattractive through design").
- Leaving a dungeon to heal should cost progress, because floors regenerate on the next visit and request timers continue. This is the "refill" pressure.
- Six to eight encounters per run is a sanity check for floor count multiplied by encounter density (inference). A three-floor prototype cave should hold roughly 6-10 meaningful fights, not 30 trash fights.

### Gaps
- I did not read the 5e DMG adventuring-day table directly. The "6-8 medium or hard encounters" figure is commonly attributed to the 2014 DMG (p. 84) [memory]. Angry GM states it as his own target.

---

## 4. Encounter variety: monster roles, reaction, morale, parley and factions

### Takeaway
Encounters stop feeling samey when (a) a fight mixes **roles** that ask different things of the party, (b) bosses have **enough actions** to threaten a full party and change phase mid-fight, and (c) not every encounter is a fight: **reaction rolls, morale and factions** mean monsters may flee, bargain, ignore you, or join you.

### Cited Findings
- 4e monster roles: brute (high damage, low defence); soldier ("well armored, get in the enemy's face and prevent them from attacking your allies"); skirmisher (mobile hit-and-run, goes for the back line); lurker (ambush); artillery (ranged); controller (area debuffs, movement control); and minions. DMG rule of thumb as quoted: build around two or three brutes or soldiers and add one or two of other roles. Roles are "great for determining behavior and tactics as well as establishing the 'feel' of a battle." [snippet; practitioner posts, not official text] — [EN World, monster roles thread](https://www.enworld.org/goto/post?id=4496419); [EN World, Roles - do they work?](https://www.enworld.org/threads/roles-do-they-work.249920/)
- Choose roles for the fight you want: "a tough fight to batter their way into the dungeon door" calls for a soldier (long fight), not a brute. A lurker suits setup-then-strike. [snippet] — [EN World](https://www.enworld.org/goto/post?id=4496419)
- Matt Colville's action-oriented monsters: boss monsters "typically don't have the tools or action economy to deal with a full party". The fix is **Villain Actions**, usable outside the boss's own turn, that escalate as the fight goes on, often with boosted HP. The idea comes from his Chain of Acheron campaign and was formalized in MCDM's *Flee, Mortals!* Warning: "Don't go overboard." [snippet; secondary summaries, original video not found] — [RJD20](https://www.rjd20.com/2019/10/my-take-on-matthew-colvilles-5e-action.html); [Bell of Lost Souls on Flee, Mortals!](https://www.belloflostsouls.net/2022/04/flee-mortals-matt-colvilles-new-monster-book-brings-a-little-4e-to-your-5e-monsters.html)
- B/X / OSE reactions and morale:
  - Reaction rolls are 2d6 bands. For hiring: 2 or less ill will, 3-5 refuse, 6-8 roll again, 9-11 accept, 12+ accept with +1 loyalty.
  - Per B/X Essentials, the reaction adjustment applies "when hiring Retainers and when interacting with monsters".
  - Monster morale is 2d6 against a morale score, failing if the roll is above it. It is checked when the first of a group dies and when the group falls to half. Undead and mindless monsters have morale 12 and never check.
  - [snippet] — [OSE SRD, Retainers](https://oldschoolessentials.necroticgnome.com/srd/index.php/Retainers); [Christian Lindke, B/X Reactions, Loyalty and Morale](https://www.christianlindke.com/bx-reactions-loyalty-and-morale.html); [Swords & Stitchery](http://swordsandstitchery.blogspot.com/2026/06/a-d100-encounter-table-tailored-for.html)
  - Sources disagree on whether Charisma modifies monster morale or reactions. [snippet] — [Lindke](https://www.christianlindke.com/bx-reactions-loyalty-and-morale.html) vs [B/X Essentials text](https://i.4pcdn.org/tg/1509982170193.pdf)
- Variant: both sides roll 2d6, the higher result decides, and close results lead to negotiation. [snippet] — [Methods & Madness / Norbert G.](https://methodsetmadness.blogspot.com/2026/11/retainers-bx-minimalist.html)
- The overloaded die's omen result also encodes ecology: signs of nearby creatures turn an encounter into a choice to avoid, prepare or ambush. [fetched] — [RPG Cauldron](https://discourse.rpgcauldron.com/t/blog-book-club-58-overloading-the-encounter-die/3685)

### Inferences
- **Roles for spawn tables** (inference): tag each monster kind with a role and have floor spawn events build *groups* from a template, e.g. 2 soldiers + 1 artillery, or 1 lurker + minions. Homeland's behaviours (lurk, wander, watch, run, call allies; HYBRID_STUDY row 12) already map: lurk is lurker, call allies is a controller or leader, run is morale. This is the cheapest anti-sameness lever.
- **Morale as a digital behaviour** (inference): a group flees when its first member falls or at half strength, and mindless kinds never flee. That gives fights a natural ending other than "kill everything", and creates chase and escape situations, which loops make interesting.
- **Reaction leads to recruiting** (inference): PMD recruits after defeat. A tabletop-flavoured version gives some monsters a *disposition* on first sight: hostile, wary (leaves you alone unless provoked), or curious (can be fed or befriended without a fight). Recruitment chance then depends on how you treated it: food offered, allies spared, beaten without killing its pack. This gives parley and avoidance outcomes without menus. The interaction is an action in the world (drop food, put away your weapon), not a dialogue tree.
- **Boss design** (inference): co-op parties of 4 trivialize single-action bosses. Give bosses Colville-style phase actions on HP thresholds (summon, terrain change, AoE) and let them answer *every* player's action. Homeland's response rule already lets a monster answer each player, which suits a boss with a high response rate.
- **Factions** (inference): floors that hold two monster kinds hostile to each other (wandering fights, or a "monster house" that is one faction's lair) produce emergent variety. The party can lure one faction into the other.

### Gaps
- I did not fetch official 4e, 13th Age or PF2e role text, nor primary MCDM material. Dungeon ecology and faction posts (e.g. The Alexandrian's "Game Structures", Goblin Punch) were not read.

---

## 5. Failure design: fail forward, death and capture, rescue, West Marches

### Takeaway
The tabletop lesson is that failure should create a **new playable situation** rather than either ending play or being secretly converted into success. For a crawler, a party wipe that posts a rescue request (HYBRID_STUDY row 14) is a textbook fail-forward. West Marches is the closest tabletop model of the user's ideal persistent co-op world: player-initiated expeditions from a home base, rotating parties, a dangerous wilderness, and shared knowledge.

### Cited Findings
- Alexander, "Failure for the Beginning GM": either the intended path fails and the PCs must find an alternative, or you fail forward without annihilating the route by imposing a cost: "So, when in doubt, just impose a cost: You succeed, but…" The costs he lists are extra expense, damage, broken equipment, lost time, or unwanted attention. [snippet] — [The Alexandrian, Failure for the Beginning GM](https://thealexandrian.net/wordpress/46186/roleplaying-games/failure-for-the-beginning-gm)
- Critiques: "As a player, I've found failing forward to be incredibly frustrating in practice." The term "fail forward" is often not applied to combat or death. Some players dislike games where death is impossible. [snippet] — [EN World, Failing Forward](https://www.enworld.org/threads/failing-forward.473785/)
- A useful precise definition: fail-forward means failure produces a *new playable state*, not automatic progress, and must not "secretly become success". [snippet; low-authority source, but a clear formulation] — [GitHub issue, rpg-mcp-live #108](https://github.com/Mnehmos/rpg-mcp-live/issues/108)
- West Marches (Ben Robbins, Ars Ludi):
  - No fixed schedule: players propose sessions and destinations by email, and the GM can veto boring plans.
  - No fixed party: a pool of about 10-14 players.
  - "There was no regular plot: The players decided where to go and what to do." "The players initiate all adventures."
  - A frontier town is the base. PCs rest, trade information and plan at the tavern, and "going back east is off-limits".
  - "The environment is dangerous. Very dangerous." "as the great MUD Nexus teaches us, danger unites."
  - The motivation was "to overcome player apathy and mindless 'plot following'". Players make their own maps and trade information, and they "fight it out among themselves, sometimes literally" over plans.
  - [fetched, first 100k chars] — [Ars Ludi, Grand Experiments: West Marches](https://arsludi.lamemage.com/index.php/78/grand-experiments-west-marches/)
- Darkest Dungeon's designers frame their harshness as realism ("We're realists"). Losing heroes is part of the loop, and the hamlet roster is the persistent layer. [snippet] — [GamesBeat](https://gamesbeat.com/darkest-dungeon-designers-really-arent-sadists-were-realists/)

### Inferences
- **On Q4, faint cost** (inference): use Alexander's cost menu. Half the coin plus the bag (not gear), rescuable, is a "succeed-but"-style cost that keeps levels, consistent with PMD. Rescue makes it a new playable state for *another* player: a rescue run is a ready-made adventure with a known destination (floor N), which is the "players initiate adventures" principle. Make sure the rescuer gets something (a reward from the board, reputation, a share of recovered items), so a rescue isn't charity.
- **Avoid secret success** (inference): if a rescue always succeeds, or a wipe costs nothing, faint loses meaning. Let rescue requests expire after some time or number of runs, after which the bag goes to lost property (already in HYBRID_STUDY row 13). That gives the rescue loop urgency.
- **West Marches mapped to the hybrid** (inference):
  - The base town is the tavern.
  - The job board is the players' proposed expeditions. Players pick destinations; the game doesn't push plot.
  - The persistent overworld with lamps and entrances is the Marches. Players can enter any open area, including deadly ones.
  - Drop-in co-op fits the rotating parties: anyone online can join a dive.
  - The "God's map" that fills in as players explore (HYBRID_STUDY row 16) is the shared player map. Unlike Robbins' players, it can be partly communal: overworld knowledge is shared and dungeon floors are regenerated.
  - **This argues for Q6: keep Homeland's open zones between dungeons** rather than shrinking to a PMD base town, since the user values open, non-linear worlds and the overworld is where West Marches-style expedition choice happens.
- **Danger gradient** (inference, common West Marches practice): make danger scale with distance or depth from town, so players can read risk from the map and choose it. The fetched part of Robbins' first post doesn't state this (see Gaps).
- **Capture as a defeat outcome** (inference): instead of only a faint, some floors or foes could *capture* a fallen player, who is moved to a deeper "holding room". The rescue then has a specific location and story. That turns the wipe into an adventure hook, as tabletop "defeat leads to capture" does.

### Gaps
- The later West Marches posts (danger by distance, the shared map, "players are the bards") were not read. The first post's remaining 75k characters were also not read. I make no claim here that Robbins wrote about danger by distance.
- No source found on "capture instead of TPK" as a codified tabletop technique, or on Burning Wheel or other fail-forward origins. OSR death versus 5e death saves was not researched with sources.

---

## 6. Party roles, hirelings and retainers: recruiting monsters

### Takeaway
Tabletop parties work because of complementary roles, and tabletop handles NPC companions with **loyalty and morale**: hirelings who can refuse, flee, or quit when mistreated. Both map onto PMD recruiting and ally tactics.

### Cited Findings
- OSE retainers: hiring uses the 2d6 reaction bands above. Loyalty checks are 2d6 against the loyalty score (succeeding at or below it), made in sudden peril and after an adventure. Ordinary retainers start at about 7, adjustable from 5 to 11. Treatment adjusts loyalty (per Lindke). [snippet] — [OSE SRD, Retainers](https://oldschoolessentials.necroticgnome.com/srd/index.php/Retainers); [Lindke, B/X Retainer Hiring and Loyalty](https://www.christianlindke.com/bx-retainer-hiring-and-loyalty.html)
- OSRe 2nd edition computes retainer morale as 7 + Loyalty + modifier, so systems differ. [snippet] — [OSReign, Retainers](https://osreign.com/second-edition/refereeing/retainers.html)
- The Five Room Dungeon's room 2 (a non-combat challenge) exists to "spotlight different characters", i.e. to make different roles matter. [fetched] — [Roleplaying Tips](https://www.roleplayingtips.com/5-room-dungeons/)
- West Marches: "danger unites". Dangerous environments push players into cooperation. [fetched] — [Ars Ludi](https://arsludi.lamemage.com/index.php/78/grand-experiments-west-marches/)

### Inferences
- **Recruit loyalty** (inference): recruited monsters get a hidden loyalty value. Low-loyalty recruits may flee at low HP (a morale check) or ignore tactic orders. Loyalty rises with runs survived, food shared and victories, and falls when a recruit is left fainted or starved. This gives the roster texture without sheets, and pairs with Homeland's Hiring hall (HYBRID_STUDY row 2).
- **On Q1 and party composition** (inference): give creature kinds distinct roles (tank/soldier, skirmisher, artillery, support/controller) so a 4-member team is a composition puzzle. Design floors with role-gated shortcuts: a breakable wall for a brute, a gap for a flyer, a hidden path for a scout. This applies Jaquaying's secret paths and the Three Clue Rule ("three bypasses"), so no single composition is required, but each one opens a different route.
- Solo players fill the team with recruits on tactics. In co-op, humans replace recruits under the shared cap of 4 (HYBRID_STUDY row 4).

### Gaps
- No direct source fetched on 4e/13th Age *player* role design rationale, or on digital companion-loyalty systems (e.g. Darkest Dungeon's roster, BG3 approval).

---

## 7. Session zero and expectation setting; digital translations

### Takeaway
Tabletop's session zero sets tone, lethality and boundaries before play. The digital analogue is host-chosen run settings that fix faint cost, hunger severity and permadeath at world creation, visible to everyone who joins.

### Cited Findings
- West Marches set expectations up front: the environment is very dangerous, players initiate adventures, and the GM vetoes boring plans. The "contract" was explicit. [fetched] — [Ars Ludi](https://arsludi.lamemage.com/index.php/78/grand-experiments-west-marches/)
- The overloaded-die discussion notes that random resource loss "likely won't serve" groups who value preparation over chaos. Tolerance for attrition varies by group. [fetched] — [RPG Cauldron](https://discourse.rpgcauldron.com/t/blog-book-club-58-overloading-the-encounter-die/3685)
- Darkest Dungeon blends "classic party-based CRPGs, boardgames, roguelikes, and wargames" with stress and affliction systems. Its mechanics are theme-driven ("the inspiration for a lot of the mechanics in the game has been the theme"). [snippet] — [GDC Vault postmortem](https://gdcvault.com/play/1023089/contactUs); [Game Developer, Road to the IGF](https://www.gamedeveloper.com/audio/road-to-the-igf-red-hook-studios-i-darkest-dungeon-i-)

### Inferences
- **Host "session zero" presets** (inference): when a world is created, the host picks faint cost (lenient: keep the bag; standard: half coin plus bag, rescuable; harsh: lose gear too), hunger (off, POW-as-belly, or separate belly), and the rescue window. Joining players see these before they join. That handles the varying attrition tolerance without forking the design, and lets the default stay PMD-like.
- Digital games that translated tabletop structure, from memory and uncited [memory]: Darkest Dungeon (light and food clocks, stress, a disposable roster with a persistent hamlet); Dungeon of the Endless (each door opened advances the threat, a pure exploration clock); BG3 and Solasta (5e rest economy, with BG3 limiting long rests through camp supplies). The BG3 camp-supply cost is a digital answer to the 15-minute day, but it is unverified here.

### Gaps
- No sources fetched on session-zero or safety tools themselves, on Gloomhaven digital (card exhaustion as an attrition clock), Dungeon of the Endless, BG3 camp supplies, or Solasta. These need a follow-up pass.
