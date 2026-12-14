
# ================================================================ CHAPTER 7: THE CROWN (Story mode finale, f_*)
# Voltspire ferry (after the rooftop) -> Crown Landing -> Route 10 Pilgrims' Road -> Crown Village (Rook's hall is shut: he's
# holding the summit gate) -> Summit Path: Flint & Marla (f_arrive, f_fm_quit), Vesper (f_vesper_pre/post)
# -> The Crown: Hale (f_hale_pre/post), Aurelith (f_ending, Sovereign Charm) -> back to the village.
# ================================================================ CHAPTER 8: THE LEAGUE (new)
# Rook (Summit Badge, badge8) -> Route 11 -> Basalt Caverns (Victory Road; Rowan's last battle) -> Circuit Council (4)
# -> Champion Aurora -> Hall of Fame -> f_epilogue_adv -> postgame.
# This file is exec'd by make_islands.py (it shares its helpers and tables).

SPEAKERS["rook"] = {"name": "Warden Rook", "portrait": "", "sprite": "npc_blaze", "color": "#c8c8d8"}

SCRIPTS["volt_ferry_talk"] = [if_flag("c6_roof_done",
    [scene("volt_ferry_crown"), {"cmd": "warp", "map": "crown_landing", "pos": [10, 9], "facing": "up"}],
    [if_flag("ch3_done",
             [scene("volt_ferry_go"), {"cmd": "warp", "map": "dune_landing", "pos": [10, 9], "facing": "up"}],
             [scene("volt_ferry_wait")])])]
DLG["volt_ferry_crown"] = lines(
    ("ferry", "The Crown? Nobody's sailed there since I was a boy. ...Get in. If the whole world's ending, I'd like to be useful."),
    ("rowan", "(already sitting in the bow) Took you long enough. What did she say?"),
    ("rowan", "...Yeah. That sounds like her. Let's go and say no to her together."),
    ("narrator", "The ferry heads for the centre of the ring of islands, where a single peak climbs into a sky that can't decide what it is."),
)

DLG["crown_arrive"] = lines(
    ("narrator", "Crown Landing. Sun, then sleet, then sun again, every few breaths. Wild critters huddle under every rock."),
    ("rowan", "The pilgrims' road goes up through the village. Mum's at the top. ...I'll be right behind you. I promise."),
)

m = Map("crown_landing", "Crown Landing", 20, 14, "b", music="music_route", weather="storm", bg={"default": "route_path"})
m.rect(0, 12, 20, 2, "~").rect(8, 0, 4, 12, "=").rect(4, 9, 12, 3, "k")
m.obj("rock", 3, 3).obj("rock", 15, 4)
m.sign(12, 3, "Crown Landing. The Pilgrims' Road climbs north to Crown Village.")
m.link([(9, 0), (10, 0)], "route10", [(9, 46), (10, 46)], "up")
m.npc("crown_ferry", "npc_sunny", 11, 10, "left", "crown_ferry_talk")
m.trigger(8, 8, 4, 1, "crown_arrive_go", unless="crown_arrived")
SCRIPTS["crown_arrive_go"] = [scene("crown_arrive"), flag("crown_arrived"), {"cmd": "save"}]
SCRIPTS["crown_ferry_talk"] = [say("ferry", "Back to Voltspire? Say the word."), {"cmd": "warp", "map": "voltspire", "pos": [6, 26], "facing": "down"}]

m = Map("route10", "Route 10 · Pilgrims' Road", 26, 48, ".", enc="route10", weather="storm", bg={"tallgrass": "route_grass", "default": "route_path"})
m.border("R", gaps={(9, 47), (10, 47), (12, 0), (13, 0)})
m.rect(9, 38, 2, 9, "=").rect(9, 36, 12, 2, "=").rect(19, 26, 2, 10, "=").rect(5, 24, 16, 2, "=").rect(5, 12, 2, 12, "=").rect(5, 10, 16, 2, "=")
m.rect(19, 1, 2, 9, "=").rect(12, 1, 8, 2, "=")
m.rect(2, 38, 6, 7, '"').rect(13, 39, 9, 6, '"').rect(9, 27, 9, 8, '"').rect(10, 13, 10, 9, '"').rect(1, 2, 9, 6, '"').rect(22, 12, 3, 12, "R")
m.trees("pine", [(2, 30), (22, 30), (2, 16), (22, 4), (8, 4)])
m.obj("rock", 15, 30).obj("rock", 3, 26)
m.sign(11, 45, "Route 10 · Pilgrims' Road. North: Crown Village. The first trainers walked this way.")
m.link([(9, 47), (10, 47)], "crown_landing", [(9, 1), (10, 1)], "down")
m.link([(12, 0), (13, 0)], "crown_village", [(15, 30), (16, 30)], "up")
m.trainer("r10_veteran", "Veteran Hask", "npc_camper", 12, 36, "left", [["triceragrove", 49], ["titanshell", 50]], 1700,
          "I walked this road forty years ago and lost at the top. Let's see how far you get.",
          "Further than me. Go on.", sight=5)
m.trainer("r10_pilgrim", "Pilgrim Sela", "npc_mystic", 19, 30, "left", [["cosmind", 50], ["lumiwisp", 49], ["hexowl", 49]], 1700,
          "Every pilgrim battles on the way up. It's tradition. Also, I'm bored.",
          "Tradition upheld. Boredom cured.", sight=4)
