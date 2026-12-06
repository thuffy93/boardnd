# Godot plan: desktop and mobile

**Status:** adopted 2026-12-04. Port done (§3) with full fixture parity; solo vertical slice started (§8 step 2). It sits alongside [DESIGN.md](DESIGN.md). The rules, pillars and Keeper/Quester model don't change; this changes the platform, the networking and the presentation.

**Targets:** Windows / macOS / Linux / Steam Deck through Steam; iOS and Android through their stores. A web build is for demos and playtests only.

---

## 1. What changes and what doesn't

| Stays the same | Changes |
|---|---|
| Dice, conditions, Keeper's Turn / Players' Turn, conflicts, Counsel | Language: TypeScript → typed GDScript |
| Host authority: `apply(state, sender, intent)` | Hosting: Cloudflare relay → the Keeper's own device hosts, through a relay or Steam |
| Deterministic seed + intent log, replays, fair dice | Crypto: out of the game (Steam rules); fair-dice commit/reveal stays (no tokens) |
| Data-driven missions and Questers | Content files: TS objects → JSON or Godot `Resource`s |

The good news: Godot's multiplayer model *is* Homeland's model. In Godot's high-level multiplayer, peer 1 is the server and has authority. The Keeper is peer 1, and Questers send intents to peer 1 through RPC.

## 2. GDScript or C#

**Recommend typed GDScript.**
- It exports to every target, including web for demos.
- C# mobile export has been experimental since Godot 4.2, and C# doesn't export to web in Godot 4. Check the current release, since this keeps moving.
- The rules core is small integer arithmetic, so GDScript's speed doesn't matter.
- One thing to handle: GDScript integers are 64-bit, so the u32 RNG math needs masking with `& 0xFFFFFFFF`. That's simple, and the golden tests below prove it.

## 3. Porting the rules without losing correctness

The TypeScript prototype becomes the **reference spec**, then retires.
1. Export **golden fixtures** from TS: for a set of seeds, the full intent sequence and the resulting event log, as JSON.
2. Port `rng`, `dice`, `quester`, `resolve`, `conflict`, `mission`, `session`, `keeper` and `bots` to GDScript, as pure `RefCounted` classes with no Nodes.
3. A headless Godot test (GUT or gdUnit4, run with `godot --headless`) replays every fixture and requires byte-identical event logs.
4. Once they match, GDScript is the source of truth. Delete the TS, or keep it only until the sim is ported.

Keeping our own mulberry32 RNG instead of Godot's `RandomNumberGenerator` is what makes the fixtures comparable. It also keeps replays stable across Godot versions.

Estimate: a few days for the port and the fixture harness. The logic is about 1,000 lines.

## 4. Project layout

```
project.godot
core/                 # pure rules; never touches the scene tree; testable headless
  rng.gd  dice.gd  quester.gd  resolve.gd  conflict.gd
  mission.gd  session.gd  keeper.gd  bots.gd  narrate.gd
content/              # missions, callings, kin, foes as JSON (moddable later)
net/
  host.gd             # autoload; peer 1 holds the SessionState and applies intents
  client.gd           # sends intents, applies broadcast events to a local mirror
  transport/          # one interface, several backends (see §5)
ui/
  hollow/             # hub: party, join codes, character sheets
  road/               # mission view: obstacle cards, path map
  dice_tray/          # the star of the show: pools, helper dice flying in, explosions
  keeper_console/     # twist/condition picker with Counsel suggestions, foe scripting
  conflict/           # secret scripting, then reveal
platform/             # Steam, Game Center / Play Games, cloud saves, IAP
test/                 # golden fixtures + unit tests
```

**Rule:** `core/` imports nothing from `net/`, `ui/` or `platform/`. Solo play is `host.gd` and `client.gd` in one process with a loopback transport, the way Homeland's offline module worked.

## 5. Networking across Steam and mobile

