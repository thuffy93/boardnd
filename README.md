# boardnd: *Lamplighters* (working title)

A host-as-Dungeon-Master dice adventure for 1 Keeper and 1–4 Questers. It borrows its session and hosting model from Homeland (Chunsoft, 2005) and its turn structure and dice from Mouse Guard. The setting, names and code are original. Design: [docs/DESIGN.md](docs/DESIGN.md); platform plan: [docs/GODOT_OPTION.md](docs/GODOT_OPTION.md).

## The game (Godot 4.7, `game/`)

```sh
npm run godot:play      # walk the world; you lead the party, the AI Keeper runs it
npm run godot:editor    # open the project in the Godot editor
npm run godot:test      # headless: unit checks + replay/autoplay parity with the reference
npm run godot:smoke     # headless: bots play a whole mission through the real UI code
```

Set `GODOT=/path/to/godot` if the engine is not at `~/tools/godot-4.7.2/godot`.

- `game/core/`: the rules: pure GDScript, no scene tree, deterministic. `Session.apply(state, sender, intent)` is the whole authoritative host.
- `game/content/`: missions, callings, kin and foes as JSON.
- `game/app/game.gd`: autoload "Game", the local host (session + AI Keeper). A network host would replace only this.
- `game/world/`: the walkable greybox world (the Hollow, the Old Root Road, obstacle sites).
- `game/ui/`: HUD and encounter overlay.
- `game/test/`: test runner + golden fixtures.

## Reference implementation (TypeScript, `src/`)

The original rules prototype, kept as the spec for the rules. Change a rule here first, run `npm run export` to regenerate `game/content` and the golden fixtures, then make `npm run godot:test` pass again.

```sh
npm install
npm run play -- --keeper   # terminal game; you are the Keeper
npm run sim                # balance stats over 1000 missions
npm run check              # typecheck + tests
```