m.trainer("r10_grunt_a", "Team Talon Grunt", "talon_grunt", 6, 20, "right", [["velocirend*", 50], ["infernix*", 49]], 1700,
          lines(("talon_grunt", "The Director's orders: nobody goes up! ...Please go home. I want to go home too.")),
          lines(("talon_grunt", "My golden's shaking. Is that... normal?")), sight=4, forced=True)
m.trainer("r10_ace", "Ace Trainer Corin", "npc_blaze", 14, 10, "down", [["vulpheron", 50], ["megalomaw", 50], ["pterion", 49]], 1900,
          "Ace Trainers don't wait out storms. We battle through them!",
          "...Fine. I'll wait out the storm.", sight=4)
m.trainer("r10_grunt_b", "Team Talon Grunt", "talon_grunt", 19, 4, "down", [["skyserpent*", 50], ["phantomask*", 50]], 1750,
          lines(("talon_grunt", "Last line of defence before the village! Well, second to last. Third? Battle!")),
          lines(("talon_grunt", "I'm going to go and sit in the village. Quietly.")), sight=4, forced=True)
ENC["route10"] = {
    "max_wild": 4, "grass_chance": 0.12, "roam_tiles": ["grass", "grass2", "path"],
    "grass": [wild("pterion", 47, 50, 15), wild("lumiwisp", 47, 50, 12), wild("bloomstag", 47, 49, 15), wild("hexowl", 47, 50, 10, "night"),
              wild("thunderox", 47, 50, 15), wild("glimrix", 48, 50, 5), wild("velocirend", 48, 50, 10, "night"), wild("verdalune", 49, 51, 3)],
    "roam": [wild("pterion", 46, 49, 30), wild("bloomstag", 46, 49, 30, "day")],
}

m = Map("crown_village", "Crown Village", 34, 32, ".", music="music_town", weather="storm", bg={"default": "town_square"})
m.border("R", gaps={(15, 31), (16, 31), (15, 0), (16, 0), (33, 15), (33, 16)})
m.rect(15, 0, 2, 31, "=").rect(3, 15, 31, 2, "=").rect(3, 6, 12, 2, "=")
m.rect(2, 20, 8, 6, '"').rect(23, 21, 8, 6, '"')
m.trees("pine", [(2, 2), (30, 2), (2, 28), (30, 28)])
m.obj("summit_hall", 21, 4, 8, 3, door=[25, 6])   # Summit Hall
m.obj("heal_lodge", 4, 9, 6, 3, door=[6, 11], interact={"script": "lodge_heal"})
m.obj("outfitter", 20, 9, 5, 3, door=[22, 11])
m.obj("house", 4, 18, 5, 2, door=[6, 19])
m.obj("house", 23, 18, 5, 2, door=[25, 19])
m.sign(17, 29, "Crown Village. The last stop before the summit.")
m.sign(26, 7, "Summit Hall. Warden: Rook.")
m.sign(17, 2, "North: the Summit Path. Pilgrims only.")
m.sign(31, 13, "East: Route 11 and the Basalt Caverns, the road to the Circuit Council.")
m.link([(15, 31), (16, 31)], "route10", [(12, 1), (13, 1)], "down")
m.link([(15, 0), (16, 0)], "summit_path", [(11, 28), (12, 28)], "up")
m.warp(33, 15, script="route11_gate").warp(33, 16, script="route11_gate")
m.warp(25, 6, script="summit_hall_door")
m.warp(6, 11, script="lodge_heal_door")
m.warp(22, 11, script="crown_mart_door")
m.warp(6, 19, script="crown_house_a")
m.warp(25, 19, script="crown_house_b")
m.npc("rook_gate", "npc_blaze", 16, 3, "down", "rook_gate_talk", unless="ch7_done")
m.npc("cv_elder", "villager", 12, 17, "right", "cv_elder_talk")
m.npc("cv_kid", "npc_kid", 20, 22, "left", "cv_kid_talk", wander=2)
m.npc("cv_hiker", "npc_camper", 9, 14, "down", "cv_hiker_talk")
SCRIPTS["rook_gate_talk"] = [scene("rook_gate")]
DLG["rook_gate"] = lines(
    ("rook", "Rook. Warden of the Summit Hall. Normally I'd make you earn the right to climb."),
    ("rook", "Today the summit's on fire, freezing and flooding all at once, and you're the one the other Wardens keep talking about. Go. I'll hold the village."),
    ("rook", "Come back down alive, and then we'll battle properly."),
)
SCRIPTS["summit_hall_door"] = [if_flag("ch7_done", [{"cmd": "warp", "map": "summit_hall", "pos": [7, 16], "facing": "up"}],
                                       [say("narrator", "The hall is empty. Rook is standing at the summit gate, north of the village.")])]
SCRIPTS["crown_mart_door"] = [say("merchant", "Pilgrim supplies! Full tonics, revives, the best charms on the islands."), {"cmd": "shop"}]
SCRIPTS["crown_house_a"] = [if_flag("ch7_done", [say("villager", "The sky's one colour again. Blue. I'd forgotten how much I like blue.")],
                                    [say("villager", "The engine at the top has been humming for days. The cups rattle on the shelves. The critters won't come out.")])]
