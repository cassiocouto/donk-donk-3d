# Vendored art

Third-party models the game ships with. Every file here is **CC0** (public
domain) and is credited in [`CREDITS.md`](../../CREDITS.md) and on the in-game
Credits screen. `tools/fetch_art.sh` re-downloads all of it from the URLs below.

Game code never loads these paths directly: the placeholder generator wraps
each model in a scene at a **stable path** (e.g. `assets/characters/donk.tscn`)
or bakes it into the terrain scenes, driven by
[`tools/art_manifest.gd`](../../tools/art_manifest.gd). Swapping a model means
editing the manifest and regenerating — never touching gameplay code.

## KayKit — Character Pack: Adventurers 1.0 (Kay Lousberg, CC0)

Source: <https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0>
(also <https://kaylousberg.itch.io/kaykit-adventurers>). Licence: `kaykit/LICENSE.txt`.

| File | Original |
|---|---|
| `kaykit/barbarian.glb` | `Characters/gltf/Barbarian.glb` |
| `kaykit/mage.glb` | `Characters/gltf/Mage.glb` |

## Quaternius (CC0)

Source: <https://quaternius.com>, mirrored model by model on Poly Pizza.
Licence: `quaternius/LICENSE.txt`.

| File | Model | Page |
|---|---|---|
| `quaternius/rocks/rock_a.glb` | Rock Large | <https://poly.pizza/m/54jZKTAt5p> |
| `quaternius/rocks/rock_b.glb` | Rock Large | <https://poly.pizza/m/li0YBlBEMz> |
| `quaternius/rocks/rock_c.glb` | Rock | <https://poly.pizza/m/34W5ymEePk> |
| `quaternius/rocks/rock_d.glb` | Rock | <https://poly.pizza/m/b7gRkv0cEa> |
| `quaternius/rocks/rock_e.glb` | Rock | <https://poly.pizza/m/R2UjZAX3By> |
| `quaternius/trees/pine_a.glb` | Pine | <https://poly.pizza/m/igSu0cPoBz> |
| `quaternius/trees/pine_b.glb` | Pine | <https://poly.pizza/m/79gmlLnweB> |
| `quaternius/dressing/fern.glb` | Fern | <https://poly.pizza/m/jqcanvH7D6> |
| `quaternius/dressing/grass_wispy.glb` | Grass Wispy | <https://poly.pizza/m/Msr9zx66VU> |
| `quaternius/dressing/clover.glb` | Clover | <https://poly.pizza/m/IQ9NVyVpUw> |
| `quaternius/dressing/flowers.glb` | Flower Group | <https://poly.pizza/m/hfPzQAedOe> |
| `quaternius/dressing/mushroom.glb` | Mushroom | <https://poly.pizza/m/db1tjMhmiA> |
| `quaternius/dressing/bush.glb` | Bush | <https://poly.pizza/m/ooG6CkLyE8> |
| `quaternius/ruins/arch.glb` | Arch | <https://poly.pizza/m/QwWdOcNIMh> |
| `quaternius/monsters/green_blob.glb` | Green Blob | <https://poly.pizza/m/y4kJh8EeYS> |
| `quaternius/monsters/runner.glb` | Ninja | <https://poly.pizza/m/mCNoqcqpvC> |
| `quaternius/monsters/brute.glb` | Yeti | <https://poly.pizza/m/ceRHrn8HHE> |
| `quaternius/monsters/spitter.glb` | Cactoro | <https://poly.pizza/m/66CYX5UhRK> |
| `quaternius/monsters/splitter.glb` | Pink Slime | <https://poly.pizza/m/AyP8sQmDLh> |
| `quaternius/monsters/bomber.glb` | Mushnub Evolved | <https://poly.pizza/m/0SZyA6MV51> |
| `quaternius/monsters/charger.glb` | Dino | <https://poly.pizza/m/wuerCFCWNR> |
| `quaternius/monsters/shaman.glb` | Wizard | <https://poly.pizza/m/o87Upt5uHX> |
| `quaternius/monsters/bat.glb` | Demon (flying) | <https://poly.pizza/m/Mo2ky6vkf8> |
| `quaternius/monsters/burrower.glb` | Mushnub | <https://poly.pizza/m/LWKmS30Xxl> |
