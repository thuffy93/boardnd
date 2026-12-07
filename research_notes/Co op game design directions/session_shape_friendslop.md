# Session Shape and Retention in Small-Group Co-op Games (incl. the 2023-2026 "Friendslop" Wave)

Research date: 2026-12-06. Most sales figures for friendslop titles are third-party estimates (Gamalytic, VG Insights, SteamSpy-style trackers), because developers often don't publish numbers. CCU means Steam peak concurrent users, which leaves out console players. Older data is marked with its year.

## 1. Session structures: persistent host worlds vs mission/run loops vs open shared worlds

### Takeaway
There are two dominant shapes. In the first, the host owns a persistent world (Valheim, Enshrouded, Palworld). These sell huge numbers but run into the "world only exists while the host is online" problem, which players fix with dedicated servers. In the second, short self-contained runs (Lethal Company, R.E.P.O., Content Warning, Peak, Deep Rock Galactic) let any subset of a friend group play on any night without anyone falling behind. The friendslop wave is almost entirely the second shape.

### Cited Findings
**Persistent host worlds**
- Valheim (Iron Gate; Early Access Feb 2021): sold 5 million units in its first month of Early Access, 3 million in under 3 weeks, and peaked at about 502,387 Steam CCU (2021 data). — [NME](https://www.nme.com/news/valheim-surpasses-5-million-units-sold-on-steam-2893955); [TheGamer](https://www.thegamer.com/valheim-500000-concurrent-players/); [NME, 3M](https://www.nme.com/news/valheim-continues-to-break-its-concurrent-player-records-with-3million-copies-sold-2885109)
- Valheim passed 10 million copies in just over a year (2022). — [Game Developer](https://gamedeveloper.com/business/valheim-has-sold-10-million-copies-in-just-over-a-year); [NME](https://www.nme.com/news/valheim-surpasses-10million-copies-sold-and-500000-player-peak-3211930)
- The Valheim 1.0 FAQ: "Valheim 1.0 will be a game for 1-10 players". 1.0 shipped in September 2026 (sources conflict slightly on the exact date). Existing worlds get the new content, but biome generation only works in unexplored areas, and Iron Gate still "always recommend[s] that you start the game over from scratch". — [hosthavoc (Sept 2026)](https://hosthavoc.com/blog/valheim-1-0-update-server-owners); [low.ms (July 2026)](https://low.ms/blog/valheim-1-0-deep-north-server-hosting)
- Host-offline problem in Valheim: when a player hosts from their own game, the world only runs while that player is online. When the host quits, everyone is dropped. Moving the world to a dedicated server keeps it up and "nobody has to be the designated host." A Valheim world is a folder that can be copied between machines. — [low.ms (Aug 2026)](https://low.ms/blog/valheim-move-world-to-dedicated-server); [PC Gamer server guide](https://www.pcgamer.com/valheim-multiplayer-dedicated-server)
- Enshrouded: character saves are stored per player and world progress is stored with the world. In peer-hosted play, the others cannot enter the world while the host is offline unless the group uses a dedicated server. — [itechguides](https://www.itechguides.com/how-progression-works-in-enshrouded-multiplayer/); [Attack of the Fanboy](https://attackofthefanboy.com/guides/how-do-shared-worlds-work-in-enshrouded/)
- Enshrouded's shared-world quest progress causes friction. On its 16-person servers, one player can progress quests for everyone, including players who are offline. — [GamesRadar+ (headline only; body not retrieved)](https://www.gamesradar.com/enshrouded-players-frustrated-to-discover-that-one-player-can-progress-quests-for-everyone-on-the-survival-rpgs-16-person-servers-even-if-youre-not-actually-online)
- Palworld: when a co-op world is moved from the host's machine to a dedicated server, the original host's character does not carry over. The local host has a fixed ID the server doesn't recognise, so community tools (e.g. xNul/palworld-host-save-fix) are needed to remap it. Guests keep their progress. — [nerdschalk](https://nerdschalk.com/migrate-palworld-co-op-save-to-dedicated-server/); [winternode](https://winternode.com/blog/palworld/palworld-server-migration-moving-from-local-to-dedicated-without) (these are hosting-vendor guides, so treat the details with caution)

**Mission/run loops**
- Lethal Company (Zeekerss, Oct 2023 EA, $9.99): players explore moons and collect scrap to meet a quota while monsters hunt them. Steam CCU peaked at 240,817 on 3 Dec 2023. — [SteamDB](https://steamdb.info/app/1966720/charts); [Steambase (price, 509k reviews)](https://steambase.io/games/lethal-company)
- R.E.P.O. (semiwork, EA Feb 2025): loot/extraction, often grouped with Lethal Company as a "Lethal-like". Steam CCU peaked at 271,571 on 23 March 2025, about 25 days after launch. — [SteamDB](https://steamdb.info/app/3241660/charts); [Wikipedia: Friendslop](https://en.wikipedia.org/wiki/Friendslop)
- Content Warning (Landfall, 1 Apr 2024): players film creepy things before their oxygen runs out, escape, and upload the footage, which is then scored by views. It was free for 24 hours at launch and $7.99 after. It had 6.2M claims on day one (later reported as 6.6M) and 204,439 CCU. — [Game Developer](https://gamedeveloper.com/business/content-warning-opens-to-near-205k-players-nets-6-2m-owners-at-launch); [GamesRadar+](https://gamesradar.com/a-24-hour-free-giveaway-sent-steams-new-viral-co-op-mega-hit-to-the-moon-with-62-million-owners-after-its-first-day)
- Content Warning had 8.8M players and 2.2M paid sales two months after launch. — [Game Developer](https://gamedeveloper.com/business/content-warning-sells-2-2-million-copies-nets-8-8m-players-in-two-months)
- Peak (Aggro Crab + Landfall, 16 June 2025, $7.99): goal is to reach the summit before nightfall. CCU peaked at 170,759. Sales: 100k in the first 24 hours, 1M in under a week, 2M in 9 days, 4.5M by 8 July, about 10M by mid-August (Alinea Analytics estimate), and later reported at 11M on Steam. The launch week was discounted to $4.95. — [PC Gamer](https://www.pcgamer.com/games/adventure/peak-has-now-sold-2-million-copies-in-just-9-days-as-the-devs-reveal-whats-next-for-this-co-op-climbing-game-lets-talk-about-what-were-cooking); [80.lv](https://80.lv/articles/climbing-sim-peak-has-sold-4-5-million-copies-in-less-than-a-month); [Outlook Respawn](https://respawn.outlookindia.com/gaming/gaming-news/from-game-jam-to-10-million-units-indie-hit-peak-success); [GamesRadar+](https://gamesradar.com/games/co-op/after-a-few-months-of-work-led-to-11-million-copies-sold-on-steam-peak-devs-embrace-what-many-companies-refuse-to-learn-were-not-going-to-continually-have-a-graph-go-up); [Notebookcheck](https://www.notebookcheck.net/Peak-climbs-past-5-million-sales-in-under-a-month-earning-devs-millions-off-a-month-long-jam.1056949.0.html)
- Deep Rock Galactic (Ghost Ship, EA 2018): GDC 2023 talk. Sold 90,000 copies in its first week (in early access). The team needed about 10,000 extra sales per month to stay afloat. Retention comes from free seasons (a level track with cosmetics and currency), holiday events, and free weekends, each of which shows up as an activity spike. — [Game Developer, GDC 2023 recap](https://www.gamedeveloper.com/marketing/developing-a-live-game-that-never-truly-left-early-access-with-deep-rock-galactic)
- DRG sales: 2M by Jan 2021, 3M+ by Nov 2021, over 4M by mid-2022. A 2026 Japanese developer interview cites 12M+ "dwarves" (players). — [Game Developer](https://gamedeveloper.com/business/deep-rock-galactic-has-topped-3-million-sales); [Game*Spark 2022](https://www.gamespark.jp/article/2022/06/24/119782.html); [Game*Spark 2026](https://www.gamespark.jp/article/2026/06/06/167526.html)
- Helldivers 2 (Arrowhead/Sony, Feb 2024): Steam CCU peaked at about 458,709. The 30-day average fell to around 41,860, roughly 90% down, within about four months. It dropped 64% to 166,305 by end of May 2024 (after the PSN-account controversy, which also delisted it in about 180 countries) and hit a low of 12,944 on 9 July 2024 (2024 data). — [HotHardware](https://hothardware.com/news/helldivers-2-has-lost-90-of-its-pc-players); [VideoGamer](https://www.videogamer.com/news/helldivers-2-has-lost-97-of-its-players-as-it-hits-the-lowest-point-ever); [Gameranx](https://gameranx.com/updates/id/502454/article/helldivers-2s-concurrent-player-numbers-have-dropped-by-90-four-months-later/)

**Hybrid: management/sim co-op**
- Schedule I (TVGS, a solo developer in Sydney; EA 24 March 2025): drug-empire sim with up to 4-player co-op, each player handling part of the business. Steam CCU peaked at 459,075 on 6 April 2025, reportedly the largest Steam launch by a solo developer. Sales estimates conflict widely (2M to 8M+) and are not official. — [80.lv](https://80.lv/articles/walter-white-simulator-schedule-i-becomes-steam-s-most-popular-indie-game-of-2025); [TweakTown](https://www.tweaktown.com/news/104474/schedule-i-hits-459k-peak-players-the-most-by-solo-developer-in-steam-history/images/applenews-v4.png); [Sportskeeda (Gamalytic 5M)](https://sportskeeda.com/esports/news-schedule-1-reportedly-sold-5-million-copies-on-steam); [Creative Bloq (2M)](https://creativebloq.com/3d/video-game-design/steams-most-popular-indie-game-of-2025-is-a-walter-white-simulator)

### Inferences
- The persistent-host shape is proven at a scale of 10M+ sales (Valheim), but every big example ends up depending on dedicated servers or third-party hosting to fix host absence. The fact that host-to-server migration loses Palworld's host character shows this is easy to get wrong if it isn't designed in from day one. For a Homeland-style game where one player hosts, the minimum the sources point to is (a) portable world files, (b) character progress stored separately from the world, and (c) a clear rule for whether the world advances while the host is away. Enshrouded's offline quest progression shows that "the world moves on without you" frustrates players.
- Run-based friendslop games avoid the scheduling problem entirely: nothing persists that someone could miss, apart from light unlocks or quota state inside a single session.
- A Homeland-like design, with a persistent world that advances through stages toward an ending, sits between the two. It could borrow run-sized incidents (DRG/Lethal-style missions as the unit of play) inside a persistent world whose stage state belongs to the host.

### Gaps
- I found no authoritative median session-length data for any of these games. Developer statements on target mission length (DRG, Lethal Company quota cycle, Peak climb length) did not come up in searches. HowLongToBeat-style data was not retrieved.
- Sea of Thieves, Minecraft (Realms as an always-on host world), Terraria and Risk of Rain 2 were not researched within the tool budget. In particular, nothing was found on Minecraft Realms as a commercial answer to "the friend who owns the server".
- Palworld and Enshrouded sales and CCU figures were not retrieved in this pass.

## 2. What pulls friends back next week

### Takeaway
For friendslop titles, the evidence shows a huge launch spike, a decay of roughly 90% or more, and then a stable few-thousand to tens-of-thousands base that spikes again with each content update. Longer-lived games (DRG, Valheim) rely on seasons, events, free weekends and big milestone updates. Peak's developers openly reject the forever-game model.

### Cited Findings
- Lethal Company went from a 240,817 CCU peak (Dec 2023) to an average of about 2,700 concurrent in 2026, with a spike to 18,971 on 6 April 2026. One tracker describes it as settled into "a solid mid-size player base." — [Explosion tracker](https://www.explosion.com/game-guides/lethal-company-player-count/); [tracker.gg](https://tracker.gg/population/steam/1966720)
- R.E.P.O.: the May 2026 "Cosmetics Update" (7 May) lifted daily peaks from about 35K to about 96,900 (one outlet says about 105K), its biggest surge since an October 2025 update. Mid-2026 snapshots show 24-32K concurrent. Reviews were about 96% positive across 330k+ reviews (May 2026). — [ComicBook](https://comicbook.com/gaming/news/steam-most-popular-horror-game-2025-is-back-at-the-top-of-the-charts-thanks-to-a-major-update/); [foro3d](https://foro3d.com/en/2026/mayo/repo-vuelve-a-rugir-con-105000-jugadores-tras-su-cosmetic-update.html); [mein-mmo](https://mein-mmo.de/en/hit-on-steam-is-at-96-percent-positive-now-has-as-many-players-as-it-hasnt-in-a-long-time-thanks-to-a-new-update,1566802/); [tracker.gg](https://tracker.gg/population/steam/3241660)
- Cosmetics on their own can bring players back. R.E.P.O.'s biggest 2026 rebound came from an update named for cosmetics. — [ComicBook](https://comicbook.com/gaming/news/steam-most-popular-horror-game-2025-is-back-at-the-top-of-the-charts-thanks-to-a-major-update/)
- Peak: Aggro Crab said "We never had plans to update Peak at all" and doesn't want "to be a studio that works on one game forever". The developers say "any update is a bonus, not a right… neither us or Aggro Crab are live service studios" and "We're not going to continually have a graph go up". — [PC Gamer](https://www.pcgamer.com/games/adventure/we-never-had-plans-to-update-peak-at-all-aggro-crab-reveals-that-it-doesnt-want-to-be-a-studio-that-works-on-one-game-forever); [PC Gamer](https://pcgamer.com/games/adventure/any-update-is-a-bonus-not-a-right-peak-devs-snap-back-at-ungrateful-players-demanding-more-updates-neither-us-or-aggro-crab-are-live-service-studios); [GamesRadar+](https://gamesradar.com/games/co-op/after-a-few-months-of-work-led-to-11-million-copies-sold-on-steam-peak-devs-embrace-what-many-companies-refuse-to-learn-were-not-going-to-continually-have-a-graph-go-up) (headlines; full bodies not retrieved)
- Peak still sold 1.7M units in a single week during a 38% discount, so discounts work as a re-engagement and acquisition event. — [Gamereactor](https://www.gamereactor.eu/?p=111372)
- DRG retention levers: free seasons with cosmetic and currency reward tracks; Matrix Cores, described as "essentially free lootboxes" from timed events; holiday events; free-to-play weekends; and the 1.0 launch. Each shows up as an activity spike. — [Game Developer GDC 2023](https://www.gamedeveloper.com/marketing/developing-a-live-game-that-never-truly-left-early-access-with-deep-rock-galactic)
- Helldivers 2 commentators blamed part of the drop on burnout and "the lack of progression goals", alongside the PSN controversy. One commenter argued that keeping about 10% of peak after five months is good for a paid game (opinion). — [VideoGamer](https://www.videogamer.com/news/helldivers-2-is-losing-players-at-an-alarming-rate); [Esports.net](https://www.esports.net/news/gaming/is-helldivers-2-dying/)
- Academic evidence (MMORPG logs, 51,104 players, 2017): what drives retention varies by player level. Achievement is a consistent driver, and social activity matters more for some groups. — [arXiv 1702.08005](https://arxiv.org/abs/1702.08005v1)

### Inferences
- In run-based games, the "next week" pull usually comes from external events (updates, cosmetics drops, sales, new streamer coverage), not from built-in persistence. A persistent world with stages toward an ending gives a built-in reason to return ("we're one stage from the ending"). It also creates the scheduling problems covered in section 5.
- Small teams can choose a finite game deliberately (Peak) and still make a lot of money. Choosing the finite path should be an explicit decision, not something that happens by default.

### Gaps
- I found no published day-7 or day-30 retention curves for any friendslop game. Steam CCU is the only proxy, and it leaves out console players and doesn't distinguish returning from new players.
- I found no data on how much persistent unlocks (e.g. R.E.P.O.'s between-level shop upgrades) contribute to retention compared with updates.

## 3. Friendslop: traits, virality, retention, critiques

### Takeaway
"Friendslop" covers cheap (≤$20, often $5-10), low-fidelity, physics-heavy co-op games, usually for 4 players and often with proximity voice chat. They are designed so the friends supply the comedy, and they spread through streamers and clips. Launch spikes are enormous (100k-460k CCU) and decay steeply. Developers built the hits in weeks to months. The label started as an insult and is now largely accepted.

### Cited Findings
- Definition: cooperative indie games with a low barrier to entry and a social focus. Common traits are proximity chat (sometimes lip-synced), physics interactions, low-fi 3D, a price usually at or under US$20 (The Verge), and being described as unenjoyable solo. — [Wikipedia: Friendslop](https://en.wikipedia.org/wiki/Friendslop)
- Origin of the term: a tweet about indie "friendfarming". AV Club dates its coinage to around March 2025. It surged with Peak (mid-2025). Lineage is traced back to Among Us (2018) and pandemic-era remote play. — [Wikipedia](https://en.wikipedia.org/wiki/Friendslop); [AV Club](https://www.avclub.com/not-every-co-op-game-is-friendslop)
- Lethal Company "really solidified the genre." — [Dexerto (20 Jul 2025)](https://www.dexerto.com/gaming/embracing-friendslop-how-peaks-devs-turned-one-small-idea-into-the-next-big-thing-3228031/)
- Design philosophy (Landfall's Caelan Pollock): friendslop games "assume that you and your friends will make up the difference in comedy and interaction in what the game is lacking"; "The comedy that happens in Lethal Company is not a mistake." Peak was made after the team "locked in for a month" and grew out of a game-jam idea ("let's make a game about being lost scouts"). Advice: "prototype things that are small and maybe we throw them away." — [Dexerto](https://www.dexerto.com/gaming/embracing-friendslop-how-peaks-devs-turned-one-small-idea-into-the-next-big-thing-3228031/)
- Peak's studio "proudly wear[s] the friendslop badge" and studied games like R.E.P.O. to work out what makes them fun. A Peak co-creator urged indies to "make friendslop games before the fad dies." — [GamesRadar+](https://www.gamesradar.com/games/co-op/we-proudly-wear-the-friendslop-badge-peak-studio-unpacks-one-of-the-biggest-trends-on-steam-and-beyond-after-studying-games-like-repo-to-find-out-what-makes-them-fun/); [GamesRadar+](https://www.gamesradar.com/games/co-op/make-friendslop-games-before-the-fad-dies-peak-co-creator-encourages-indie-games-to-free-themselves-from-traditional-dev-practices/) (headlines; bodies not retrieved)
- Content Warning was "mostly developed in a single month". — [Yahoo/GamesRadar](https://www.yahoo.com/tech/mega-viral-co-op-horror-205435610.html)
- R.E.P.O.'s origin is described as "Let's just fail quickly": it was expected to flop. — [Gamepressure](https://www.gamepressure.com/newsroom/lets-just-fail-quickly-how-a-game-meant-to-flop-became-a-steam-hi/z07dad)
- Chained Together (Anegar Games, June 2024; about $4.99 list price): 94,480 CCU peak on 26 June 2024. It won the Golden Joystick Streamers' Choice award and The Streamer Awards' Stream Game of the Year 2024. Sales estimates range from 3.4M to 10M (unverified). — [SteamDB](https://steamdb.info/app/2567870/charts); [Wikipedia](https://en.wikipedia.org/wiki/Chained_Together)
- Newer entries in 2025-2026 include RV There Yet?, Mage Arena, Guilty as Sock!, Gamble with Your Friends (reported at 1M sales; its developer said in May 2026 the term is no longer derogatory), Yapyap, Flock Around and BOMBANANA! The trend is spreading into management, climbing and simulation. — [Wikipedia](https://en.wikipedia.org/wiki/Friendslop); [Argentics 2026 guide](https://www.argentics.io/best-friendslop-games)
- Critiques: AV Club argues every small co-op game gets lumped in, and that many are rushed cash-ins. Jay Castello (Aftermath, July 2025) says it isn't a real genre and the term began as hostility toward "whimsy and joy". House House's Stuart Gillespie-Cook says "slop" implies a carelessness the games don't have (Kotaku, Aug 2026). — [AV Club](https://www.avclub.com/not-every-co-op-game-is-friendslop); [Wikipedia (citing Aftermath, Kotaku)](https://en.wikipedia.org/wiki/Friendslop)
- Positive framing: Inverse (Nov 2025) calls it a response to the loneliness epidemic. The FT (Aug 2026) defines friendslop as playing with friends rather than matchmaking with strangers. — [Inverse](https://www.inverse.com/gaming/friendslop-peak-repo-fortnite-trend); [Wikipedia](https://en.wikipedia.org/wiki/Friendslop)

### Inferences
- The defining design move is to hand the entertainment to the players' social interaction (voice, physics mishaps, failure) rather than to authored content. That is what lets 1-month builds compete with AAA games on concurrent players.
- Decay of 90%+ from peak seems structural for this shape (Lethal Company about 99% down by 2026, Helldivers 2 about 90% in 4 months). Teams should plan revenue around the launch spike plus update spikes, not a stable base.

### Gaps
- I found no developer postmortem quantifying how much streamer coverage drove sales. "Streamers and clips drove it" is widely asserted but not measured in the sources retrieved.
- The specific roles of proximity chat and ragdoll physics in virality are described qualitatively only.

## 4. Shareability features (clips and stories)

### Takeaway
The most shareable mechanics produce failure that is funny and readable to an outside viewer: proximity voice that cuts out when a friend dies or wanders off, physics and ragdoll mishaps, being chained together, and Content Warning's in-game camera, which literally produces clips. A free or very cheap entry price lowers the cost of joining a friend group.

### Cited Findings
- Proximity chat (sometimes lip-synced) and physics-based interaction are listed as core friendslop traits. — [Wikipedia](https://en.wikipedia.org/wiki/Friendslop)
- Content Warning's loop is shareability built in: players film horror moments in-game and "upload the footage" to an in-game platform, scored by views. — [Game Developer](https://gamedeveloper.com/business/content-warning-opens-to-near-205k-players-nets-6-2m-owners-at-launch); [GamesRadar+](https://gamesradar.com/a-24-hour-free-giveaway-sent-steams-new-viral-co-op-mega-hit-to-the-moon-with-62-million-owners-after-its-first-day)
- Removing the price barrier worked for Content Warning. 6.2-6.6M free claims in 24 hours still converted into 1M sales soon after and 2.2M sales within two months. — [Game Developer (1M)](https://gamedeveloper.com/business/content-warning-sells-1-million-copies-following-launch-giveaway); [Game Developer (2.2M)](https://gamedeveloper.com/business/content-warning-sells-2-2-million-copies-nets-8-8m-players-in-two-months)
- Chained Together is described as "perfect for streamers and viral clips" and won two streamer-voted awards. — [PCGamesN](https://www.pcgamesn.com/chained-together/steam-charts-new-coop-game); [Wikipedia](https://en.wikipedia.org/wiki/Chained_Together)
- Peak's developers let players make the "Peak = peak" joke themselves rather than forcing it, and treated the name as an "ego move". — [Dexerto](https://www.dexerto.com/gaming/embracing-friendslop-how-peaks-devs-turned-one-small-idea-into-the-next-big-thing-3228031/)

### Inferences
- For a Homeland-like game, the candidates are proximity voice, physical (not purely menu-based) interaction, and failure states that are fun to watch. An in-world "record and replay" or snapshot feature tied to incidents could fill the role of Content Warning's camera.

### Gaps
- I found no quantitative clip or virality metrics (TikTok views, Twitch hours watched) for these games within the budget.

## 5. Friend-group logistics: scheduling, mismatched progress, catch-up, solo play, the server-owner problem

### Takeaway
Friend coordination is a real cost to engagement. One 2025 study found that party play with friends lowered subsequent play, except where friends' schedules matched. Persistent host worlds raise this cost (host-offline lockout, one player progressing the shared world for everyone). Run-based games lower it.

### Cited Findings
- An, Liu, Santhanam & Zhao, "The Impact of Teaming with Friends on User Retention" (ICIS 2025, gameplay records from a leading online multiplayer game): "players perform worse when teaming with friends and subsequently engage in less gameplay". The proposed mechanisms are relatedness-need fulfilment and "friend coordination challenges". Overall engagement is higher when coordination is easier, measured as friends having similar play schedules. — [AIS eLibrary](https://aisel.aisnet.org/icis2025/hti/hti/33)
- The host-offline lockout: in a self-hosted Valheim or Enshrouded world, nobody else can play while the host is away. The usual fix is a rented or dedicated server. — [low.ms](https://low.ms/blog/valheim-move-world-to-dedicated-server); [itechguides](https://www.itechguides.com/how-progression-works-in-enshrouded-multiplayer/)
- Mismatched progress: on Enshrouded's shared servers, one player can progress quests for everyone, including players who are offline. — [GamesRadar+](https://www.gamesradar.com/enshrouded-players-frustrated-to-discover-that-one-player-can-progress-quests-for-everyone-on-the-survival-rpgs-16-person-servers-even-if-youre-not-actually-online)
- Fragile migration: moving a Palworld co-op save to a dedicated server loses the original host's character without community tools. — [nerdschalk](https://nerdschalk.com/migrate-palworld-co-op-save-to-dedicated-server/)
- Solo viability: friendslop games are "often described as unenjoyable when played alone". — [Wikipedia](https://en.wikipedia.org/wiki/Friendslop)
- Valheim supports 1-10 players, so the same world works solo or with a group. — [hosthavoc](https://hosthavoc.com/blog/valheim-1-0-update-server-owners)

### Inferences
- Design levers the sources point to: character progress stored separately from the world, so guests carry gear and levels between worlds (Enshrouded's split); a portable world file, so another friend can host (Valheim folder copy); and an explicit rule for world advancement when the host is away. For Homeland-style incidents that advance stages, the cited complaints suggest gating stage advancement on a quorum or on the host being present.
- Short, self-contained incidents let mismatched schedules still produce a session. Long continuous campaigns don't.

### Gaps
- I found no sourced data on catch-up mechanics (e.g. DRG's per-player class levels versus shared mission state), or on how Sea of Thieves and Minecraft Realms handle absent friends.

## 6. Price points and scope small teams shipped with

### Takeaway
The winning friendslop price band is $5-10 (Chained Together about $5, Content Warning $7.99, Peak $7.99, Lethal Company $9.99). Persistent survival games sit higher. Build times for the viral hits ran from about 1 month (Peak, Content Warning) to a solo developer (Schedule I, Lethal Company).

### Cited Findings
- Peak's $7.99 rationale (Nick Kaman, Aggro Crab): "eight bucks is still five bucks"; "4 bucks is also kind of 5 bucks, 3 bucks is 2 bucks. And 2 bucks is basically free". Kaman says there is no exact science behind it. — [GamesRadar+](https://www.gamesradar.com/games/co-op/peak-is-usd8-because-the-devs-wanted-you-to-see-a-usd5-price-tag-and-hey-eight-bucks-is-still-five-bucks); [PC Gamer](https://www.pcgamer.com/games/adventure/peak-dev-solves-game-pricing-and-possibly-all-economics-4-bucks-is-also-kind-of-5-bucks-3-bucks-is-2-bucks-and-2-bucks-is-basically-free); [Game File interview](https://www.gamefile.news/p/peak-interview)
- Peak was built in about a month as a jam-style collaboration between two studios. It came after Aggro Crab's burnout on a larger game: "the realization that smaller projects like this can work has set our studio in a new direction." — [Dexerto](https://www.dexerto.com/gaming/embracing-friendslop-how-peaks-devs-turned-one-small-idea-into-the-next-big-thing-3228031/); [PC Gamer](https://www.pcgamer.com/games/sim/peak-developers-react-to-selling-1m-copies-after-suffering-a-lot-of-burnout-from-making-bigger-games-the-realization-that-smaller-projects-like-this-can-work-has-set-our-studio-in-a-new-direction)
- Content Warning: free for 24 hours, then $7.99, mostly built in one month. — [Game Developer](https://gamedeveloper.com/business/content-warning-opens-to-near-205k-players-nets-6-2m-owners-at-launch); [Yahoo/GamesRadar](https://www.yahoo.com/tech/mega-viral-co-op-horror-205435610.html)
- Lethal Company is priced at $9.99. — [Steambase](https://steambase.io/games/lethal-company)
- Chained Together lists at about $4.99. — [SteamDB](https://steamdb.info/app/2567870)
- R.E.P.O. revenue estimates range from about $10.7M gross on 1.5M units (VG Insights) to about $25.5M on 3.1M units (Gamalytic, range $5.1-46M). Semiwork has not disclosed figures. — [WN Hub](https://wnhub.io/news/indie/item-47358)
- Schedule I sells for about $20 and was made by one developer. Revenue estimates conflict ($9M to $125M). — [YourStory](https://yourstory.com/2025/06/20-dollars-game-destroyed-entire-industry); [80.lv](https://80.lv/articles/walter-white-simulator-schedule-i-becomes-steam-s-most-popular-indie-game-of-2025)
- Friendslop is generally priced at or under $20. — [Wikipedia, citing The Verge](https://en.wikipedia.org/wiki/Friendslop)

### Inferences
- A price of $8-10 or less appears to be a deliberate lever for friend-group adoption, because one person persuades three others to buy. Pricing rationales focus on that buy-in rather than on content volume.
- A persistent-world, campaign-length game (Valheim-style) arguably justifies a higher price than run-based friendslop. But the price then becomes a barrier to bringing in the 3rd and 4th friend. The sources retrieved don't resolve this trade-off.

### Gaps
- Valheim's, Enshrouded's and Palworld's launch prices and team sizes were not confirmed in this pass. The claim that Valheim was made by a 5-person team came up but was not verified by any source retrieved.
- No R.E.P.O. price was confirmed from a primary source.
