# Reference notes: Poke2D Arena (poke2darena.com)

Looked at 2026-12-11 by playing a Quick Battle (3v3 training) and inspecting the page.
These notes are for **inspiration only**: it is an unofficial fan game that uses
Pokémon characters and community-ripped sprites. Copy none of its files, sprites,
names or code (project rule; see `CLAUDE.md`).

## What it is
- Real-time, top-down arena. You steer one critter (WASD + mouse aim), the rest of a team of 3 wait.
- Move bar at the bottom: Space = Dash (on some critters Protect), left click, right click, Q, E = Ultimate (charges as you hit: "ULT +20" pop-up).
- Each move has its own cooldown, range, radius, projectile speed, kind (`melee` / `projectile`), all in one JSON table bundled in the JS.
- When your critter faints, a capsule-throw animation plays and the next one comes in where the last one stood.
- Top corners: portrait, name, type tags, segmented HP bar; the player's side also shows team portraits and HP. The last move used shows as a banner under the enemy panel ("WATERFALL!").

## How it's made (tech)
- Phaser 3 bundled with Vite (one `index-*.js`, ~MBs).
- **Low-res render, scaled up:** the game canvas is 650x490 and drawn at 1040x784 with CSS `image-rendering: pixelated` (1.6x). A second full-size canvas sits on top for crisp UI/text. HUD widgets are small canvases with `crisp-edges`.
- Fonts: Press Start 2P and Silkscreen (both free pixel fonts, OFL).
- Camera follows your critter; the arena is bigger than the screen.
- **Arena = one painted image** (`stages/volcanic_rect/arena.png`, 1586x992): floor, lava cracks, walls and rocks are all baked in. Only a few props are separate.

## Critter sprites and animation
- Sprites use the **PMD SpriteCollab sheet format**: one PNG per animation per species (`Walk-Anim`, `Idle-Anim`, `Attack-Anim`, `Charge-Anim`, `Shoot-Anim`, `Hurt-Anim`, `Faint-Anim`, `Strike-Anim`, `SpAttack-Anim`...).
  - Each sheet has **8 rows, one per direction**: Down, DownRight, Right, UpRight, Up, UpLeft, Left, DownLeft. Columns are the frames.
  - Small frames: 32x32 to 72x72 px. A creature is ~24-40 px tall on screen before the 1.6x scale.
- A generated table (`movementClips.generated.js`, 281 KB) gives each species, per animation: frame width, height, frame count, **per-frame durations in 1/60 s ticks** (e.g. walk `[6,8,6,8]`, hurt `[2,8]`, attack `[4,2,4,2,2,...]`), and an anchor point (feet position).
  - Uneven durations do the work: a long first idle frame (40 ticks) then quick ones, or a fast wind-up and a held hit frame.
  - Missing animations fall back to another (Shoot reuses Charge, Pain reuses Hurt).
- The character turns to face the aim/move direction by picking the row; no mirroring needed.
- Animations seen in play: walk cycle while moving, a charge pose with a "CHARGING" tag, a short hurt flinch with a white flash, a faint, and an attack pose timed with the effect.

## Effects (VFX)
- Tiny strip sheets, **16 px tall**: e.g. `electric_hit_burst.png` 64x16 (4 frames), `flamethrower_stream_sheet.png` 256x16 (16 frames), capture capsule 96x16 (6 frames), plus a separate flash sheet.
- One hit burst per type (fire, water, electric, grass, ice, psychic, ghost, dragon, flying, fighting...), plus ~120 move-specific sheets and status sheets (paralysis zap, burn sparks, "stat down" tag).
- Some effects are built in code from those pieces: the capsule animation is a scripted timeline (closed -> rotate -> squash on landing -> open -> 8-way ring burst).
- Floating text: damage numbers, "ULT +20", move-name banner.

