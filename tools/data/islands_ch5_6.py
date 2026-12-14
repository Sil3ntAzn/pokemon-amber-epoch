
# ================================================================ CHAPTER 5: WYRMREST (new; fits between Story chapters 4 and 5)
# Dune Landing ferry -> Wyrm Landing -> Wyrmrest (w_arrive: Odessa, dragons circling, a fallen forced Drakeling)
# -> Route 8 Wyrm Peaks (climb, poacher grunts) -> the Nest: poachers + Rowan without his band (w_nest, tag battle)
# -> Relic Hall: Odessa (w_odessa_pre/post, Wyrm Badge) -> the ice-breaker north to Rimeholt (w_next).
# This file is exec'd by make_islands.py (it shares its helpers and tables).

DLG["w_arrive"] = lines(
    ("narrator", "Wyrmrest is a village of black stone built into the side of a mountain. Dragons circle the peaks above it, far too many, and far too low."),
    ("narrator", "In the square, an old woman in a teal coat kneels beside a Drakeling. Its scales are gold. It's shaking."),
    ("odessa", "Don't crowd it. ...This one fell out of the sky an hour ago. Gold-banded. Forced. It tried to fly home and its own heart wouldn't let it."),
    ("odessa", "Odessa. Warden of Wyrmrest, curator of the Relic Hall, and this morning, apparently, a nurse."),
    ("odessa", "Poachers have been on the peaks for a week, catching wild dragons and banding them for the Accord. The whole flock is panicking."),
    ("rowan", "(running up the path) They're Talon. I saw their camp from the boat. Up by the old nesting cliffs."),
    ("odessa", "You're Solenne's boy. ...The dragons won't trust anyone whose critter wears an Accord band. Does yours?"),
    ("rowan", "(he unclips the last gold band from Stormwing's neck and drops it in the dust) Not any more."),
    ("odessa", "Good. My hall is closed until the flock is safe. If you want a badge, earn it on the peaks first. Route 8 starts at the east gate."),
)
DLG["w_nest"] = lines(
    ("narrator", "The nesting cliffs. Nets are strung between the rocks. Dragons are caged in gold-wired crates, and two Talon poachers are fitting bands to a screaming Skyserpent."),
    ("talon_grunt", "More kids? The boss said kids would come. The boss said to make them go away."),
    ("rowan", "Stormwing. ...Hey. It's just us now. No band. You don't have to listen to me. But I'd like it if you did."),
    ("narrator", "Stormwing looks at him for a long moment. Then it rises, crackling, and lands at his side."),
    ("rowan", "...Okay. Okay! {player}, with me. Two on two."),
)
DLG["w_nest_post"] = lines(
    ("talon_grunt", "Forget the crates! Forget the bonus! RUN!"),
    ("narrator", "You open the crates one by one. The dragons pour into the sky. The Skyserpent stays a moment and touches its nose to Rowan's hand, then follows them."),
    ("rowan", "It didn't flinch. It didn't flinch at me."),
    ("odessa", "(climbing up behind you, cane first) No. It didn't. Well done, both of you."),
    ("odessa", "Come down to the Relic Hall when you're ready. I owe you a battle, and I always pay my debts."),
)
DLG["w_odessa_pre"] = lines(
    ("odessa", "My hall holds the bones of every dragon that ever ruled these skies. I've studied them for forty years."),
    ("odessa", "And still the living ones teach me more in an afternoon. Show me what yours have taught you."),
)
DLG["w_odessa_post"] = lines(
    ("odessa", "Hah! Splendid. A real dragon-tamer's patience. The Wyrm Badge is yours."),
    ("odessa", "Old Wyrmrest wisdom: the three fossil beasts weren't monsters. They were keepers. They held the Crown's weather steady, until the first trainers sang them to sleep."),
    ("odessa", "If the Accord wakes them with machines instead of songs... I don't want to see what they'll keep then."),
)
DLG["w_next"] = lines(
    ("odessa", "Rimeholt's bay is frozen shut. My ice-breaker, the Old Wyrm, sails from the harbour at the foot of the village. Tell the captain I sent you."),
    ("rowan", "(at the door) The Glacier Skull's under that ice. It's the last one. I'm going ahead."),
    ("rowan", "...{player}. Thanks. For the peaks. Keep up."),
)

m = Map("wyrm_landing", "Wyrm Landing", 20, 14, "b", music="music_town", bg={"default": "route_path"})
m.rect(0, 12, 20, 2, "~").rect(8, 0, 4, 12, "=").rect(4, 9, 12, 3, "k")
m.obj("rock", 3, 3).obj("rock", 15, 2).obj("crate", 5, 8)
m.sign(12, 3, "Wyrm Landing. North: Wyrmrest. Please don't feed the dragons.")
m.link([(9, 0), (10, 0)], "wyrmrest", [(15, 26), (16, 26)], "up")
m.npc("wyrm_ferry", "npc_sunny", 11, 10, "left", "wyrm_ferry_talk")
SCRIPTS["wyrm_ferry_talk"] = [say("ferry", "I'll take you back to Sandhollow whenever you like. ...After that dragon stops looking at me."),
                              {"cmd": "warp", "map": "dune_landing", "pos": [10, 9], "facing": "up"}]