SCRIPTS["crown_house_b"] = [say("villager", "Champion Aurora trained the professor, did you know? Forty years ago, on this very road. She still walks it every spring.")]
SCRIPTS["cv_elder_talk"] = [say("villager", "Pilgrims used to sing on the way up. A different verse on every island. The Accord said singing was 'inefficient'.")]
SCRIPTS["cv_kid_talk"] = [say("kid", "Rook can punch through a boulder! Well, his critters can. Same thing!")]
SCRIPTS["cv_hiker_talk"] = [say("hiker", "The Basalt Caverns east of here are the last test before the Council. Bring revives. Bring lots.")]
SCRIPTS["route11_gate"] = [if_flag("badge8", [{"cmd": "warp", "map": "route11", "pos": [1, 8], "facing": "right"}],
                                   [say("narrator", "A stone arch. The carving reads: 'Eight badges, or turn back.'"), {"cmd": "push", "dir": "left"}])]

m = Map("summit_path", "The Summit Path", 24, 30, "b", music="music_route", weather="storm", bg={"default": "crown"})
m.border("R", gaps={(11, 29), (12, 29), (11, 0), (12, 0)})
m.rect(11, 20, 2, 9, "=").rect(5, 18, 14, 2, "=").rect(5, 8, 2, 10, "=").rect(5, 6, 14, 2, "=").rect(17, 1, 2, 5, "=").rect(11, 1, 6, 1, "=")
m.rect(14, 10, 8, 6, "a").rect(1, 22, 8, 6, "a").rect(15, 22, 7, 5, "R").rect(9, 10, 3, 6, "R")
m.link([(11, 29), (12, 29)], "crown_village", [(15, 1), (16, 1)], "down")
m.warp(11, 0, script="summit_top").warp(12, 0, script="summit_top")
m.npc("flint_sp", "flint", 11, 18, "down", unless="f_fm_done")
m.npc("marla_sp", "marla", 13, 18, "down", unless="f_fm_done")
m.npc("rowan_sp", "rowan", 12, 22, "up", **{"if": "f_fm_go", "unless": "ch7_done"})
m.trigger(10, 21, 4, 1, "f_fm_go", unless="f_fm_done")
m.npc("vesper_sp", "vesper", 17, 4, "down", unless="f_vesper_done")
m.trigger(17, 6, 2, 1, "f_vesper_go", cond="f_fm_done", unless="f_vesper_done")
SCRIPTS["f_fm_go"] = [
    flag("f_fm_go"), {"cmd": "show", "npc": "rowan_sp"}, scene("f_arrive"), battle("flint_marla_f", "talon", lose_ok=True),
    won([scene("f_fm_quit"), flag("f_fm_done"), {"cmd": "hide", "npc": "flint_sp"}, {"cmd": "hide", "npc": "marla_sp"}, {"cmd": "save"}],
        [scene("f_fm_retry")]),
]
DLG["f_fm_retry"] = lines(("marla", "Flint, they're down. ...Let them heal. It's only fair. We're villains, not monsters."))
TRAINERS["flint_marla_f"] = {"name": "Admins Flint & Marla", "sprite": "flint", "portrait": "flint", "doubles": True, "forced": True,
                             "team": [["blazeboar*", 50], ["rockram*", 49], ["seermoth*", 50], ["thunderox*", 50], ["gravelgolem", 51]],
                             "partner": {"name": "{rival}", "team": [["stormhawk", 50], ["rival_starter", 51]]},
                             "arena": "crown", "arena_kind": "talon", "money": 4000}
SCRIPTS["f_vesper_go"] = [
    scene("f_vesper_pre"), battle("vesper_f", "talon", lose_ok=True),
    won([scene("f_vesper_post"), flag("f_vesper_done"), {"cmd": "hide", "npc": "vesper_sp"}, {"cmd": "heal"}, {"cmd": "save"}],
        [scene("f_vesper_retry")]),
]
DLG["f_vesper_retry"] = lines(("vesper", "Sound plan. Poor execution. Yours, not mine. Try again if you like."))
TRAINERS["vesper_f"] = {"name": "Commander Vesper", "sprite": "vesper", "portrait": "vesper", "title": "Team Talon Commander", "boss": True,
                        "team": [["voltwyrm*", 49], ["phantomask", 48], ["titanshell", 48], ["skyserpent", 49], ["cosmind", 49], ["leviawave", 50]],
                        "forced": True, "shrink": True, "arena": "crown", "arena_kind": "talon", "money": 6000}
SCRIPTS["summit_top"] = [if_flag("f_vesper_done", [{"cmd": "warp", "map": "crown_summit", "pos": [11, 17], "facing": "up"}],
                                 [say("narrator", "Vesper stands in the way. There's no going around her.")])]

