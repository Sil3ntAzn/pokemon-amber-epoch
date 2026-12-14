"""Overhaul ALL NPCs, Villains, Gym Wardens, Elite Four, Rival, Professor, and Champion
to sleek, fashionable Gen 4/5 Pokemon pixel art (matching our Cynthia/Steven player sprites!)
across game/art/showdown/, game/art/trainers/, and game/art/world/.
"""
from pathlib import Path
from PIL import Image

GAME = Path(r"F:\CritterClash\game")
IF2_TR = Path(r"D:\InfiniteFusion2\Graphics\Trainers")
IF2_CH = Path(r"D:\InfiniteFusion2\Graphics\Characters")


def fit_h(im: Image.Image, target_h: int) -> Image.Image:
    bb = im.getbbox()
    if bb:
        im = im.crop(bb)
    scale = target_h / max(1, im.height)
    nw = max(8, int(round(im.width * scale)))
    return im.resize((nw, target_h), Image.NEAREST)


def find_ch(cands):
    for name in cands:
        p = IF2_CH / f"{name}.png"
        if p.exists():
            return p
    return None


def find_tr(cands):
    for name in cands:
        p = IF2_TR / f"{name}.png"
        if p.exists():
            return p
    return None


# Character key -> (battle/showdown trainer candidates, overworld character sheet candidates)
CAST_MAP = {
    # Villains (Team Talon / Amber Epoch Syndicate)
    "hale": (["ROCKETEXEC_Ariana", "TEAM_MAGMA_BOSS", "SCIENTIST_Colress"], ["NPC_Hoenn_Aqua_Exec_F", "NPC_Clair", "NPC_Cynthia"]),
    "flint": (["TEAM_MAGMA_EXEC_M", "ROCKETEXEC_Archer"], ["NPC_Hoenn_Aqua_Archie", "NPC_Hoenn_AceTrainer_M"]),
    "marla": (["TEAM_MAGMA_EXEC_F", "TEAM_AQUA_EXEC_F"], ["NPC_Hoenn_Aqua_Exec_F", "NPC_Hoenn_AceTrainer_F"]),
    "talon_grunt": (["TEAM_MAGMA_GRUNT_M_oras", "TEAM_MAGMA_GRUNT_M", "TEAMPLASMA_M"], ["NPC_Hoenn_Aqua_Grunt_M", "NPC_Hoenn_AceTrainer_M"]),
    # Core Story Cast
    "professor": (["PROFESSOR", "SCIENTIST_Colress"], ["NPC_Hoenn_Birch", "NPC_Elm"]),
    "rowan": (["RIVAL2", "COOLTRAINER_M2"], ["NPC_Gary", "NPC_Cheren"]),
    "wren": (["MOM_Caroline", "AROMALADY"], ["NPC_Hoenn_BrendanMom", "NPC_Hoenn_AromaLady"]),
    # Gym Wardens
    "ezra": (["LEADER_Falkner", "LEADER_Brock"], ["NPC_Falkner", "NPC_Hoenn_Leader_Norman"]),
    "bram": (["LEADER_Blaine", "LEADER_Flannery"], ["NPC_Blaine", "NPC_Hoenn_Leader_Flannery"]),
    "lys": (["ELITEFOUR_Phoebe", "HEXMANIAC"], ["NPC_Hoenn_E4_Phoebe", "NPC_Hoenn_Beauty"]),
    "tobi": (["LEADER_Winona", "POKEMONRANGER_M"], ["NPC_Hoenn_Birdkeeper", "NPC_Hoenn_AceTrainer_M"]),
    "mika": (["LEADER_Roxanne", "POKEMONBREEDER_F"], ["NPC_Hoenn_Leader_Roxanne", "NPC_Hoenn_Breeder_F"]),
    "odessa": (["LEADER_Clair", "DRAGONTAMER"], ["NPC_Clair", "NPC_Hoenn_Dragontamer"]),
    "juno": (["ELITEFOUR_Glacia", "LEADER_Misty"], ["NPC_Hoenn_E4_Glacia", "NPC_Hoenn_Lady"]),
    # Elite Four & Champion
    "council_ash": (["ELITEFOUR_Bruno", "PYROMANIAC"], ["NPC_Bruno_OW", "NPC_Hoenn_Firebreather"]),
    "council_nerei": (["LEADER_Wallace", "LEADER_Juan"], ["NPC_Hoenn_Wallace", "NPC_Hoenn_Leader_Wallace"]),
    "council_sylvan": (["LEADER_Erika", "AROMALADY"], ["NPC_Erika", "NPC_Hoenn_AromaLady"]),
    "council_vex": (["ELITEFOUR_Sidney", "ELITEFOUR_Drake"], ["NPC_Hoenn_E4_Sidney", "NPC_Hoenn_E4_Drake"]),
    "aurora": (["FRONTIER_Lucy", "ELITEFOUR_Lance", "CHAMPION"], ["NPC_Hoenn_Beauty", "NPC_Clair"]),
    # Townsfolk & Route NPCs
    "youngster": (["YOUNGSTER"], ["NPC_Hoenn_Bugcatcher_M", "NPC_Hoenn_Breeder_M"]),
    "lass": (["LASS", "BEAUTY"], ["NPC_Hoenn_Lass", "NPC_Hoenn_Beauty"]),
    "villager": (["GENTLEMAN", "POKEFAN_M"], ["NPC_Hoenn_Gentleman", "NPC_Hoenn_Collector"]),
    "merchant": (["COLLECTOR", "RUINMANIAC"], ["NPC_Hoenn_Collector", "NPC_Hoenn_Gentleman"]),
}