m = Map("wyrmrest", "Wyrmrest", 34, 28, "b", music="music_town", bg={"default": "town_square"})
m.border("R", gaps={(15, 27), (16, 27), (33, 10), (33, 11)})
m.rect(15, 5, 2, 22, "=").rect(3, 17, 28, 2, "=").rect(17, 10, 17, 2, "=").rect(3, 9, 12, 2, "=")
m.rect(1, 1, 6, 6, "R").rect(27, 1, 6, 6, "R").rect(1, 20, 4, 6, "R").rect(29, 21, 4, 5, "R")
m.rect(22, 22, 6, 4, "~").rect(24, 20, 2, 2, "k")
m.obj("relic_hall", 12, 4, 8, 3, door=[16, 6])    # the Relic Hall
m.obj("heal_lodge", 5, 12, 6, 3, door=[7, 14], interact={"script": "lodge_heal"})
m.obj("outfitter", 22, 13, 5, 3, door=[24, 15])
m.obj("house", 6, 21, 5, 2, door=[8, 22])
m.obj("house", 18, 21, 5, 2, door=[20, 22])
m.obj("market_stall", 11, 13)
m.sign(17, 25, "Wyrmrest. Where the dragons come home.")
m.sign(18, 7, "The Relic Hall. Warden: Curator Odessa.")
m.sign(30, 12, "East: Route 8, the Wyrm Peaks.")
m.sign(26, 19, "The harbour. Ice-breaker 'Old Wyrm' sails north.")
m.link([(15, 27), (16, 27)], "wyrm_landing", [(9, 1), (10, 1)], "down")
m.link([(33, 10), (33, 11)], "route8", [(1, 36), (1, 37)], "right")
m.warp(16, 6, script="relic_hall_door")
m.warp(7, 14, script="lodge_heal_door")
m.warp(24, 15, script="wyrm_mart_door")
m.warp(8, 22, script="wyrm_house_a")
m.warp(20, 22, script="wyrm_house_b")
m.npc("odessa_town", "odessa", 16, 13, "down", unless="w_arrived")
m.npc("rowan_wyrm", "rowan", 18, 13, "left", unless="w_arrived")
m.npc("w_captain", "npc_tide", 26, 20, "down", "w_captain_talk")
m.npc("w_keeper", "villager", 12, 19, "up", "w_keeper_talk")
m.npc("w_kid", "npc_kid", 27, 17, "left", "w_kid_talk", wander=2)
m.trigger(14, 20, 4, 1, "w_arrive_go", unless="w_arrived")
SCRIPTS["w_arrive_go"] = [scene("w_arrive"), flag("w_arrived"), {"cmd": "hide", "npc": "odessa_town"}, {"cmd": "hide", "npc": "rowan_wyrm"}, {"cmd": "save"}]
SCRIPTS["relic_hall_door"] = [if_flag("w_nest_done", [{"cmd": "warp", "map": "relic_hall", "pos": [7, 16], "facing": "up"}],
                                      [say("narrator", "A note on the door, in very neat handwriting: 'Closed. On the peaks. Mind the dragons. - O.'")])]
SCRIPTS["wyrm_mart_door"] = [say("merchant", "Dragon Scales? Sold out. Everything else, though!"), {"cmd": "shop"}]
SCRIPTS["wyrm_house_a"] = [scene("wyrm_house_a")]
DLG["wyrm_house_a"] = lines(("villager", "Every child in Wyrmrest gets a dragon egg to watch over. Not to keep. Just to watch. Mine hatched when I was nine. It still visits."))
SCRIPTS["wyrm_house_b"] = [if_flag("w_nest_done", [scene("wyrm_house_b_after")], [scene("wyrm_house_b")])]
DLG["wyrm_house_b"] = lines(("villager", "The flock flies so low the roof tiles rattle. They're looking for the missing ones. They'll keep looking."))
DLG["wyrm_house_b_after"] = lines(("villager", "The flock's back up high where it belongs. Listen. That's them singing."))
SCRIPTS["w_keeper_talk"] = [scene("w_keeper")]
DLG["w_keeper"] = lines(("villager", "Odessa catalogued every bone in the Relic Hall herself. She says the fossil beasts' skeletons were never found. Not stolen. Never found. As if they're still sleeping somewhere."))
SCRIPTS["w_kid_talk"] = [scene("w_kid")]
DLG["w_kid"] = lines(("kid", "Drakelings evolve if you're patient! Grandpa says patient. I say BORING. But they're cool when they do."))
SCRIPTS["w_captain_talk"] = [if_flag("badge6",
    [scene("w_captain_go"), {"cmd": "warp", "map": "rime_landing", "pos": [10, 9], "facing": "up"}],
    [scene("w_captain_wait")])]