m = Map("crown_summit", "The Crown", 24, 20, "b", music="music_route", weather="storm", bg={"default": "crown"})
m.border("R", gaps={(11, 19), (12, 19)})
m.rect(8, 6, 8, 12, "=").rect(3, 4, 18, 2, "b")
m.obj("machine", 9, 2, 6, 2, hide_flag="ch7_done")
m.link([(11, 19), (12, 19)], "summit_path", [(11, 1), (12, 1)], "down")
m.npc("hale_top", "hale", 11, 7, "down", unless="ch7_done")
m.npc("rowan_top", "rowan", 14, 12, "up", unless="ch7_done")
m.npc("prof_top", "professor", 9, 12, "up", unless="ch7_done")
m.trigger(8, 10, 8, 1, "f_hale_go", unless="ch7_done")
SCRIPTS["f_hale_go"] = [
    scene("f_hale_pre"), battle("hale_f", "boss", lose_ok=True),
    won([scene("f_hale_post"), {"cmd": "heal"}, battle("aurelith_f", "primal", lose_ok=True),
         won([scene("f_ending"), {"cmd": "give_critter", "id": "aurelith", "level": 55}, {"cmd": "give", "item": "sovereign_charm"},
              flag("ch7_done"), {"cmd": "hide", "npc": "hale_top"}, {"cmd": "hide", "npc": "rowan_top"}, {"cmd": "hide", "npc": "prof_top"},
              scene("f_after_summit"), {"cmd": "heal"}, {"cmd": "save"},
              {"cmd": "warp", "map": "crown_village", "pos": [16, 4], "facing": "down"}],
             [scene("f_aurelith_retry")])],
        [scene("f_hale_retry")]),
]
DLG["f_hale_retry"] = lines(("rowan", "Get up. Please. She's not going to stop, so we can't either."))
DLG["f_aurelith_retry"] = lines(("professor", "It's in pain, not angry! Heal them and try again. Calm it, don't break it."))
DLG["f_after_summit"] = lines(
    ("rowan", "...It's over. She's taking her own engine apart up there. With a spanner. She looks almost happy."),
    ("professor", "Go down and rest. Rook will want his battle, and after that... the Circuit Council will want to meet the trainer who calmed the Crown."),
    ("rowan", "And I'll be waiting in the Basalt Caverns. One more battle. The last one, before the League. Keep up."),
)
TRAINERS["hale_f"] = {"name": "Director Hale", "sprite": "hale", "portrait": "hale", "title": "Director of the Gilded Accord", "boss": True,
                      "team": [["velocirend", 49], ["pyrophoenix", 49], ["shadewraith", 48], ["titanshell", 49], ["zapcoil", 50], ["infernix", 51]],
                      "forced": True, "arena": "crown", "arena_kind": "talon", "money": 8000,
                      "weather_cycle": ["sun", "fog", "storm", "sandstorm", "rain", "clear"], "cycle_every": 15,
                      "intro": "Director Hale. The weather changes every fifteen seconds!"}
TRAINERS["aurelith_f"] = {"name": "Aurelith", "sprite": "", "team": [["aurelith", 56]], "encounter": "aurelith",
                          "boss_hp": 4.0, "boss_atk": 0.6, "arena": "crown", "arena_kind": "primal", "money": 0,
                          "intro": "Aurelith rises, its six rings cracked and screaming!",
                          "tips": ["Aurelith mirrors your team's types at two-thirds health.", "Below a quarter it starts the Sixfold Chorus: finish it fast."]}

# ---------------------------------------------------------------- Rook and the League
m = Map("summit_hall", "Summit Hall", 16, 18, "p", music="music_town", outdoor=False, bg={"default": "sanctum_stone"})
m.border("R").rect(1, 1, 14, 1, "R")
m.rect(3, 5, 3, 1, "R").rect(10, 5, 3, 1, "R").rect(3, 11, 3, 1, "R").rect(10, 11, 3, 1, "R")
m.rect(7, 17, 2, 1, "m")
m.link([(7, 17), (8, 17)], "crown_village", [(25, 7), (25, 7)], "down")
m.npc("rook_gym", "npc_blaze", 7, 2, "down", "rook_talk")
m.trainer("sh_black", "Black Belt Kenji", "npc_camper", 4, 8, "right", [["thornhorn", 51], ["magmaroo", 52]], 1800,
          "Rook's training: a thousand punches before breakfast. Want to see one?", "...I'll do a thousand more.", sight=3)
m.trainer("sh_smith", "Smith Hilde", "lass", 11, 13, "left", [["ferrix", 52], ["titanshell", 52]], 1850,
          "Steel's forged in the fire of battle! And also in actual fire.", "Back to the forge with me.", sight=3)
SCRIPTS["rook_talk"] = [if_flag("badge8", [say("rook", "Eight badges. The Council's waiting past the Basalt Caverns. Hit them like you hit me.")], [
    scene("rook_pre"), battle("rook", "warden"),
    won([scene("rook_post"), {"cmd": "badge", "name": "Summit Badge"}, flag("badge8"), {"cmd": "heal"}, {"cmd": "save"}], [scene("rook_lost")])])]
DLG["rook_pre"] = lines(("rook", "You came back down. Good. The summit's quiet for the first time in a month, and I can finally do my job."),
                        ("rook", "Steel bends. Iron breaks. Fists don't. Show me which one you are!"))
DLG["rook_post"] = lines(("rook", "Ha! Fists, then. The Summit Badge is yours. That's eight."),
                         ("rook", "The road east goes through Route 11 and the Basalt Caverns to the Circuit Council. Nobody's walked it in years. Make it worth the wait."))
DLG["rook_lost"] = lines(("rook", "Bent, not broken. Come back."))
TRAINERS["rook"] = {"name": "Warden Rook", "sprite": "npc_blaze", "portrait": "",
                    "team": [["ferrix", 52], ["triceragrove", 52], ["titanshell", 53], ["magmaroo", 53], ["brawlrix", 54]],
                    "arena": "sanctum_stone", "arena_kind": "warden", "money": 5400, "styles": [[0.7, "fight"], [0.2, "balanced"]]}

