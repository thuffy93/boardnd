# Combat Feel, Encounter Variety, and Mobile + Desktop Crossplay Co-op

Scope: (A) timing-based, turn-ish real-time combat that feels good and reads well in co-op, plus how games keep encounters varied; (B) control, UI, readability and session constraints for co-op that ships on phones and desktop together. Project context: Godot 4 Mobile renderer, toon low-poly, far telephoto top-down camera. A monster "binds" whoever comes close. Each action is a turn the monster may answer. Its answer shows a closing ring with a gold guard/parry window.

Research budget note: about 15 tool calls. Several primary sources (GDC Vault recordings, the Apple HIG games page, the GamesRadar Expedition 33 sound article) returned truncated or empty bodies. Where only a headline or abstract was reachable, I say so. Items marked "background, unsourced" are designer common knowledge that I could not verify in this pass. The report writer should treat them as hypotheses, not citations.

## A1. Telegraphs and parry design in turn-ish / timing-based combat

### Takeaway
The closest analogue to this project is Clair Obscur: Expedition 33 (2025): turn-based menus with real-time dodge/parry on every enemy attack. Its developers found that parry readability is the hard part. They had to rework hard-to-read attack animations and lean on sound cues. They also scale window size with difficulty and give a more forgiving dodge alongside a strict parry.

