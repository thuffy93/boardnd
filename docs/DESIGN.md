# Lamplighters: design draft

**Working title.** Repo: `boardnd`. Status: prototype 0.1 (rules core + CLI), 2026-12-04.

A small-folk adventure game for 1 Keeper and 1–4 Questers. The Keeper hosts the world and runs it as Dungeon Master. The Questers carry lanterns down dangerous roads, rolling handfuls of dice against what the Keeper puts in their way.

> **Provenance rule.** We borrow *ideas, structures and feel* from Homeland and from Mouse Guard. Their code, art, text, names, characters and settings are not ours, and no Homeland code or data is used, even though the decomp sits next door. Research notes from the decomp come into this repo only as plain-language descriptions like the ones below. The setting (the Underbough, Lamplighters, the Keeper, the Hollow) and every name in `src/content/` are original working names.

---

## 1. Pillars

1. **One player is the world.** As in Homeland, the host *is* the server and plays its god: here, the Keeper. Hosting is a role you play, not an admin screen.
2. **Failure moves the story.** A failed roll never means "nothing happens". The Keeper picks a **twist** (a new obstacle) or a **condition** (you get through, at a cost).
3. **Help is the multiplayer.** Every test is a moment where the others can throw in dice. Co-op happens inside the roll, not alongside it.
4. **Small creatures, big world.** Weather, beasts and distance are the real enemies. Missions are journeys, not dungeons-as-loot-boxes.
5. **The AI assists; it doesn't replace.** A human Keeper always decides. The Keeper's Counsel suggests, voices characters, and fills in when nobody hosts.

## 2. What we take from where

| From | Idea | Our version |
|---|---|---|
| Homeland | Host's console is the server; host plays God | The Keeper hosts the session and runs the authoritative rules (`session.ts`) |
| Homeland | Separate server / client / offline modules; offline links client code with the network stubbed | One rules core; *host*, *client* and *solo* are thin shells around it. Solo runs host and client in-process |
| Homeland | Questers carry their character from world to world | Questers are portable records that can join any Keeper's Hollow (see §8, crypto) |
| Homeland | Town hub, then out into the world, then back | The Hollow (lobby), then a mission, then back home (Wild restored) |
| Homeland | Hand-holding to link up and move as a group | Future: physical "link up" in the overworld forms the party for a test or conflict |
| Mouse Guard | GM's Turn / Players' Turn | **Keeper's Turn** (obstacles, imposed) → **Players' Turn** (recover, pursue goals; first action free, more cost checks) |
| Mouse Guard | d6 pool, 4+ succeeds, Obstacle number | Same core math. Dice pools are tactile and make helping visible |
| Mouse Guard | Twist-or-condition on failure | Same, and it's the Counsel's main decision point |
| Mouse Guard | Conditions (Hungry, Angry, Tired, Injured, Sick) | Hungry, Tired, Angry, Hurt, Sick with our own effects; Hurt + Sick + one more = Downed |
| Mouse Guard | Scripted conflict actions in secret | Strike / Guard / Feint / Press with our own interaction table. Secret scripting also hides network latency |
| Mouse Guard | Nature, Beliefs/Goals/Instincts, Fate/Persona, earning checks with traits | Kin **Wild** (tap for dice, taxed on failure), Belief/Goal/Instinct, **Embers** (6s explode) and **Resolve** (+1D), checks earned by using a trait against yourself |
| Classic D&D | Party roles, a DM who runs the world, character growth | **Callings** (Warden, Scout, Herbalist, Tinker, Lorekeeper); skills that advance by use |

## 3. Core rules (as implemented)

**Tests.** Roll a pool of d6 equal to your skill rating; each 4–6 is a success. Meet the Obstacle (Ob) to pass.
- *Untrained:* beginner's luck, half the governing ability (rounded up). Four beginner's-luck attempts teach the skill at 2.
- *Help:* +1D per helper who has the same skill or ability, or another skill that fits the obstacle. Angry or Downed Questers can't help.
- *Wild:* add your kin's Wild rating in dice. If the test still fails, Wild drops by 1 until you get home.
- *Resolve:* +1D each, max 3 per test. *Ember:* 6s explode (chain).
- *Trait against yourself:* −1D, earn a check.
- *Conditions:* Tired −1D on everything; Hurt −1D on Brawn tests; Sick −1D on Wits and Heart tests.

**Advancement.** From rating R, advance after R passes and ⌈R/2⌉ fails, so you must test at the edge of your ability. The cap is 6.

