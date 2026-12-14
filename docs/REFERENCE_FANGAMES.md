# Notes: non-battle features in three fan games (inspiration only)

The user pointed at three installed fan games (D:\Infinite Fusion, D:\Luminescent 2.1 Final, D:\Pokemon Uranium) to study **story and features that aren't about battling**. Project rule: inspiration only. Copy no files, code, sprites, names, maps or text.

**How this was studied (2026-12-11):** their data is packed (RPG Maker XP `.rxdata` / encrypted `.rgssad`, and a Switch `romfs` mod), so the stories can't be read as text without extraction tools. These notes come from their own readme/changelog files plus general knowledge of how each game plays. A hands-on playthrough with screen control is possible but slow (many hours per game) and was not done.

## Pokémon Uranium (Tandor region, ~150 original species)
- **Story with stakes from the start:** a serious plot for an older audience. A nuclear disaster in the region's past shapes the present; a whole new "Nuclear" type comes from it. The villain team's goal ties to that disaster, and the region's legendary is part of the same story. *For us:* the fossils and the Fuse Engines are our equivalent: one historical event (the first forced golden, the amber age) that explains the villain, the legendaries and the special mechanic together.
- **Complex characters:** rivals with their own arcs and family problems, a professor parent figure, characters who change sides.
- **Challenge modes** (e.g. Nuzlocke-style rules built in, harder modes). We already plan difficulty / one-life / randomizer options.
- **Post-game storyline** continued in updates.
- **Online trades and battles** via a server (out of scope for us).

## Pokémon Infinite Fusion (Kanto-based)
- **The signature mechanic is a non-battle system:** fuse any two creatures with an item, unfuse later; a huge community sprite library for fusions. *For us:* our golden forms and fossil revival are the signature non-battle systems; make them visible, collectible and fun to experiment with (a gallery of goldens, a fossil museum).
- **Lots of side content around the main route:** side quests from NPCs, hidden areas, a quest log, optional bosses, many legendaries spread over the map.
- **Modern conveniences in an old-style game:** fast travel, running shoes, a PC everywhere, rematches, difficulty settings, a randomizer, a speed-up key.
- **Multiple save files**, custom content folders.

## Luminescent Platinum (a rebalanced remake mod)
From its changelog and design: a "complete" version of a classic region with
- **A Pokédex habitat screen** showing exactly where and when each species appears (time of day, statics, gifts, honey trees). *For us:* add a "Habitat" tab to the Critterdex from `world/encounters.json`.
- **Hall of Fame** images for the final team.
- **Underground digging minigame** that rewards evolution items, fossils and other useful items. *For us:* a fossil dig minigame in Sandhollow fits the Jurassic theme perfectly.
- **Contests** (performance shows with special moves), **the Great Marsh** (a safari-style zone with cameras), a **bike shop**, a **department store** with power items, **move restoration**, **eggs and breeding** (shiny eggs visible before hatching), releasing from boxes.
- **Reset NPC** that respawns legendaries you missed, so nothing is lost for good.
- Trainers with tuned teams; a harder rebalanced difficulty.

## What to take into Critter Clash (added to docs/FEATURES.md priorities)
1. A **fossil dig minigame** (Sandhollow and Ember Canyon cliffs): tap to chip rock without collapsing the wall; rewards fossils, amber, evolution items.
2. **Critterdex habitat tab** (where, time of day, rarity).
3. **Side quest log** with NPC quests and optional bosses; a **Reset NPC** so missed legendaries can return.
4. **Challenge modes** at new game: Normal, Hard, One-life (faint = release), Randomizer.
5. **Hall of Fame** screen after the Champion.
6. **Speed-up key** for walking and text, multiple save slots.
7. A villain plot rooted in one past event (done: the amber age + the first Fuse Engine).

## Walking and dialogue (classic feel, now in the game)
- **Walk sheets:** 4 rows (down, left, right, up) x 4 frames; frames 0 and 2 are the same standing pose, 1 and 3 are the two footsteps. One tile step shows the footstep then the standing pose, and the foot alternates every tile (world.gd `step_parity`).
- **Turn in place:** a quick tap turns you without moving; holding past ~0.09 s starts walking.
- **Wall bump:** walking into something marches on the spot with a soft bump sound every ~0.4 s.
- **Running** (Running Boots, Shift or auto-run) doubles the speed with the same frames.
- **Dialogue:** coloured nameplate tab above the box, portrait at the left, typewriter text that pauses after . ! ? and briefly after , ; :, long lines split into pages of about three lines, a bouncing ▼ while it waits, a soft click when you go on, text speed in Options.
- Overworld walkers for townspeople come from scarloxy's CC BY 4.0 pack (credited in CREDITS.txt).
