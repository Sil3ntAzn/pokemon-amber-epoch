# Porting Critter Clash (for example to Unity)

The project is split so that a port rewrites only the presentation layer.

## Engine-neutral: copy as-is

| Files | Notes |
|---|---|
| `game/data/critters.json` | Critters, keywords, abilities (data-driven), shop rules, bots. |
| `game/data/combat.json` | Battle tuning, moves, statuses, weather, arenas, traits. |
| `game/data/effects.json` | Effect specs: particle colors, counts, speeds, lifetimes, shake, flash. |
| `game/data/types.json` | 18 types, effectiveness chart, colors, battle style per type, stab. |
| `game/data/capture.json`, `game/data/items.json` | Catch formula, charms, Trainer Calls, party size, XP; bag items. |
| `game/world/*.json`, `game/world/maps/*.json` | Overworld maps (tile rows + legend), warps, NPCs, trainers, triggers, event scripts, wild encounters, battle arenas by place × kind, regions. |
| `game/art/world/*.png` | Overworld tiles (procedural, `tools/make-tiles.py`), characters (front/back/side), buildings and props. |
| `game/story/chapters.json` | Story steps per chapter (scene, starter, rounds, battle, reward), arenas, starters. |
| `game/story/encounters.json` | Warden teams and Primal boss stats, phases and rules. |
| `game/story/dialogue/*.json`, `game/story/characters.json` | Dialogue lines; speakers, portraits and colors. |
| `game/art/portraits/*.png` | Dialogue portraits. |
| `game/art/critters/<id>_<anim>.png` | Horizontal strips with square cells, feet on the bottom row, facing right. |
| `game/art/critters/frames/<id>_<anim>_<n>.png` | The same frames as single PNGs. |
| `game/art/critters/manifest.json` | Each critter's animations, frame counts, cell size, fps and loop flag. |
| `game/art/arenas/*.png`, `game/art/trainers/*.png`, `game/icon.png` | Plain PNGs. |
| `game/audio/*.wav` | 16-bit mono WAVs. |
| `tools/*` | Art and sound generation; does not depend on the engine. |

## Pure logic: translate line by line to C#

These scripts use no nodes, scenes or drawing. Each becomes one plain C# class.

| GDScript | C# |
|---|---|
| `scripts/core/db.gd` | static `DB`: loads the JSON (`System.Text.Json` or JsonUtility). |
| `scripts/core/critter.gd` | `Critter` (shop-side unit). |
| `scripts/core/battle_unit.gd` | `BattleUnit`. |
| `scripts/core/battle_sim.gd` | `BattleSim`: `Step()` at a fixed tick. It emits events (`windup`, `release`, `hit`, `dodge`, `guard_up`, `guard_hit`, `guard_break`, `clash`, `faint`, `summon`, `status`, `stage`, `callout`, `pulse`, `nova`, `bolt`, `miss`, `over`...) into `events`. |
| `scripts/core/abilities.gd` | `Abilities`: runs the `abilities` entries in critters.json for the shop and for battle. |
| `scripts/core/rpg.gd` | `Rpg`: stats by level, XP, learnsets, evolution checks and evolve, catch chance, shiny rolls. |
| `scripts/core/game_state.gd` | `GameState`: the Adventure save (team, box, bag, dex, flags, position, clock, options) as JSON. |
| `scripts/core/story.gd` | `Story`: Story step machine, encounter builder, rewards, JSON save (`user://story_save.json`). |
| `scripts/core/shop.gd` | `Shop` + `PlayerState`: buy, sell, play, upgrade, reroll, freeze, triples, bot brain. |
| `tests/sim_test.gd` | A unit test: 200 random battles plus full bot games. |
| `tests/story_test.gd` | Story balance check: win rates per encounter, Primal power on Circuit teams. |

Story rules live in `BattleSim.apply_encounter`: survive timer, protect, lightning hazard, duo, all alive, Aurelith phases. They also cover boss phases, Primal traits and the special moves (`line`, `lanterns`, `marks`, `wall`, `wave`, `chorus`, `bloom`). New events: `mark_warn`, `mark_strike`, `line`, `wall`, `wall_block`, `wave`, `phase`, `misfire`.

GDScript dictionaries used for events and projectiles map to small C# structs or classes. `RandomNumberGenerator` maps to `System.Random`; the sim takes a seed, so battles are reproducible.

## Godot-only: rewrite

| GDScript | What it does | Unity equivalent |
|---|---|---|
| `scripts/data.gd` (autoload) | Texture and font lookups, gold/white sprite variants | ScriptableObject or asset loader; gold and flash as a shader |
| `scripts/sfx.gd` (autoload) | Sound pool, music loop | AudioSource pool |
| `scripts/view/arena_view.gd` | Steps the sim and turns events into sprites, particles, text, shake and hit-stop. Reads effects.json | MonoBehaviour + SpriteRenderers / ParticleSystem |
| `scripts/view/battle_screen.gd` | Battle header and speed/skip buttons | uGUI / UI Toolkit |
| `scripts/view/adventure.gd` | Title, intro, event-script runner, battles, XP and evolution scene, menus | Unity scenes + a script interpreter class |
| `scripts/view/world.gd` | Overworld: tile drawing, grid movement, NPCs, trainers' sight, wild critters | Tilemap + character controller |
| `scripts/view/adv_battle.gd` | Battle HUD: Trainer Calls, Hold Back, charm throwing and timing | uGUI / UI Toolkit |
| `scripts/view/main.gd`, `card.gd`, `parade.gd`, `demo.gd` | Title, shop UI, drag-and-drop, round flow, modals, Story dialogue, starter pick | uGUI / UI Toolkit |
| `scenes/*.tscn`, `project.godot`, `export_presets.cfg` | Godot scene and project files | Unity scenes and build settings |
| `tools/release.ps1`, `installer/CritterClash.iss` | Godot export + Inno Setup | Unity build + the same Inno script (change `[Files]`) |

## Shiny palette swap

Every critter has a `shiny_palette` in `critters.json` (hue shift, saturation and value multipliers, optional `invert_val`). In Godot it's applied to the sprite sheet's pixels when the texture loads (`data.gd` → `sheet(..., "shiny")`). In Unity it becomes a Shader Graph palette-swap / HSV-shift material driven by the same JSON values.