**Mission flow.**
1. **Keeper's Turn.** The Keeper presents obstacles from the mission path. A Quester declares a test, others help, and someone rolls.
   - *Pass:* the obstacle is cleared.
   - *Fail:* the Keeper picks **twist** (replace it with a worse obstacle from the library) or **condition** (cleared, and the actor takes a condition).
   - *Conflict obstacles:* the party engages. Each side rolls disposition, then scripts 3 actions per volley in secret. A side at 0 loses.
   - *Winning a conflict:* if the winning party lost more than ¼ of its disposition, it pays 1–2 conditions as a compromise.
   - *Losing a conflict:* treated as a failed test (twist or condition).
2. **Players' Turn.** Each Quester gets one free action: recover a condition (Hungry before Tired) or pursue a Goal. Extra actions cost checks.
3. **Debrief.** The Keeper awards Embers and Resolve for Beliefs, Goals and Instincts played.
4. **Return home.** Downed Questers recover their footing and Wild refills.

**Conflict table** (`conflict.ts`).
- Strike vs Strike, and Guard vs Guard, roll independently.
- Strike vs Guard is versus: the winner either damages or restores.
- Feint beats Guard and Press, but loses to Strike.
- Press is versus against Strike and Guard. Winning it gives position: bonus dice on your side's next action, max +3.
- Everyone standing acts once before anyone acts twice.

**Dice odds cheat-sheet.** Each die succeeds 50% of the time. At Ob 3: 4D passes 31%, 5D 50%, 6D 66%, 8D 86%.

## 4. The Keeper and the Counsel (human + AI)

- The Keeper is a player with god-tools: choose obstacles, twist or condition, assign compromises, script foes, judge Beliefs at debrief. In `--keeper` CLI mode you play this role, and the Counsel's suggestion is always option 1.
- **Counsel** (`keeper.ts`) has two layers:
  - `HeuristicAdvisor`: deterministic and offline. It avoids downing a Quester, prefers twists when the path is short, spreads compromises around, and fits the condition to the obstacle type (weather → Tired, beasts → Hurt, folk → Angry).
  - `KeeperAdvisor`: an async interface for a Claude-backed advisor. That layer would write fresh twists and voice NPCs (the toll-toad haggling), summarize "previously on…", and suggest debrief awards from the session log.
- **Safety:** an advisor only ever produces ordinary intents, which the host validates like any other move. The model can't break rules or touch state directly.
- **Solo / no Keeper:** `autoKeeper()` runs the whole Keeper role, the way Homeland's offline module stands in for the network.

## 5. Architecture

```
src/core/     pure, deterministic rules: no I/O, no clock, no Math.random
  rng.ts        seeded mulberry32; its state is one u32 stored in the session
  dice.ts       pools, explosions, odds
  quester.ts    characters, conditions, advancement
  resolve.ts    pool building, tests, versus
  conflict.ts   volleys and disposition
  mission.ts    obstacles, twists, mission state
  session.ts    host-authoritative state machine: apply(state, sender, intent) → state + events
  keeper.ts     Counsel and auto-Keeper
  bots.ts       Quester bots (solo, simulation, AFK)
  narrate.ts    events → text
src/content/  callings, kin, foes, missions (data)
src/cli/      play.ts (terminal game), sim.ts (balance simulator)
```