## Ideas worth borrowing for Critter Clash (in our own art)
1. **Render at low res and scale with nearest-neighbour.** Matches our pixel look and hides small art flaws. Godot: set the viewport to a small base size with `stretch/mode=viewport` or `canvas_items` and nearest filtering.
2. **Per-frame durations** in our animation manifest instead of one fps per clip. A held contact frame and a quick wind-up make hits feel much stronger, with the same number of frames.
3. **Directional rows.** We currently have side-facing poses. Down/side/up (mirrored for left) would make overworld battles read better; 4-5 directions is enough.
4. **Fallback chain** for missing clips (attack -> charge -> idle), so a critter without all poses still works. This fits our unfinished pose frames.
5. **Small type hit-burst sheets** (one per type, 4-6 frames) cover most moves cheaply; add special sheets only for signature moves.
6. **Scripted capture-charm animation** (throw arc, squash, wobble, ring burst) from 2-3 frames plus code, instead of drawing every frame.
7. Move-name banner and floating numbers are cheap and make the real-time fight easy to follow.

Not worth copying: the painted single-image arena (we battle on the real overworld map), and its control scheme (our critters fight by themselves).

---

# Target look: "PB Ranked" tournament video (user's goal)

The user said **"in the end I want it to be this"**: youtube.com/watch?v=6pX3VmjQv04 (PB Ranked Season 1 Championship, a ~4.6 h stream of AI-vs-AI battles in a Poke2D-Arena-style game, with chat betting). Watched samples at about 0:30, 1:40, 3:05 and 4:18 h. Same rule: copy the feel, not the creatures, names or art.

## Battle and mechanics
- **1v1 on screen, team of 3 behind it.** Critters move and fight on their own (AI-driven); trainers don't fight.
- **Trainers stand on the field**, one at each side edge, as small sprites. When a critter faints the trainer calls out ("Go, Metagross!" speech bubble) and throws a capsule in an arc; the next critter pops out where it lands.
- Moves are real-time: melee dashes, projectiles, beams (a long laser line with a glowing impact spot), area rings, terrain moves (a wall of rock slabs that pushes across the arena), stat moves.
- Trainer **commands appear as speech bubbles** next to the trainer and a move banner in the top corner under that side's HP panel ("FLASH CANNON!", "ROCK SLIDE!", "SKY UPPERCUT!").
- **Transform mid-battle** (their "Mega"): a full-screen title in big rainbow letters, a dust/light ring around the critter, a caption "X evolved!", the critter's name changes in the HUD. We could do this for our evolutions or a Kindle "Flare" form.
- **CLASH!**: when two melee moves meet, both show "CLASH!" in big yellow outlined letters, plus "MISS".
- Match timer at the top centre (1-2 min matches), then the next match.