m = Map("route11", "Route 11 · Ashen Steps", 36, 18, "a", enc="route11", weather="sun", bg={"ashgrass": "ember", "default": "route_path"})
m.border("R", gaps={(0, 8), (0, 9)})
m.rect(1, 8, 34, 2, "=").rect(6, 2, 8, 5, "g").rect(18, 11, 10, 5, "g").rect(24, 2, 6, 4, "L").rect(4, 12, 6, 4, "L")
m.rect(33, 7, 2, 1, "O")
m.link([(0, 8), (0, 9)], "crown_village", [(32, 15), (32, 16)], "left")
m.warp(33, 7, "basalt_caverns", [3, 20], "up").warp(34, 7, "basalt_caverns", [4, 20], "up")
m.trainer("r11_ace_a", "Ace Trainer Mira", "lass", 12, 10, "up", [["triceragrove", 54], ["pyrophoenix", 54], ["maristelle", 55]], 2200,
          "Eight badges? Me too! Only one of us goes on.", "You go on. I'll go again.", sight=4)
m.trainer("r11_ace_b", "Ace Trainer Rhys", "npc_blaze", 26, 7, "down", [["tyrannoblaze", 55], ["megalomaw", 55], ["voltaros", 54]], 2300,
          "The Council is the real test. I'm just the warm-up. A very hot warm-up.", "Warm enough for you?", sight=4)
ENC["route11"] = {
    "max_wild": 3, "grass_chance": 0.12, "roam_tiles": ["ash", "path"],
    "grass": [wild("infernix", 52, 55, 10), wild("magmaroo", 52, 54, 20), wild("cindrix", 52, 55, 10), wild("gravelgolem", 52, 55, 25),
              wild("pyrophoenix", 54, 56, 3), wild("tyrannoblaze", 54, 56, 2), wild("velocirend", 52, 55, 15, "night")],
    "roam": [wild("magmaroo", 50, 53, 50)],
}

m = Map("basalt_caverns", "Basalt Caverns", 30, 24, "X", music="music_route", outdoor=False, enc="basalt_caverns", bg={"default": "lair_pyrrhosk"})
m.rect(1, 1, 28, 22, "v")
m.rect(6, 4, 2, 15, "X").rect(12, 1, 2, 14, "X").rect(18, 8, 2, 15, "X").rect(24, 1, 2, 16, "X")
m.rect(3, 21, 2, 1, "v").rect(8, 10, 4, 3, "L").rect(20, 3, 4, 3, "L")
m.link([(3, 21), (4, 21)], "route11", [(33, 8), (34, 8)], "down")
m.warp(27, 1, script="council_door").warp(28, 1, script="council_door")
m.trainer("bc_veteran", "Veteran Orla", "npc_camper", 9, 16, "up", [["coralord", 55], ["elderoak", 55], ["thunderox", 56]], 2400,
          "Most trainers turn back here. Are you most trainers?", "No. No, you're not.", sight=4)
m.trainer("bc_ace", "Ace Trainer Bastian", "npc_blaze", 15, 6, "down", [["vulpheron", 56], ["verdalune", 56], ["raptoryx", 56]], 2500,
          "I've been training in the dark for a year. Let's see if it shows!", "It showed. On me.", sight=4)
m.trainer("bc_mystic", "Mystic Edda", "npc_mystic", 22, 17, "up", [["cosmind", 56], ["lumiwisp", 56], ["spectrail", 57]], 2500,
          "The caverns whisper the names of every trainer who turned back. Shall I add yours?", "...No. Not yours.", sight=4)
m.obj("crate", 2, 3, interact={"script": "bc_item_a"}, hide_flag="bc_item_a")
m.obj("crate", 21, 20, interact={"script": "bc_item_b"}, hide_flag="bc_item_b")
SCRIPTS["bc_item_a"] = [say("narrator", "Tucked behind the rocks: a Max Tonic!"), {"cmd": "give", "item": "max_tonic"}, flag("bc_item_a"), {"cmd": "hide_self"}]
SCRIPTS["bc_item_b"] = [say("narrator", "Half buried in ash: a Revive Seed!"), {"cmd": "give", "item": "revive_seed"}, flag("bc_item_b"), {"cmd": "hide_self"}]
m.npc("rowan_bc", "rowan", 27, 4, "down", unless="rowan_final_done")
m.trigger(26, 6, 3, 1, "rowan_final_go", unless="rowan_final_done")
SCRIPTS["rowan_final_go"] = [scene("rowan_final_pre"), battle("rowan_final", "rival", lose_ok=True), scene("rowan_final_post"),
                             flag("rowan_final_done"), {"cmd": "hide", "npc": "rowan_bc"}, {"cmd": "heal"}, {"cmd": "save"}]
DLG["rowan_final_pre"] = lines(
    ("rowan", "There you are. I've been sitting on this rock for an hour practising what to say."),
    ("rowan", "Hearthmoor. The barn. 'Keep up.' I said it like I was the one in front. I wasn't, not once."),
    ("rowan", "But I'm right behind you now. Close enough to touch. So this one's for real. My whole team, no band, no Mum, no excuses."),
)
DLG["rowan_final_post"] = lines(
    ("rowan", "...Yeah. Yeah, that's about right."),
    ("rowan", "Go on. The Council's through that door. I'll be in the stands, shouting louder than anyone. Kept up, didn't you?"),
)
TRAINERS["rowan_final"] = {"name": "{rival}", "sprite": "rowan", "portrait": "rowan", "title": "Your rival",
                           "team": [["stormhawk", 56], ["leviawave", 56], ["voltwyrm", 57], ["titanshell", 56], ["skyserpent", 57], ["rival_starter", 59]],
                           "arena_kind": "rival", "money": 6000, "arena": "lair_pyrrhosk", "switch_iq": 0.6}