DLG["w_captain_wait"] = lines(("sailor", "The Old Wyrm only sails for people Odessa vouches for. And Odessa only vouches for people she's battled."))
DLG["w_captain_go"] = lines(("sailor", "Odessa's word is good enough for me. North to Rimeholt! Hold on, the ice bites."),
                            ("narrator", "The Old Wyrm grinds north through the pack ice. The air turns bitter. Ahead, ruined arenas ring a frozen bay."))

m = Map("route8", "Route 8 · Wyrm Peaks", 40, 40, "b", enc="route8", bg={"default": "route_path"})
m.border("R", gaps={(0, 36), (0, 37)})
m.rect(1, 35, 14, 3, "=").rect(13, 26, 2, 10, "=").rect(13, 25, 16, 2, "=").rect(27, 14, 2, 12, "=").rect(8, 13, 21, 2, "=").rect(8, 3, 2, 11, "=")
m.rect(8, 2, 24, 2, "=")
m.rect(2, 2, 5, 9, "R").rect(17, 28, 8, 6, "R").rect(30, 28, 9, 11, "R").rect(31, 5, 8, 7, "R")
for (x, y, w, h) in [(3, 25, 8, 8), (17, 17, 8, 6), (31, 17, 7, 9), (12, 5, 12, 6)]:
    m.rect(x, y, w, h, "g")
m.rect(22, 34, 2, 1, "O").rect(15, 34, 9, 2, "=")
m.sign(4, 34, "Route 8 · Wyrm Peaks. Nesting cliffs at the top. Keep your voice down.")
m.link([(0, 36), (0, 37)], "wyrmrest", [(32, 10), (32, 11)], "left")
m.warp(22, 34, "wyrm_cave", [8, 12], "up").warp(23, 34, "wyrm_cave", [9, 12], "up")
m.trainer("r8_climber", "Climber Ash", "npc_camper", 13, 30, "up", [["talonyx", 37], ["pterion", 38]], 1200,
          "I climb for the view. I battle for the snacks.", "No snacks for me today.", sight=4)
m.trainer("r8_tamer", "Dragon Tamer Vey", "npc_blaze", 20, 25, "left", [["drakeling", 37], ["blazejaw", 38], ["drakorix", 38]], 1300,
          "A dragon doesn't obey. It agrees. Let's see if yours agree with you.",
          "Mine agreed to lose. Generous of them.", sight=5)
m.trainer("r8_grunt_a", "Talon Poacher", "talon_grunt", 27, 20, "down", [["drakeling*", 37], ["raptling", 37]], 1200,
          lines(("talon_grunt", "Poaching? No. Relocating. Forcibly. For money.")),
          lines(("talon_grunt", "The boss is up at the cliffs. He'll stop you. Probably.")), sight=4, forced=True)
m.trainer("r8_grunt_b", "Talon Poacher", "talon_grunt", 14, 13, "right", [["voltwyrm*", 38], ["velocirend", 37]], 1250,
          lines(("talon_grunt", "These dragons are worth a fortune banded! Unbanded, they just bite!")),
          lines(("talon_grunt", "...Ow. That one bit me too.")), sight=5, forced=True)
m.trainer("r8_birder", "Bird Keeper Lark", "lass", 9, 6, "down", [["hexowl", 37], ["zephrix", 38], ["pterion", 37]], 1150,
          "The dragons scared all my birds into the clouds. Battle me while I wait for them!",
          "There's one coming back! ...No, that's a dragon. Never mind.", sight=4)
m.npc("rowan_peaks", "rowan", 21, 3, "left", **{"if": "w_arrived", "unless": "w_nest_done"})
m.npc("poacher_boss", "talon_grunt", 26, 2, "left", unless="w_nest_done")
m.obj("crate", 28, 2, hide_flag="w_nest_done").obj("crate", 29, 2, hide_flag="w_nest_done").obj("crate", 30, 2, hide_flag="w_nest_done")
m.trigger(19, 2, 1, 2, "w_nest_go", cond="w_arrived", unless="w_nest_done")
SCRIPTS["w_nest_go"] = [
    scene("w_nest"), battle("poachers_w", "talon", lose_ok=True),
    won([scene("w_nest_post"), flag("w_nest_done"), {"cmd": "hide", "npc": "poacher_boss"}, {"cmd": "hide", "npc": "rowan_peaks"},
         {"cmd": "hide_self"}, {"cmd": "heal"}, {"cmd": "save"}],
        [scene("w_nest_retry")]),
]
DLG["w_nest_retry"] = lines(("rowan", "Stormwing's still with me. That's what counts. Heal up, we go again."))
TRAINERS["poachers_w"] = {"name": "Talon Poachers", "sprite": "talon_grunt", "doubles": True, "forced": True,
                          "partner": {"name": "{rival}", "team": [["stormhawk", 38], ["rival_starter", 39]]},
                          "team": [["skyserpent*", 39], ["drakeling*", 38], ["voltwyrm*", 39], ["blazejaw*", 38]],
                          "arena_kind": "talon", "money": 3000}
