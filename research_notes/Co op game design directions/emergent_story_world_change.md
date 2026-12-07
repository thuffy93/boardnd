# Emergent Story and World Change in Multiplayer: Systems, Content Cost and Shared-World Problems

Scope note: these notes come from about 18 search/fetch calls. Several primary sources (the GDC talks by Hoge, Austin, Beachum and Grinblat) are members-only or video, so the notes often rely on session descriptions, wikis and press summaries. Each claim says which kind of source it rests on. Kenshi, Darkest Dungeon, Crusader Kings and Ink/inkle were not researched (see Gaps).

## 1. Homeland's stage/incident structure compared with Majora's Mask, Outer Wilds, Dwarf Fortress/Caves of Qud, RimWorld, Wildermyth, Sea of Thieves, Pathologic and Nemesis

### Takeaway
Little is documented in English about how Homeland's events and world stages work internally. What is confirmed is non-linear, branching storylines, an ending that depends on player actions and the *number of players*, and a host "gamemaster" who can intervene live. The comparison games split into four families:
- **Fixed-schedule worlds:** Majora's Mask, Pathologic. The clock is the antagonist; player knowledge and choices decide which outcomes happen.
- **Knowledge-gated worlds:** Outer Wilds.
- **Simulated histories:** Dwarf Fortress, Caves of Qud.
- **Event selectors / directors:** RimWorld, Wildermyth, Nemesis.

The project's "incidents advance stages; unresolved incidents fail at a later stage" model is closest to Majora's Mask and Pathologic (deadline-driven, multiple-outcome quests) with a Homeland-style host layered on top.