ENC["basalt_caverns"] = {"max_wild": 0, "cave_chance": 0.08, "grass_chance": 0.0,
                         "cave": [wild("gravelgolem", 53, 56, 25), wild("magmaroo", 53, 56, 20), wild("raptoryx", 54, 57, 10), wild("abyssmaw", 55, 57, 5),
                                  wild("titanshell", 54, 57, 15), wild("petrix", 54, 57, 8), wild("terrix", 54, 57, 8)],
                         "grass": [wild("gravelgolem", 53, 56, 1)]}

SCRIPTS["council_door"] = [if_flag("rowan_final_done", [scene("council_welcome"), {"cmd": "heal"}, {"cmd": "warp", "map": "council_hall", "pos": [9, 16], "facing": "up"}],
                                   [say("narrator", "Someone is sitting on a rock in front of the door. He looks like he's been waiting for you.")])]
DLG["council_welcome"] = lines(("narrator", "Great stone doors swing open. Beyond them, a long hall, four arenas, and at the very end, a gold door."),
                               ("narrator", "Your team is healed. From here there's no going back until it's over."))

m = Map("council_hall", "The Circuit Council", 20, 18, "p", music="music_town", outdoor=False, bg={"default": "council_hall"})
m.border("R").rect(1, 1, 18, 1, "R")
m.rect(4, 3, 1, 14, "R").rect(15, 3, 1, 14, "R")
m.npc("council_ash_n", "council_ash", 2, 14, "right", "council_ash_talk")
m.npc("council_nerei_n", "council_nerei", 2, 6, "right", "council_nerei_talk")
m.npc("council_sylvan_n", "council_sylvan", 17, 14, "left", "council_sylvan_talk")
m.npc("council_vex_n", "council_vex", 17, 6, "left", "council_vex_talk")
m.rect(9, 2, 2, 1, "p")
m.warp(9, 2, script="champion_door").warp(10, 2, script="champion_door")
m.rect(3, 6, 2, 1, "p").rect(3, 14, 2, 1, "p").rect(15, 6, 2, 1, "p").rect(15, 14, 2, 1, "p")
for (cid, nm, nxt) in [("ash", "Councillor Ash", "c_ash"), ("nerei", "Councillor Nerei", "c_nerei"), ("sylvan", "Councillor Sylvan", "c_sylvan"), ("vex", "Councillor Vex", "c_vex")]:
    SCRIPTS["council_%s_talk" % cid] = [if_flag("beat_" + cid, [scene("%s_after" % nxt)], [
        scene("%s_pre" % nxt), battle("council_" + cid, "elite", lose_ok=True),
        won([scene("%s_post" % nxt), flag("beat_" + cid), {"cmd": "save"}], [scene("council_lost")])])]
DLG["council_lost"] = lines(("narrator", "You black out... and wake at Crown Village. The Council doors are closed again, but the Councillors you beat will remember."))
DLG["c_ash_pre"] = lines(("council_ash", "I'm Ash. I don't give speeches. I give heat. Let's see if your team can stand in it."))
DLG["c_ash_post"] = lines(("council_ash", "...You didn't flinch. Good. Go on."))
DLG["c_ash_after"] = lines(("council_ash", "The others won't go easy because I didn't."))
DLG["c_nerei_pre"] = lines(("council_nerei", "Welcome, little wave. I've watched every Champion walk this hall. Most of them drowned right here."),
                           ("council_nerei", "Show me you can swim."))
DLG["c_nerei_post"] = lines(("council_nerei", "Like a fish. How lovely. Keep going, the current's with you."))
DLG["c_nerei_after"] = lines(("council_nerei", "The tide turned the moment you walked in. I felt it."))
DLG["c_sylvan_pre"] = lines(("council_sylvan", "HA! Sylvan! Big beard, bigger trees. The forest takes its time, and so do I. Battle!"))
DLG["c_sylvan_post"] = lines(("council_sylvan", "Felled! Like a mighty oak! Off you go, sapling. Well. Not a sapling. Not any more."))
DLG["c_sylvan_after"] = lines(("council_sylvan", "Vex is the scary one. Don't tell her I said so."))
DLG["c_vex_pre"] = lines(("council_vex", "Vex. I know what you did on the summit. Very brave. Very loud."),
                         ("council_vex", "In here it's quiet. Let's see what's left of you when nobody's cheering."))
DLG["c_vex_post"] = lines(("council_vex", "...Still standing. Still quiet. Fine. The gold door is open."))
DLG["c_vex_after"] = lines(("council_vex", "She's been waiting for you a very long time."))
TRAINERS["council_ash"] = {"name": "Councillor Ash", "sprite": "council_ash", "portrait": "council_ash", "title": "Circuit Council",
                           "team": [["magmaroo", 56], ["blazeboar", 56], ["infernix", 57], ["cindrix", 56], ["pyrophoenix", 57], ["tyrannoblaze", 58]],
                           "arena": "council_hall", "arena_kind": "warden", "money": 7000, "switch_iq": 0.7}
