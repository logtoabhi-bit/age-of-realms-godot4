# Age of Realms II — Godot 4 Orthographic Isometric RTS

A clean, modular **Godot 4.3+ (GDScript)** RTS architecture built to scale up to **1999 *Age of Empires II: The Age of Kings*** quality and beyond.

## Quick Start (Run in Godot 4)
1. Install **Godot 4.3+** (Standard edition) from [godotengine.org](https://godotengine.org).
2. Open Godot Project Manager → **Import** → select `godot-aoe-rts/project.godot`.
3. Press **F5** (Play). It runs immediately with lit 3D architectural fallback meshes, dynamic sun shadows, `NavigationServer3D` pathfinding, GPU Fog of War, and a working Skirmish AI.

## Controls
- **Left Click / Drag**: Select units & buildings (double-click selects all visible units of same type).
- **Right Click**: Smart context command (Move in formation, Gather Wood/Food/Gold/Stone, Hunt Sheep, Build/Repair, Garrison, Attack, or Set Building Rally Point).
- **WASD / Arrows / Middle-Drag / Scroll Wheel**: Pan and zoom the orthographic isometric camera.
- **H**: Jump to Town Center | **.** Cycle Idle Villager | **A**: Attack-Move | **Ctrl+1..5 / 1..5**: Control Groups | **Esc**: Cancel / Deselect.

---

## Project Architecture
```text
godot-aoe-rts/
├── project.godot                     # Godot 4.3 config, Autoloads, input map, physics layers
├── scenes/
│   └── main.tscn                     # Entry scene (F5 runnable)
├── shaders/
│   ├── terrain.gdshader              # Multi-biome seamless ground + slope cliffs + GPU Fog of War
│   └── water.gdshader                # Animated water ripple surface
├── scripts/
│   ├── main.gd                       # Root world orchestrator, lighting, spawning, victory loop
│   ├── autoload/
│   │   ├── game_data.gd              # 4 Civilizations, 4 Ages, Units, Buildings, Techs, Counters
│   │   ├── game_state.gd             # Signal-driven economy, pop cap, ages, techs, scoreboard
│   │   └── asset_catalog.gd          # Drop-in .glb model & .ogg/.wav audio loader + 3D fallbacks
│   ├── camera/
│   │   └── rts_camera.gd             # True 35.264° / 45° orthographic isometric camera rig
│   ├── world/
│   │   ├── terrain_generator.gd      # 3D heightmap ArrayMesh + NavigationRegion3D baker
│   │   └── fog_of_war.gd             # R8 ImageTexture 3-state Fog of War + enemy LOS culling
│   ├── entities/
│   │   ├── unit.gd                   # CharacterBody3D + NavigationAgent3D (RVO avoidance)
│   │   ├── building.gd               # Construction, queues, Garrison, defensive arrow volleys
│   │   ├── resource_node.gd          # Trees, Berry Bushes, Gold Mines, Stone Quarries
│   │   └── projectile.gd             # Parabolic 3D arrows with melee/pierce armor
│   ├── systems/
│   │   ├── selection_manager.gd      # 3D raycast, 2D marquee box, placement ghost, control groups
│   │   └── formation_helper.gd       # Line, Box, Staggered, and Flank 3D formation solver
│   ├── ai/
│   │   └── skirmish_ai.gd            # Economy, housing, Age progression, defense & attack waves
│   └── ui/
│       └── rts_hud.gd                # AoE2 HUD: Top resource bar, Scoreboard, Command Grid, Minimap
└── assets/                           # Drop your real .glb models & .ogg/.wav SFX here!
    ├── models/buildings/
    ├── models/units/
    ├── models/resources/
    └── audio/
```

---

## Reaching True 1999+ AoE2 Visuals (Drop-In Asset Pipeline)

`AssetCatalog` (`scripts/autoload/asset_catalog.gd`) automatically swaps out every procedural fallback mesh as soon as you drop real `.glb` / `.gltf` / `.tscn` files into `res://assets/models/`:

| Folder | Expected Filenames | Recommended Free CC0 Sources |
| :--- | :--- | :--- |
| `assets/models/buildings/` | `town_center.glb`, `house.glb`, `mill.glb`, `lumber_camp.glb`, `mining_camp.glb`, `barracks.glb`, `archery_range.glb`, `stable.glb`, `blacksmith.glb`, `castle.glb`, `watch_tower.glb`, `stone_wall.glb` | **Quaternius — Ultimate Medieval Village & Castle Packs (CC0)**, **Kenney Castle Kit (CC0)**, or custom Blender exports |
| `assets/models/units/` | `villager.glb`, `militia.glb`, `spearman.glb`, `archer.glb`, `skirmisher.glb`, `scout.glb`, `knight.glb`, `ram.glb`, `sheep.glb` | **Quaternius — Medieval Characters / Knights (CC0, rigged with animations)**, Mixamo, or Meshy/Tripo3D |
| `assets/models/resources/` | `tree.glb`, `berries.glb`, `gold.glb`, `stone.glb` | **Quaternius — Stylized Nature MegaKit (CC0)** |
| `assets/audio/` | `select.ogg`, `command.ogg`, `chop.ogg`, `sword.ogg`, `arrow.ogg`, `age_up.ogg`, `music_medieval.ogg` | **OpenGameArt.org** & **Freesound.org** (CC0 medieval Foley & lute/orchestral tracks) |

> **Tip for Team Colors on Custom `.glb` Models**: Name any flag, shield, tunic, or roof sub-mesh in Blender containing `Team` or `Banner` (e.g., `Banner_Cloth`, `TeamColor_Roof`), and `AssetCatalog` will automatically tint it Blue/Red per player at runtime!
