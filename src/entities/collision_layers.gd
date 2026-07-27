extends RefCounted
class_name Layers
## Named collision layer bits, so entity scripts stay readable instead of using
## magic numbers. Only projectile->enemy detection actually uses the physics
## engine; player/enemy/gem interactions are distance-based for cheapness at the
## 220-enemy cap.

const PLAYER := 1 << 0      # 1
const ENEMY := 1 << 1       # 2
const PROJECTILE := 1 << 2  # 4
const GEM := 1 << 3         # 8
