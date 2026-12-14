# Critter Clash: Art and Mechanics Guide

Critter Clash is a free, non-commercial fan project inspired by monster-battling games. It is not affiliated with or endorsed by Nintendo, Game Freak, Creatures Inc. or The Pokémon Company.

This guide uses other games in the genre for **style and system inspiration only**. Every creature, move name, ability name and piece of art in Critter Clash is original. Never put another game's name or creature names in a ComfyUI prompt.

## Core: real-time pixel battles

The top priority. Battles are real time, with no turns and no grid. Critters act on their own:

- **Move**: close in on a target, keep their preferred range, circle it and reposition.
- **Dodge**: a visible sidestep or roll (dodge frames plus brief invulnerability) away from incoming shots and lunges. The chance comes from type and speed.
- **Guard**: a visible guard pose with a shield flash that blocks or cuts a hit the critter sees coming. A guard meter drains under sustained pressure, and an empty meter causes a guard break (a short stun).
- **Clash**: two melee strikes released at the same moment, or two projectiles that meet, collide. The result is a clash spark, knockback on both and a short freeze-frame (hit-stop).
- **Own attacks**: every critter has a basic attack plus a signature move, each with wind-up, release, impact and an effect.

## Art direction

- 3/4 top-down pixel art on a ~16 px grid, drawn at an integer scale.
- Outlines are a dark shade of the object's own color, not pure black. Shade with 3-4 tone, hue-shifted ramps: shadows cooler and bluer, highlights warmer. Shade in clusters, with no dithering noise.
- Every creature and prop gets a soft contact shadow.
- Each biome has a tight palette (snow: blue/white; spooky: purple monochrome; farm: warm greens and yellows) plus small scattered props.
- Ambient effects: falling snow or ash, glow pools around lights, a vignette in spooky areas, gently swaying plants.
- Battles: the backdrop is drawn in perspective with parallax layers (sky, far, mid, near) and strong mood lighting. Each critter stands on an oval floor shadow. Cards show HP and energy bars, tier and a type badge.
- Move effects use particle auras: electric arcs, flame licks, water spray, leaf swirls, psychic rings, shadow smoke.
- Sprite targets: critters 40-64 px tall. Frames: idle (2 keyframes plus procedural breathing), attack (wind-up, strike, follow-through), hit, dodge, guard, faint. Optional rare palette variants (the golden form already uses one).
- Arenas: one per biome (meadow, ember canyon, haunted swamp, frozen ruins, storm city, desert palace), each with an ambient particle layer.

## Moves and abilities (all names original)

- Each critter has a **basic attack** (from its type) and a **signature move**. A move has a category (physical, special or status), power, range, wind-up, cooldown and energy cost. Energy fills over time and when the critter is hit. Fast moves (short wind-up) effectively strike first.
- **Status conditions**, shown as icons over the critter:
  - Burn: damage over time and lower Attack.
  - Shock: slower attacks and a small chance to stall.
  - Sleep: can't act until hit or about 2 s pass.
  - Poison: damage over time that stacks.
  - Root: can't move.
  - Daze: attacks may hit a random target.
  - Fear: briefly runs away.
- **Stat stages**: temporary ± Attack, Defense and Speed, shown with arrow popups.
- **Weather and terrain** per arena:
  - Sun boosts Fire.
  - Rain boosts Water and weakens Fire.
  - Storm boosts Electric.
  - Sandstorm boosts Rock and chips the other types.
  - Fog boosts Ghost dodging.
- **Passive traits**, one per critter. These are the shop and battle abilities in `critters.json`, plus genre staples for the critters that have none: lower enemy Attack on entry, contact damage back to attackers, heal when hit by its own type, a boost at low HP, set the weather at battle start.
- **Guard stance**: see Core above.

All of this lives as data in JSON (`game/data/*.json`). See PORTING.md.

## Real-time catching (built; numbers in `game/data/capture.json`)

Catching happens inside the live wild battle, not in a menu.

