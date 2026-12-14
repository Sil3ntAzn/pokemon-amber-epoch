# Gemini design ideas (2026-12-12)

Gemini was asked what makes two fan projects compelling *as systems*: creature fusion (variety and discovery) and competitive ranked play (team building and a ladder). It then gave 10 original ideas for Critter Clash. These are ideas only and nothing is built. Its code sketches used made-up node names (CritterActor, MoveExecutor and so on), so each idea still has to be mapped onto `battle_sim.gd`, `adventure.gd` and the JSON data. The rule stands: no creatures, names, art or exact mechanics copied from either source.

## Kindle Isles: could go in now
1. **Aspect Attunement:** at a sanctum shrine, a bench critter lends the lead a secondary type tint (shader), one passive and a changed signature move. This gives fusion-style discovery with no new sprites. Data: `aspects.json` `{id, type_overlay, tint, passive, sig_mod}`.
2. **Dojo Move-Splicing:** a move shape (dash, beam, burst) plus an element catalyst makes a custom cooldown move. For example, lunge plus a fire catalyst gives a lunge that leaves a burning trail. Data: `splices.json` `{core, catalyst, cooldown_mult, spawn_hazard}`.
3. **Tag-In Bursts:** swapping in a critter triggers a 1.5 s entry effect by type. Wind clears hazards, Steel auto-guards for 0.5 s, Fire knocks back. This makes the bench feel like a squad. Data: `entry_bursts.json`.
4. **Warden Blueprints:** beating a Warden unlocks a Dojo card explaining their team's win condition, plus a rematch against their squad.
5. **AI behaviour sliders per critter:** Spacing (rush, mid or kite), Guard bias (greedy or cautious) and Energy use (save for the signature or spend on cooldowns). These feed the auto-pilot.

## Later: Battle Tower / ranked
6. **Ghost League:** an asynchronous ladder where you upload your team and fight others' teams run by the AI, with an Elo rating. It needs a server, so it's outside the free offline scope unless the user decides otherwise.
7. **Tower Draft and Rental runs:** a 7-match tower where you borrow a squad or draft from packs of 3, using the match timer and Sudden Death.
8. **Seasonal mutator rulesets:** rotating rules such as faster cooldowns, double vents, one type only, or no relics, checked by a team validator.
9. **Post-match stats:** damage dealt, perfect parries, hazard damage, signatures cast and time survived, shown per critter.

## Later: future regions
10. **Drifted variants:** rare wild critters with a biome-given second type, a palette shader and one off-type move.

**Claude's note:** 3, 4 and 9 fit the existing code best. The sim already emits brace, hazard and damage events, and a Dojo already exists. 1 and 2 are bigger design changes and need the user's go-ahead.