## Effects
- **Big floating damage numbers** (e.g. "475") above the target, with "SUPER EFFECTIVE!" in a coloured outlined banner and "X FAINTED!" across the screen.
- Hit = expanding concentric rings (blue/white) + screen-space sparks; the type icon flashes over the target when a type effect lands (green DNA-style badge for a status).
- Beams draw as a line with a soft glow, plus a burst at the end.
- Dust clouds and debris particles for heavy moves; camera stays fixed on the arena (no follow cam, unlike Poke2D's player mode).
- Status shown as small tags in the HP panel (e.g. "SPA+2", "ATK+1", "SPD+2").

## Arena
- **One fixed screen per arena**, top-down at about 3/4 view, the whole fight visible without scrolling.
- Seen: dark crystal cave (purple/blue glowing crystals on the walls, cracked stone floor), dirt pitch with a centre circle and wooden crates as obstacles, sandy island with palm trees and water around it, snowy/ice field. Arena changes per match.
- Decor at the edges only; the middle stays open. A few obstacles (crates, rocks) that moves can hit.
- Soft vignette/lighting; floor art is detailed but low contrast so critters and effects pop.

## HUD
- Top-left / top-right panels: portrait, NAME in bold italic caps, type tags, % HP number, long HP bar, stat-change tags, and the trainer's name + team pips (3 capsules) under it.
- Bottom bar (stream overlay, not game): bracket, betting, leaderboard. Not needed for our game.

## Do we need Unity for this? No.
Everything here is plain 2D: sprite-sheet animation, tweens (squash, arcs, shakes), particles, additive glow, big outlined text, a fixed camera. The reference game itself runs in a web browser (Phaser). Godot 4 does all of it with what we already use: `AnimatedSprite2D`/`SpriteFrames`, `Tween`, `GPUParticles2D`/`CPUParticles2D`, `Line2D` for beams, shaders for flash/glow, `Label` with outline for the callouts. Unity would mean rewriting the project for no gain here. The real work is **art** (directional, multi-frame critter sprites, hit-effect sheets and painted arenas) and **feel** (timing, hit-stop, screen shake), not the engine.

## What it means for Critter Clash
Our battles already fight on their own in real time, 1v1, with switches. Closest gaps:
1. Trainers visible at the edge of the battle, calling moves in speech bubbles; capsule-throw on switch-in.
2. Big damage numbers, SUPER EFFECTIVE / FAINTED banners, move-name banner per side, CLASH.
3. Ring/spark hit effects per type, beam effect, dust for heavy moves, hit flash + small screen shake + 2-3 frame hit-stop.
4. Evolution-in-battle moment (title card + ring) as a set piece.
5. Battle arenas: the user's current design battles on the overworld map. The video uses dedicated fixed arenas. **Ask the user** whether to switch to an arena screen (one per area: cave, beach, pitch, snow) or keep overworld battles with these effects.

---

# Sprite design notes from a sprite archive (pokemondb.net/sprites), inspiration only
Looked at the archive's per-generation sprite grids (2026-12-11). Nothing is copied; these are general design rules the classic sprites follow, used for our original critters:
1. **Readable silhouette at tiny size.** Each species reads at ~40-64 px from its outline alone: one big shape (head, shell, wings) plus one or two spiky or round accents.
2. **3-4 main colours plus one accent.** The accent marks the signature feature (a flame tip, a gem, a flower). Our `twist` field is that feature.
3. **One feature carries through every stage.** The stage-1 hook grows up with it (our starters: eggshell -> crest -> obsidian crown; freckles -> glowing -> aurora; bud -> flower -> blooming tree).
4. **Evolution = bigger, more angular, more detail**: stage 1 is round and cute, stage 2 is a gangly "teen", stage 3 adds horns/wings/armour and a stronger stance.
5. **Front three-quarter view plus a back view** for every species; the newer games add full animation. Ours: down / side / up facings (left = mirrored side), per the video.
6. **Shiny = a palette swap** of the same sprite, readable at a glance (we do this already).
7. **Type shows in colour and material**: fire = warm reds with glowing tips, water = blues with fins/freckles, grass = greens with leaves/flowers, rock = grey stone plates, etc. Our second types also show in the design (Megalomaw's fossil plates = Rock).

---

# PB Ranked (pbranked.com), hands-on solo Battle Tower run (2026-12-11), inspiration only
Played floor 1 of a Free run (solo, no multiplayer) with the user signed in. Nothing copied; these are presentation and system notes for our original game.

**Flow:** Battle Tower = draft 3 fighters (pick 1 of 3, three rounds), climb floors; each battle starts healed; after a win pick a reward (swap in a beaten foe's fighter, a new move or a run boon); every 5th floor a boss. Before each floor: order the lead, pick who Mega Evolves (once per battle), give one held item.
**VS screen:** diagonal split, red (you) / blue (foe) with a lime slash, framed trainer portraits, your team as round icons vs the foe's balls, then a big **3 · 2 · 1** countdown over it.
**HUD:** slanted top panels (round portrait, NAME, type tags, big HP %, HP bar with a red drain trail, thin energy bar), party balls + trainer name below, slanted corner banners with the last move per side, timer pill "3:42 left". Bottom: 4 move cards (type circle, name, effectiveness tag, power, key 1-4; a called card lights lime; after use it dims and refills as its cooldown), party slots (Z X C) with HP bars, a rainbow-bordered **MEGA EVOLVE** button (M), GUARD (Shift) and AUTO.
**Effects are BIG** (2-3x the fighter): a fire burst is a layered five-point flame star with a white core; dark moves are a black spiky star with a red rim plus a pixel smoke cloud; electric = a storm cloud forms over the target, then the bolt drops, then yellow lightning wraps the target; beams leave a long scorch streak on the floor; two beams meeting make a burst with white radial streaks (clash).
**Floor keeps the history:** scorch stars, beam scars, dust clouds and rock debris stay on the arena for a while.
**Text:** damage numbers in a chunky pixel font; "SUPER EFFECTIVE!", "NOT VERY EFFECTIVE", "IS PARALYZED!" in yellow italic stacked over the target; status tag (PAR) added to the HUD panel; trainers shout the move name as plain text beside them.
**Units:** a tiny HP bar floats over a fighter; dashes have speed-line streaks; fainted party slot greys out.

---

# PB Ranked: arena size, animation and effects (from the Season 1 stream's preview frames, 2026-12-12)
- **Arena fills the screen, fixed camera.** The whole field is visible at all times. Fighters are small: about 1/9-1/10 of the screen height (~75-80 px at 720p), with lots of open floor around them. Trainers stand at the side edges, smaller still.
- **Arenas:** a soccer-pitch style field (centre circle, halfway line, goal boxes) in many themes (sand with boulders, snow, wood floor, dark cave), with a few obstacles (rocks) in the open. Edges carry decor.
- **Effects are 2-3x the fighter:** explosion stars, energy balls, beams with long scorch streaks. Scorch marks and dust stay on the floor.
- **Knockout impact frame:** on a big finishing hit the screen cuts to white with black radial speed lines and black silhouettes of attacker and target, frozen for a moment, then "X FAINTED!" across the field.
- **Shrinking field:** late in some matches the playable area closes in (dark border, smaller box in the middle).
- **Text:** huge damage numbers, "CLASH!" in yellow, "NOT VERY EFFECTIVE" / "SUPER EFFECTIVE!" stacked over the target, move banners in the top corners, "X WINS!" on a slanted ribbon.
What we took (our own art and code): fixed full-arena camera, critter size ~1/9 of the screen, the knockout impact frame with a punch-in. Shrinking field added for special battles (Strata Tower, Champion, Council, Story finale). Not yet: the "X WINS!" ribbon.


---

# PB Ranked Season 1 Championship — American Stream (`youtube.com/watch?v=__A593CQgQg`, studied 2026-12-13)
Sampled 90 storyboard frames across the 4.5-hour championship stream (`docs/art_tests/ref_pb_stream/`). Key arenas, animations, and moves incorporated into **Pokémon: Amber Epoch**:
- **Environmental Arenas:** Meadow Clearing, Tropical Sandy Island (`island_beach`), Dirt Pitch Stadium with crowd & corner boulders (`stadium_dirt`), Emerald League Turf (`turf_stadium`), Amber-Tech Steel Gym (`tech_gym`), Spear Pillar / Amber Chain Summit with chained Legendary monoliths (`amber_pillar`), and Glacial Ice Rink (`ice_rink`) — now auto-selected per overworld map/biome in `adv_battle.gd`.
- **Battlefield & Dramatic Presentation:** Giant comic `K.O.!` stamp over fainted fighters, `"[TRAINER]'S LAST POKÉMON!"` golden banner, Mega Evolution spotlight dim + radiant ring + hovering rainbow Keystone orb, visible floor entry hazards (`spikes`, `toxic_spikes`, `stealth_rock`), and curving emerald drain-heal streams (`drain_punch`, `giga_drain`).
- **Moves Added from Stream:** `psychic_fangs`, `poison_fang`, `mystical_fire`, `seed_bomb`, `crabhammer`, `icy_wind`, `ingrain`, `dig`, `toxic_spikes`, `stealth_rock`, `spikes` (bringing `combat.json` to **319 moves**).