### Cited Findings
- Expedition 33's creative director Guillaume Broche added parrying after playing Sekiro and asking why he couldn't parry in his own turn-based game. — [GamesRadar](https://gamesradar.com/games/rpg/clair-obscur-expedition-33-creative-director-put-parrying-in-his-turn-based-rpg-after-playing-sekiro-and-thinking-why-cant-i-parry-in-my-game)
- Broche: "you're not supposed to parry everything... that would be far too hard." Difficulty settings make the parry and dodge windows bigger or smaller. — [GamingBolt interview](https://gamingbolt.com/clair-obscur-expedition-33-creative-director-talks-about-build-options-and-unique-character-mechanics)
- Dodge timing is considerably more forgiving than parry timing, which gives a beginner tier and an expert tier of the same defensive verb. — [Wccftech guide](https://wccftech.com/how-to/clair-obscur-expedition-33-how-to-parry-consistently/) (third-party guide, not a dev statement)
- The team said the formula lets players who are good at real-time inputs take more risks, while others "counterbalance with specific items and strategies". Skill is one route, not a gate. — [Unreal Engine developer interview](https://www.unrealengine.com/en-US/developer-interviews/inside-the-development-journey-of-clair-obscur-expedition-33)
- The combat was designed to remove frustrating deaths from random chance: outcomes come from learnable patterns, not dice. — [Spilled.gg](https://spilled.gg/clair-obscur-expedition-33-director-combat-system-frustrating-deaths-patterns-random-chance)
- Broche says the game can be cleared without taking a single hit, and he called the design "very Japanese". — [GamesRadar](https://www.gamesradar.com/games/jrpg/clair-obscur-expedition-33-director-says-the-jrpg-has-very-japanese-gameplay-which-makes-it-possible-to-play-without-taking-a-single-hit-even-if-im-told-its-impossible-i-want-to-keep-trying)
- Headline: "Parrying was not easy: Clair Obscur Expedition 33 devs had to turn to sound to fix an integral part of the JRPG's combat". Secondary coverage also says early attack animations were hard to read and were reworked. — [GamesRadar](https://www.gamesradar.com/games/rpg/parrying-was-not-easy-clair-obscur-expedition-33-devs-had-to-turn-to-sound-to-fix-an-integral-part-of-the-jrpgs-combat/) (body not retrievable; headline plus search summary only)
- Devs later admitted that "practice is everything" undersold the real experience: players learn hard parries by dying over and over until they land a counter. — [GamesRadar](https://gamesradar.com/games/rpg/clair-obscur-expedition-33-devs-admit-we-were-wrong-about-practice-is-everything-advice-for-the-rpgs-difficult-parries-the-true-strategy-is-dying-over-and-over-until-you-land-a-counter)
- Doom Eternal: when player mobility outpaced enemies there was "nothing to master". id shortened fireball windups to roughly half, keeping a readable tell but a faster reaction, and made "the chess pieces — the AI — much more responsive at the expense of maybe even some visual flair". — [Game Developer Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-)

### Inferences
- Expedition 33's lessons map onto the bind/ring/gold-window loop: (1) a readable tell matters more than animation fidelity; (2) a distinct audio cue at the window is the strongest fix for readability; (3) offer two defensive tiers, a wide "guard" (reduced damage) and a narrow gold "parry" (riposte), so failing is soft; (4) the window width is a difficulty knob.
- A far telephoto camera makes animation tells (wind-ups) nearly unreadable on phones. A closing ring is a UI telegraph that doesn't depend on silhouette, so it is well suited to this camera. Pair it with a per-monster audio cue, as Expedition 33 had to.
- Latency fairness (inference, no source found): the windowed parry should resolve on the defending client and be reported to the host with a timestamp, or the host should widen the window by measured RTT/2. Otherwise mobile players on cellular get a smaller effective window than desktop players on LAN. Showing the ring locally from the moment the host's "answer" message arrives keeps visual and input timing consistent on each client.
- Background, unsourced: Mario & Luigi / Paper Mario action commands (a timed press on every attack and defense in a turn-based shell), Sekiro's posture/deflect (parrying builds pressure rather than just negating damage), Hades' clear wind-up flashes, Hollow Knight's nail-parry clang, and Grandia's visible IP timeline bar (interrupting a charged move by timing) are the standard reference points. Grandia's shared, visible action timeline is especially relevant: it makes "who acts next" legible in a turn-ish hybrid.

### Gaps
- No primary transcript reached for Sekiro, Mario & Luigi, Hades, Hollow Knight, Grandia, FF ATB or Ni no Kuni design talks.
- No source found on frame-exact parry window sizes in shipped games, or on how online games compensate parry windows for latency (Monster Hunter's netcode, for example).
- The body of the Expedition 33 "turn to sound" article could not be fetched, so the specific audio solution is unknown.

## A2. Co-op specifics: roles, revives, combos, friendly interactions, threat

### Takeaway
I found little primary sourcing in this pass. The strongest cited co-op lesson is Sky's: social mechanics shape behavior ("a nudge, rather than a leash"), and gating social power reduces toxicity. Role synergy, revive and friendly-fire references are background knowledge.

### Cited Findings
- Sky (thatgamecompany): "With very small changes in the design, you can change how this person behaves, how they treat each other." Guiding principle: "a nudge, rather than a leash". The game is solo-capable but "shines when fellow players work together". — [Apple Developer, Behind the Design](https://developer.apple.com/news/?id=zm47it7t)
- Jenova Chen's GDC talk on reducing toxicity: players earn social powers behind deliberately high barriers; new players communicate wordlessly (emotes, actions, gifts). — [PC Gamer](https://pcgamer.com/games/mmo/nobody-is-born-toxic-says-journeys-creative-director-while-preparing-to-launch-the-kindest-mmo-on-pc); [GDC 2024 session listing](https://schedule.gdconf.com/session/free-to-play-summit-designing-to-reduce-toxicity-in-online-games/901907)
- Sky's "Designing Social Play" GDC talk (John Hughes) argues that emotion drives the social play. — [Game Developer](https://gamedeveloper.com/design/using-emotion-to-drive-social-play-in-i-sky-children-of-the-light-i-)

### Inferences
- For the bind mechanic: if the monster answers only the player who acted (or a chosen target), other players' actions decide who gets "answered". That is a natural threat/aggro lever. A "guard-for-ally" technique (intercept the ring aimed at a teammate) would make co-op role play visible without a full tank/healer trinity.
- Cross-player links (inference): a riposte by one player could open a short "stagger" window in which a teammate's technique gets a bonus. This is the Expedition 33 / Mario & Luigi team-attack idea applied across players, rewarding coordination without voice chat.
- Background, unsourced: Divinity: Original Sin's elemental surfaces (water + lightning = electrified, poison + fire = explosion), Magicka's spell element combos, and Helldivers' always-on friendly fire are the usual references for "friendly interactions". In a low-key co-op game, friendly fire is usually swapped for friendly *combos* (positive interactions), which avoids grief.
- Revives are standard; a downed state that a teammate must walk to creates "enemies that make you move" pressure in co-op.

### Gaps
- No primary sources reached on Magicka, Divinity, Helldivers, Monster Hunter co-op aggro, or revive design. A follow-up should target Arrowhead (Magicka/Helldivers) and Larian design talks.

## A3. Encounter variety: enemy ecology, roles, arenas, modifiers, non-combat options

### Takeaway
id's "combat chess" holds that variety comes from mixing enemy pieces with distinct roles and tuning arena size to player speed, not from enemy count. Even spectacle goes stale; id warns that repeated "hallway-arena" structure made Doom 2016's third act repetitive.

### Cited Findings
- id described Doom's combat as "combat chess": the player decides which demon to take down first and how to reach it. Hugo Martin calls it "speed chess". — [Shacknews, Stairway to Badass](https://www.shacknews.com/article/99662/stairway-to-badass-the-making-and-remaking-of-doom?page=3); [Bethesda](https://bethesda.net/en-EU/news/inside-doom's-brutally-fast-single-player-campaign)
- Kurt Loudy and Jake Campbell (id) gave a GDC 2018 talk on Doom's combat philosophy and implementation; only the abstract was reachable. — [80.lv](https://80.lv/articles/gdc-the-combat-mechanics-of-doom)
- Doom 2016 AI used hierarchical finite state machines, which gave designers control over behavior sequences. — [Game Developer, Cyber Demons: The AI of Doom 2016](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-)
- Martin on arena scale: "Too big, you actually feel slow. Too small, you're frustrated." He said Doom 2016's "hallway-arena combat" made the third act "a bit repetitive". On spectacle as a fix: "That will get repetitive as well." — [Game Developer Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-)
- Mancubus's AoE blast is "almost instant": some enemies exist to demand immediate reaction, a distinct role from slow ranged casters. — [Game Developer Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-)
- Deep Rock Galactic spawns waves and swarms on timers or when events trigger, and swarm timing and size vary per mission. Community posts describe swarmer waves forcing players to sprint away. — [Fan-written spawn-mechanics doc (unofficial)](https://docs.google.com/document/d/1g13t4J77OL-R5R72WK9vxErqGPINazwweAvTdi9aOVQ/export?format=pdf); [Steam discussion](https://steamcommunity.com/app/548430/discussions/1/1771511442690769459) (unofficial, low confidence)

### Inferences
- The project already has movement modes (lurk, wander, watch at a distance, run away, call allies). These map onto chess-piece roles: a *lurker* ambushes and punishes careless approach; a *watcher* keeps range and forces the party to close distance; a *runner* creates a chase/priority decision; a *caller* is a priority target, like Doom's "kill this first" pieces. Spawn groups should be authored as role *mixes* (e.g. 1 caller + 2 lurkers), not random duplicates.
- Variety levers that suit a bind/turn system (inference): monsters that answer *every other* action; monsters that answer whoever is *farthest* away (enemies that make you move); monsters whose ring closes at different speeds (fast/slow mixes break rhythm, like Doom's halved windups); terrain that changes the bind radius; and Diablo-style elite affixes ("Hasty: rings close 30% faster", "Echoing: answers twice", "Warded: silence on riposte") applied to existing monsters for cheap variety.
- Non-combat solutions: the existing "run away" and "watch" modes plus the bind radius make sneaking past (staying outside bind range) a natural non-combat option. Rewarding avoidance, not only kills, reduces samey grind.
- Background, unsourced: Halo's enemy roles (Grunts as fodder, Elites as leaders whose death routs Grunts, Jackals as shield blockers) and its "30 seconds of fun" loop; Diablo's elite affix stacking; Left 4 Dead's AI Director pacing by player stress. These are common references to verify.

### Gaps
- No primary source reached on Halo's enemy roles, Diablo's affix design, Left 4 Dead/DRG directors, or encounter mutators. The GDC Vault Doom talk would supply specific enemy roles.

## A4. Juice and feel on a low budget, with a far camera

### Takeaway
Hitstop (a freeze of a few frames on impact, applied to both attacker and target) and screenshake are the cheapest, highest-yield techniques. Sakurai scales hitstop by attack power. With a far camera, effects should be bigger and more global (camera, sound, flashes) because small sprite wobble won't read.

### Cited Findings
- Jan Willem Nijman's "The Art of Screenshake" (INDIGO 2013) showed the same shooter with and without effects; it is widely cited as the origin of "juice". — [GameDo summary](https://gamedo-live.pages.dev/news/game-feel-juice-guide-indie-devs) (secondary)
- Hitstop is typically about 2–5 frames, and should freeze both attacker and target so the hit reads as mutual. — [GameDo](https://gamedo-live.pages.dev/news/game-feel-juice-guide-indie-devs); [FreeGameSprites](https://freegamesprites.com/es/news/game-feel-2d-combat-juice-tricks) (secondary)
- Sakurai (Smash Ultimate): the target and attacker shake by different amounts during the freeze; hitstop length scales with attack power times a per-move multiplier; he published 8 hitstop techniques. — [GoNintendo](https://www.gonintendo.com/contents/13581-sakurai-s-latest-game-dev-video-features-8-hit-stop-techniques); [WikiDocs (Korean) summary](https://wikidocs.net/461505)
- Long or frequent hit pauses feel disruptive rather than impactful. — [r/gamedev thread](https://lr.in.psf.lt/r/gamedev/comments/yy79kh/juice_your_game_in_60_seconds) (forum)
- A Godot 4 single-script implementation of screen shake plus hit stop exists. — [DEV Community](https://dev.to/saltmire/godot-4-screen-shake-and-hit-stop-in-one-script-11eh)

### Inferences
- In networked co-op, hitstop should be local and cosmetic: freeze only the local presentation, never the host simulation. Otherwise one player's riposte stalls everyone.
- Priority with a far telephoto camera on phones: (1) a distinct sound per event (parry "clang", answer wind-up cue); (2) a parry flash or radial burst large enough to read at small scale; (3) short camera punch or zoom on *your own* parries only, never teammates', to avoid nausea and confusion; (4) number pops kept big and sparse (crits and ripostes only); (5) phone haptics on parry success, a cheap, strong cue that desktop lacks.

### Gaps
- No primary Vlambeer or Sakurai transcript reached; frame counts are secondhand. Nothing found specific to far-camera juice.

## B1. Crossplay co-op on phones + desktop: controls, UI, readability, sessions, hardware, network

### Takeaway
Shipped cross-platform games treat touch as a separately designed scheme, not a port. Supercell iterated Brawl Stars controls many times, and Sky spent years landing a one-handed default. Mobile sessions are short (median roughly 4–7 minutes in casual data), so co-op content must allow drop-in, drop-out play in small chunks.

### Cited Findings
- Brawl Stars controls were "much more demanding" than earlier Supercell games, and a lot of prototyping went into making them simple and well suited to touch (GDC 2019, Antti Summala). — [GDC Vault abstract](https://gdcvault.com/play/1025751); [Game Developer video post](https://gamedeveloper.com/design/video-designing-the-control-and-progression-schemes-of-i-brawl-stars-i-)
- Brawl Stars started in landscape with tap-to-move and went through multiple control iterations before twin-stick (move stick left, attack stick right). Tapping the attack stick fires an auto-aimed "quick-fire"; dragging aims manually. — [Pratt IXD design critique](https://ixd.prattsi.org/2025/02/design-critique-brawl-stars/); [Deconstructor of Fun](https://deconstructoroffun.com/blog/2018/5/11/bs)
- A Supercell dev: players can be "fairly successful with solid positioning and auto-aim, but you will definitely hit a wall eventually". Auto-aim is the floor, manual aim the ceiling. — [Red Bull interview](https://www.redbull.com/us-en/brawl-stars-supercell-interview-meo)
- Brawl Stars players misclick because the attack controls sit close together; the game offers customizable button layouts. — [Pratt IXD](https://ixd.prattsi.org/2025/02/design-critique-brawl-stars/)
- Sky: after years of experimentation the team chose "a simple set of familiar controls designed to appeal to everyone". Casual players "would never put two hands on the screen at the same time", so the default is one-handed. A console-like **two-hand mode** was added after launch. Subtle corner rings expand and contract to show range and speed without on-screen controls blocking the view. The goal was "design and feedback that is actually better than a real controller". — [Apple Developer, Behind the Design](https://developer.apple.com/news/?id=zm47it7t)
- Sky built a custom Metal engine and worked to keep performance up while preserving battery on device. — [Apple Developer](https://developer.apple.com/news/?id=zm47it7t)
- Sky launched on iOS (2019), then Android, Switch, PlayStation, then PC. Tim Nixon: cross-platform for a live service is "tricky", especially with an in-house engine and a small team, but the aim is to play with friends and family on any platform. Chen ("lessons pivoting PC/console to mobile") picked mobile because almost everyone owns a phone. — [PocketGamer.biz, Tim Nixon](https://www.pocketgamer.biz/indie-spotlight-thatgamecompany-tim-nixon-sky); [PocketGamer.biz GDC](https://www.pocketgamer.biz/news/78479/gdc-jenova-chen-hard-lessons-pivoting-pcconsole-mobile/); [Apple Developer](https://developer.apple.com/news/?id=zm47it7t)
- Genshin Impact: crossplay co-op (up to 4) across PC, mobile and PlayStation (and per a 2026 guide, Xbox), on the same regional server. Mobile and console control schemes are "entirely different": touch vs buttons. Some content (Spiral Abyss) is single-player only. Sources disagree on which platforms are included over time. — [GamesRadar](https://gamesradar.com/genshin-impact-crossplay-cross-platform); [Driffle 2026](https://driffle.com/blog/is-genshin-impact-cross-platform-crossplay-cross-save/); [Android Central](https://www.androidcentral.com/there-difference-between-mobile-and-console-versions-genshin-impact)
- Mobile session lengths: GameAnalytics 2021 (via Udonis) gives a casual median of about 4 min and about 7 min for the top 25%; Flurry 2017 averaged 7 min 6 s; Unity Q3 2016 measured Android 11.2 min and iOS 8.1 min. All dated. — [Udonis](https://blog.udonis.co/mobile-marketing/mobile-games/session-length); [PocketGamer.biz/Flurry](https://www.pocketgamer.biz/flurry-analytics-session-report-2017/); [Unity](https://blog.unity.com/fr/games/games-by-the-numbers-q3-2016-overview-of-the-mobile-games-landscape)

### Inferences
- Controls for this project. Movement: a floating left stick, or Sky-style one-handed drag, plus an optional two-hand mode. Combat: because combat is already turn-ish (bind, then choose action), it suits contextual buttons, a big Attack button with Technique and Item as a small radial or two-button cluster, auto-targeting the bound monster. The guard/parry press should be one large, fixed-position button (or tap-anywhere-on-right-half during a ring) so timing isn't lost to finding the button. This also avoids "menu-like play": no menus during a bind, only 2–3 big verbs.
- Input fairness: touch is less precise and has more latency than mouse/keyboard (touch sampling plus display latency on phones). Per-device parry window offsets, or a slightly wider window on touch, may be needed. This is an inference; no source quantified it.
- Readability at a far camera on phones: rely on large colored rings, team-colored outlines, and icons above heads rather than small text. Status effects (poison, sleep, paralysis, blind, silence) need distinct icon *shapes* plus colors (color-blind safe), and silence/blind should change the button UI (greyed technique button), not just add an icon.
- Session design: 4–7 minute median sessions argue for missions or areas that finish in 5–15 minutes, drop-in/drop-out joining, and saving on a phone backgrounding the app.
- Hardware (inference plus Sky precedent): with the Godot Mobile renderer, cap phones at 30 fps by default with a 60 fps option; lower effects when the device heats up. Apple exposes `ProcessInfo.thermalState` (from model background knowledge, not fetched).
- Network (background, unsourced): avoid hosting on a phone. Cellular carrier-grade NAT often blocks peer-to-peer, apps get suspended when backgrounded (iOS), and the host's battery drains. Prefer a desktop host or a relay/dedicated server, with phones as clients. Godot's ENet high-level multiplayer needs a reachable host; WebRTC with STUN/TURN or a relay is the usual workaround.
- Chat: Sky's wordless emotes and gated social powers, plus Among Us-style quick-chat, suit phones, where typing mid-combat is impractical. Pings/emotes ("help!", "parry this", "go here") cover most co-op needs without voice.

### Gaps
- Apple HIG games page and Android touch-target docs were not retrievable this pass. Commonly cited values (iOS 44x44 pt minimum hit target; Android 48x48 dp) are model knowledge, unverified here.
- No sources reached for Minecraft Bedrock, Among Us, Stardew Valley mobile, Diablo Immortal, or Roblox control/UI decisions, or for mobile voice-chat adoption rates.
- No quantified data found on touch vs mouse input latency or on thermal throttling curves for Godot Mobile renderer games.
- No source on NAT traversal failure rates on cellular networks.
