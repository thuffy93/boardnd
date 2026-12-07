# Roguelike and Mystery Dungeon design patterns for a co-op, persistent-world crawler

Scope note: these notes cover genre conventions and ideas only. Names such as "Wonder Mail", "SOS Mail", "A-OK Mail", "Zot clock", "Parallel Play", "Social Strand System", "Rescue Aids" and "monster house" are game-specific terms. Use them as reference labels, not as names in our game. Project context comes from `docs/HYBRID_STUDY.md` §5 and `docs/HOMELAND_STUDY.md` §§5-6. The research budget was about 28 tool calls. Bulbapedia and the Reddit mirrors refused automated fetches (HTTP 403), so some per-game PMD details came only from search-result snippets of fan wikis and guides. Those are marked.

## 1. What is lost on fainting in Mystery Dungeon games, and how rescue undoes it

### Takeaway
The genre convention is consistent across both lines. A full team faint loses the bag and the money carried, but character levels persist. Money and items stored in town are safe, and an Escape Orb-style item lets you leave with everything. Rescue (by another player, or by the same player's second team) restores the fainted team where it fell with nothing lost. The fainted player also gets a cap on rescue attempts, and some dungeons forbid rescue entirely. This closely matches HYBRID_STUDY's proposed "half coin + bag, rescuable", except that MD games usually take all the money carried, not half.

### Cited Findings
- **PMD Rescue Team DX (2020):** when the whole team faints, completed missions count as failed and "all items & money carried are lost." The fainted Pokémon return the next day without them. Items and money in the town bank and storage are not lost. Guides recommend always carrying an Escape Orb to leave with items intact. — [GameWith DX guide (via search snippet)](https://gamewith.net/pokemon-mystery-dungeon-dx/article/show/16211); [Game8 DX](https://game8.co/games/pokemon-mystery-dungeon-dx/archives/285200)
- **DX rescue:** you can request help online (Nintendo Switch Online required) or send a second team of your own. Rescuers must reach "the exact same spot you fainted in". On success "you will be revived at the exact spot where you fainted… all of your money and items will not be lost!" — [GameWith DX guide (snippet)](https://gamewith.net/pokemon-mystery-dungeon-dx/article/show/16211)
- **DX Helper Orb:** summons another rescue team to help mid-dungeon. — same GameWith source (snippet)
- **PMD Gates to Infinity:** if you faint after completing a mission, the job still succeeds, "however items can still be lost". On a failed adventure "some items may be lost, depending on the amount of currently carried items." In no-items dungeons all items and Poké are lost. The Escape Orb "prevents the player from losing any items or money." — [Mystery Dungeon Wiki: Gates:Adventure](https://mobile.mysterydungeonwiki.com/wiki/Gates:Adventure)
- **Series in general:** being knocked out ejects you from the dungeon, "losing many of their items and potentially their money." — [TV Tropes: Mystery Dungeon](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/MysteryDungeon)
- **PMD Red/Blue:** if the player faints during a rescue job, they fail it "and [are] unable to redo it." — [Mystery Dungeon Wiki: Rescue Team:Item (snippet)](https://mysterydungeonwiki.com/wiki/Rescue_Team:Item)
- **PMD rescue in Red/Blue and Explorers:** the game generates SOS and A-OK mail as 54-character passwords encoding dungeon, floor and the Pokémon to rescue. Wonder Mail jobs use 14-byte passwords that the game's code calculates, not a fixed list, with a checksum. From Gates to Infinity on, Wonder Mail became 8-character codes checked against a fixed list in the game data, used mostly for item gifts. — [Bulbapedia: Wonder Mail (snippet)](https://bulbapedia.bulbagarden.net/wiki/Wonder_Mail); [Mystery Dungeon Wiki: Wonder Mail](https://mysterydungeonwiki.com/wiki/Wonder_Mail); [dhrgr password generator](https://dhrgr.github.io/generators/passwords.html)
- **Shiren series:** after a knockout there is "usually" an option to be rescued and continue where you left off. Rescue first appeared in *Magic Castle of the Desert* (GBC, via passwords and the link cable) and became a franchise staple. Methods include passwords, local wireless and the internet, though many online services are now "Defunct". After a successful rescue the player resumes and "all monsters on that floor are removed." Shoplifting, or being accused of theft, disables rescue. — [Mystery Dungeon Wiki: Shiren:Rescue Mechanics](https://mysterydungeonwiki.com/wiki/Shiren:Rescue_Mechanics)
- **Shiren 6 (Serpentcoil Island, 2024):** a rescued player continues "without losing items or Gitan". Each dungeon attempt allows up to 3 rescue requests. The room where the fallen player is found becomes a monster house, so the revive spot is dangerous on purpose. Rescuers keep no Gitan or items found, but earn **Aid Points** (bonus for success). These unlock "Rescue Aids" such as starting at a higher level or extra HP and Fullness. Offline "Rescue Self" exists but earns no points. Some dungeons forbid rescue. — [Gematsu, Jan 2024](https://gematsu.com/2024/01/shiren-the-wanderer-the-mystery-dungeon-of-serpentcoil-island-details-online-features-rescue-and-parallel-play-more-characters)
- **Shiren 5:** players can request rescue up to 3 times through servers or by a hand-entered password. A fan wiki says rescue passwords for Shiren 1 stay valid for all users indefinitely, so players share them as dungeon seeds with rare items. That page says this is unconfirmed for Shiren 5. You can keep adventuring while you wait to be rescued. — [Shiren 5 fan wiki: Wanderer Rescue](https://sharksnack.github.io/shiren-5/system/wanderer-rescue); [Mystery Dungeon Wiki: Shiren 5 Vita:Rescue](https://mysterydungeonwiki.com/wiki/Shiren_5_Vita:Rescue)
- **Shiren 6 also has "Parallel Play":** a player uploads a save from any point in a run, and others replay it under identical conditions using a Parallel ID. It can be re-shared mid-run for relay-style adventures. Items and Gitan are not kept. — [Gematsu](https://gematsu.com/2024/01/shiren-the-wanderer-the-mystery-dungeon-of-serpentcoil-island-details-online-features-rescue-and-parallel-play-more-characters)

### Inferences
- **Faint cost (Q4).** The genre baseline is: the bag and the money carried are lost, while levels, banked money and storage are safe. "Half the coin plus the bag" is slightly gentler than PMD, which is fine for a co-op game where one person's mistake wipes everyone. Add an Escape Orb-style "leave with your stuff" consumable. It turns the faint cost into a push-your-luck decision rather than pure punishment.
- **Rescue design to borrow, as genre patterns:**
  - Cap requests per dive at about 3.
  - The rescuer must reach the exact floor and spot.
  - The rescuer keeps no loot but earns a separate goodwill currency, which unlocks small helps.
  - The revive spot is made dangerous, so rescue is not free.
  - Allow a self-rescue with a second team or the house-sitters, for no reward.

  This maps directly onto the HYBRID_STUDY idea of house-sitters as rescuers, and onto Homeland's "hand up costs Exp".
- A "rescuer keeps nothing" rule prevents farming rescues for loot. A side currency keeps rescuing worthwhile. Our persistent world could use Homeland-style friend bonds or Clear Points as that currency.
- The password-as-seed behaviour (rescue codes reused to share rare-item seeds) shows that players will turn any shareable seed into a social object. A "share this floor seed" feature is cheap given our seeded `core/rng.gd`.

### Gaps
- No primary source fetched for the exact Red/Blue and Explorers faint penalty (whether all money and all items are lost, or a portion). Bulbapedia returned 403. Background knowledge, *unverified*, says that in Red/Blue and Explorers you lose all money carried and part or all of the bag.
- No Chunsoft developer interviews (Koichi Nakamura, Seiichiro Nagahata) were found on why rescue was designed this way. Searches did not surface translated Famitsu or 4Gamer pieces.
- Torneko, Chocobo (1997) and Super MD faint rules were not verified.
- No reception data (counts of rescues sent, player surveys) for PMD rescue mail was found.

## 2. Belly/hunger and floor timers in MD games, and the wider designer debate on food clocks

### Takeaway
MD games stack two clocks. **Belly** is a slow resource you manage with food. The **floor "wind"** is a hard per-floor turn limit that ejects you if you camp. The roguelike community has moved away from food clocks: DCSS deleted food in 0.26 and replaced it with a per-branch "Zot clock" that ordinary play never touches. Its purpose is to stop lingering, not to make you manage rations. Arguments for food clocks are about stopping grinding and capping exploration. Arguments against are tedium and few real decisions.

### Cited Findings
- **PMD Belly mechanics:**
  - The leader's Belly drops from 100 over time. Shiny Pokémon have 200.
  - Warnings come at 20 ("Getting hungry...") and 10 ("Getting dizzy from hunger...").
  - At 0, HP drains 1 per turn up to Gates to Infinity, and 3 per turn from Super MD onward.
  - Belly resets to full on leaving the dungeon.
  - In Gates to Infinity it only operates in the last three dungeons. — [Bulbapedia: Stat (Mystery Dungeon)/Hunger (snippet)](https://bulbapedia.bulbagarden.net/wiki/Hunger); [Mystery Dungeon Wiki: Super MD:Belly](https://mysterydungeonwiki.com/wiki/Super_MD:Belly)
- **PMD floor timer:** a Let's Play of Red Rescue Team describes a warning of strong winds coming if you stay too long on one floor, then being blown out of the dungeon. A DX guide says the turn limit per floor "discourages you from camping for EXP." — [LP Archive, PMD Red](https://lparchive.org/Pokmon-Mystery-Dungeon-Red-Rescue-Team/Update%202); [Game8 DX (snippet)](https://game8.co/games/pokemon-mystery-dungeon-dx/archives/280968)
- **PMD turns:** each time the player moves or attacks, enemies act too. — [StrategyWiki: PMD Game Concepts (snippet)](https://strategywiki.org/wiki/Pok%C3%A9mon_Mystery_Dungeon%3A_Blue_Rescue_Team_and_Red_Rescue_Team/Game_Concepts)
- **DCSS 0.26 "Roll Around the Clock" (2020):** "food is gone, replaced with a Zot clock that prevents players from lingering too long in one branch." The removal covered eating, butchering, spell and ability hunger, and rations. — [DCSS blog: 0.26](https://crawl.develz.org/wordpress/0-26-roll-around-the-clock); [DCSS July 2020 archive](https://crawl.develz.org/wordpress/2020/07)
- **Zot clock mechanics:**
  - It runs per branch. Entering a new floor adds 6,000 decaAuts (one decaAut is one normal-speed turn), up to 27,000 per branch.
  - When it runs out, max HP is permanently cut by 16.6%, compounding, and the clock resets to 1,000.
  - A warning appears at 1,000. The Abyss has no clock.
  - The wiki says it "is designed not to hinder regular gameplay." In the lore, Zot only notices those who linger. — [CrawlWiki: Zot clock](http://crawl.chaosforge.org/Zot_clock)
- **Arguments against food clocks:**
  - A secondhand comment attributed to a DCSS developer says hunger was removed because it "does not add any decision making or interesting gameplay and just adds a bit of tedium". Treat the attribution as unverified. — [itch.io comment](https://itch.io/post/7909616)
  - Crawl forum posts called food a source of "frustration and drudgery", and noted that corpses meant food rarely ran out. — [Crawl Tavern](https://crawl.develz.org/tavern/viewtopic.php?p=293249)
- **Arguments for food clocks:**
  - Kyzrati (Cogmind) argued in r/roguelikedev FAQ Friday #37 that the clock serves "not just to prevent grinding, but even to put a limit on your exploration phase as well".
  - Another commenter noted that in Brogue, Cogmind and TGGW, grinding for XP isn't the point, so the anti-grind role matters less there. — [r/roguelikedev FAQ Friday #37 (mirror, snippet)](https://redlib.hbubli.cc/r/roguelikedev/comments/4gx30s/faq_friday_37_hunger_clocks/d2lif3a/?context=3)
  - A tutorial gives the plain reason: a hunger clock encourages the player to move faster. — [Bracket Productions Rust tutorial ch.19](https://bracketproductions.com/posts/roguetutorial/chapter_19)
- An itch.io commenter disputed that hunger adds no decisions, and called the Zot clock a hard cap "on how long you can even exist in the game" (opinion). — [itch.io](https://itch.io/post/7909616)
- Mark R. Johnson weighed which "food clock" variant to use for Ultima Ratio Regum (a designer essay on alternatives). — [markrjohnsongames.com](https://www.markrjohnsongames.com/2021/09/25/what-clock-should-urr-have/)

### Inferences
- **POW as belly (Q2).** The evidence favours keeping the anti-camping job and dropping the bookkeeping. PMD's per-floor wind already solves camping, and Belly mostly adds "do I have food?" tension. DCSS concluded that the tension wasn't worth the tedium.
  - Merging hunger into POW makes a real trade-off ("cast now or keep walking") rather than pure upkeep. It also avoids adding a third bar. That supports the elegant option *(opinion)*.
  - The risk is the DCSS complaint: if food is plentiful, the bar is noise. If it is scarce, techniques feel rationed by walking.
  - **Recommended experiment:** a per-floor "wind" timer (generous, warns, then ejects or harms), plus POW that drains slowly only while exploring. Tune it so a normal floor costs a small share of POW. "No hunger, wind timer only" is the safe fallback, and the DCSS precedent supports it.
- **Co-op note.** A per-floor timer shared by a team needs a team-wide rule (it starts when the first member arrives). Otherwise one slow player stalls everyone. Homeland's `IDLE_PRESSURE` is already a per-monster version of the same "no lingering" idea.

### Gaps
- No direct Brian Walker statement on Brogue's food clock was retrieved. A 2019 podcast interview exists but was not transcribed. — [Spelunky Showlike ep.18](https://thespelunkyshowlike.libsyn.com/18-exploring-brogue-with-brian-walker)
- The exact PMD wind turn counts per game, and the Shiren fullness rules (max 100, 1 per 10 turns, as commonly cited), were not verified from sources. The NetHack nutrition page was found but not fetched. — [NetHack wiki: Nutrition](https://nethack.fandom.com/wiki/Nutrition)

## 3. Turns with several players: what MD games and multiplayer roguelikes did

### Takeaway
Very few turn-based MD games ship live co-op. Every Buddy's local co-op ties turns to the main player ("the world only moves when Chocobo moves"), so player 2 is effectively a puppeted ally. Shiren and PMD put their social play in asynchronous rescue rather than shared turns. In general turn-based co-op, the known pain is waiting, and simultaneous turns are praised for co-op. That supports Homeland's per-player "nobody waits" response rule as a sensible differentiator.

### Cited Findings
- **Chocobo's Mystery Dungeon Every Buddy (2019):**
  - Local 2-player co-op only, no online. Player 2 joins once the main player has befriended a monster, and controls that "buddy". Drop-in/drop-out. — [Co-Optimus](https://www.co-optimus.com/game/5522/nintendo-switch/chocobo-s-mystery-dungeon-every-buddy.html)
  - The official copy says the world "only moves whenever Chocobo moves!" — [Nintendo eShop](https://nintendo.com/us/store/products/chocobos-mystery-dungeon-every-buddy-switch/)
  - "a second player can take control of dungeon buddies, giving the game some cooperative appeal." — [Kotaku](https://kotaku.com/the-second-cutest-final-fantasy-spinoff-is-back-and-it-1833445111)
- **Shiren 6 online** is rescue plus Parallel Play only, with no live co-op mode described. — [Gematsu](https://gematsu.com/2024/01/shiren-the-wanderer-the-mystery-dungeon-of-serpentcoil-island-details-online-features-rescue-and-parallel-play-more-characters)
- **Waiting in turn-based co-op:** "In co-op play, you spend most of a fight doing nothing, just waiting for your turn" (Baldur's Gate 3 piece). — [PC Gamer](https://pcgamer.com/baldurs-gate-3s-simultaneous-turn-based-combat-is-a-blessing-for-multiplayer); see also ["Co-op and turn-based tactics just don't mix"](https://www.pcgamer.com/co-op-and-turn-based-tactics-just-dont-mix/)
- **Simultaneous submission:** when players submit near-simultaneously, "the later player's action [may be] suboptimal or invalid", so conflicts need a resolution rule. In Conclave, a dozen or more combatants acting between your turns was hard to follow. — [Game Developer: async gameplay for more than two players](https://gamedeveloper.com/design/making-asynchronous-gameplay-work-for-more-than-two-players)
- **Stolen Realm,** a simultaneous-turn dungeon crawler, is cited as excelling in co-op because teams coordinate their actions. — [weloveeverygame](https://weloveeverygame.com/games/1330000-stolen-realm.html)
- **Coop Catacombs** is a traditional roguelike with asynchronous multiplayer and co-op, avoiding live turn timing. — [itch.io](https://aikoncwd.itch.io/coop-catacombs)

### Inferences
- The MD convention is "nothing moves until you act", which assumes one actor. Every Buddy kept that by making the second player subordinate. Our per-player response model is a third way: each player's action drives only the monsters bound to them.
  - Main risk: two players fighting the same monster. Its "turns" then come from both players' actions, so a fast-acting player draws more responses.
  - Possible mitigations, all inference: cap each monster to one response per N ticks, or let a monster answer only its current target's actions plus Speed rolls for others. Homeland's rule already does the latter.
- The "follow the leader, take the stairs together" team rule (HYBRID_STUDY row 4) mirrors Every Buddy and PMD partner behaviour, and avoids split-floor desync.

### Gaps
- I did not research and found no sources for: Pixel Dungeon multiplayer forks, Tangledeep, Ultima Online/MUD round models, Frozen Synapse's simultaneous-plan model, PMD Gates/Super MD local play, or DCSS's lack of co-op (its spectator-only online play is commonly known but unverified here). The search budget ran out.
- The exact turn ordering between the two players in Every Buddy was not documented in the sources found.

## 4. Generated vs hand-made floors: hybrids

### Takeaway
The successful pattern is generated structure with hand-authored pieces:
- Spelunky stitches hand-made room templates along a generated solution path.
- Brogue drops template "machines" (vaults, key puzzles) into generated levels, rubber-banding how often they appear.

MD games likewise use generated floors with fixed story and boss floors. This supports "generated, plus hand-made story and boss floors" for Q5.

### Cited Findings
- **Spelunky:**
  - Each level is a 4x4 grid of 16 rooms. The generator first builds a guaranteed **solution path** from a top-row start to the exit, choosing left/left/right/right/down on a d5.
  - Rooms are typed by exits (type 1: left and right; type 2: plus bottom; type 3: plus top). Off-path spaces get filler rooms.
  - Special set-pieces (snake pits) replace vertical runs of filler rooms. — [Darius Kazemi, Spelunky Generator Lessons](https://tinysubversions.com/spelunkyGen/)
- **Brogue machines:**
  - Each machine type is defined by a template saying what appears and how it is arranged. Example: a treasure vault with a central chest, a locked entrance and a guarding monster (third-party explainer). — [Machine Generation notes](https://drwjf.github.io/roc/notes/machine.html)
  - Reward-machine generation is rubber-banded: the chance rises when none has appeared recently (notes on Walker's 2015 talk "Procedural level design in Brogue and beyond"). — [anderoonies: brogue generation](https://anderoonies.github.io/2020/03/17/brogue-generation.html); [mebusy pcg_brogue notes](https://github.onedrive11.workers.dev/mebusy/notes/blob/master/dev_notes/pcg_brogue.md)
  - A fan wiki says treasure machines generate at depths 3, 7, 11, 15, 19 and 23, with a 20% chance of a second and later ones delayed to catch up. — [Brogue fandom: Level Generation](https://brogue.fandom.com/wiki/Level_Generation)
  - The UnBrogue variant developer says they "plug new values into the well written framework" of machine rooms. — same Brogue fandom/search snippet
- **Shiren rescue:** rescuing turns the fallen player's room into a monster house (Shiren 6). That is a generated floor with a scripted event overlaid. — [Gematsu](https://gematsu.com/2024/01/shiren-the-wanderer-the-mystery-dungeon-of-serpentcoil-island-details-online-features-rescue-and-parallel-play-more-characters)

### Inferences
- **For `core/floor_gen.gd`:**
  - Use a Spelunky-like approach: a guaranteed path from entry to stairs, then rooms and corridors around it.
  - Add a library of hand-made "set-piece rooms" (monster house, treasure vault, rescue-target room, story room). Place them by rubber-banded odds, as Brogue does.
  - This fits Homeland's existing "weighted spawn events approved by the zone script".
- Hand-made story and boss floors can be just another map definition in the same zone format. Floors 1 to N-1 are generated and floor N is fixed. That costs nothing extra in the engine.
- The job target ("rescue the farmer on floor 3") is a set-piece placed on a generated floor. It is not a hand-made floor.

### Gaps
- DCSS vault (.des) details, Hades' hand-made chambers, and how PMD places fixed story floors and boss rooms were not fetched. Brian Walker's own account (the 2015 interview at wwwmarknews.blogspot.com) was truncated in search.

## 5. Meta-progression vs pure run risk

### Takeaway
Hades' "every run counts" philosophy ties progress to dying, through story and permanent upgrades. MD games achieve something similar structurally: levels persist through a faint and the town bank and storage are safe, so only the carried run state is at risk. A persistent-world co-op game already sits at the meta-progression end of the spectrum. Risk should apply to the run's carried items, not the character.

### Cited Findings
- Greg Kasavin (Supergiant): the team focused on the moment of death and asked whether players could look forward to it rather than dread it. — [VICE](https://www.vice.com/en/article/how-hades-made-a-genre-known-for-being-impossibly-hard-accessible)
- "The story would advance when you died… The characters literally tell you, 'This is how you learn.'" — [Inlander interview with Kasavin](https://inlander.com/culture/hades-writer-greg-kasavin-on-how-he-made-video-game-deaths-drive-a-feel-good-story-22725237)
- The mantra was "every run counts". Hades should never feel like it erases all your progress. — [Tom's Guide](https://www.tomsguide.com/features/hades-exclusive-interview-supergiant)
- Progress and narrative aren't tied to winning in Hades. — [GameSpot](https://gamespot.com/articles/hades-changes-what-it-means-to-be-a-roguelike/1100-6483420/); [Game Developer: narrative rewards in Hades](https://gamedeveloper.com/design/how-supergiant-weaves-narrative-rewards-into-i-hades-i-cycle-of-perpetual-death)
- **PMD DX:** bank and storage contents survive fainting. Only carried items and money are lost. — [GameWith (snippet)](https://gamewith.net/pokemon-mystery-dungeon-dx/article/show/16211)
- **Shiren 6:** Rescue Aids unlocked with Aid Points (higher starting level, extra HP and Fullness) are a meta-progression earned by helping others. — [Gematsu](https://gematsu.com/2024/01/shiren-the-wanderer-the-mystery-dungeon-of-serpentcoil-island-details-online-features-rescue-and-parallel-play-more-characters)

### Inferences
- Homeland already splits run state from persistent state: leaving a world loses items and Exp, while mascots, cosmetics, Clear Points and Miracles persist (HOMELAND_STUDY §5). The MD "bag at risk, levels and bank safe" split fits inside that.
- Use failed dives to drive incidents and story, as Hades does, so a wipe produces something: a rumour, a rescue request, or a rival team's notice-board post.

### Gaps
- Rogue Legacy, Dead Cells and Shiren's warehouse and bank (storage jars, Gitan bank) were not researched with sources.

## 6. Async and social help systems, and goodwill

### Takeaway
The strongest examples share a design. Help is one-way, help is anonymous or nearly so, and the helper gets no material reward (or only a side currency or a "like"):
- Dark Souls summoning was explicitly inspired by strangers helping without reward.
- Death Stranding's likes have no mechanical payoff.
- Shiren rescuers keep no loot.

This supports a rescue loop that pays in reputation or a goodwill currency rather than loot.

### Cited Findings
- **Dark Souls summoning:** Miyazaki said that when his car got stuck in snow, strangers pushed it up the hill and "silently vanish[ed]". He credits this with inspiring summoning. — [GamesRadar](https://gamesradar.com/elden-ring-and-dark-souls-summoning-system-was-inspired-by-miyazakis-car-breaking-down). A different retelling has the car at the tail of a queue pushing forward. — [Infinite Blades Substack](https://infiniteblades.substack.com/p/dark-souls)
- **Dark Souls messages:** Miyazaki barred voice chat, limiting communication to messages scrawled on the ground. Players use them for tips and warnings. — [Prima Games](https://primagames.com/?p=7452); [Wikipedia: Dark Souls](https://wikipedia.com/wiki/Dark_Souls)
- **Death Stranding:**
  - Likes "don't have a physical impact in the game. They can't be converted to currency, nor do they make you stronger." The team reviewed likes data and heatmaps to rework the feature for the Director's Cut. — [PlayStation Blog, DS2 interview](https://blog.playstation.com/?p=404517)
  - Kojima is "most proud" of the game's positive shared-world multiplayer approach. — [GamesRadar](https://www.gamesradar.com/kojima-is-most-proud-of-death-strandings-positive-shared-world-multiplayer-approach); [Game Developer: Kojima on subtly social gameplay](https://www.gamedeveloper.com/game-platforms/kojima-details-the-subtly-social-gameplay-of-i-death-stranding-i-)
- **Shiren 6:** rescuers keep nothing but earn Aid Points. — [Gematsu](https://gematsu.com/2024/01/shiren-the-wanderer-the-mystery-dungeon-of-serpentcoil-island-details-online-features-rescue-and-parallel-play-more-characters)
- **PMD DX:** online rescue requests plus self-rescue by a second team. — [GameWith (snippet)](https://gamewith.net/pokemon-mystery-dungeon-dx/article/show/16211)

### Inferences
- **For our rescue request:**
  - Make the rescuer's reward non-loot: bond or friend-book entries, a "thank-you" item chosen by the rescued player (a PMD Thank-You Mail-style convention), and rank points.
  - Keep messages from a word list, as Homeland already does with kid-safe preset phrases. Dark Souls shows that constrained messaging still creates goodwill.
- House-sitters doing rescues while their owner is offline is a strong fit. It is the persistent-world analogue of PMD's "send your second team".

### Gaps
- Demon's Souls World Tendency and bloodstains were not researched.
- No quantitative evidence on goodwill (rescue rates, surveys) was found for any of these systems. Kojima's Game Informer answers on likes were not retrieved. — [Game Informer](https://www.gameinformer.com/index.php/interview/2019/09/16/hideo-kojima-answers-our-questions-about-death-stranding)

## 7. Grid vs freeform movement; "time moves when you move"

### Takeaway
Every MD title found uses "the world moves when you move", with enemies acting after each player move or attack. Every Buddy's marketing leads with this as the identity of the genre. No source was found that tests whether freeform steps preserve the feel. The question of free steps vs grid snapping remains a playtest question.

### Cited Findings
- **PMD:** each time the player moves or attacks, enemies do too. — [StrategyWiki (snippet)](https://strategywiki.org/wiki/Pok%C3%A9mon_Mystery_Dungeon%3A_Blue_Rescue_Team_and_Red_Rescue_Team/Game_Concepts)
- **Every Buddy:** the world "only moves whenever Chocobo moves!" — [Nintendo eShop](https://nintendo.com/us/store/products/chocobos-mystery-dungeon-every-buddy-switch/)
- **Homeland:** binding within about 3 units. Each player action is a turn, and bound monsters respond by Speed roll (about 40-95%). — HOMELAND_STUDY.md §6 (project doc)

### Inferences
- **Grid (Q3).** Discrete steps matter because they make "one step = one turn" legible: the player can count distances, corridor chokepoints read clearly, and so do ranges. Fixed-length 8-direction steps while bound (HYBRID_STUDY §3) give most of that without a tile map. The risk is diagonal moves past wall corners and ambiguous ranges *(inference)*.
  - Recommendation: snap bound movement to an implicit grid (positions quantised to the step length) even if exploration stays free. Range and line-of-sight checks then behave like tiles.

### Gaps
- SUPERHOT ("time moves when you move"), Crypt of the NecroDancer's beat model and Frozen Synapse were not researched, so there are no sources for those comparisons.
- No source was found on who you play (Q1: creature vs person). Q6 (overworld size) also has no sourced findings; only inferences apply (keep the overworld, because the persistent world and house-sitters depend on it).
