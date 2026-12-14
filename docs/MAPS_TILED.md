# Editing maps in Tiled

Maps live in `game/world/maps/<id>.json` (the game reads only these). Tiled is the comfortable way to paint and
lay them out; `tools/tiled.py` converts both ways and never loses anything (checked on every map, including after
a save in Tiled itself).

Tiled 1.12.2 is installed (`C:\Program Files\Tiled`, via winget `Tiled.Tiled`). Free and open source: mapeditor.org.

## Everyday loop
1. `tools\maps-to-tiled.bat` (once, or `--force` to refresh from the JSON) → `maps_tiled\<id>.tmj`
2. `tools\open-tiled.bat` opens the project. Double-click a map.
3. Paint, place, save (Ctrl+S).
4. `tools\maps-from-tiled.bat` (or `... route1` for one map) → back into `game/world/maps/`.
5. Run the game.

New map: `python tools/tiled.py new route2 24 40`, paint it, import it, then add warps to and from it.
`python tools/tiled.py check` confirms the converter still round-trips every map.

## What is where
- **ground** layer: paint with the `tiles` tileset. Each tile's `char` property is its letter in the JSON
  (`.` grass, `"` tall grass = wild encounters, `=` path, `~` water, `h` hedge, `#` wall...). Tall grass and water animate in Tiled too.
- **objects** (grey): buildings and props. The rectangle is the footprint in tiles; `sprite` = `art/world/<sprite>.png`; `door` = [x, y].
- **warps** (red): `to` map + `pos` [x, y] + `facing`, or a `script` (e.g. a door that runs an event).
- **npcs** (blue): `id`, `sprite`, `facing`, `script`; optional `unless`/`hidden`/`wander`/`battle_name`.
- **trainers** (orange): `name`, `sprite`, `facing`, `sight`, `team` as JSON (`[["sparkit", 4], ["pebblit", 5]]`), `intro`/`defeat` scripts, `money`.
- **triggers** (purple): a rectangle that runs `script` when stepped on; `unless` a story flag.
- **signs** (green): `text`.
- **Map properties** (Map ▸ Map Properties): name, music, outdoor, weather, encounters, battle_bg, region, auto (scripts that run on entering, JSON).

Move a rectangle and its position updates; you never type coordinates. To add something, copy an existing one on
the same layer (Ctrl+C / Ctrl+V) or draw a rectangle and set its Class: the project's custom classes fill in the fields.
Leave a field empty to leave it out. Hidden `_shape` / `_keys` properties are bookkeeping: leave them.

`maps_tiled/` sits outside `game/`, so it is not shipped with the game.