ENC["route8"] = {
    "max_wild": 4, "grass_chance": 0.12, "roam_tiles": ["basalt", "path"],
    "grass": [wild("drakeling", 35, 38, 20), wild("talonyx", 35, 38, 15), wild("pterion", 36, 39, 15), wild("hexowl", 35, 38, 10, "night"),
              wild("rockram", 35, 37, 15), wild("velocirend", 37, 39, 8, "night"), wild("drakorix", 37, 39, 5), wild("zephrix", 37, 39, 5)],
    "roam": [wild("pteryl", 34, 37, 40), wild("rockram", 35, 37, 30)],
}

m = Map("wyrm_cave", "Dragon's Hollow", 20, 14, "X", music="music_route", outdoor=False, enc="wyrm_cave", bg={"default": "lair_pyrrhosk"})
m.rect(1, 1, 18, 12, "v").rect(5, 4, 3, 2, "X").rect(12, 7, 3, 3, "X").rect(8, 13, 2, 1, "v")
m.link([(8, 13), (9, 13)], "route8", [(22, 35), (23, 35)], "down")
m.obj("crate", 16, 2, interact={"script": "dragon_scale_pickup"}, hide_flag="got_dragon_scale")
SCRIPTS["dragon_scale_pickup"] = [say("narrator", "Tucked in a nest of shed scales: an Obsidian Claw, sharp as glass."), {"cmd": "give", "item": "obsidian_claw"},
                                  flag("got_dragon_scale"), {"cmd": "hide_self"}]
ENC["wyrm_cave"] = {"max_wild": 0, "cave_chance": 0.09, "grass_chance": 0.0,
                    "cave": [wild("drakeling", 36, 39, 30), wild("blazejaw", 37, 40, 15), wild("gravelgolem", 36, 39, 30), wild("skyserpent", 40, 42, 3)],
                    "grass": [wild("drakeling", 36, 39, 1)]}

m = Map("relic_hall", "Relic Hall", 16, 18, "p", music="music_town", outdoor=False, bg={"default": "sanctum_sky"})
m.border("R").rect(1, 1, 14, 1, "R")
for (x, y) in [(2, 4), (13, 4), (2, 9), (13, 9)]:
    m.obj("rock", x, y)
m.obj("sign", 5, 2, interact={"text": "A skeleton of a long-necked dragon, bigger than a house. The label: 'Ancestral Wyrm. Donated by the Wyrmrest flock, who were done with it.'"})
m.rect(7, 17, 2, 1, "m")
m.link([(7, 17), (8, 17)], "wyrmrest", [(16, 7), (16, 7)], "down")
m.npc("odessa_gym", "odessa", 7, 2, "down", "odessa_talk")
m.trainer("rh_scholar", "Scholar Ilse", "npc_mystic", 4, 12, "right", [["drakeling", 39], ["cosmind", 39]], 1300,
          "Bones, books and battles. In that order. Usually.", "I'll be in the archive. Sulking.", sight=3)
m.trainer("rh_tamer", "Dragon Tamer Bren", "npc_blaze", 11, 7, "left", [["blazejaw", 39], ["voltwyrm", 40]], 1350,
          "Odessa says I'm her most stubborn student. Let's see who's more stubborn!",
          "You. It's you.", sight=3)
SCRIPTS["odessa_talk"] = [if_flag("badge6", [scene("odessa_after")], [
    scene("w_odessa_pre"), battle("odessa", "warden"),
    won([scene("w_odessa_post"), {"cmd": "badge", "name": "Wyrm Badge"}, flag("badge6"), {"cmd": "give", "item": "obsidian_claw"},
         scene("w_next"), flag("ch5w_done"), {"cmd": "heal"}, {"cmd": "save"}], [scene("odessa_lost")])])]
DLG["odessa_lost"] = lines(("odessa", "Patience. Rest them, and come back when the wind is kinder."))
DLG["odessa_after"] = lines(("odessa", "The flock sings at night again. I keep notes, of course. Forty years of notes, and I've never heard them this happy."))
TRAINERS["odessa"] = {"name": "Warden Odessa", "sprite": "odessa", "portrait": "odessa",
                      "team": [["drakeling", 38], ["blazejaw", 38], ["voltwyrm", 39], ["skyserpent", 39], ["drakorix", 40]],
                      "arena": "sanctum_sky", "arena_kind": "warden", "money": 4000, "styles": [[0.6, "fight"], [0.3, "balanced"]]}

