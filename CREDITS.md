# Credits

Who and what made **Donk Donk**. The in-game Credits screen
([`src/states/credits.gd`](src/states/credits.gd)) shows the same entries —
**when you add an entry here, add it there too** (and its strings to
`locales/translations.csv`).

## Design & code

- cassiocouto

## Engine

- [Godot Engine](https://godotengine.org) — MIT license.
  Copyright (c) 2014-present Godot Engine contributors.
  Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.
  The game shows the full engine licence and the list of bundled third-party
  components on its Credits → Licences page (read from the engine at runtime,
  so it always matches the build).

## Art

- All placeholder art, maps, portraits, the logo and the icon are **generated
  by code** (`tools/placeholder_gen.gd`, `tools/map_gen.gd`). No third-party
  assets yet.

## Audio

- None yet (deliberately — see the roadmap's audio pass).

## Third-party assets

None yet. When real art or audio arrives (roadmap 0.4.0 / 0.8.0), list every
pack here with its **source URL, author and licence** (CC0 preferred; CC-BY
needs the attribution the licence asks for), and mirror it on the in-game
Credits screen.