### Cited Findings
**Homeland (Chunsoft, 2005)**
- Released only in Japan, April 29, 2005. Online play let one player act as gamemaster for up to 35 others (36 total). The GameCube itself ran the server, so players hosted rather than connecting to Chunsoft servers — [Wikipedia](https://en.wikipedia.org/wiki/Homeland_(video_game)); [Nintendo World Report](https://www.nintendoworldreport.com/news/9448/chunsofts-homeland-gamecube-rpg-goes-online)
- Nonlinear with branching storylines; "the ending depends on the player's actions and the number of players." Named storyline example: "Parasquid" (return a squid king to his throne). Online mode unlocks only after the first adventure is finished offline — [Wikipedia](https://en.wikipedia.org/wiki/Homeland_(video_game))
- Players mostly cooperate. Some storylines require coordinated action. Players can join hands into a chain where the leader controls the group and is the only one who attacks or takes damage — [Wikipedia](https://en.wikipedia.org/wiki/Homeland_(video_game))
- The gamemaster picks a "god" mascot, sets parameters, can see the whole map and all players, and spends Power points on "miracles" (spawning monsters or items to help or hinder). Sessions can be suspended and resumed, with autosave every few minutes to the host's memory card — [Wikipedia](https://en.wikipedia.org/wiki/Homeland_(video_game))

**Majora's Mask (fixed schedules, time loop)**
- The Bombers' Notebook tracks fixed NPC schedules across the three-day cycle and lists 20 characters who need help. The 3DS remake added alarms that alert the player when specific scheduled events are about to happen — [Wikipedia (MM)](https://en.wikipedia.com/wiki/Tatl); [GameSkinny](https://www.gameskinny.com/tips/majoras-mask-3d-guide-changes-to-the-bombers-notebook-and-other-side-quests/)
- The cycle was originally planned as a full week and was cut to three days for development time ("a lot of material was shortened to fit the three-day limit") — [Zelda Universe](https://zeldauniverse.net/2019/05/07/zeldas-study-majoras-mask-was-originally-planned-to-have-a-weeklong-cycle/); [Zelda Dungeon](https://zeldadungeon.net/?p=11216)
- One critic argues only two questlines (Kafei, Romani Ranch) actually force strict timing commitments. The rest are loosely timed — [Zelda Dungeon / Backloggd commentary in search results](https://www.zeldadungeon.net/?p=161756) (secondary opinion)

**Outer Wilds (knowledge as progression)**
- The team wanted the player to only "collect knowledge about the world they're exploring," rather than unlock areas through abilities — [Game Developer](https://www.gamedeveloper.com/design/live-die-repeat-how-i-outer-wilds-i-piques-curiosity-in-an-ambivalent-solar-system)
- Alex Beachum: the only thing you can bring back in time is your memories. The loop also originally existed so the team could have irreversible large-scale events (planets falling apart) — [Game Developer](https://www.gamedeveloper.com/design/live-die-repeat-how-i-outer-wilds-i-piques-curiosity-in-an-ambivalent-solar-system); [GamesRadar making-of](https://www.gamesradar.com/the-making-of-outer-wilds)
- GDC 2020 "The 4D Level Design of Outer Wilds" (Alex Beachum) is about controlling the pacing and delivery of narrative through level design across time. Only the description was available — [GDC news](https://gdconf.com/news/see-4d-level-design-outer-wilds-deconstructed-gdc-2020)

**Dwarf Fortress / Caves of Qud (procedural history, legends)**
- Tarn Adams: "description, mechanics, and player agency all come together to produce emergent narrative" — [Adams, "Characterization and Emergent Narrative in Dwarf Fortress" (PDF)](https://wileywiggins.com//documents/dorf/Adams%20-%20Characterization%20and%20Emergent%20Narrative%20in%20Dwarf%20F.pdf)
- Legends mode is a readable log of the world's whole generated history. Adams says "people go back and read these stories," and a class of players plays neither main mode and only reads Legends — [PC Gamer interview (via search)](https://www.pcgamer.com/uk/dwarf-fortress-creator-tarn-adams-talks-about-simulating-the-most-complex-magic-system-ever/)
- Caves of Qud (Grinblat and Bucklew, 2017) skips simulating historical cause and effect. It generates events and then *rationalizes them after the fact* into mythic biographies, framed as word-of-mouth and in-world texts rather than objective history — [Grinblat & Bucklew 2017 (PDF)](https://pcgworkshop.com/archive/grinblat2017subverting.pdf); [Wikipedia](https://www.wikipedia.org/wiki/Caves_of_Qud)
- Each Qud world has 5 sultans, each with 10–22 events (usually 11–14): origin, 8 random life events, death, built from regions generated earlier in the timeline — [Caves of Qud wiki: Sultan history](https://wiki.cavesofqud.com/wiki/Sultan_history); [World generation](https://wiki.cavesofqud.com/wiki/World_generation)

**RimWorld (storytellers)**
- The storyteller looks at the colony's situation and picks events it judges will make the most interesting story. Tynan Sylvester settles "game vs story generator" design conflicts in favour of story generator — [Wikipedia](https://en.wikipedia.org/wiki/RimWorld); [Game Developer](https://gamedeveloper.com/design/how-i-rimworld-i-fleshes-out-the-i-dwarf-fortress-i-formula)
- Cassandra Classic: rising tension curve, mild early threats. Phoebe Chillax: more downtime between events. Randy Random: ignores pacing rules. The stated goal is a rising and falling curve that does not "over-brutally murder struggling players" — [RimWorld wiki](https://rimworldwiki.com/wiki/About_RimWorld); [Wikipedia](https://en.wikipedia.org/wiki/RimWorld)
- The storyteller is said to be modelled on Left 4 Dead's AI Director. This is a wiki claim only; no primary Sylvester quote was found — [RimWorld wiki](https://rimworldwiki.com/wiki/RimWorld)

**Wildermyth (procedural character arcs)**
- The game searches its event database for every story that fits the current situation, then picks one at random — [Wildermyth wiki: Event Types](https://www.wildermyth.com/wiki/Event_Types)
- Events fill *roles* (e.g. coward, leader, snark) with party heroes and branch on personality "hooks" (romantic, family, proud). Outcomes write permanent history lines, stat changes (+5 Attunement etc.) and role changes onto characters. Principle: "Events should feel particular to who is involved in them"; brevity is "do as much as possible in as few words as possible" — [Wildermyth wiki: Event design philosophy](https://wildermyth.com/wiki/Event_design_philosophy)
- The wiki admits "branching events are currently pretty awkward in our system," so most stories turn on a single choice — [Wildermyth wiki: Event Types](https://www.wildermyth.com/wiki/Event_Types)
- Nate Austin describes alternating "layers of handcrafted and procedural content." Random events "started to make sense a lot more because they took place within this plot structure." Tying events to character deaths and injuries had unintended side effects — [search summaries of Austin interviews](https://www.gamedeveloper.com/game-platforms/procedural-narrative-the-future-of-indie-game-writing-); GDC 2022 talk "Getting Players Emotionally Invested in Procedural Characters" (members-only) — [GDC Vault](https://gdcvault.com/play/1027614/Independent-Games-Summit-Session-Getting)

**Pathologic (failing world, deadlines)**
- Pathologic 2 runs on a fixed 12-day schedule, and time passes during conversations and travel. Incomplete quests are marked "failure" but do not end the game. The developers said it was "supposed to be almost unbearable" — [PC Gamer review](https://pcgamer.com/pathologic-2-review); [GameSpot](https://Gamespot.com/reviews/pathologic-2-review-the-big-sick/1900-6417158/)
- After criticism of tedium, Ice-Pick Lodge patched in difficulty modifiers. Pathologic 3 lets players travel back to earlier days with completed quests staying done, which reviewers say first builds "mounting competence" and then collapses into pressure — [PC Gamer](https://www.pcgamer.com/games/survival-crafting/pathologic-3s-time-travel-system-will-let-players-explore-the-unknown-boldly-and-without-fearing-permanent-ruin-and-that-makes-me-way-more-inclined-to-play-it); [Quarter to Three](https://www.quartertothree.com/fp/?p=53631)

**Shadow of Mordor Nemesis**
- The system tracks the relationship between Talion and Uruk captains. Talion can't die permanently, so when he returns, enemies remember. Shadow of War expanded the tracked "history and memories and stories." Influences cited: sports games, pen-and-paper RPGs, multiplayer — [PC Gamer](https://www.pcgamer.com/shadow-of-mordors-nemesis-system-inspired-by-multiplayer-sports); [GameSpot](https://www.gamespot.com/articles/shadow-of-mordor-s-nemesis-system-was-inspired-by-/1100-6423740/)
- Chris Hoge's GDC 2018 "Helping Players Hate (or Love) Their Nemesis" aims to maximise positive and negative emotion toward procedural enemies. Only the description was retrievable — [GDC Vault](https://www.gdcvault.com/play/1025150/contactUs); [80.lv](https://80.lv/articles/gdc-helping-players-hate-or-love-their-nemesis)

**Sea of Thieves (shared world, Tall Tales)**
- Rare credits emergent stories to many player types sharing one world. Player-made betrayal stories spanned up to 18 months — [Game Developer](https://www.gamedeveloper.com/design/how-emotional-psychology-and-the-goonies-inspired-i-sea-of-thieves-i-); [Game Informer](https://gameinformer.com/b/features/archive/2017/11/17/how-rare-cast-away-its-developmental-process-for-sea-of-thieves?PostPageIndex=1)
- Mike Chapman: "give them a world, let's give them a set of tools and how they use those tools and interact with others means that the game is going to play differently each time." The first Tall Tales campaign was 9 quests, 10–20 hours — [Gamereactor / Shacknews via search](https://shacknews.com/article/111119/sea-of-thieves-tall-tales-campaign-hands-on-impressions)

### Inferences
- The project's stage-advance-fails-old-incidents rule is a Majora/Pathologic "clock" without a reset. Pathologic shows the risk: players read deadlines as punishment unless failure produces *interesting* states rather than just loss. Majora softens deadlines with a journal (Bombers' Notebook) that makes schedules legible.
- Homeland's "ending depends on number of players" plus a live gamemaster suggests its own design partly relied on the host as a human director. A RimWorld-style director could stand in for an absent gamemaster.
- Qud's "generate, then rationalize" is the cheapest way to get legends: record outcomes as structured events and render them with templates into an in-world chronicle, instead of simulating causality.

### Gaps
- No English source was found on Homeland's internal "stage"/"incident" mechanics, how many storylines exist, or how unresolved events fail. Japanese sources (2005 Famitsu, fan wikis) would be needed.
- Nemesis design specifics (what data is tracked, callback rules) need the GDC 2018 video. No text summary had them.

## 2. Structures that give multiple solutions and visible consequences without exploding content cost

### Takeaway
The best-documented low-cost structure is the **storylet**: content + prerequisites + effects on world state, selected by qualities, or by salience (the best match for the current state). Storylets avoid combinatorial branching because content recombines. The cost moves to *surfacing* content and *tuning/testing* the selection, not to writing every branch. Shared-world event chains (Guild Wars 2) show that outcome-dependent states work when failure loops back into new content rather than a dead end.

### Cited Findings
- Storylet definition: a piece of content, prerequisites for when it can play, and effects on world state afterwards. Storylets are "simple, atomic, robust, and recombinable"; other systems call them "events" or "snippets." They can be prototyped on index cards — [Emily Short, "Storylets: You Want Them"](https://emshort.blog/2019/11/29/storylets-you-want-them/)
- Classic shapes (gauntlet, branch-and-bottleneck, sorting hat, loop-and-grow) can be built from storylets with a progress quality. A "menace" stat can track how much trouble the player is in — [Short 2019](https://emshort.blog/2019/11/29/storylets-you-want-them/)
- Costly anti-pattern: "time caves" (every piece depends on the exact path) are "possibly the most annoying type of work to build with storylets" and throw away their value. Full branching causes "combinatorial explosion" — [Short 2019](https://emshort.blog/2019/11/29/storylets-you-want-them/)
- Storylets suit games meant to "last for years" with DLC or mods, because content can be added later and stories can interlock — [Short 2019](https://emshort.blog/2019/11/29/storylets-you-want-them/)
- Quality-based narrative (Failbetter, Fallen London): "allows a lot of short stories to slot together in interesting ways." Several clues can be gathered in any order with one gated storylet for the final step, where a branching version needs "a lot of ugly repetition." Downsides: content is "uninteresting until there are a fair number of storylets," large catalogues overwhelm players, and spine tracking is "a lot of bookkeeping" — [Emily Short, "Beyond Branching"](https://emshort.blog/2016/04/12/beyond-branching-quality-based-and-salience-based-narrative-structures/)
- Salience-based narrative (Elan Ruskin's Left 4 Dead dialogue system, later used in Firewatch): the system picks the content that best fits the current world state. Authors start with broad defaults and add specific variants over time, with few side effects. Risk: players can hit a bad ending "more or less accidentally." The cost shifts to tuning; Short suggests thousands of randomized playthroughs to find unused or overused content — [Short 2016](https://emshort.blog/2016/04/12/beyond-branching-quality-based-and-salience-based-narrative-structures/)
- Waypoint narrative (Short's Glass): pathfinding over topic transitions pulls the story back toward authored beats. Adding content *improves* routing rather than multiplying branches — [Short 2016](https://emshort.blog/2016/04/12/beyond-branching-quality-based-and-salience-based-narrative-structures/)
- Wildermyth applies storylets to characters: role-filled events plus permanent history lines give personal consequence from short, mostly single-choice events — [Wildermyth wiki](https://wildermyth.com/wiki/Event_design_philosophy)
- Guild Wars 2 dynamic events: chains "cycle back into different states based on their outcomes" and are never lost to everyone forever. Some outcomes decide whether other events trigger — [GW2 wiki: Colin Johanson Q&A](https://wiki.guildwars2.com/wiki/Colin_Johanson_Answers_Your_Dynamic_Event_Questions)
- GW2 critiques: players "never had a need to fear failure" (low stakes). In one case players avoided *winning* a boss because the failure branch took over an hour to restart, i.e. outcome states with a bad cycle time — [Engadget 2012](https://www.engadget.com/2012-03-20-flameseeker-chronicles-setting-up-for-success.html); [PC Gamer](https://pcgamer.com/guild-wars-2-players-cant-stop-winning-a-group-event-they-desperately-want-to-lose)

### Inferences
- For the project, each incident step can be a storylet: prerequisites read world qualities (stage, place flags, NPC states, party composition), and effects write qualities. Multiple solutions become several storylets with different prerequisites that write the *same* completion quality plus a flavour quality (how it was solved). Later content can then call back to the flavour cheaply.
- Make the "failed" outcome a quality that unlocks its own storylets (a ruined bridge, a hostile faction, a new spawn table) so failure produces content, as GW2 intends, instead of only removing it. Weighted spawn tables keyed to world qualities are a near-free visible consequence.
- Salience selection (pick the most specific matching variant) is a cheap way to vary NPC barks and incident intros by stage and outcome, which addresses "samey content" without new quests.
- Budget for a headless simulation that runs many random playthroughs to find storylets that never fire, which Short recommends.

### Gaps
- Failbetter's own article on quality-based narrative returned a 404. Claims rely on Emily Short's summary.
- No quantitative content-cost data (words or hours per storylet) was found.

## 3. How shared-world games handle one player's choice changing the world for everyone

### Takeaway
Phasing (each player sees the world for their own quest state) is the main MMO answer. It breaks grouping: friends in different phases can't see each other. Alternatives are shared session state with crew votes (Sea of Thieves checkpoints), cyclic world states that come back around (GW2), and a host-owned world with persistent save (Homeland). No source found addressed consent or catching up absent players directly.

### Cited Findings
- WoW phasing changes outdoor areas based on each player's quest progress. Players in different phases generally can't see each other unless grouped with party sync. Sharding and layering are separate tools for managing population — [Warcraft wiki: Phase](https://warcraft.wiki.gg/wiki/Phase)
- Shadowlands-era players reported groups split across phases, with joining a group no longer moving members into the leader's phase. Blizzard acknowledged a "party phasing problem" as a bug (player forum anecdotes) — [Blizzard forums](https://us.forums.blizzard.com/en/wow/t/party-phasing-problem/733528); [Mein-MMO](https://mein-mmo.de/en/wow-the-phasing-in-shadowlands-has-already-been-fixed,622243)
- Layering in Classic-era WoW moves characters onto different layers when they cross zone boundaries, leave groups or take zeppelins, and players complained "Where did everyone go?" — [Icy Veins](https://www.icy-veins.com/wow-forever/news/where-did-everyone-go-wow-forever-players-blast-its-disruptive-layering/)
- A community-event example: a large WoW community gathering was "ruined by phasing" — [Mein-MMO](https://mein-mmo.de/en/groesstes-community-event-in-wow-durch-phasing-ruiniert,169312)
- Sea of Thieves Tall Tales: starting from a checkpoint is a crew vote at the Voyage Table. Each player keeps one checkpoint per Tale (overwritten by later ones), and a crew member who hasn't reached a checkpoint can still vote to start there. There is no manual save "since it is a multiplayer game." These details come from community wikis, not official docs — [Sea of Thieves wiki](https://seaofthieves.wiki.gg/wiki/Tall_Tales); [Rare Thief](https://rarethief.com/sea-of-thieves-tall-tale-checkpoints)
- Newer Tall Tales were designed so other crews can't interfere: the story is instanced from the PvP sandbox — [PC Gamer](https://pcgamer.com/in-the-new-sea-of-thieves-tall-tales-other-players-wont-be-able-to-mess-with-you)
- GW2 avoids permanent one-way change. Chains cycle, so a player who missed an outcome can see the chain again — [GW2 wiki](https://wiki.guildwars2.com/wiki/Colin_Johanson_Answers_Your_Dynamic_Event_Questions). Joining is frictionless: no party needed and no penalty for helping — [ArenaNet](https://guildwars2.com/en/the-game/dynamic-events/)
- Homeland's model: one host owns the world, which autosaves to the host's memory card and can be suspended and resumed. The host can watch everyone and intervene — [Wikipedia](https://en.wikipedia.org/wiki/Homeland_(video_game))

### Inferences
- In a host-owned world of small groups like the project's, a single shared world state (no phasing) is simpler and avoids WoW's group-split failure. The cost is that absent players miss changes. Mitigations implied by the sources:
  1. A persistent, readable chronicle (Legends mode / Bombers' Notebook style) showing what changed, who did it and when.
  2. Votes or host confirmation for irreversible stage advances (the Sea of Thieves voyage-table model).
  3. GW2-style cycling for side incidents so missed content can come back, while main stage transitions stay permanent.
- Crediting the players who were present in chronicle entries turns "I missed it" into "my friend did that," which is itself a retellable story.

### Gaps
- No sources were found on explicit consent mechanics for world-changing choices, or on how drop-in/drop-out co-op games (e.g. Valheim, Deep Rock, Destiny) brief returning players. Valheim's world-boss global keys and Destiny's world-state events would be good follow-ups.
- No research was found on player attitudes to "I missed it" in persistent co-op worlds.

## 4. What makes players retell stories

### Takeaway
The recurring ingredients across these sources:
- Characters the system *remembers* (Nemesis, Wildermyth history lines).
- Permanent marks on characters and the world.
- Readable chronicles that let players rediscover events (DF Legends, Qud's in-world histories).
- Players acting in their own stories (Adams).
- Other humans as the source of drama (Sea of Thieves).

### Cited Findings
- Adams opens his essay by noting that people who play games tend to tell stories about what happened to them. Emergent narrative comes from description + mechanics + agency, and players being actors in their own stories is a large part of it — [Adams essay](https://wileywiggins.com//documents/dorf/Adams%20-%20Characterization%20and%20Emergent%20Narrative%20in%20Dwarf%20F.pdf); [Gamasutra Q&A](https://gamasutra.com/design/q-a-dissecting-the-development-of-i-dwarf-fortress-i-with-creator-tarn-adams)
- Players dig up stories in Legends, e.g. a dwarf whose history was mostly footraces, all of which she won — [Kotaku review](https://kotaku.com/dwarf-fortress-the-kotaku-review-1834600921)
- Qud frames history as unreliable in-world accounts, which makes generated events read as legend rather than log — [Grinblat & Bucklew 2017](https://pcgworkshop.com/archive/grinblat2017subverting.pdf)
- Nemesis: enemies remember encounters with a protagonist who keeps coming back, which creates an antagonistic relationship — [PC Gamer](https://www.pcgamer.com/shadow-of-mordors-nemesis-system-inspired-by-multiplayer-sports); [GDC Vault](https://www.gdcvault.com/play/1025150/contactUs)
- Wildermyth: events cast specific heroes in roles, and outcomes leave permanent history lines and trait changes ("Events should feel particular to who is involved in them") — [Wildermyth wiki](https://wildermyth.com/wiki/Event_design_philosophy)
- Sea of Thieves: player-on-player betrayals lasting up to 18 months were among the stories reported — [Game Informer](https://gameinformer.com/b/features/archive/2017/11/17/how-rare-cast-away-its-developmental-process-for-sea-of-thieves?PostPageIndex=1)

### Inferences
- Cheap wins for the project:
  1. Give recurring foes and NPCs persistent names and memory of which player beat or failed them (a small Nemesis: a monster that killed a player gets promoted and named).
  2. Write outcomes into an in-world chronicle using templates.
  3. Show the chronicle at the ending, since Homeland already makes the ending reflect outcomes.
- Using player names in the chronicle ties stories to people, which multiplayer gets for free.

### Gaps
- No study was found that measures retelling. The evidence is designer statements and anecdote.

## 5. Pacing tools: escalation, director curves, deadlines vs no deadlines

### Takeaway
Directors (RimWorld storytellers, reportedly modelled on L4D) shape tension to a rise-and-fall curve and choose difficulty presets by *pacing* rather than raw difficulty. Hard deadlines create meaning but are widely experienced as punishing (Pathologic needed difficulty patches; Majora shortened its cycle and later added alarms and a notebook). Softened deadlines keep progress across retries (Pathologic 3, Outer Wilds), and failure that isn't game-over (Pathologic) is the common fix.

### Cited Findings
- RimWorld's storyteller presets are pacing profiles: a rising curve (Cassandra), extra downtime (Phoebe), or no rules (Randy). The design aim is not to "over-brutally murder struggling players" — [Wikipedia](https://en.wikipedia.org/wiki/RimWorld); [RimWorld wiki](https://rimworldwiki.com/wiki/About_RimWorld)
- Short suggests "dramatic-arc variables" in salience systems to prevent accidental early bad endings — [Short 2016](https://emshort.blog/2016/04/12/beyond-branching-quality-based-and-salience-based-narrative-structures/)
- Pathologic 2: a fixed 12-day clock that always ticks. Failed quests are labelled but not game-over. Criticism of tedium led to difficulty modifiers — [PC Gamer](https://pcgamer.com/pathologic-2-review)
- Pathologic 3: rewinding with completed quests kept gives "mounting competence," then the pressure returns — [Quarter to Three](https://www.quartertothree.com/fp/?p=53631); [PC Gamer](https://www.pcgamer.com/games/survival-crafting/pathologic-3s-time-travel-system-will-let-players-explore-the-unknown-boldly-and-without-fearing-permanent-ruin-and-that-makes-me-way-more-inclined-to-play-it)
- Majora's Mask 3D added notebook alarms for scheduled events, making deadlines legible rather than hidden — [GameSkinny](https://www.gameskinny.com/tips/majoras-mask-3d-guide-changes-to-the-bombers-notebook-and-other-side-quests/)
- Outer Wilds' 22-minute-scale loop sets the cadence of progress and makes irreversible events tolerable because knowledge carries over — [Game Developer](https://www.gamedeveloper.com/design/live-die-repeat-how-i-outer-wilds-i-piques-curiosity-in-an-ambivalent-solar-system); [Super Jump](https://medium.com/super-jump/outer-wilds-reinvented-video-game-progression-74ec5e5fdd5)
- GW2: a failure state with a very long restart led players to avoid success, showing that cycle time matters as much as the stakes — [PC Gamer](https://pcgamer.com/guild-wars-2-players-cant-stop-winning-a-group-event-they-desperately-want-to-lose)

### Inferences
- For the project:
  1. Stage advances work like a deadline, so show clearly which incidents are at risk (a notice board / Bombers' Notebook) before a stage advance fails them.
  2. Make failed incidents produce new content and spawn changes rather than closing doors silently.
  3. Use a director that scales spawn-table weights and event frequency to a tension curve and to player count. Homeland's ending already depended on player count.
  4. Offer storyteller-style presets (a calm option with no stage pressure) for players who dislike timers.
- Stage advance could be triggered by player action (completing key incidents) rather than wall-clock time. That keeps an open world with no countdown while still failing leftovers, so the deadline is one players choose and can see coming.

### Gaps
- No quantitative data on player tolerance for timers or fail states was found. Evidence is reviews and developer patches.
- Not researched for lack of budget: Kenshi (faction world changes), Darkest Dungeon (stress and affliction as character stories, hamlet persistence), Crusader Kings (character-driven emergent drama, event chains), Ink/inkle storylet tooling, and the Left 4 Dead AI Director's primary sources (Michael Booth's 2009 talk).
