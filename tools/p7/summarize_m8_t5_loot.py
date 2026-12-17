"""Compare isolated T5 loot tests and matched Adventure journeys."""

from collections import Counter
import json
from pathlib import Path
from statistics import median

from summarize_m8_journeys import account_for, acquired_rarities, load_reports


REPORTS = Path(__file__).resolve().parents[2] / "project/reports"
TIERS = ("Basic", "Master", "Epic", "Cursed", "Chaos", "Unique", "Legendary")


def read(report, name):
    path, = (REPORTS / report).rglob(name)
    return json.loads(path.read_text(encoding="utf-8"))


def summarize_loot(data):
    rows = []
    for depth in data["depths"]:
        for cell in depth["cells"]:
            for source, sample in cell["sources"].items():
                quality = sample["quality_by_tier"]
                rows.append({
                    "depth": depth["depth"], "magic_find": cell["magic_find"], "source": source,
                    "sets": sample["sets"], "items": sample["offers"],
                    "tier_share": {tier: sample["counts"][tier] / sample["offers"] for tier in TIERS},
                    "sets_with_tier": sample["sets_with_tier"],
                    "tier_hit_intervals": sample["sets_with_tier_wilson95"],
                    "fit_2plus": {fit: sum(row["beneficial_fit_2plus"][fit] for row in quality.values())
                                  for fit in ("physical", "elemental", "economy")},
                    "slots_generated": len(set().union(*(row["slots"] for row in quality.values()))),
                    "range_samples": sum(row["supported_positive_affixes"] for row in quality.values()),
                    "range_position_sum": sum(row["range_position_sum"] for row in quality.values()),
                    "drawbacks": sum(row["drawbacks"] for row in quality.values()),
                    "unidentified": sum(row["unidentified"] for row in quality.values()),
                })
    return {"cells": rows, "weights": {row["depth"]: row["shop_weights"] for row in data["depths"]},
            "potions": data["potions"], "knives": data["knives_c10_mf0"]["sets_with_tier"]}


def summarize_shop(data):
    assert data["complete"]
    rows = []
    for branch in data["branches"]:
        paid = branch["batches"][1:]
        offers = [offer for batch in paid for offer in batch["offers"]]
        upgrades = [offer for batch in paid for offer in batch["offers"]
                    if offer["power_delta"] is not None and offer["power_delta"] > 0
                    and offer["price"] <= batch["wallet"]]
        rows.append({
            "magic_find": branch["magic_find"], "reroll_fees": [batch["fee"] for batch in paid],
            "offers_on_rerolls": len(offers), "tiers_on_rerolls": dict(Counter(o["tier"] for o in offers)),
            "initial_stock": [offer["signature"] for offer in branch["batches"][0]["offers"]],
            "rerolled_stock": [[offer["signature"] for offer in batch["offers"]] for batch in paid],
            "upgrade_prices": [offer["price"] for offer in upgrades],
            "upgrade_slots": sorted({offer["slot"] for offer in upgrades}),
        })
    return {"checkpoint_sha256": data["checkpoint_sha256"], "earned_through": data["earned_through"],
            "earned_wallet": data["wallet_before_capacity_sale"], "capacity_sale": data["capacity_sale"],
            "outfits": rows}


def summarize_journey(row):
    reached = row["final"]["completed_contracts"]
    last = row["final"]
    c10 = next((checkpoint for checkpoint in row["checkpoints"] if checkpoint["completed_contracts"] == 10), None)
    acquired = acquired_rarities(row)
    elite_wins = sum(f.get("role") == "elite" and f["won"] for f in row["fights"])
    shop_offers_examined = sum(len(e.get("gear_stock", [])) for e in row["checkpoints"])
    first_premium = {tier: next((item for item in sorted(acquired, key=lambda item: item["contract"])
                                if item["tier"] == tier), None) for tier in ("LEGENDARY", "UNIQUE")}
    return {
        "reached": reached, "wallet": last["wallet"], "spending": last["spending"], "lives": last["lives"],
        "selected_trees": last["trees"], "elite_wins": elite_wins,
        "shop_offers_at_recorded_checkpoints": shop_offers_examined,
        "first_premium": first_premium,
        "premium_item_totals": dict(Counter(item["tier"] for item in acquired if item["tier"] in first_premium)),
        "equipment_changes": sum(event["kind"] == "equip" for event in row["events"]),
        "c10_equipment": [{key: item[key] for key in ("slot", "tier", "name", "affixes")}
                          for item in c10["equipped"]] if c10 else None,
        "c10_equipped_drawbacks": sum(affix["drawback"] for item in c10["equipped"]
                                     for affix in item["affixes"]) if c10 else None,
        "pressure_controls": [{
            "kind": branch["kind"], "through": branch["source_completed_contracts"],
            "outcome": branch["outcome"], "lives": branch["final"]["lives"],
            "gold_delta": branch["final"]["wallet"] - branch["initial"]["wallet"],
            "elite_wins": sum(fight["won"] and fight["role"] == "elite" for fight in branch["fights"]),
            "premium_claims": [event["chosen"]["tier"] for event in branch["events"]
                               if event["kind"] == "reward_gear" and event["chosen"]
                               and event["chosen"]["tier"] in first_premium],
        } for branch in row["controls"] if branch["kind"].startswith("pressure_")],
    }


def main():
    control_shops = summarize_shop(read("p7_m8_t5_loot_control", "t5_shop.json"))
    trial_shops = summarize_shop(read("p7_m8_t5_loot_trial", "t5_shop.json"))
    assert control_shops["checkpoint_sha256"] == trial_shops["checkpoint_sha256"]
    control = load_reports([REPORTS / "p7_m8_t4_trial"])
    trial = load_reports([REPORTS / "p7_m8_t5_trial_journeys"])
    assert len(control) == len(trial) == 6
    assert account_for(control + trial)["pass"]
    pairs = []
    for old, new in zip(control, trial, strict=True):
        identity = ("seed", "primary", "policy")
        assert all(old[key] == new[key] for key in identity)
        pairs.append({key: old[key] for key in identity} | {
            "control": summarize_journey(old), "trial": summarize_journey(new),
        })
    destination = REPORTS / "p7_m8_t5_review"
    destination.mkdir(exist_ok=True)
    out = {"control": summarize_loot(read("p7_m8_t5_ranges_control", "t5_loot.json")),
           "trial": summarize_loot(read("p7_m8_t5_ranges_trial", "t5_loot.json")),
           "paid_shop_control": control_shops, "paid_shop_trial": trial_shops, "journeys": pairs}
    (destination / "loot_comparison.json").write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")
    for cohort in ("control", "trial"):
        survivors = [pair[cohort] for pair in pairs if pair[cohort]["c10_equipment"] is not None]
        print(cohort, len(survivors), "C10 survivors")
        if survivors:
            print("  wallet", median(row["wallet"] for row in survivors))
            print("  equipped", Counter(item["tier"] for row in survivors for item in row["c10_equipment"]))


if __name__ == "__main__":
    main()