- **Authority.** Clients send intents. The host stamps the sender from the connection, never from the payload. `apply` checks the role (a Quester can't act for another; only the Keeper presents obstacles), returns a *new* state, and emits events. Rejected intents change nothing.
- **Determinism.** A session is fully described by (seed, intent log), so it can be replayed exactly. That gives us bug reports, spectating, reconnect-by-replay, and provable fairness.
- **Networking plan.** Homeland's model is host = server. Browsers can't accept inbound connections, so a hosted Hollow needs a relay. Options:
  - **(a) Cloudflare Durable Object per Hollow** that runs `session.ts` itself, with the Keeper as owner and WebSocket clients. Simplest, scales to zero, and keeps "the Keeper's world" as one addressable object.
  - **(b) WebRTC** with the Keeper's browser as host and a tiny signaling server. Closest to Homeland, but NAT is painful.

  Recommendation: (a) first, and keep `session.ts` transport-agnostic so (b) and LAN play remain possible.

## 6. Stack: discussion and recommendation

> **Superseded: we are building in Godot** for desktop and mobile; see [GODOT_OPTION.md](GODOT_OPTION.md). The TypeScript code is now the reference spec for the rules, and its golden fixtures keep the two in lockstep. Steam does not allow blockchain games that issue or trade crypto or NFTs, so §8 would apply only to a separate, non-Steam product.

Goals named so far: mobile + web reach, crypto integration, Homeland-style hosting.

| | Web TS (PixiJS/Phaser or Three.js) + Capacitor | Godot 4 | Love2D |
|---|---|---|---|
| Web reach | Best: a link, instant load, PWA | Works, but large WASM download; C# builds don't export to web (GDScript only) | No official web export (community love.js only) |
| iOS/Android | Capacitor wrapper, or PWA | Strong native exports | Official ports exist but rough tooling |
| Crypto | Native home of wallet SDKs (viem, wagmi, thirdweb, MUD), which you've already used on other projects | Needs a JS bridge on web or a custom native plugin; thin ecosystem | Effectively none; you'd write bridges |
| Networking | WebSocket/WebRTC natively; Durable Objects | Built-in high-level multiplayer; WebSocket/WebRTC available | ENet/LuaSocket; no browser WebSockets |
| Shares the rules core | Same TS everywhere: client, host, server, tests | Rules would be duplicated, or Godot becomes a thin client of a TS host | Same problem as Godot |
| 3D isometric option | Three.js (you know it) | Excellent | 2D only, practically |

**Recommendation.**
- **Write the rules core in TypeScript** (done).
- **Ship web-first** with a TS renderer, and wrap it with Capacitor for the app stores.
- **Godot as an option, not a requirement.** Because the host is authoritative and speaks a plain intent/event protocol, a Godot client could later connect to the same TS host as a thin client if we want Godot's 3D and native polish. Love2D doesn't fit the reach or crypto goals.

**App-store caveat.** On iOS, digital items that unlock features generally must be sold through in-app purchase. That makes "crypto purchases in the mobile app" a policy problem, not a technical one. Plan crypto as an optional, web-first layer. The mobile app should play without it.

## 7. Visual direction (deferred)

Kept renderer-agnostic on purpose. The core emits events with full roll data (faces, pool parts), so any front end can animate dice and helpers. Two candidates:
- **2D top-down pixel** (cheap to produce; PixelLab tooling available).
- **Chunky isometric 3D** (closer to Homeland's feel).

## 8. Crypto hooks (optional layer, outside the core)

- **Fair dice:** before a session, the Keeper (or relay) commits to `hash(seed)` and reveals the seed afterwards. Anyone can replay the intent log and verify every roll. This needs no chain at all, but anchoring the commit on-chain makes it public.
- **Portable Questers:** a Quester sheet is a small JSON record. Signing it (or minting it as a token whose metadata is the sheet hash) lets it travel between Keepers' Hollows, like Homeland characters on a memory card. The receiving host decides whether to trust a sheet's history.
- **Keeper reputation / hosted Hollows:** Keepers could publish Hollows and earn from them. *Design carefully;* paying the referee changes incentives.
- **Never** put game logic on-chain for the prototype. Your Super Tiny World (`stw_homeland`) design notes are a useful reference for the costs if we ever do.

## 9. Roadmap

1. **0.1 (now):** rules core, sample mission, CLI (auto + human Keeper), simulator, tests.
2. **0.2:**
   - balance pass (see below);
   - mission and character-sheet data format (JSON) with a validator;
   - character creation (Calling + Kin + Belief/Goal/Instinct);
   - weather and seasons as a mission-level modifier.
3. **0.3:**
   - Durable Object host + minimal browser client (text UI, dice animation);
   - Keeper console with Counsel suggestions;
   - join by code.
4. **0.4:** Claude-backed `KeeperAdvisor` (twists, NPC voice, recaps) behind a feature flag.
5. **0.5:** choose renderer; walkable Hollow + one road; bump-to-engage into tests and conflicts; link-up mechanic.

## 10. Balance status (`npm run sim`, 1000 missions, sample party)

| Measure | Now | Target (proposal) |
|---|---|---|
| Obstacle test pass rate | 82% | 55–65%: failure should be routine; that's where the story comes from |
| Conflict win rate (stoat, nature 3) | 49% | 60–70% for a "fair" fight |
| Twists per mission | 0.25 | ~1 |
| Conditions per Quester after the Keeper's Turn | 0.5 | ~1 |

The bots spend Wild and Embers greedily and help on everything, which inflates the pass rate. The real fixes are probably higher Obs (3–4 standard) and capping helpers per test. Conflict bots script at random, so conflict numbers are noisy.

## 11. Open questions

- **d6 pool vs d20.** I chose the pool for tactile co-op help and the readable "lit dice" moment. If "classic D&D" should mean d20 + modifier vs DC, only `dice.ts` and `resolve.ts` need to change.
- **How many Keepers per Hollow?** Homeland had one god per world. Should we allow co-Keepers?
- **How persistent is a Hollow?** Is it a world that changes between sessions (lanterns relit stay lit)?
- **What's the name?** "Lamplighters" and "the Underbough" are placeholders.
