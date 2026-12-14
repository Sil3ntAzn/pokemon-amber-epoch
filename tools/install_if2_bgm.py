"""
Install catchy Pokemon Infinite Fusion 2 OGG BGM soundtrack into game/audio/
(sfx.gd automatically loads .ogg before .wav and loops seamlessly!).
"""
import os, shutil

SRC = r"D:\InfiniteFusion2\Audio\BGM"
DST = r"F:\CritterClash\game\audio"

MAP = {
    "music_shop.ogg": "pif_title.ogg",
    "music_town.ogg": "city_littleroot.ogg",
    "music_route.ogg": "route_104.ogg",
    "music_battle.ogg": "battle_trainer.ogg",
    "music_warden.ogg": "battle_gymLeader.ogg",
    "music_talon_boss.ogg": "battle_magma_boss.ogg",
    "music_hale.ogg": "battle_spearpillar.ogg",
    "music_council.ogg": "battle_elitefour.ogg",
    "music_champion.ogg": "battle_cynthia.ogg",
    "music_tower_boss.ogg": "battle_frontierBrain.ogg",
    "music_boss.ogg": "battle_weatherTrio.ogg",
    # Legendaries & Primals
    "music_legend_aeonyx.ogg": "battle_weatherTrio.ogg",
    "music_legend_cryodon.ogg": "battle_weatherTrio.ogg",
    "music_legend_voltaptera.ogg": "battle_weatherTrio.ogg",
    "music_legend_pyrrhosk.ogg": "battle_weatherTrio.ogg",
    "music_legend_thalassyr.ogg": "battle_weatherTrio.ogg",
    "music_legend_zenithar.ogg": "battle_weatherTrio.ogg",
    "music_legend_zenithar_ascended.ogg": "battle_weatherTrio.ogg",
    "music_legend_aurelith.ogg": "battle_deoxys.ogg",
    "music_legend_nyxaurel.ogg": "battle_deoxys.ogg",
    "music_legend_meteorath.ogg": "battle_deoxys.ogg",
    "music_legend_fulgaron.ogg": "battle_regi.ogg",
    "music_legend_sarcolith.ogg": "battle_regi.ogg",
    "music_legend_morrowisp.ogg": "battle_regi.ogg",
    "music_legend_elderbough.ogg": "battle_regi.ogg",
    "music_legend_echo.ogg": "battle_regi.ogg",
    "music_legend_origenix.ogg": "battle_regi.ogg",
    "music_legend_nacrelle.ogg": "battle_regi.ogg",
}

copied = 0
for dst_name, src_name in MAP.items():
    sp = os.path.join(SRC, src_name)
    dp = os.path.join(DST, dst_name)
    if os.path.exists(sp):
        shutil.copy2(sp, dp)
        copied += 1
    else:
        print("MISSING:", sp)
print(f"Installed {copied}/{len(MAP)} catchy Infinite Fusion 2 OGG BGM tracks into {DST}.")