# ================================================================ CHAPTER 6: RIMEHOLT (Story mode chapter 5, c5_*)
# Rime Landing -> Route 9 Frostbound Shore -> Rimeholt (c5_arrive_adv: every Warden waits, Odessa included)
# -> Rowan's fair fight by the bay (c5_rowan_pre/post) -> Tide Hall: Juno (c5_juno_pre/post, Tide Badge)
# -> that night: the Three Strikes (c5_strikes) -> the glacier drill: Vesper -> c5_dawn
# -> the bay: Thalassyr (c5_thalassyr_pre, all_alive, c5_end) -> the message: Accord roof in Voltspire (c5_rooftop) -> The Crown.

DLG["c5_arrive_adv"] = lines(
    ("narrator", "Rimeholt is freezing over. The ruins of the first Circuit ring the frozen bay, each arena facing the cloud-wrapped peak."),
    ("juno", "Every Warden is here. Ezra, Bram, Lys, Tobi, Mika, even Odessa came down from her mountain. The ice has been singing for a week, and they came to see if you're ready for whatever it's singing about. So did I."),
)

m = Map("rime_landing", "Rime Landing", 20, 14, "n", music="music_town", weather="snow", bg={"default": "frozen"})
m.rect(0, 12, 20, 2, "i").rect(8, 0, 4, 12, "=").rect(4, 9, 12, 3, "k")
m.trees("pine", [(2, 2), (15, 3), (3, 6)])
m.sign(12, 3, "Rime Landing. North: Route 9 and Rimeholt.")
m.link([(9, 0), (10, 0)], "route9", [(9, 36), (10, 36)], "up")
m.npc("rime_captain", "npc_tide", 11, 10, "left", "rime_captain_talk")
SCRIPTS["rime_captain_talk"] = [say("sailor", "Back to Wyrmrest? The Old Wyrm's always ready."), {"cmd": "warp", "map": "wyrmrest", "pos": [24, 19], "facing": "down"}]

m = Map("route9", "Route 9 · Frostbound Shore", 22, 38, "n", enc="route9", weather="snow", bg={"default": "frozen"})
m.border("I", gaps={(9, 37), (10, 37), (10, 0), (11, 0)})
m.rect(9, 28, 2, 9, "=").rect(4, 26, 12, 2, "=").rect(4, 14, 2, 12, "=").rect(4, 12, 14, 2, "=").rect(16, 2, 2, 10, "=").rect(10, 1, 8, 2, "=")
m.rect(12, 29, 8, 6, "G").rect(1, 29, 7, 5, "G").rect(7, 15, 8, 9, "G").rect(1, 2, 8, 8, "G").rect(17, 16, 4, 8, "i")
m.trees("pine", [(14, 4), (2, 22), (19, 25), (11, 9), (7, 34)])
m.sign(11, 35, "Route 9 · Frostbound Shore. North: Rimeholt. The ice is thin. Stay on the trail.")
m.link([(9, 37), (10, 37)], "rime_landing", [(9, 1), (10, 1)], "down")
m.link([(10, 0), (11, 0)], "rimeholt", [(15, 28), (16, 28)], "up")
m.trainer("r9_skier", "Skier Nils", "npc_blaze", 6, 26, "right", [["rimerix", 42], ["shellguard", 41]], 1400,
          "Skiing is just falling with style! So is battling!", "I fell. Without style.", sight=4)
m.trainer("r9_diver", "Ice Diver Kaia", "npc_tide", 5, 18, "right", [["maristelle", 43], ["leviawave", 42]], 1450,
          "The water under the ice is warm! Ish. Warm-ish. Battle?", "Brr. Back in I go.", sight=4)
m.trainer("r9_hiker", "Hiker Tor", "npc_camper", 13, 12, "down", [["titanshell", 43], ["gravelgolem", 42], ["coralord", 42]], 1500,
          "The ice has been singing all week. Makes my teeth ache. Battle me so I stop hearing it!",
          "Still singing. Oh well.", sight=4)
m.trainer("r9_grunt", "Team Talon Grunt", "talon_grunt", 16, 4, "left", [["velocirend*", 43], ["rimerix*", 42]], 1400,
          lines(("talon_grunt", "The drill crew needs peace and quiet! Go away!")),
          lines(("talon_grunt", "Fine. You'll hear the drill soon enough.")), sight=4, forced=True)
ENC["route9"] = {
    "max_wild": 4, "grass_chance": 0.13, "roam_tiles": ["snow", "path"],
    "grass": [wild("rimerix", 40, 43, 20), wild("shellguard", 40, 42, 15), wild("maristelle", 41, 43, 5), wild("coralord", 40, 43, 15),
              wild("leviawave", 42, 44, 5), wild("hexowl", 40, 43, 15, "night"), wild("titanshell", 42, 44, 5)],
    "roam": [wild("puddlefin", 38, 41, 40), wild("rimerix", 40, 42, 20)],
    "water": [dict(wild("tidecaller", 40, 43, 40), rod=2), dict(wild("leviawave", 42, 45, 15), rod=3), dict(wild("megalomaw", 44, 46, 3), rod=3)],
    "fish_miss": 0.2,
}

