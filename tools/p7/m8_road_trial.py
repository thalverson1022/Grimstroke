"""Stage a Mountain Road HP trial in a disposable project."""

from pathlib import Path


def apply_road_trial(project: Path, variant: str = 'a'):
    path = project / 'scripts/systems/mountain_encounter_catalog.gd'
    source = path.read_text(encoding='utf-8')
    yeti_hp, queen_hp, dragon_hp, final_hp = (45000, 65000, 80000, 95000)
    if variant == 'b':
        yeti_hp, queen_hp, dragon_hp, final_hp = (35000, 55000, 65000, 78000)
    boar_hp, gormac_hp, ezmerelda_hp = 65000, 65000, 65000
    hermit_hp, pumacorn_hp, harpee_hp = [70000, 52000], [57000, 75000], [78000, 90000]
    if variant == 'c':
        boar_hp, gormac_hp, ezmerelda_hp = 64870, 65180, 64935
        yeti_hp, queen_hp, dragon_hp, final_hp = 44875, 65240, 79865, 95180
        hermit_hp, pumacorn_hp, harpee_hp = [70140, 51935], [56880, 75145], [78260, 89840]
    replacements = (
        ('"Boarceratops", "hp": 100000', f'"Boarceratops", "hp": {boar_hp}'),
        ('"Gormac", "hp": 150000', f'"Gormac", "hp": {gormac_hp}'),
        ('"Ezmerelda", "hp": 150000', f'"Ezmerelda", "hp": {ezmerelda_hp}'),
        ('"Yeti Chieftain", "hp": 150000', f'"Yeti Chieftain", "hp": {yeti_hp}'),
        ('"round_hp": [400000, 600000]', f'"round_hp": {hermit_hp}'),
        ('"round_hp": [120000, 140000]', f'"round_hp": {pumacorn_hp}'),
        ('"round_hp": [480000, 540000]', f'"round_hp": {harpee_hp}'),
        ('"Ice Queen", "hp": 192000', f'"Ice Queen", "hp": {queen_hp}'),
        ('"White Dragon", "hp": 240000', f'"White Dragon", "hp": {dragon_hp}'),
        ('\n\tWHITE_DRAGON,\n]', '\n\t{"display_name": "White Dragon", '
         f'"hp": {final_hp}, "armor": 800, "poison_resistance": 2.0 / 3.0}},\n]'),
    )
    for before, after in replacements:
        if source.count(before) != 1:
            raise ValueError(f'Missing or ambiguous Road profile {before!r}')
        source = source.replace(before, after)
    path.write_text(source, encoding='utf-8', newline='\n')
