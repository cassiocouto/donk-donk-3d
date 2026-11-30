#!/usr/bin/env bash
# Re-download the vendored CC0 art into assets/vendor/ (dev-only).
#
# The files are committed, so a clean checkout never needs this script:
# it exists to record exactly where every vendored file came from and to
# make a refresh reproducible. Licences and credits: CREDITS.md and
# assets/vendor/README.md. After running it: godot --headless --import
set -euo pipefail
cd "$(dirname "$0")/.."
V=assets/vendor

get() {  # get <dest> <url>
	mkdir -p "$(dirname "$V/$1")"
	curl -fsSL -o "$V/$1" "$2"
	echo "  $1"
}

# KayKit - Character Pack: Adventurers 1.0, by Kay Lousberg (CC0)
# https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0
K="https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/main"
get kaykit/LICENSE.txt "$K/LICENSE.txt"
get kaykit/barbarian.glb "$K/addons/kaykit_character_pack_adventures/Characters/gltf/Barbarian.glb"
get kaykit/mage.glb "$K/addons/kaykit_character_pack_adventures/Characters/gltf/Mage.glb"

# Quaternius (CC0), mirrored model by model on Poly Pizza (the pack downloads
# on quaternius.com are Google Drive folders that rate-limit scripts).
get quaternius/rocks/rock_a.glb https://static.poly.pizza/c14651f6-9ef8-41e8-8aca-cafed61d9ca2.glb  # Rock Large: https://poly.pizza/m/54jZKTAt5p
get quaternius/rocks/rock_b.glb https://static.poly.pizza/a50f220b-3c4c-4226-ae97-0458ed615cd2.glb  # Rock Large: https://poly.pizza/m/li0YBlBEMz
get quaternius/rocks/rock_c.glb https://static.poly.pizza/0ffcfce1-6983-4cb1-b055-77f71d50f3f1.glb  # Rock: https://poly.pizza/m/34W5ymEePk
get quaternius/rocks/rock_d.glb https://static.poly.pizza/cab13892-7496-451f-9046-f47dd2aa6e60.glb  # Rock: https://poly.pizza/m/b7gRkv0cEa
get quaternius/rocks/rock_e.glb https://static.poly.pizza/d660895f-ac6c-4139-b4c4-965321efa803.glb  # Rock: https://poly.pizza/m/R2UjZAX3By
get quaternius/trees/pine_a.glb https://static.poly.pizza/712aaefa-ae7f-4cb3-8834-a1b8860df3b2.glb  # Pine: https://poly.pizza/m/igSu0cPoBz
get quaternius/trees/pine_b.glb https://static.poly.pizza/082c2026-56af-4e3f-bea7-9ae5de71101f.glb  # Pine: https://poly.pizza/m/79gmlLnweB
get quaternius/dressing/grass_a.glb https://static.poly.pizza/13e30b64-4050-4652-8289-222b57511aea.glb  # Grass: https://poly.pizza/m/Db4UVcNWnF
get quaternius/dressing/clover.glb https://static.poly.pizza/b03d60f5-bcfa-487b-9064-65f3b0f8ad6b.glb  # Clover: https://poly.pizza/m/IQ9NVyVpUw
get quaternius/dressing/flowers.glb https://static.poly.pizza/89f163b2-af28-4dd7-bd09-ed7b80fde2b7.glb  # Flower Group: https://poly.pizza/m/hfPzQAedOe
get quaternius/dressing/mushroom.glb https://static.poly.pizza/c30dcc3b-c43d-4ce8-9b2d-6dd942b81fd7.glb  # Mushroom: https://poly.pizza/m/db1tjMhmiA
get quaternius/dressing/bush.glb https://static.poly.pizza/6bbb833e-26cb-4bf9-ae67-a31b98e30bd9.glb  # Bush: https://poly.pizza/m/ooG6CkLyE8
get quaternius/dressing/fern.glb https://static.poly.pizza/f94d836f-4eb4-4db0-aa53-3ecdddffa527.glb  # Fern: https://poly.pizza/m/jqcanvH7D6
get quaternius/dressing/grass_wispy.glb https://static.poly.pizza/12298e95-47ef-4af3-bfde-1241dd5ecbb9.glb  # Grass Wispy: https://poly.pizza/m/Msr9zx66VU
get quaternius/ruins/arch.glb https://static.poly.pizza/b4f2ce7f-e692-4b4c-aa2e-0d6b6e42d552.glb  # Arch: https://poly.pizza/m/QwWdOcNIMh
get quaternius/ruins/column_broken.glb https://static.poly.pizza/105dfd4b-6af3-4732-8c29-a89b15135b07.glb  # Column Round: https://poly.pizza/m/n8ZvVFcJhl
get quaternius/monsters/green_blob.glb https://static.poly.pizza/64ab590e-1f77-4678-b357-78c430fd73bf.glb  # Green Blob: https://poly.pizza/m/y4kJh8EeYS