The hard part: Steam networking only connects Steam users, but we want a phone and a PC to play together.

**A transport interface with interchangeable backends.**

| Backend | Use | Notes |
|---|---|---|
| **Loopback** | Solo, tests | No network |
| **Relay + join code** (WebSocket or WebRTC through a tiny relay) | **Default; cross-play everywhere** | The relay only forwards bytes; the game logic stays on the Keeper's device. Turn-based traffic is tiny, so it's cheap to run. Could be a small Cloudflare Worker or VPS |
| **Steam** (GodotSteam lobbies + Steam networking) | Desktop nicety: invite friends from the Steam overlay | Valve's relay is free for Steamworks games. Steam players only |
| *Epic Online Services* (alternative) | Free cross-platform lobbies + P2P relay | Through a community Godot plugin; check its maturity before relying on it |
| LAN / ENet direct | Couch and LAN play | Free |

**Recommendation:** relay + join codes first, since it covers every platform. Add Steam lobbies as a desktop convenience. Both carry the same intent/event messages.

## 6. Mobile-specific problems

**A Keeper on a phone will get backgrounded.** iOS suspends apps soon after they leave the foreground, which kills their sockets. A phone hosting a Homeland-style world can't stay alive through a phone call or a text. Mitigations, which the design already supports:
- **Turn-based tolerance.** Nothing happens in real time, so a short host absence just pauses play.
- **Resume by replay.** The host saves (seed, intent log) after every intent. When it comes back, it rebuilds the state and clients resync. Determinism makes this almost free.
- **Hand-off (later).** If the Keeper is gone too long, another device rebuilds the session from the log and takes over as host.
- **Fallback (later).** A "cloud Hollow": the same `session.gd` running in headless Godot on a server. This costs money, so offer it only if testing shows it's needed.

**Session length:** missions should fit about 20–40 minutes and save at any point. Mobile sessions get interrupted.

**Store rules:** any paid expansions go through each store's own purchase system (Steam, Apple, Google). Buying on one platform won't unlock the content on another without extra work. Keep v1 premium on desktop and decide the mobile price model later.

## 7. UI for touch, mouse and gamepad

- **Landscape on all platforms** to keep one layout. The dice tray sits in the centre. Obstacle card on top, party on the side, character sheet as a drawer.
- **Touch first:** big targets, no hover-only information. Long-press on mobile and hover on desktop both open the same tooltips.
- **Gamepad navigation** for Steam Deck and Steam Deck Verified status. Godot's focus system handles this if we design for it from the start.
- **Keeper console:** it's dense. It must work on a phone, but tell players it's best on a tablet or PC. The Counsel's suggestion is always the large default button, so a phone Keeper can run a session one-handed.
- **Text scaling and colourblind-safe dice:** successes are marked by shape as well as colour.

## 8. What this does to the roadmap

1. **Port** (§3): GDScript core + golden-fixture parity + headless sim.
2. **Solo vertical slice:** dice tray, obstacle cards and Keeper console in a minimal UI, playing *The Unlit Waystone* with the AI Keeper. Export to desktop + Android. Test with real people as early as possible; this is the "do they come back for a second mission" check.
3. **Multiplayer:** transport interface, relay + join codes, resume-by-replay.
4. **Platforms:** GodotSteam (lobbies, achievements, cloud saves), iOS build, Steam page for wishlists.
5. **Art direction decision:** 2D pixel or isometric 3D, both easy in Godot.

## 9. Open questions

- **Cross-play at launch, or Steam-only first?** Steam-only first is less work; cross-play is the bigger promise.
- **Phone Keepers:** support them fully, or recommend a tablet or PC for the Keeper?
- **Mobile price:** premium, or free with a paid unlock?
- **Mod support:** JSON missions make Keeper-written content shareable (Steam Workshop on desktop). Is that a v1 goal? It's very much in Homeland's spirit of player-hosted worlds.
