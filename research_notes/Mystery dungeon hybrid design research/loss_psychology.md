# Psychology of loss, risk and death penalties (for the faint/rescue loop)

Scope: what a faint should cost in a persistent, hosted, co-op, PMD-style crawler built on Homeland mechanics. The current proposal is that a wipe halves coin and loses the bag but keeps gear, valuables go to a lost-property keeper, and a rescue by another team cancels the loss. POW-as-belly is also under consideration. Monetization is undecided and none is assumed here.

How to read these notes: "Cited Findings" are sourced. "Inferences" are my reasoning applied to this game and are not findings. Where a claim comes from a search-result snippet rather than a full read of the source, it is marked *(snippet)*.

---

## 1. Loss aversion, prospect theory, endowment and reference points, and what game studies show

### Takeaway
That losses loom larger than gains is a real and usable effect, but its size is contested. At small stakes it may shrink to roughly neutral, and its size depends on how the task is framed. The strongest evidence from games (DayZ) shows that anticipated loss creates tension and meaning that players value, even players who say they do not "enjoy" it. The same players reject losses they see as meaningless: bugs, or deaths they could neither see nor answer.

### Cited Findings
**Magnitude debate (contested):**
- Gal & Rucker (2018, *J. Consumer Psychology*, DOI 10.1002/jcpy.1047) argued for "moving beyond loss aversion as a generalized principle". In the same dialogue, Simonson & Kivetz disagreed with parts of their evidence, but agreed loss aversion is "less robust and universal than has been assumed" — [Stanford GSB comment page](https://www.gsb.stanford.edu/faculty-research/publications/bringing-contingent-loss-aversion-down-earth-comment-gal-ruckers) *(snippet)*
- A review of the literature: for small losses, people often show loss–gain neutrality rather than loss aversion. One study found loss aversion at $100 stakes with a mean λ = 1.54, "not as extreme as previously reported". A meta-analysis (Walasek, Mullett & Stewart 2018) found that only 6 of 19 studies observed significant loss aversion — [JDM 2022 article](https://dlab.sauder.ubc.ca/sjdm/journal/22/220414/jdm220414.html) *(snippet)*
- Counterpoint: Mrkva, Johnson, Gächter & Herrmann (2020, *JCP* 30:407–428, DOI 10.1002/jcpy.1156), "Loss Aversion Has Moderators, But Reports of its Death are Greatly Exaggerated". They found loss aversion even at small stakes (max €6 / $20). It was higher in older consumers and in people who construct their preferences — [Bath research portal](https://researchportal.bath.ac.uk/en/publications/moderating-loss-aversion-loss-aversion-has-moderators-but-reports/); [preprint PDF](https://nottingham-repository.worktribe.com/preview/3681607/Mrkva-Johnson-Gaechter-Herrmann_2019-11-20.pdf)
- Counter-counterpoint: a 2022 *Judgment and Decision Making* paper re-ran these tasks with symmetric gains and losses in random order (n = 2,001) and found no loss aversion in five studies. Its authors attribute the earlier small-stakes results partly to asymmetric task design — [JDM 2022](https://dlab.sauder.ubc.ca/sjdm/journal/22/220414/jdm220414.html) *(snippet)*
- Yechiam (2018), a critical review of loss aversion, is listed but was not read in this session — [PDF](https://www.Gwern.net/doc/statistics/bias/2018-yechiam.pdf)

**Game studies of death and loss:**
- Allison, Carter & Gibbs (2015), "Good Frustrations: The Paradoxical Pleasure of Fearing Death in DayZ", OzCHI '15, pp. 119–123, DOI 10.1145/2838739.2838810. It reports 1,704 survey responses from 64 countries (98.4% male, mean age 23.3) — [PDF](https://minerva-access.unimelb.edu.au/bitstream/handle/11343/57076/AllisonCarterGibbs%20DayZ%202015%20OzCHI%20CAMERA%20READY.pdf). Key results:
  - Enjoyment of "the consequential nature of death", on a 1–5 scale: 51% rated it 5, 26% rated it 4, 14% rated it 3, 6% rated it 2 and 3% rated it 1. Most respondents who rated it 1/5 still described it as essential and positive. Some of them even named it their favourite feature.
  - Frustration was attached to **loss of loot and the need to redo work**, not to the death itself. Few players mourned the character. One quote: "it's so frustrating to have to look for a Canteen, Backpack and Can Opener every single time."
  - The loss was intense enough that some players quit for weeks and then came back ("when I die i stop playing for a couple weeks").
  - Players described awareness of risk as an "adrenaline rush" that gave actions meaning. The authors explain this through Zillmann's *excitation transfer*: fear-arousal is reinterpreted as relief or pleasure on survival.
  - **Only "meaningless" deaths were purely negative.** These were bugs, glitches and "kill on sight" by unseen snipers, deaths that left players "little ability to respond or to incorporate the lessons", and "no entertaining experience to recall or share with friends."
  - One quote: "You hate to lose gear but love collecting it and are bored when you have it all."
- Carter, Gibbs & Wadley (2013), "Death and dying in DayZ" (IE 2013), found that permadeath increased personal investment in the character, created moral dilemmas and intensified social interaction. This is as summarized in Allison et al. 2015 (above) and listed at [dblp](https://dblp.dagstuhl.de/rec/conf/ie/CarterGW13.html).
- Carter & Allison (2017), "Fear, loss and meaningful play: Permadeath in DayZ", *J. Gaming & Virtual Worlds* 9(2) — [DOI](https://www.doi.org/10.1386/jgvw.9.2.143_1) (full text not read)
- Klastrup distinguishes avatar death from the penalty paid for it: the penalty is what shapes the experience. She warns that an overly harsh penalty discourages players. As summarized in Allison et al. 2015 — [PDF](https://minerva-access.unimelb.edu.au/bitstream/handle/11343/57076/AllisonCarterGibbs%20DayZ%202015%20OzCHI%20CAMERA%20READY.pdf)
- Keogh (2013) played Minecraft with permadeath. He found that the threat of permadeath changed the whole playthrough even though his character never died: "the true effect of perma-death is not simply in the character's death, but in how it drastically alters the player's lived experience" — cited in [Allison et al. 2015](https://minerva-access.unimelb.edu.au/bitstream/handle/11343/57076/AllisonCarterGibbs%20DayZ%202015%20OzCHI%20CAMERA%20READY.pdf)
- Copcic, McKenzie & Hobbs (2013), "Permadeath: A review of literature" (IEEE IGIC, pp. 40–47), defines permadeath as "the permanent loss of a character with no option to respawn or retrieve" — cited in [Allison et al. 2015](https://minerva-access.unimelb.edu.au/bitstream/handle/11343/57076/AllisonCarterGibbs%20DayZ%202015%20OzCHI%20CAMERA%20READY.pdf)

**Juul, failure and responsibility:**
- Juul's punishment taxonomy has four types, in order of severity:
  - **energy** punishment (lose health);
  - **life** punishment (lose a life);
  - **game termination** (game over);
  - **setback** punishment (replay part of the game, lose abilities).
  He argues that casual games owe much of their appeal to avoiding substantial setbacks — [Juul, "Fear of Failing?"](https://jesperjuul.net/text/fearoffailing/)
- Juul's experiment (n = 85, Pac-Man/Snake-like prototype), with ratings out of 10:
  - players who completed the game after losing some lives rated it **4.8**;
  - players who completed it without failing rated it **4.0**;
  - players who did not complete it rated it **3.9** (p = 0.06, marginal).
  Players who blamed themselves ("I made a mistake") rated the game **4.9**, against **3.9** for those who blamed the game (p < 0.016). Juul's line is "failure adds content". The study is small and Juul flags its limits — [Juul, "Fear of Failing?"](https://jesperjuul.net/text/fearoffailing/)
- In *The Art of Failure* (MIT Press 2013), the "paradox of failure" is that players avoid failure yet seek out games that make them fail. The key point is that failure in a game implies that *you* are inadequate, and escaping that feeling through improvement is a core pleasure (the "failure-improvement cycle") — [Penguin Random House](https://www.penguinrandomhouse.com/books/656618/the-art-of-failure-by-jesper-juul/); [Big Think summary](https://bigthink.com/personal-growth/play-video-games-to-fail) *(snippet)*

### Inferences
- **Don't calibrate to "λ = 2".** The size of loss aversion depends on stakes and framing. The robust design lesson is qualitative: *a loss you can see coming changes behaviour before it ever happens* (Keogh, DayZ). What creates tension is the threat of losing the bag, more than the loss itself.
- **Make losses legible and attributable.** DayZ players accepted harsh loss when they could see why it happened. The co-op crawler should make sure a wipe always has a readable cause: visible monster-house warnings, telegraphed traps, and a death recap. It should never come from a desync, a lag-induced bind, or an off-screen one-shot. Homeland's respond-by-Speed rule and the `IDLE_PRESSURE` timeout are possible sources of "I didn't see that coming" deaths and need playtesting for that.
- **Hit the bag (the redo-work frustration), not identity.** DayZ frustration centred on re-gathering basic kit. The proposal already spares gear and levels, which matches the PMD convention. The bag is the right stake because it holds tactical, replaceable consumables. Halving coin is a second stake on accumulated progress, and it carries more risk of a "weeks of work" feeling.
- **Endowment effect** (not separately researched here, see Gaps): items a player has carried and named feel worth more than identical spares. That argues for letting valuables go to a lost-property keeper (recoverable) rather than vanish.

### Gaps
- I did not fetch Kahneman & Tversky (1979) or Tversky & Kahneman (1992). The commonly cited λ ≈ 2–2.25 comes from those papers and I did not verify it this session.
- I did not read Gal & Rucker 2018 or Yechiam 2018 in full. The summaries above come from secondary snippets.
- I found no game-specific empirical study of the endowment effect or sunk cost applied to death penalties.
- I found no controlled study comparing magnitudes of non-permadeath penalties (e.g. 25% vs 50% coin loss) on retention or enjoyment.

---

## 2. Risk-of-loss genres: what made penalties feel fair or punitive

### Takeaway
Across extraction shooters, EVE, MMOs and Soulslikes, players accept loss when four conditions hold:
1. the player chooses what to risk (loadout choice, a safe slot, "fly what you can afford");
2. there is a floor that is never lost (secure container, free loadout, levels);
3. the cost to get back to playing is short;
4. the surrounding systems compensate (social help, cheap gear).

Penalties turned punitive when getting back took a long time (EverQuest corpse runs in 3D), or when the safety net was sold for money (the Tarkov Unheard Edition backlash).

### Cited Findings
- **Escape from Tarkov:**
  - The secure container is "limited in capacity" but "guarantees items stored in it to be brought back should the operator die" — [HyperX guide](https://blog.hyperx.com/article/9216/how-to-get-secure-containers-in-escape-from-tarkov) *(snippet)*
  - Insurance returns insured items after death unless another player loots them — [LePrestore guide](https://leprestore.com/guides/eft/escape-from-tarkov-insurance-explained/) *(snippet)*
  - In April 2024 the $250 "Unheard Edition" was sold with a PvE mode and a larger "unique" secure container. The backlash forced an apology from CEO Nikita Buyanov. Battlestate also gave PvE to Edge of Darkness owners and removed the container's "unique" label — [PCGamesN](https://www.pcgamesn.com/escape-from-tarkov/apology); [TechRaptor](https://Techraptor.net/gaming/news/escape-from-tarkov-unheard-edition-backlash); [GamesRadar](https://gamesradar.com/games/fps/escape-from-tarkov-devs-attempt-to-put-out-fire-caused-by-dollar250-pay-to-win-edition-by-giving-everyone-access-to-an-exclusive-game-mode-but-only-for-6-months). Outlets disagree on some details of the concessions.
- **Arc Raiders:**
  - Free loadouts let players start with low-end kit whose loss "is less impactful" — [Epic Games Store article](https://store.epicgames.com/news/how-arc-raiders-lets-you-thrive-in-a-post-apocalyptic-world-dominated-by-machines) *(snippet)*
  - Design lead Virgil Watkins said he sometimes runs a free loadout himself because building one is a hassle, and that Embark is "super aware" of demand for saved loadouts — [GamesRadar](https://www.gamesradar.com/games/third-person-shooter/arc-raiders-lead-is-super-aware-of-demand-for-custom-loadouts-that-save-us-100-clicks-admits-he-sometimes-runs-a-free-loadout-because-he-cant-be-bothered-making-one); [PC Gamer](https://www.pcgamer.com/games/action/arc-raiders-lead-admits-putting-together-new-loadouts-is-a-pain-when-you-want-to-just-get-in-there-and-do-stuff-says-the-game-got-a-lot-right-but-looking-through-a-bunch-of-menus-isnt-necessarily-it)
  - So the friction of re-gearing after a loss (menus, stash management) is a cost in its own right.
- **EVE Online:**
  - The community's "number one rule" is "don't fly what you can't afford to lose", which players argue should be phrased "what you're not willing to lose" — [EVE University wiki](https://wiki.eveuniversity.org/Dos_and_Don%27ts_for_Noobs_in_EvE); [EVE forums](https://forums.eveonline.com/t/only-fly-what-you-can-afford/24121.md)
  - Insurance "is not a system to fully replace losses" but a partial return on a bet that the ship will be lost. It covers little of the value of advanced (T2) hulls — [EVE University wiki: Insurance](https://wiki.eveuniversity.org/Insurance)
  - I found no official CCP design statement on this.
- **MMO corpse runs (EverQuest → WoW):**
  - Raph Koster argues corpse runs are not bad in themselves. In MUDs they were "a powerful social force, creating a mutual need and indebtedness that brought people together". Supporting features made them bearable: short travel, global chat for help, donation rooms with gear for the newly dead, and less emphasis on perfect gear. In 3D EverQuest a run was "WAY more painful" because of travel time, and commenters add that corpse decay made it worse. In UO, instant teleport to the corpse or summoning a friend could turn a run into "satisfying revenge". His conclusion: "features do not exist in isolation" — [Raph Koster, "Why are corpse runs bad?" (2008)](https://www.raphkoster.com/2008/11/17/why-are-corpse-runs-bad/)
  - EverQuest death cost experience, possibly a level, and a corpse run to recover gear. A resurrection by another player recovered some of the lost XP — [Massively OP guide to death penalties (2016)](https://massivelyop.com/2016/03/05/massively-ops-guide-to-death-penalties/) *(snippet)*
  - WoW beta corpse runs drew forum outrage, and a designer defended them. Koster thinks it was Tom Chilton but is unsure, so treat this as a secondhand recollection. WoW lets players resurrect on the spot at the spirit healer for a durability cost, which makes the run optional — [Koster blog and comments](https://www.raphkoster.com/2008/11/17/why-are-corpse-runs-bad/)
  - A designer blog says WoW death became "a slap on the wrist" — [Zen of Design](https://www.zenofdesign.com/?p=2166) *(snippet)*
- **Minecraft:**
  - Items dropped on death despawn after 6,000 ticks (~5 minutes), and only while their chunk is loaded.
  - The `keepInventory` game rule disables the drop.
  - Mojang's own feedback site has player complaints about the despawn timer, and many mods extend it to 10–30 minutes or make it infinite.
  Sources: [Sportskeeda](https://www.sportskeeda.com/minecraft/how-long-take-items-despawn-minecraft); [Minecraft feedback post](https://feedback.minecraft.net/hc/en-us/community/posts/36562801100813-Frustration-Over-Item-Despawn-Timer-Leading-to-Loss-of-Valuable-Items); [Modrinth mod example](https://modrinth.com/mod/better-death-drops)
- **Dark Souls / Demon's Souls:**
  - Miyazaki has said that letting souls be recovered without risk would remove suspense and the sense of accomplishment, so a single bloodstain chance was kept. This is reported by [Destructoid](https://www.destructoid.com/?p=58976) *(snippet; the page refused fetch, so exact wording is unverified)*.
  - He has said difficulty was never the goal; the goal was "a sense of accomplishment" — [Game Informer 2009](https://gameinformer.com/games/demons_souls/b/ps3/archive/2009/11/05/feature-demon-s-souls-director-discusses-difficulty-sequels-and-more.aspx)
  - He has also talked about making death enjoyable and giving it meaning beyond failure — [GamesRadar](https://gamesradar.com/elden-ring-creator-says-he-tries-to-make-death-enjoyable-but-admits-he-dies-a-lot-too)
- **PMD Rescue Team DX (the direct genre precedent):**
  - Fainting fails the mission, and all money and items being carried are lost.
  - Money in Felicity Bank and items in Kangaskhan Storage are safe.
  - A fallen player can post a rescue request to friends (or via the post office in DX). If rescued, they "start again from where you left off with the items and money intact".
  - Requests expire after a week, and rescuers earn rewards and rank points.
  Sources: [GameWith](https://gamewith.net/pokemon-mystery-dungeon-dx/article/show/16211); [Serebii rescues](https://serebii.net/dungeonrescueteamdx/rescues.shtml); [Bulbapedia: Friend Rescue](https://bulbapedia.bulbagarden.net/wiki/Friend_Rescue) *(snippets)*

### Inferences
- **The proposal is PMD-faithful and in line with industry norms.** Gear and levels are kept (the floor), the bag is lost (the stake), and town storage and the bank are safe (player-chosen insurance). Adding a **lost-property keeper** makes the loss partly recoverable, which softens the endowment sting without removing tension.
- **Consider a small "safe pouch" (1–2 slots) that survives a wipe**, the Tarkov secure container pattern. It lets the player choose what they will not risk (autonomy) and protects quest-critical items, the most "meaningless"-feeling loss. Never sell expansions to it; see section 6 and the Tarkov backlash.
- **Halving coin is the riskiest part of the proposal.** Coin is accumulated across sessions, and losing half of a large balance is the "weeks of work" pattern. Safer options:
  - (a) lose only coin carried into the dungeon, with a bank in town as PMD does;
  - (b) cap the loss, e.g. 50% of carried coin up to a limit;
  - (c) scale the loss to the dungeon's danger tier.
  Option (a) gives players the EVE "fly what you're willing to lose" decision before every dive.
- **Keep the cost to get back to playing short.** A wipe should put the team in town quickly and let them re-provision quickly. Arc Raiders' loadout friction and EverQuest travel both show that the *time* to recover is felt as punishment, separately from the items lost.
- **Hardcore as opt-in.** Diablo-style hardcore (permadeath) could be a later opt-in mode or a per-dungeon "no-rescue" challenge flag, not the default (see the Diablo gap below).

### Gaps
- No primary developer interviews were found for Tarkov insurance tuning, Hunt: Showdown's hunter permadeath, Dark and Darker, or Diablo hardcore design rationale.
- No primary Blizzard statement on softening WoW's death penalty was found; there is only Koster's uncertain recollection.
- I could not confirm Arc Raiders' "safe pocket" / augment safe-slot specifics.
- I found no quantitative retention data from any studio comparing penalty severities.

---

## 3. Recovery mechanics as a source of tension

### Takeaway
A *chance* to recover what was lost (bloodstain, corpse run, insured return, rescue) turns the moment after death from pure loss into a new goal with its own stakes. It works best when it is single-shot and time- or risk-bounded, and when getting back to the spot is short. If recovery is guaranteed it adds no tension. If it is long and lonely it becomes a chore.

### Cited Findings
- Dark Souls keeps exactly one chance to recover dropped souls, and dying on the way loses them for good. Miyazaki's stated rationale is suspense and accomplishment — [Destructoid](https://www.destructoid.com/?p=58976) *(snippet)*
- Koster: a corpse run can be "satisfying revenge" if reaching the corpse is quick (teleport or summoning friends), and a social bond if help is available. It is miserable when long, as in EverQuest's 3D world with corpse decay — [Koster 2008](https://www.raphkoster.com/2008/11/17/why-are-corpse-runs-bad/)
- EverQuest gave back some lost XP when another player resurrected you instead of you releasing, a recovery mechanic that runs through another player — [Massively OP](https://massivelyop.com/2016/03/05/massively-ops-guide-to-death-penalties/) *(snippet)*
- PMD rescue: if rescued, the player resumes "with the items and money intact". Requests last a week — [GameWith](https://gamewith.net/pokemon-mystery-dungeon-dx/article/show/16211) *(snippet)*
- The Minecraft 5-minute despawn timer creates a run back to recover items. Mojang's feedback site and many mods suggest players find a short window too harsh — [Minecraft feedback](https://feedback.minecraft.net/hc/en-us/community/posts/36562801100813-Frustration-Over-Item-Despawn-Timer-Leading-to-Loss-of-Valuable-Items); [Sportskeeda](https://www.sportskeeda.com/minecraft/how-long-take-items-despawn-minecraft)
- Allison et al.: survival and relief after fear produce positive affect through excitation transfer. A recovery run is a second loop of fear and relief — [OzCHI 2015](https://minerva-access.unimelb.edu.au/bitstream/handle/11343/57076/AllisonCarterGibbs%20DayZ%202015%20OzCHI%20CAMERA%20READY.pdf)

### Inferences
- **The rescue request is the game's bloodstain, done socially.** Design it so it has stakes and urgency:
  - **A time window** measured in real time or world days. PMD uses a week. In a persistent hosted world, a few in-world days or a fixed number of other teams' dives would work.
  - **The rescuer's dive is a real dive**: the same floor, generated fresh, with real risk to the rescuer's own bag. That gives the rescue meaning (DayZ: "what are you risking?").
  - **A fallback that is not punitive.** If nobody comes in time, the default penalty applies, so waiting never makes things *worse* than giving up straight away. Otherwise players will leave requests up forever and stall, or feel pressured to keep friends on call.
- **Self-rescue option:** let the fallen team themselves dive back as a "recovery run" to the floor where they fell (Souls-style) to reclaim the bag from a marked spot, one chance only. That gives solo players a recovery path when nobody is online. It answers Koster's warning that a run only works when help is available or travel is short. The danger tier stays the same, but the floors are regenerated, so the player is not walking back through floors they have already memorised.
- **Lost-property keeper as a slow recovery:** valuables can be bought back with in-game coin or earned back through a small job. That gives a third, low-tension route, which matters most for children and casual players. Never charge real money for it (section 6).
- **"Nothing is lost" on rescue is generous; consider "almost nothing".** EverQuest's partial XP return shows a middle ground. For example, a rescued team keeps the bag but pays the rescuer a small reward from carried coin. That gives a gift economy without zero cost. *(opinion; needs playtest)*

### Gaps
- I found no empirical study that measures emotion or behaviour change caused specifically by recovery mechanics (corpse run vs none). The evidence here is developer opinion and design analysis.
- I found no data on PMD rescue-request usage rates.

---

## 4. Reward schedules, near misses, flow, challenge and self-determination theory

### Takeaway
Self-determination theory (SDT) has strong, replicated support: game enjoyment and well-being come from **competence, autonomy and relatedness**. A loss supports competence when the player can attribute it to their own fixable mistake (Juul), and undermines it when it feels random. Variable rewards and near misses are powerful, but in this context they are the mechanisms most tied to compulsion and gambling-like design. Use them for drama and avoid tying them to spending.

### Cited Findings
- Ryan, Rigby & Przybylski (2006), "The Motivational Pull of Video Games: A Self-Determination Theory Approach", *Motivation and Emotion* 30(4):347–363, DOI 10.1007/s11031-006-9051-8. Across four studies, enjoyment and well-being effects were predicted by need satisfaction. Ryan: "the psychological 'pull' of games is largely due to their capacity to engender feelings of autonomy, competence, and relatedness" — [Springer PDF](https://link.springer.com/content/pdf/10.1007%2Fs11031-006-9051-8.pdf); [Rochester news](https://www.rochester.edu/news/printable.php?id=2719)
- Przybylski, Rigby & Ryan (2010), "A Motivational Model of Video Game Engagement", *Review of General Psychology* 14(2):154–166: appeal and well-being effects rest on satisfying the needs for competence, autonomy and relatedness — [snippet via search](https://www.rochester.edu/warner/lida/wp-content/uploads/2022/11/02bfe513dd59366750000000.pdf)
- Work on problem play using SDT distinguishes a healthy "pull" (needs being satisfied) from a compulsive "push" (needs frustrated elsewhere) — [Carleton GOAL Lab PDF](https://carleton.ca/goallab/wp-content/uploads/Exploring-the-Pull-and-Push-Underlying-Problem-Video-Game-Use_-A-Self-Determination-Theory-Approach.pdf) (not read in full)
- Juul: players who failed some and then succeeded rated the game highest (4.8, against 4.0 for those who never failed). Self-attributed failure was rated higher (4.9) than failure blamed on the game (3.9). 27% of "too easy" descriptions referred to no longer needing to rethink strategy — [Juul](https://jesperjuul.net/text/fearoffailing/)
- DayZ: periods of boredom and loss make "moments of glee like finding a nice gun all the sweeter". The contrast between them carries the value — [Allison et al. 2015](https://minerva-access.unimelb.edu.au/bitstream/handle/11343/57076/AllisonCarterGibbs%20DayZ%202015%20OzCHI%20CAMERA%20READY.pdf)

### Inferences
- **Competence:** a wipe should teach. Show a recap of what killed the team, which mistakes were made, and how hungry they were. Juul's attribution result suggests players accept a penalty more readily when they can see their own error.
- **Autonomy:**
  - let players choose what to carry and what to bank;
  - give them a safe pouch;
  - let them choose between waiting for rescue, self-recovery and accepting the loss.
  Penalties forced on players with no choice undermine autonomy.
- **Relatedness:** rescue is a relatedness engine (section 5).
- **POW as belly (hunger plus technique resource merged):**
  - Pro: one resource creates real trade-offs ("use a technique now and starve sooner?"). This is the "rethink strategy" content Juul's players valued.
  - Con: when one meter does two jobs, a failure becomes harder to read. A player who starved may not realise that their technique use caused it, which weakens self-attribution.
  - Ways to keep it readable: show a clear projected-steps-left readout; give low-POW warnings well before Life starts to drain; make sure food is placed so that starvation is a result of choices, not of map RNG.
  - The hunger drain should be energy punishment (Juul's mildest type). It should lead to a wipe only after a long, visible decline, never suddenly.
  - Keeping the two meters separate is the lower-risk option for a child audience. *(opinion)*
- **Variable rewards:** random floor loot and recruit chances are healthy variable reward in a game with no real-money economy. They become a concern only when tied to purchase or to loss-recovery for money (section 6). Near-miss effects ("almost recruited", "one floor from the stairs") are dramatic and fine as narrative, but must never be manufactured to prompt spending.

### Gaps
- I did not fetch primary sources for Csikszentmihalyi's flow (1990) or for the near-miss literature (e.g. Reid 1986; Clark et al. 2009, the gambling near-miss fMRI study). These are not cited here for that reason.
- I found no published study on hunger or belly mechanics specifically.

---

## 5. Co-op: social loss, blame, shared vs individual penalties, rescue as a prosocial reward

### Takeaway
Social systems can turn a death penalty into a bond: Koster's MUD corpse runs created "mutual need and indebtedness". There is some evidence that failure blamed on the team is worse for retention than failure blamed on oneself, but it comes from a single unverified snippet and should be treated as weak. Games with prosocial content increase helping behaviour by a small-to-moderate amount (meta-analytic r ≈ .20, a secondhand figure). Asynchronous helping (Death Stranding, PMD) is widely praised, but I found no controlled study of it.

### Cited Findings
- Koster: in MUDs, corpse runs were "a powerful social force, creating a mutual need and indebtedness that brought people together", helped by global chat and donation rooms. A commenter on his post suggests rewarding positive social behaviour instead of relying on frustration — [Koster 2008](https://www.raphkoster.com/2008/11/17/why-are-corpse-runs-bad/)
- Carter et al. (2013): permadeath intensified social interaction between DayZ players. Allison et al. (2015): the meaning of encounters came from their high stakes — [Allison et al. 2015](https://minerva-access.unimelb.edu.au/bitstream/handle/11343/57076/AllisonCarterGibbs%20DayZ%202015%20OzCHI%20CAMERA%20READY.pdf)
- An ICIS paper analysing more than 3 million data points from an online game reportedly found that **self-failure increases, while team-failure decreases**, players' likelihood of staying in the game — [U. Miami listing](https://scholarship.miami.edu/esploro/outputs/conferenceProceeding/ICIS---The-Bright-Side-of/991032069202502976) *(snippet only; the page was down for maintenance, so title, authors and method are unverified)*
- CHI PLAY 2025 companion (Overcooked 2, N = 23): casual players judge teammate performance by **relative comparison** with themselves, not absolute metrics — [arXiv 2508.19230](https://arxiv.org/html/2508.19230v1) *(snippet; small sample)*
- Milanovic & Pitt (2021), "Misattribution of Error Origination: The Impact of Preconceived Expectations in Co-Operative Online Games" — [researchr](https://researchr.org/publication/MilanovicP21). Only the title was found; it suggests that players misattribute who caused errors in co-op games.
- Greitemeyer & Mügge (2014), *Personality and Social Psychology Bulletin* 40(5):578–589, meta-analysis: prosocial games increase prosocial outcomes, r ≈ 0.20 (k = 12, N = 8,307). Violent games decrease them, r ≈ −0.11. The figures are reported secondhand by Shao et al. 2019 — [PubMed](https://pubmed.ncbi.nlm.nih.gov/24458215/); [PsyPost](https://www.psypost.org/prosocial-video-games-increase-likelihood-of-helping-others/)
- Death Stranding: asynchronous structures built by other players, rewarded with "Likes" for both helper and helped, are analysed as producing prosocial "passive collaboration" without combat. This is humanities analysis, not experiment — [Vilnius Tech journal 2023](https://journals.vilniustech.lt/index.php/NTCS/article/view/19412); [Charles University thesis](https://dodo.is.cuni.cz/handle/20.500.11956/196716?show=full); [PC Gamer](https://pcgamer.com/quiet-co-operation-with-other-players-makes-death-stranding-special)
- PMD DX: rescuers earn rewards, items and rescue-team rank points. The rescued team keeps items and money — [GameWith](https://gamewith.net/pokemon-mystery-dungeon-dx/article/show/16211) *(snippet)*

### Inferences
- **Shared vs individual penalty.** If a team wipe costs everyone the same, a weak or new player who caused the wipe becomes a target for blame. The team-failure retention finding is weak evidence, but it points the same way. Mitigations:
  - (a) each player loses only *their own* carried bag and coin, so nobody pays for another person's stake;
  - (b) the death recap shows causes without singling out a culprit (e.g. "the team was overwhelmed in a monster house", not "Player 2 died first");
  - (c) Homeland's "hand-holding chain" (the team travels together and can't leave the fallen) already frames the loss as shared fate. Keep that, but keep the cost individual.
- **Partial wipes:** when one teammate faints but the team survives, Homeland's existing "hand up costs Exp" and reviver items let teammates help each other in the moment. That is the best kind of relatedness: rescue that comes from a choice the helper made, not an obligation.
- **Make rescuing someone intrinsically and extrinsically rewarding, but not a grind.**
  - Rewards: rank points, a thank-you gift chosen by the rescued player, and a visible "rescued by" credit (like Death Stranding's Likes).
  - Avoid rewards so large that teams fail on purpose to farm rescues, or rescue becomes a chore that friends feel obliged to do.
- **Absent players' house-sitters as rescuers** (HYBRID_STUDY row 14) give a rescue path when nobody is online. That keeps the safety net from depending on having friends, which matters for fairness to solo players and children.
- **Guilt:** "letting friends down" can be a strong motivator, but it should not be used to extract play time. For example, don't send notifications that pressure an offline friend ("Your team is waiting for rescue!") without opt-in. *(opinion; see section 6)*

### Gaps
- I found no controlled study comparing shared and individual death penalties in co-op games.
- I could not verify the ICIS self- vs team-failure paper (title, authors and game unknown).
- I found no empirical study of Dark Souls jolly cooperation or summoning as a prosocial behaviour.

---

## 6. Ethics and dark patterns

### Takeaway
Loss aversion becomes exploitative when it is converted into money or time:
- paying to recover what was lost;
- buying insurance or safe-slot expansions with real money;
- streaks that "die" unless the player logs in;
- timers that pressure players.

Regulators now treat pressuring techniques aimed at children as unlawful or non-compliant: the FTC v. Epic (2022–23) and the EU CPC Network principles (March 2025). The safe line is that **every loss is recoverable only through play, never through payment, and the rules are visible before the player takes the risk**.

### Cited Findings
- Zagal, Björk & Lewis (2013), "Dark Patterns in the Design of Games", Foundations of Digital Games. A dark game design pattern is one used deliberately by a creator to cause negative experiences for players against their interests. The taxonomy is **temporal** (e.g. Grinding, Playing by Appointment), **monetary** (e.g. Pay to Skip, monetized rivalries) and **social-capital** (e.g. Social Pyramid Schemes, Impersonation) — [Deceptive Patterns summary](https://deceptive.design/articles/dark-patterns-in-the-design-of-games); [Chalmers record](https://research.chalmers.se/en/publication/177148); [full PDF (Gothenburg)](https://gup.ub.gu.se/file/101018). Example pattern names come from the paper as summarized; I did not read the full text this session.
- Later work adds a **psychological** category, and critics question the framing that most patterns are "value-neutral" — [arXiv 2412.05039](https://arxiv.org/html/2412.05039v1) *(snippet)*
- **FTC v. Epic Games (Fortnite), finalized 2023:**
  - Epic paid $245M in refunds for dark patterns that tricked players into unwanted purchases, and the order bars charging without affirmative consent.
  - A separate $275M COPPA penalty covered collecting data from under-13 players.
  - Epic had locked accounts of players who disputed charges.
  Sources: [GameSpot](https://www.gamespot.com/amp-articles/epic-games-agrees-to-pay-500-million-in-fortnite-ftc-case/1100-6510151/); [NPR](https://www.npr.org/2022/12/19/1144119348/fortnite-epic-games-ftc-child-privacy-dark-patterns-deceptive-design); [Orrick analysis](https://www.orrick.com/en/Insights/2023/02/6-Top-Takeaways-from-FTCs-Landmark-Epic-Games-Settlements)
- **EU CPC Network, "Key principles on in-game virtual currencies" (21 March 2025):**
  - There are seven non-binding principles. They require game design to respect consumer vulnerabilities, "in particular when it comes to children".
  - They were published alongside action against Star Stable for "pressuring techniques" such as time-limited offers aimed at children.
  - Currencies earned only through gameplay are **out of scope**.
  Sources: [European Commission](https://commission.europa.eu/live-work-travel-eu/consumer-rights-and-complaints/enforcement-consumer-protection/coordinated-actions/social-media-online-games-and-search-engines_en); [Linklaters](https://techinsights.linklaters.com/post/102k6t4/game-changer-eu-introduces-consumer-protection-guidance-for-in-game-virtual-curr); [Lewis Silkin](https://lewissilkin.com/insights/2025/03/26/eu-bodies-act-against-gaming-companies-to-protect-children-from-in-game-purchase-102k658); [ZwillGen](https://www.zwillgen.com/gaming/cpcn-announces-virtual-currency-consumer-protection-guidelines/)
- Tarkov 2024: selling a bigger secure container (the loss-protection slot) in a $250 edition was widely labelled "pay to win" and forced an apology. Some players asked for all paid features to be purely cosmetic — [Prima Games](https://primagames.com/gaming/escape-from-tarkov-is-taking-pay-to-win-to-the-next-level); [PCGamesN](https://www.pcgamesn.com/escape-from-tarkov/apology)
- Allison et al. note that the DayZ survey was restricted to over-18s by ethics rules, yet 28.8% chose the minimum age option ("18"). Evidence on harsh loss comes largely from young adult men and may not transfer to children — [OzCHI 2015](https://minerva-access.unimelb.edu.au/bitstream/handle/11343/57076/AllisonCarterGibbs%20DayZ%202015%20OzCHI%20CAMERA%20READY.pdf)

### Inferences
- **Hard rules for this game, whatever the monetization model turns out to be:**
  1. No real-money recovery of fainting losses: no paid revives, paid lost-property buyback, or paid rescue.
  2. No real-money insurance, safe-pouch slots or bank capacity.
  3. No losses that grow while a player is offline (decaying requests that escalate cost, streaks), except a clearly disclosed rescue-request expiry that only falls back to the normal penalty.
  4. Show the faint rules (what is lost, what is safe) before the first dive and at every dungeon entrance.
  5. Keep any lost-property buyback in **gameplay-earned currency only**. Earned-only currency is outside the EU CPC principles' scope, but the spirit still applies to a child audience.
- **Children (Homeland targeted kids):** the DayZ evidence for harsh loss comes from adult men. For a younger or mixed audience:
  - lean on energy and setback punishment, not loss of accumulated progress;
  - keep coin in the bank safe by default;
  - make the rescue and lost-property paths reliable even with no friends online (house-sitters);
  - consider a gentle mode or an "adventurer's insurance" item bought with in-game coin. *(opinion)*
- **Using loss for drama without exploitation:** a loss is legitimate when it serves the player's experience (tension, meaning, stories to share) and the player opted into the risk. It becomes a dark pattern when the loss's main function is to make the player pay or log in. This follows Zagal et al.'s criterion of whether the pattern works for or against the player's interests.

### Gaps
- I found no study measuring how children specifically experience item or coin loss in games.
- I did not fetch the UK ICO Children's Code or the UK CMA's guidance on games. Japan's history with kompu gacha is also not covered.
- I did not read the full Zagal et al. paper this session.