TRAINERS["council_nerei"] = {"name": "Councillor Nerei", "sprite": "council_nerei", "portrait": "council_nerei", "title": "Circuit Council",
                             "team": [["coralord", 57], ["maristelle", 57], ["marinix", 57], ["abyssmaw", 58], ["leviawave", 58], ["megalomaw", 59]],
                             "arena": "council_hall", "arena_kind": "warden", "money": 7200, "switch_iq": 0.7}
TRAINERS["council_sylvan"] = {"name": "Councillor Sylvan", "sprite": "council_sylvan", "portrait": "council_sylvan", "title": "Circuit Council",
                              "team": [["bloomstag", 58], ["elderoak", 58], ["verdrix", 58], ["fernodon", 58], ["verdalune", 59], ["triceragrove", 59]],
                              "arena": "council_hall", "arena_kind": "warden", "money": 7400, "switch_iq": 0.7}
TRAINERS["council_vex"] = {"name": "Councillor Vex", "sprite": "council_vex", "portrait": "council_vex", "title": "Circuit Council",
                           "team": [["phantomask", 59], ["spectrail", 59], ["noctrix", 59], ["shadewraith", 60], ["velocirend", 60], ["wraithrix", 60]],
                           "arena": "council_hall", "arena_kind": "warden", "money": 7600, "switch_iq": 0.8}
SCRIPTS["champion_door"] = [{"cmd": "if", "flag": "beat_ash", "then": [{"cmd": "if", "flag": "beat_nerei", "then": [{"cmd": "if", "flag": "beat_sylvan", "then": [
    {"cmd": "if", "flag": "beat_vex", "then": [{"cmd": "warp", "map": "champion_room", "pos": [7, 12], "facing": "up"}],
     "else": [say("narrator", "The gold door won't move. One Councillor is still waiting for you.")]}],
    "else": [say("narrator", "The gold door won't move. One Councillor is still waiting for you.")]}],
    "else": [say("narrator", "The gold door won't move. Two Councillors are still waiting for you.")]}],
    "else": [say("narrator", "The gold door is sealed. Four arenas, four Councillors. Beat them all.")]}]

m = Map("champion_room", "Champion's Hall", 16, 14, "p", music="music_town", outdoor=False, bg={"default": "champion_hall"})
m.border("R").rect(1, 1, 14, 1, "R")
m.npc("aurora_n", "aurora", 7, 3, "down", "aurora_talk")
SCRIPTS["aurora_talk"] = [if_flag("champion", [scene("aurora_after")], [
    scene("aurora_pre"), battle("aurora", "champion", lose_ok=True),
    won([scene("aurora_post"), {"cmd": "hall_of_fame"}, scene("f_epilogue_adv"), flag("postgame"), {"cmd": "heal"}, {"cmd": "save"},
         {"cmd": "warp", "map": "crown_village", "pos": [16, 18], "facing": "down"}],
        [scene("council_lost")])])]
DLG["aurora_pre"] = lines(
    ("aurora", "So you're the one. My old student has written me nine letters about you. Nine. She used to write me one a year."),
    ("aurora", "Aurora. Champion of the Kindle Isles. I walked the pilgrims' road when the professor was still learning to tie her boots."),
    ("aurora", "You calmed the Crown. You stood up to the Accord. Today none of that matters. Today it's just you, your team, and the best I've got."),
    ("aurora", "Let's make it a battle they sing about."),
)
DLG["aurora_post"] = lines(
    ("aurora", "...Oh, that was wonderful. I haven't lost in nineteen years, and I don't think I've ever enjoyed it more."),
    ("aurora", "Come. The Hall of Fame. Your team's names belong on the wall."),
    ("rowan", "(bursting through the door with the professor right behind him) I KNEW it! I knew it, I knew it, I KNEW it!"),
    ("professor", "Champion. Oh, my dear. Look at you."),
)
DLG["aurora_after"] = lines(("aurora", "Back for another? I'd like that. Come back after you've seen the rest of the islands. I'll be stronger too."))
TRAINERS["aurora"] = {"name": "Champion Aurora", "sprite": "aurora", "portrait": "aurora", "title": "Champion",
                      "team": [["raptoryx", 56], ["infernix", 56], ["leviawave", 57], ["elderoak", 57], ["zapcoil", 58], ["voltwyrm", 60]],
                      "arena": "champion_hall", "arena_kind": "champion", "money": 12000, "switch_iq": 0.85, "shrink": True,
                      "styles": [[0.5, "balanced"], [0.3, "fight"]]}

DLG["f_epilogue_adv"] = lines(
    ("narrator", "Team Talon disbands within the week. The Gilded Accord's crest comes down from every turbine."),
    ("narrator", "Commander Vesper is never found. Some say a woman in grey has been seen climbing the Strata Tower, floor by floor, alone."),
    ("flint", "Fossils cleaned! Fossils polished! Revival machines returned to the museum with an apology!"),
    ("marla", "Two-for-one on Tuesdays."),
    ("rowan", "The Accord's getting a new name: the Resonance Foundation. The professor and I are running it. Turns out I'm good at paperwork."),
    ("professor", "And somewhere out there, three very old, very confused fossil beasts are free. Aeonyx, Cryodon, Voltaptera. Someone kind should find them before anyone else does."),
    ("professor", "Hale says she saw them scatter toward the old fire mountain, the frozen bay, and the lightning grove. Where they were found, perhaps. Where they slept."),
    ("professor", "The Circuit is open again on every island. The Wardens want rematches. Come back anytime. The tall grass will miss you."),
)


