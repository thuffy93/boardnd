# boardnd (working title: untitled)

A Homeland-inspired multiplayer adventure game in Godot 4.7. We borrow
Homeland's (Chunsoft, 2005) *systems and structure* only. Its code, art,
text, names and characters are not used. The current content is a neutral
placeholder world. The design past that foundation is open. See
[docs/FOUNDATION.md](docs/FOUNDATION.md) for what is built and
[docs/HOMELAND_STUDY.md](docs/HOMELAND_STUDY.md) for the study notes.

## Running it (`game/`)

```sh
npm run godot:play      # play: pick a class, walk the world, hire company
npm run godot:editor    # open the project in the Godot editor
npm run godot:test      # headless unit + simulation + network tests
npm run godot:smoke     # headless: autoplay takes a world to an ending
```

Set `GODOT=/path/to/godot` if the engine is not at `~/tools/godot-4.7.2/godot`.

- `game/core/`: the simulation, pure GDScript and deterministic: zones
  (fights, techniques, statuses, things), world state (incidents, stages,
  accounts), growth, items, scenes.
- `game/content/world_def.gd`: classes, techniques, statuses, monsters,
  items, incidents, places, talk and scenes, as data.
- `game/net/`: the host (zone manager, validation, saving) and the client
  (mirror, interpolation). The same path serves solo play, hosting and
  joining over ENet.
- `game/world/`, `game/ui/`, `game/app/`: presentation, HUD and menus,
  audio and settings.
- `game/test/`: the headless test runner.
