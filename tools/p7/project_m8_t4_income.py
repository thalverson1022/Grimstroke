"""Project the trial victory curve onto the frozen T2 receipts and purchases."""
import json
from math import floor
from pathlib import Path
import re
from statistics import median

REPORTS = Path("project/reports")
OUT = REPORTS / "p7_m8_t4_review"
PATTERN = re.compile(r"\d+_(assassin|bladedancer|shadow|thief)_(ordinary|competent|optimized)\.json")


def payout(row):
    base = row["base_reward_gold"]
    cap = min(24, floor(0.75 * base))
    excess = max(0, row["overkill_damage"])
    full_bonus = min(50, 10 * floor(excess / 100))
    has_greeves = full_bonus > 0 and row["overkill_gold"] == 2 * full_bonus
    overkill = min(cap, 6 * floor(min(400, excess) / 100)) * (2 if has_greeves else 1)
    find = row["stats"]["gold_reward_multiplier"]
    gain = max(0, find - 1)
    tapered = min(1, find) + gain / (1 + 0.5 * gain)
    midas = sum(potion.get("id") == "touch_of_midas" for potion in row["potions"])
    return floor((base + overkill) * tapered * (1 + midas))


def describe(values):
    return {"n": len(values), "min": min(values), "median": median(values), "max": max(values)}


def main():
    reports = [json.loads(path.read_text()) for primary in ("assassin", "bladedancer", "shadow", "thief")
               for path in (REPORTS / f"p7_m8_t2_final_{primary}").rglob("*.json") if PATTERN.fullmatch(path.name)]
    assert len(reports) == 96
    rows = []
    for report in reports:
        actual = {}
        trial = {}
        for fight in report["fights"]:
            number = fight["contract"]
            if number < 1 or not fight["won"] or "reward_gold" not in fight:
                continue
            actual[number] = actual.get(number, 0) + fight["reward_gold"]
            trial[number] = trial.get(number, 0) + payout(fight)
        checkpoints = {row["completed_contracts"]: row for row in report["checkpoints"]}
        previous = None
        for depth, checkpoint in sorted(checkpoints.items()):
            delta = sum(trial[c] - val for c, val in actual.items() if c <= depth)
            projected = checkpoint["wallet"] + delta
            row = {"seed": report["seed"], "primary": report["primary"], "policy": report["policy"],
                   "depth": depth, "actual_wallet": checkpoint["wallet"], "trial_wallet": projected}
            if depth == 1 and previous:
                row["actual_c1_net"] = checkpoint["wallet"] - previous["actual_wallet"]
                row["trial_c1_net"] = projected - previous["trial_wallet"]
            rows.append(row)
            previous = row
    by_depth = {}
    for depth in (0, 1, 2, 3, 5, 8, 10, 13, 15, 18):
        samples = [row for row in rows if row["depth"] == depth]
        by_depth[str(depth)] = {mode: describe([r[mode] for r in samples]) for mode in ("actual_wallet", "trial_wallet")}
        by_depth[str(depth)]["negative_projection"] = sum(r["trial_wallet"] < 0 for r in samples)
    c1 = [r for r in rows if "trial_c1_net" in r]
    net = {mode: describe([r[mode] for r in c1]) for mode in ("actual_c1_net", "trial_c1_net")}
    result = {"scope": "Static payout projection on recorded T2 outcomes and spending. Does not predict what purchases, damage, or victories a smaller wallet could sustain. A negative result flags an unaffordable unchanged basket. Main journeys had no Cathedral reward-charge spend. Gear/reroll acquisition, theft, and resale are held at recorded values.",
              "cohort": len(reports), "depths": by_depth, "paired_first_contract_net": net, "rows": rows}
    OUT.mkdir(exist_ok=True)
    (OUT / "historical_projection.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(json.dumps({"depths": by_depth, "paired_first_contract_net": net}, indent=2))


if __name__ == "__main__":
    main()