# ================================================================ POSTGAME: the three fossil legends
# f_epilogue_adv: they fled toward "the old fire mountain, the frozen bay, and the lightning grove", where they were found.
# Each waits at one spot after the Hall of Fame (flag postgame). Catchable; the Sovereign Charm never misses.
for (mp, x, y, cid, lv, flg, before, meet) in [
    ("tunnel6_2", 12, 9, "aeonyx", 70, "met_aeonyx",
     "The rock here is warm, and smells faintly of resin. Something huge slept here once.",
     "Deep in Tunnel Six, a shape of amber and stone uncurls from the warm rock. Aeonyx! It remembers the summit. It remembers you."),
    ("rime_bay", 10, 10, "cryodon", 70, "met_cryodon",
     "The ice over the bay creaks, as if something below is turning in its sleep.",
     "The bay cracks open in a perfect circle. Cryodon rises through it, frost pouring off its skull-crest. It roars, and the whole bay answers."),
    ("lightning_grove", 12, 6, "voltaptera", 70, "met_voltaptera",
     "The split tree crackles. The air tastes of a storm that hasn't arrived yet.",
     "Lightning strikes the split tree three times. On the third, Voltaptera is standing in it, wings spread, sparking like a struck wire."),
]:
    sid = "legend_" + cid
    MAPS[mp].obj("rock", x, y, interact={"script": sid}, hide_flag="caught_" + cid)
    DLG[sid + "_meet"] = lines(("narrator", meet))
    SCRIPTS[sid] = [if_flag("postgame",
        [scene(sid + "_meet"), {"cmd": "battle", "wild": cid, "level": lv, "legend": True},
         {"cmd": "if", "flag": "caught_" + cid, "then": [{"cmd": "hide_self"}], "else": []}],
        [say("narrator", before)])]


# ================================================================ move services (data/movelearn.json)
MAPS["voltspire"].npc("v_tutor", "npc_mystic", 30, 16, "down", "v_tutor_talk")
SCRIPTS["v_tutor_talk"] = [say("local", "I'm a Move Tutor. I know one great move for every type. Lessons aren't cheap, but they stick for life."),
                           {"cmd": "move_tutor"}]
MAPS["lanternmire"].npc("m_relearner", "villager", 9, 16, "down", "m_relearner_talk")
SCRIPTS["m_relearner_talk"] = [say("villager", "I help critters remember. Moves their families knew, before they grew up and forgot. A small fee, dear."),
                               {"cmd": "move_relearner"}]


# ================================================================ no silent people: story characters standing on a map say something
IDLE = {
    "rowan": ("rowan", "Don't just stand there. Keep up!"),
    "vesper": ("vesper", "You again. Walk away while you still can."),
    "hale": ("hale", "Patience. You'll understand what I'm building soon enough."),
    "flint": ("flint", "Heh. Marla, look, it's the kid again."),
    "marla": ("marla", "Don't chat with them, Flint. We're working."),
    "professor": ("professor", "Stay close. Whatever's ahead, we face it together."),
    "prof": ("professor", "Stay close. Whatever's ahead, we face it together."),
    "bram": ("bram", "Steady. Something down here is breathing."),
    "lys": ("lys", "These crates are full of our lanterns. Who would steal light?"),
    "juno": ("juno", "The sea is restless tonight. Stay sharp."),
    "mika": ("mika", "Mind the dunes. They move at night."),
    "odessa": ("odessa", "The dragons remember everyone who hurts them. And everyone who helps."),
    "poacher": ("talon_grunt", "Beat it, kid. These dragons are spoken for."),
}
for _mid, _m in MAPS.items():
    for _n in _m.d["npcs"]:
        if _n.get("script"):
            continue
        _who = _n["id"].split("_")[0]
        if _who in IDLE:
            _sid = "idle_" + _who
            if _sid not in SCRIPTS:
                SCRIPTS[_sid] = [say(*IDLE[_who])]
            _n["script"] = _sid


# ================================================================ the League answers a legend (Rpg.league_answer)
# If your team brings a legend (Aurelith, a Primal, a fossil legend...), the Council and the Champion fight harder:
# higher levels and golden aces, and Aurora brings her own legend, Zenithar.
for _tid, _name in (("council_ash", "Ash"), ("council_nerei", "Nerei"), ("council_sylvan", "Sylvan"), ("council_vex", "Vex")):
    TRAINERS[_tid]["vs_legend"] = {"levels": 3, "gold": [4, 5],
                                   "intro": "Councillor %s: A legend on your team? Then I'm done holding back." % _name}
# Aurora scales to you: the team above is what she brings against a team without a legend; this full lineup
# (levels +4, golden Zenithar and Tyrannoblaze) is what she brings when your team holds one.
TRAINERS["aurora"]["vs_legend"] = {"levels": 4, "gold": [0, 5], "team": [[0, "zenithar", 63], [1, "titanshell", 62], [2, "megalomaw", 62],
                                                                        [3, "zapcoil", 61], [4, "voltaros", 62], [5, "tyrannoblaze", 63]],
                                   "intro": "Champion Aurora: {legend} chose you. Then meet the one that chose me. Zenithar!"}