# Also mirror key trainer filenames used by Data.trainer_tex()
TRAINER_ALIASES = {
    "hale": ["hale", "director_hale", "sovereign_director_hale"],
    "flint": ["flint", "admin_flint"],
    "marla": ["marla", "admin_marla"],
    "rowan": ["rowan", "ace_rowan"],
    "wren": ["wren", "aunt_wren"],
    "ezra": ["ezra", "camper_ezra", "warden_ezra"],
    "bram": ["bram", "hiker_bram", "warden_bram"],
    "lys": ["lys", "mystic_lys", "warden_lys"],
    "tobi": ["tobi", "ranger_tobi", "warden_tobi"],
    "mika": ["mika", "breeder_mika", "warden_mika"],
    "odessa": ["odessa", "warden_odessa"],
    "juno": ["juno", "swimmer_juno", "warden_juno"],
    "aurora": ["aurora", "champion_aurora"],
}


def main():
    done_tr = 0
    done_ow = 0
    showcase_keys = ["hale", "flint", "marla", "talon_grunt", "rowan", "professor", "aurora", "odessa", "juno", "council_nerei", "council_vex", "lys"]

    for key, (tr_cands, ch_cands) in CAST_MAP.items():
        tp = find_tr(tr_cands)
        if tp:
            bm = Image.open(tp).convert("RGBA")
            fit_h(bm, 192).save(GAME / "art" / "showdown" / f"{key}.png")
            # Battle edge sprite (74px tall, facing left by default for opponents!)
            b74 = fit_h(bm, 74)
            for alias in TRAINER_ALIASES.get(key, [key]):
                b74.save(GAME / "art" / "trainers" / f"{alias}.png")
            done_tr += 1

        cp = find_ch(ch_cands)
        if cp:
            ow = Image.open(cp).convert("RGBA")
            fw, fh = ow.width // 4, ow.height // 4
            for facing, row in [("down", 0), ("side", 2), ("up", 3)]:
                fr = ow.crop((0, row * fh, fw, (row + 1) * fh))
                fit_h(fr, 34).save(GAME / "art" / "world" / f"{key}_{facing}.png")
            done_ow += 1

    # Render cast showcase sheet!
    cols = 6
    rows = 2
    sheet = Image.new("RGBA", (cols * 140, rows * 204), (24, 28, 42, 255))
    for i, k in enumerate(showcase_keys):
        p = GAME / "art" / "showdown" / f"{k}.png"
        if p.exists():
            im = Image.open(p).convert("RGBA")
            x = (i % cols) * 140 + (140 - im.width) // 2
            y = (i // cols) * 204 + (204 - im.height) // 2
            sheet.paste(im, (x, y), im)
    out_p = Path(r"F:\CritterClash\docs\art_tests\cast_overhaul_sheet.png")
    sheet.save(out_p)
    print(f"Overhauled {done_tr} showdown/battle trainers & {done_ow} overworld characters! Showcase: {out_p}")


if __name__ == "__main__":
    main()