m = Map("rimeholt", "Rimeholt", 36, 30, "n", music="music_town", weather="snow", bg={"default": "frozen"})
m.border("I", gaps={(15, 29), (16, 29), (35, 5), (35, 6)})
m.rect(15, 6, 2, 23, "=").rect(3, 18, 30, 2, "=").rect(17, 5, 19, 2, "=")
m.rect(1, 21, 12, 7, "i").rect(22, 21, 12, 7, "i")       # the frozen bay
m.rect(2, 8, 4, 4, "Z").rect(28, 9, 4, 3, "Z").rect(6, 24, 3, 2, "Z").rect(27, 24, 3, 2, "Z")   # ruined arenas
m.obj("tide_hall", 12, 4, 8, 3, door=[16, 6])   # Tide Hall
m.obj("heal_lodge", 6, 13, 6, 3, door=[8, 15], interact={"script": "lodge_heal"})
m.obj("outfitter", 22, 12, 5, 3, door=[24, 14])
m.obj("house", 23, 8, 5, 2, door=[25, 9])
m.sign(18, 27, "Rimeholt. The first Circuit was fought here.")
m.sign(22, 4, "Tide Hall. Warden: Swimmer Juno.")
m.sign(33, 4, "East: the glacier. Talon drill site. KEEP OUT.")
m.link([(15, 29), (16, 29)], "route9", [(10, 1), (11, 1)], "down")
m.warp(35, 5, script="glacier_gate").warp(35, 6, script="glacier_gate")
m.warp(16, 6, script="tide_hall_door")
m.warp(8, 15, script="lodge_heal_door")
m.warp(24, 14, script="rime_mart_door")
m.warp(25, 9, script="rime_house")
m.rect(14, 20, 4, 8, "=")
for (nid, spr, x, y, fc) in [("w_ezra", "ezra", 5, 17, "right"), ("w_bram", "bram", 10, 17, "down"), ("w_lys", "lys", 20, 17, "down"),
                             ("w_tobi", "tobi", 25, 17, "down"), ("w_mika", "mika", 29, 17, "left"), ("w_odessa", "odessa", 30, 20, "up")]:
    m.npc(nid, spr, x, y, fc, nid + "_talk", unless="ch6_done")
SCRIPTS["w_ezra_talk"] = [say("ezra", "Remember the meadow? You were so nervous. Look at you now. ...Still a bit nervous. That's fine. Me too.")]
SCRIPTS["w_bram_talk"] = [say("bram", "Pyrrhosk's been grumpy all week. Can feel the ice from inside the mountain, I reckon.")]
SCRIPTS["w_lys_talk"] = [say("lys", "The ice sings in a minor key. Something under it is very frightened.")]
SCRIPTS["w_tobi_talk"] = [say("tobi", "My scanners say the glacier's being drilled. My gut says the drill is the smallest problem.")]
SCRIPTS["w_mika_talk"] = [say("mika", "I brought blankets for the critters. And soup. Juno says nobody fights on an empty stomach.")]
SCRIPTS["w_odessa_talk"] = [say("odessa", "The Glacier Skull. The last keeper. If they take it, Solenne has her key. We can't let that happen, can we?")]
m.npc("juno_town", "juno", 16, 15, "down", unless="c6_arrived")
m.npc("rowan_rime", "rowan", 16, 21, "up", **{"if": "c6_arrived", "unless": "c6_rowan_done"})
m.trigger(14, 24, 4, 1, "c6_arrive_go", unless="c6_arrived")
m.trigger(14, 23, 4, 1, "c6_rowan_go", cond="c6_arrived", unless="c6_rowan_done")
m.trigger(14, 20, 4, 1, "c6_bay_gate", cond="ch6_vesper_done", unless="ch6_done")
SCRIPTS["c6_bay_gate"] = [{"cmd": "warp", "map": "rime_bay", "pos": [10, 14], "facing": "up"}]
SCRIPTS["c6_arrive_go"] = [scene("c5_arrive_adv"), flag("c6_arrived"), {"cmd": "hide", "npc": "juno_town"}, {"cmd": "show", "npc": "rowan_rime"}, {"cmd": "save"}]
SCRIPTS["c6_rowan_go"] = [
    scene("c5_rowan_pre"), battle("rowan_c6_adv", "rival", lose_ok=True), scene("c5_rowan_post"),
    flag("c6_rowan_done"), {"cmd": "hide", "npc": "rowan_rime"}, {"cmd": "heal"}, {"cmd": "save"},
]
TRAINERS["rowan_c6_adv"] = {"name": "{rival}", "sprite": "rowan", "portrait": "rowan", "title": "Your rival",
                            "team": [["stormhawk", 43], ["leviawave", 43], ["voltwyrm", 44], ["titanshell", 43], ["rival_starter", 45]],
                            "arena_kind": "rival", "money": 4200, "arena": "frozen"}
