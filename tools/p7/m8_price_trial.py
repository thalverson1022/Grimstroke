"""Stage the T6 price candidate in a disposable project."""

from pathlib import Path


def apply_price_trial(project: Path, variant: str = "a"):
    def revise(relative, changes):
        path = project / relative
        source = path.read_text(encoding="utf-8")
        for before, after in changes:
            if source.count(before) != 1:
                raise ValueError(f"Expected one occurrence in {relative}: {before}")
            source = source.replace(before, after)
        path.write_text(source, encoding="utf-8", newline="\n")

    gear = "scripts/systems/gear_generator.gd"
    if "GearItem.Tier.LEGENDARY: 150," in (project / gear).read_text(encoding="utf-8"):
        if variant == "a":
            revise(gear, [
                ("GearItem.Tier.EPIC: 46,", "GearItem.Tier.EPIC: 54,"),
                ("GearItem.Tier.CURSED: 40,", "GearItem.Tier.CURSED: 45,"),
                ("GearItem.Tier.CHAOS: 55,", "GearItem.Tier.CHAOS: 65,"),
                ("GearItem.Tier.UNIQUE: 85,", "GearItem.Tier.UNIQUE: 100,"),
            ])
        return
    gear_changes = [("GearItem.Tier.LEGENDARY: 80,", "GearItem.Tier.LEGENDARY: 150,")]
    if variant == "a":
        gear_changes += [
            ("GearItem.Tier.EPIC: 46,", "GearItem.Tier.EPIC: 54,"),
            ("GearItem.Tier.CURSED: 40,", "GearItem.Tier.CURSED: 45,"),
            ("GearItem.Tier.CHAOS: 55,", "GearItem.Tier.CHAOS: 65,"),
            ("GearItem.Tier.UNIQUE: 70,", "GearItem.Tier.UNIQUE: 100,"),
        ]
    else:
        gear_changes.append(("GearItem.Tier.UNIQUE: 70,", "GearItem.Tier.UNIQUE: 85,"))
    revise(gear, gear_changes)
    revise("scripts/systems/potion_catalog.gd", [
        ('"Epic": 80, "Legendary": 160', '"Epic": 90, "Legendary": 190'),
    ])
    revise("scripts/systems/town_upgrade_catalog.gd", [
        ('''static func reroll_price(state: Dictionary, count: int) -> int:
	return maxi(1, int(floor((5.0 + 5.0 * count) * (1.0 - 0.1 * state.levels.reroll_discount))))''',
         '''static func reroll_price(state: Dictionary, count: int) -> int:
	var extra := int(state.levels.gear_offers) * 3 * count
	return _discounted_reroll(state, 5 + 5 * count + _repeated_roll_surcharge(count) + extra)

static func potion_reroll_price(state: Dictionary, count: int) -> int:
	return _discounted_reroll(state, 25 + 20 * count + _repeated_roll_surcharge(count))

@warning_ignore("integer_division")
static func _repeated_roll_surcharge(count: int) -> int:
	return (count * (count - 1) / 2) * 3

static func _discounted_reroll(state: Dictionary, fee: int) -> int:
	return maxi(1, int(floor(fee * (1.0 - 0.1 * state.levels.reroll_discount))))

static func legacy_reroll_price(state: Dictionary, count: int) -> int:
	return maxi(1, int(floor((5.0 + 5.0 * count) * (1.0 - 0.1 * state.levels.reroll_discount))))'''),
        ('{"backpack": 50, "potion_belt": 50, "gear_offers": 50, "purchase_discount": 50, "reroll_discount": 50, "maximum_lives": 50, "restore_life": 50}',
         '{"backpack": 85, "potion_belt": 85, "gear_offers": 110, "purchase_discount": 100, "reroll_discount": 100, "maximum_lives": 110, "restore_life": 60}'),
    ])
    revise("scripts/autoload/build_state.gd", [
        ("return maxi(1, int(floor(float(base_price) * multiplier)))",
         "return maxi(sell_value_for(offer) + 1, int(floor(float(base_price) * multiplier)))"),
        ('''return maxi(1, int(floor(POTION_CATALOG.base_price(potion) * maxf(0.0, 1.0 - current_shop_discount()))))''',
         '''return maxi(potion_sell_value(potion) + 1, int(floor(POTION_CATALOG.base_price(potion) * maxf(0.0, 1.0 - current_shop_discount()))))'''),
        ("return shop_reroll_cost * 5", "return UPGRADE_CATALOG.potion_reroll_price(town_services, potion_reroll_count)"),
    ])
    revise("scripts/systems/save_system.gd", [
        ('''	if data.shop_reroll_cost != TOWN_UPGRADES.reroll_price(services, data.shop_reroll_count): return "Invalid next reroll fee."''',
         '''	var fee: int = data.shop_reroll_cost
	if fee != TOWN_UPGRADES.reroll_price(services, data.shop_reroll_count) and fee != TOWN_UPGRADES.legacy_reroll_price(services, data.shop_reroll_count):
		return "Invalid next reroll fee."'''),
        ('''	state.town_shop_slots = data.get("town_shop_slots", []).duplicate(true)''',
         '''	state.town_shop_slots = data.get("town_shop_slots", []).duplicate(true)
	if data.has("town_services"):
		state.shop_reroll_cost = TOWN_UPGRADES.reroll_price(data.town_services, state.shop_reroll_count)'''),
    ])
    revise("scripts/systems/blacksmith_service.gd", [
        ("GearItem.Tier.BASIC: 20,", "GearItem.Tier.BASIC: 35,"),
        ("GearItem.Tier.MASTER: 30,", "GearItem.Tier.MASTER: 55,"),
        ("GearItem.Tier.EPIC: 40,", "GearItem.Tier.EPIC: 75,"),
        ("GearItem.Tier.CURSED: 40,", "GearItem.Tier.CURSED: 75,"),
        ("GearItem.Tier.UNIQUE: 60,", "GearItem.Tier.UNIQUE: 110,"),
        ("GearItem.Tier.BASIC: 60,", "GearItem.Tier.BASIC: 90,"),
        ("GearItem.Tier.MASTER: 90,", "GearItem.Tier.MASTER: 130,"),
        ("GearItem.Tier.EPIC: 120,", "GearItem.Tier.EPIC: 170,"),
        ("GearItem.Tier.CURSED: 120,", "GearItem.Tier.CURSED: 170,"),
        ("GearItem.Tier.CHAOS: 150,", "GearItem.Tier.CHAOS: 220,"),
        ("GearItem.Tier.UNIQUE: 180,", "GearItem.Tier.UNIQUE: 265,"),
        ("GearItem.Tier.LEGENDARY: 240,", "GearItem.Tier.LEGENDARY: 350,"),
    ])
    revise("scripts/systems/cathedral_service.gd", [
        ('''{Tier.BASIC: 10, Tier.MASTER: 20, Tier.EPIC: 30, Tier.UNIQUE: 50,
	Tier.CURSED: 30, Tier.CHAOS: 40, Tier.LEGENDARY: 60}''',
         '''{Tier.BASIC: 35, Tier.MASTER: 55, Tier.EPIC: 75, Tier.UNIQUE: 95,
	Tier.CURSED: 75, Tier.CHAOS: 95, Tier.LEGENDARY: 120}'''),
    ])