1. **Throw.** Press **T** or click *Throw Charm*. The charm arcs from your trainer to the wild critter in real time. The critter can dodge it with its normal dodge chance. That chance drops to almost zero while it's Asleep, Rooted or Shocked, or below 25% HP. A dodged charm is lost.
2. **Struggle.** A hit locks a glowing tether ring around the critter. It struggles through up to 3 shakes, about 0.7 s each. The battle goes on around it, but it can't act or be hurt. If it breaks free, it gets a brief invulnerability and +1 Speed.
3. **Timing bonus.** During each shake a white ring shrinks onto the tether. Press **Space** (or the button) as it lines up for Nice ×1.1, Great ×1.2 or Perfect ×1.35. This is optional.
4. **Formula.** chance = 1.6 × species catch rate × (1 − 0.75 × HP share) × status bonus × charm bonus × timing bonus × (1 + 0.02 × lead critter's Bond level), capped at 97%. Status bonuses: Sleep 1.8, Root 1.7, Shock 1.4, Burn and Poison 1.25. Each shake passes with chance^(1/3). Once you hold a charm, rough odds (low, fair, good, great) show above the wild critter's HP bar.
5. **Hold Back.** A Trainer Call that stops your team from knocking out a wild critter: its HP can't drop below 1. It turns on automatically against species you haven't caught (an option), and switches off when you run out of charms, so a fight can't stall.
6. **Fleeing.** Below 20% HP a wild critter may run for the arena edge. Root and Sleep stop it.
7. **Charms:** Tether (basic), Bramble (Rooted or Grass), Hush (sleeping), Swift (first 10 s), Lure (night or caves), Crown (best, rare).
8. **Primals:** they can only be tethered after their calm phase. They need 3 charm hits (`capture.json` → `primal`) and have lower odds. Planned with Chapter 1.
9. **Shinies:** a sparkle burst when tethered and a chime when caught.
10. **After a catch:** a "NEW Critterdex entry" card appears and the critter joins your team, or the box if the team is full. XP is split among the critters that fought.

## Battle controls (built)

- 3 critters start; the rest wait on the bench and come in when one faints. Team order sets who starts (Team menu → Move up).
- **Trainer Calls**, each on its own cooldown: **F** Focus (everyone targets one enemy), **G** Guard up, **B** Fall back, **I** Use item (Berry Tonic heals your weakest critter), **S** Switch (swaps your most hurt critter for your healthiest bench critter).
- Wild battles only: **H** Hold Back, **T** Throw Charm, **Space** timing press, **C** change charm, **R** Run.

## Types (built)

There are 18 standard types and the standard chart, in `game/data/types.json`: 2×, ½× and 0× multipliers, with dual types multiplying, and a ×1.5 same-type bonus. Each move has its own type. Critters with a second type can learn a coverage move of that type and use it when it hits harder. Weather: Harsh sun boosts Fire and weakens Water, Rain does the opposite, Thunderstorm boosts Electric, Sandstorm chips everything except Rock, Ground and Steel, Snow chips everything except Ice, and Fog boosts Ghost and Dark dodging.

## Battle arenas by place and kind (built; `game/world/arenas.json`)

- The backdrop comes from the map's `battle_bg` and the terrain tile the fight starts on (tall grass, town edge...).
- A kind layer goes on top: wild = open terrain and a "A wild … appeared!" intro; trainer and rival = the same terrain plus a worn ring and the trainer at the edge; Warden = the Warden's built arena with banners, crowd and Warden music; Primal = a lair backdrop with boss music.
- Outdoor backdrops get a day, evening or night tint from the in-game clock (1 real second = 1 in-game minute).

## Battle format (built; `game/data/progression.json`)

- **Singles by default:** 1v1, one active critter per side. When one faints, its trainer sends in the next with a charm throw and a pop-out ("NAME IS UP!"). Wild battles are always 1v1.
- **Doubles:** 2v2 for specific fights only. Mark a trainer with `"doubles": true` in `world/trainers.json`. The sim supports any number of active critters per side.
- **Party:** up to 6 critters; more go to the box. Party order sets who leads. During battle: Switch (pick who comes in; a red recall beam, then a charm throw), Guard up, Fall back, Use item, and Hold Back in wild battles.
- **XP:** each defeated enemy gives XP to every non-fainted party critter: knockout 100%, others that fought 75%, those that sat it out 50%, boxed critters 0. The shares are in `progression.json`.
- The old 7v7 arena fights exist only in the optional Circuit Exhibition extra.

## Battle styles (built; `game/data/combat.json` → `styles`)

Hotkeys 1–5 (or the bottom bar) switch the style of your active critter at any time, with a 2 s cooldown. Styles are weights on the AI's choices:

| Style | Attacks | Dodge | Guard | Distance | Notes |
|---|---|---|---|---|---|
| Fight | much more often | ½ | ⅓ | closes in | strongest moves first |
| Dodge | less often | ×2.2 | less | normal | each dodge costs a little energy |
| Guard | less often | less | ×2.6, blocks 85% | holds ground | guard meter refills faster but still breaks |
| Balanced | default | ×1 | ×1 | normal | |
| Keep Away | slightly less | ×1.25 | less | 1.5× range, backs off | prefers ranged moves |

- Each critter has a preferred style from its nature (`critters.json` → `style`). Fighting more than 10 s in it gives extra Bond.
- AI trainers use their critters' preferred styles. Wardens switch at set HP points (`trainers.json` → `styles`; Ezra goes Guard at 60% HP, then Fight at 30%).
- Headless test, mirror matches at Lv20 vs Balanced: Fight 52%, Keep Away 46%, Balanced 45%, Dodge 42%, Guard 33% (the rest are draws).
- The active style shows as a pill on the HUD, and changing it plays a short pose plus the style name.

## Battle presentation (built for the slice)

The layout follows the PB Ranked 6v6 video reference, using our own art, fonts and icons.

- **On location:** the fight happens on the overworld map where it started (route, lab, town), drawn at the same 3/4 pixel angle and zoomed in. Small rooms shrink the battle area to the room's floor, and the trainers stand at its left and right edges in their overworld sprites.
- **HUD, top-left (you) and top-right (opponent):**
  - a square portrait of the active critter
  - its NAME in bold caps with its level (gold if shiny)
  - type pills, a style pill, and status and stat-change pills
  - a long HP bar (green, then yellow, then red) with the HP numbers
  - 6 party-charm icons, dimmed when fainted
  - the trainer's name in team color
- **Top center:** a match timer pill.
- **Callouts:** move-name speech bubbles by each trainer.
- **Combat text:** "SUPER EFFECTIVE!", damage numbers, "MISS", and comic hit words (BONK!, WHAM!, POW!...).
- **Center banners:** "NAME FAINTED!", "NAME IS UP!", phase changes, "Caught …!".
- **Signature moves** fire a full-arena beam (white-hot core, colored glow, particles along it) plus screen shake.
- **Battle scars** (scorch, splats, craters) stay on the ground until the battle ends.
- **Status overlays** are drawn on top of any sprite: Burn = flickering flames and a red tint, Shock = sparks, Sleep = drifting Zz, Poison = purple tint and bubbles, Root = vines at the feet, Daze = circling stars and a wobble, Fear = trembling and sweat drops, stat changes = a colored aura.
- **Not built yet:** destructible props (knocked-over desks, flying debris), boulders that stay as obstacles, Warden halls and Primal lairs as their own maps. These are in the ROADMAP.

## Animation standard

Every critter, trainer and NPC gets a full set listed in `art/critters/manifest.json` (frames, fps, loop). The battle view picks animations from sim state: moving → walk, dash → dash, dodge, guard, windup → attack, hurt → hit, faint, and so on.

| Animation | Frames | Now |
|---|---|---|
| Idle | 4 | 2 keyframes (base + breathing) + procedural breathing |
| Walk/run, 4 directions | 4–6 | procedural hop (side view, mirrored); frames planned |
| Dash | 2–3 | procedural stretch |
| Dodge | 3–4 | 1 keyframe + after-images |
| Guard / guard break | 2 / 3 | 1 keyframe + shield overlay / hit frame + wobble |
| Physical and special attack | 4–6 | 3 keyframes (wind-up, strike, follow-through) + squash |
| Signature | 6–8 | attack keyframes + full-arena beam effect |
| Hit | 2 | 1 keyframe + white flash + knockback |
| Faint | 4–6 | 1 keyframe + fade and tilt |
| Clash, victory, happy | 2–4 | planned |
| Send-in and recall | — | charm arc + pop-out scale / red recall beam |
| Evolution | — | silhouette flicker + element flash (evolution scene) |
| Status overlays | — | procedural layers, work for every sprite, shiny or fusion |

Keyframes come from the ComfyUI pipeline (`tools/make-critters.py`, MiniMax H3 edits of the base sprite). Anything without frames yet falls back to procedural squash, stretch, bob, tint and particles, so nothing is ever static. Trainers and NPCs currently have front, back and side sprites with a procedural walk lean. Their walk cycles, battle stance, command, throw and victory poses are next in the art queue.

## Choosing who comes out (built)

- **After a faint:** the battle drops to a near-freeze and the party picker opens. It shows the 6 party slots in the HUD style: portrait, NAME, level, HP bar, type pills, any status carried from earlier in the fight, and a matchup tag against the opponent's current critter (green STRONG, grey EVEN, red WEAK). Fainted critters are greyed out and the active one is marked IN BATTLE. Pick one to see "NAME FAINTED!", then the send-in throw and "NAME IS UP!".
- **Wild battles:** the picker also offers *Run away*.
- **Doubles:** one pick per fainted slot.
- **Everyone fainted:** you black out back to Aunt Wren's.
- **Timer:** optional; Options → "Party picker auto-picks after 30 s" (off by default).
- **Switching any time:** Switch (S) opens the same picker while the battle runs at 20% speed, so it isn't a free pause. Pick or Cancel. The outgoing critter is recalled with a red beam while the new one is thrown in (about 0.7 s). The newcomer can be hit while landing, but raises its Guard for 0.6 s as it lands, so switching into a predicted attack works. There's a 6 s cooldown between voluntary switches. The outgoing critter keeps its HP and status; stat changes reset. You can't switch while Rooted or tethered, and the picker says why. In doubles you first choose which active critter to swap.
- **The classic "switch?" moment:** when you knock out a trainer's critter, the trainer reveals the next one for 2.5 s ("EZRA IS ABOUT TO SEND OUT VOLTMOUSE! [S] SWITCH?"). Pressing S then switches even if your switch is on cooldown.
- **AI trainers** pick replacements type-aware: they counter your current critter and prefer healthier ones. Every 4 s they may switch out of a bad matchup: route trainers 25%, Wardens 60% (`switch_iq`).
- **XP:** any critter that was out at any point counts as having "fought" (75%).
- Numbers: `capture.json` → `party` (reveal_time, landing_guard), `calls.switch.cooldown`; `progression.json` → `pick_timeout`.