SCRIPTS["rime_mart_door"] = [say("merchant", "Rimeholt Provisions. Warm tonics, hot charms. Well, warm-ish."), {"cmd": "shop"}]
SCRIPTS["rime_house"] = [if_flag("ch6_done", [say("villager", "The bay's thawing. My grandmother says she can hear Thalassyr humming under the water. She's very pleased about it.")],
                                 [say("villager", "The first Circuit's trainers sang Thalassyr to sleep under this bay. Now it's awake, and the songs are gone.")])]
SCRIPTS["tide_hall_door"] = [if_flag("c6_arrived", [{"cmd": "warp", "map": "tide_hall", "pos": [7, 16], "facing": "up"}],
                                     [say("narrator", "The hall is cold and empty. Everyone seems to be down by the bay.")])]

m = Map("tide_hall", "Tide Hall", 16, 18, "i", music="music_town", outdoor=False, bg={"default": "sanctum_tide"})
m.border("I").rect(1, 1, 14, 1, "I")
m.rect(1, 5, 4, 3, "~").rect(11, 9, 4, 3, "~").rect(4, 13, 3, 2, "~")
m.rect(7, 17, 2, 1, "m")
m.link([(7, 17), (8, 17)], "rimeholt", [(16, 7), (16, 7)], "down")
m.npc("juno_gym", "juno", 7, 2, "down", "juno_talk")
m.trainer("th_swimmer", "Swimmer Oda", "npc_tide", 7, 11, "left", [["maristelle", 44], ["tidecaller", 43]], 1500,
          "Juno makes us swim the bay every morning. Even now. ESPECIALLY now.", "Brr. Worth it.", sight=3)
m.trainer("th_singer", "Choir Singer Ren", "npc_mystic", 9, 6, "left", [["cosmind", 44], ["seermoth", 44], ["psypup", 43]], 1550,
          "Juno says a battle is a song. Let's harmonise!", "Off-key. Mine, not yours.", sight=3)
SCRIPTS["juno_talk"] = [if_flag("badge7", [say("juno", "Breathe with them. Like the old songs said.")], [
    if_flag("c6_rowan_done", [
        scene("c5_juno_pre"), battle("juno", "warden"),
        won([scene("c5_juno_post_adv"), {"cmd": "badge", "name": "Tide Badge"}, flag("badge7"), {"cmd": "heal"},
             scene("c5_strikes"), {"cmd": "warp", "map": "glacier", "pos": [2, 11], "facing": "right"}], [scene("juno_lost")])],
        [say("juno", "Your friend is waiting for you down by the bay. Go and talk to him first. Some things can't wait for badges.")])])]
DLG["c5_juno_post_adv"] = lines(("juno", "There it is. A real chorus. The Tide Badge is yours. That's seven. Only Rook's Summit Hall is left."),
                              ("juno", "Now listen... the ice is singing back."))
DLG["juno_lost"] = lines(("juno", "You fought apart. Rest, and come back as a chorus."))
TRAINERS["juno"] = {"name": "Warden Juno", "sprite": "juno", "portrait": "juno",
                    "team": [["tidecaller", 42], ["coralord", 42], ["seermoth", 43], ["shellguard", 42], ["maristelle", 43], ["leviawave", 44]],
                    "arena": "sanctum_tide", "arena_kind": "warden", "money": 4500, "styles": [[0.4, "guard"], [0.4, "balanced"]]}
SCRIPTS["glacier_gate"] = [if_flag("badge7", [{"cmd": "warp", "map": "glacier", "pos": [2, 11], "facing": "right"}],
                                   [say("narrator", "A Talon fence blocks the glacier path. Grunts on the other side. You'll need a reason to be out there."), {"cmd": "push", "dir": "left"}])]

m = Map("glacier", "The Glacier", 30, 20, "n", music="music_route", weather="snow", bg={"default": "frozen"}, enc="glacier")
m.border("I", gaps={(0, 11), (0, 12)})
m.rect(1, 11, 26, 2, "=").rect(18, 4, 2, 8, "=")
m.rect(4, 2, 10, 7, "G").rect(5, 14, 14, 4, "G").rect(22, 14, 6, 4, "i")
m.obj("drill_rig", 22, 3, 3, 2, hide_flag="ch6_done")
m.link([(0, 11), (0, 12)], "rimeholt", [(34, 5), (34, 6)], "left")
m.trainer("gl_grunt_a", "Team Talon Grunt", "talon_grunt", 10, 10, "down", [["velocirend*", 45], ["titanshell*", 45]], 1500,
          lines(("talon_grunt", "Drill site! Authorised personnel only! Are you authorised? No? BATTLE!")),
          lines(("talon_grunt", "Unauthorised and undefeated. Great.")), sight=4, forced=True)
m.trainer("gl_grunt_b", "Team Talon Grunt", "talon_grunt", 15, 13, "up", [["leviawave*", 45], ["cosmind", 45]], 1500,
          lines(("talon_grunt", "The Commander said nobody gets near the drill. I'm nobody. I mean, I'm the guard!")),
          lines(("talon_grunt", "...I'm nobody again.")), sight=4, forced=True)
m.npc("vesper_gl", "vesper", 21, 6, "down", unless="ch6_vesper_done")
m.trigger(18, 8, 2, 1, "c6_vesper_go", unless="ch6_vesper_done")
SCRIPTS["c6_vesper_go"] = [
    battle("vesper_c5_adv", "talon", lose_ok=True), scene("c5_dawn"), flag("ch6_vesper_done"), {"cmd": "hide", "npc": "vesper_gl"},
    {"cmd": "heal"}, {"cmd": "save"}, {"cmd": "warp", "map": "rime_bay", "pos": [10, 14], "facing": "up"},
]
TRAINERS["vesper_c5_adv"] = {"name": "Commander Vesper", "sprite": "vesper", "portrait": "vesper", "title": "Team Talon Commander", "boss": True,
                             "team": [["voltwyrm*", 47], ["phantomask", 46], ["titanshell", 46], ["cosmind", 47], ["leviawave", 48]],
                             "forced": True, "arena_kind": "talon", "money": 5000, "arena": "frozen",
                             "intro": "Vesper doesn't even look up from the depth gauge. 'You're early. It doesn't matter.'"}
ENC["glacier"] = {"max_wild": 0, "grass_chance": 0.12,
                  "grass": [wild("rimerix", 43, 46, 40), wild("maristelle", 44, 46, 15), wild("titanshell", 44, 46, 15)]}

m = Map("rime_bay", "Rimeholt Bay", 22, 18, "i", music="music_route", weather="snow", bg={"default": "frozen"})
m.border("I", gaps={(10, 17), (11, 17)})
m.rect(8, 11, 6, 7, "n").rect(2, 2, 18, 8, "~")
m.link([(10, 17), (11, 17)], "rimeholt", [(16, 19), (16, 19)], "down")
m.npc("juno_bay", "juno", 8, 12, "up", unless="ch6_done")
m.npc("rowan_bay", "rowan", 13, 12, "up", unless="ch6_done")
m.trigger(9, 13, 4, 1, "c6_bay_go", unless="ch6_done")
SCRIPTS["c6_bay_go"] = [
    scene("c5_thalassyr_pre"), battle("thalassyr_adv", "primal", lose_ok=True),
    won([scene("c5_end"), {"cmd": "give_critter", "id": "thalassyr", "level": 48}, flag("ch6_done"),
         {"cmd": "hide", "npc": "juno_bay"}, {"cmd": "hide", "npc": "rowan_bay"}, {"cmd": "heal"}, {"cmd": "save"},
         scene("c6_message"), {"cmd": "warp", "map": "accord_roof", "pos": [9, 13], "facing": "up"}],
        [scene("c6_bay_retry")]),
]
DLG["c6_bay_retry"] = lines(("juno", "Someone fell. It needs all of you, all the way through. Heal, breathe, and again."))
DLG["c6_message"] = lines(("narrator", "Your phone buzzes. A message with no sender, and a ticket for the morning airship to Voltspire."),
                          ("rowan", "...That's her handwriting. Don't go alone. ...You're going alone, aren't you. Fine. Call me after."))
TRAINERS["thalassyr_adv"] = {"name": "Thalassyr", "sprite": "", "team": [["thalassyr", 50]], "encounter": "thalassyr",
                             "boss_hp": 2.6, "boss_atk": 0.4, "arena": "frozen", "arena_kind": "primal", "money": 0,
                             "intro": "The ice breaks. Thalassyr rises! Keep every critter standing.",
                             "tips": ["If any of your critters faints, the battle is lost.", "Swap hurt critters out early."]}

m = Map("accord_roof", "Accord Tower · Roof", 20, 16, "M", music="music_route", weather="storm", bg={"default": "talon_summit"})
m.border("N", gaps={(9, 15), (10, 15)}).rect(1, 1, 18, 2, "N")
m.obj("machine", 3, 4, 3, 1).obj("machine", 14, 4, 3, 1)
m.npc("hale_roof", "hale", 9, 5, "down", unless="c6_roof_done")
m.trigger(7, 8, 6, 1, "c6_roof_go", unless="c6_roof_done")
m.warp(9, 15, script="roof_down").warp(10, 15, script="roof_down")
SCRIPTS["roof_down"] = [{"cmd": "warp", "map": "voltspire", "pos": [19, 7], "facing": "down"}]
SCRIPTS["c6_roof_go"] = [scene("c5_rooftop"), flag("c6_roof_done"), {"cmd": "hide", "npc": "hale_roof"}, scene("c6_next"), {"cmd": "save"}]
DLG["c6_next"] = lines(
    ("professor", "(over the radio) You're alive. Good. Every Warden is heading for the Crown. So is half of Team Talon."),
    ("professor", "There's one way up: the old pilgrims' road from Crown Landing. The Voltspire ferry will take you. Rowan's already aboard."),
)
