"""Summarize the matched T6 price experiments and earned wallets."""

from collections import Counter
import json
from pathlib import Path

from summarize_m8_journeys import account_for, distribution, load_reports


REPORTS = Path(__file__).resolve().parents[2] / "project/reports"
DEPTHS = (0, 1, 3, 8, 10, 13, 15, 18)


def economy_at(report, depth):
    row = next((checkpoint for checkpoint in report["checkpoints"]
                if checkpoint["completed_contracts"] == depth), None)
    if row is None:
        return None
    return {
        "wallet": row["wallet"], "lives": row["lives"], "stocks": {
            "gear": len(row["gear_stock"]), "potions": len(row["potion_stock"]),
            "restoration_visible": any(item["id"] == "restore_life" and not item["sold"]
                                       for item in row["relic_stock"]),
        },
        "rewards_before_spending": row["income"]["fight_reward"] + row["income"]["theft"],
        "resale": row["income"]["resale"], "spending": row["spending"],
    }


def summarize(rows):
    assert account_for(rows)["pass"]
    cases = []
    for row in rows:
        checkpoints = {depth: economy_at(row, depth) for depth in DEPTHS}
        cases.append({
            "seed": row["seed"], "primary": row["primary"], "policy": row["policy"],
            "reached": row["final"]["completed_contracts"], "outcome": row["outcome"],
            "completed_checkpoints": checkpoints, "final_wallet": row["final"]["wallet"],
            "final_spending": row["final"]["spending"],
            "final_gear": dict(Counter(item["tier"] for item in row["final"]["equipped"])),
        })
    progression = {}
    for depth in DEPTHS:
        snapshots = [case["completed_checkpoints"][depth] for case in cases
                     if case["completed_checkpoints"][depth] is not None]
        progression[depth] = {
            "wallet": distribution(snapshot["wallet"] for snapshot in snapshots),
            "gross": distribution(snapshot["rewards_before_spending"] for snapshot in snapshots),
            "net_spend": distribution(-sum(snapshot["spending"].values()) for snapshot in snapshots),
            "restoration_visible": sum(snapshot["stocks"]["restoration_visible"] for snapshot in snapshots),
        }
    first_gross = []
    first_net = []
    for case in cases:
        start, end = (case["completed_checkpoints"][i] for i in (0, 1))
        if start is not None and end is not None:
            first_gross.append(end["rewards_before_spending"] - start["rewards_before_spending"])
            first_net.append(end["wallet"] - start["wallet"])
    return {"checkpoints": progression, "cases": cases, "first_contract_gross": distribution(first_gross),
            "first_contract_wallet_delta": distribution(first_net)}


def main():
    cohorts = {
        "control": ["p7_m8_t5_trial_journeys"],
        "candidate_a": ["p7_m8_t6_trial_journeys"],
        "candidate_b": ["p7_m8_t6_trial_b_shadow", "p7_m8_t6_trial_b_other"],
        "late_control": ["p7_m8_t6_late_control"],
        "late_candidate_a": ["p7_m8_t6_late_trial"],
    }
    output = {}
    for name, paths in cohorts.items():
        if not all((REPORTS / path / "summary.json").is_file() for path in paths):
            continue
        output[name] = summarize(load_reports([REPORTS / path for path in paths]))
        print(name, [(row["seed"], row["primary"], row["policy"], row["reached"])
                     for row in output[name]["cases"]])
    for name in ("p7_m8_t6_wallet_control", "p7_m8_t6_wallet_trial", "p7_m8_t6_wallet_b_verified",
                 "p7_m8_t6_trial_b_stacked"):
        probe = list((REPORTS / name).rglob("t6_prices.json"))
        if probe:
            output[name] = json.loads(probe[0].read_text(encoding="utf-8"))
    directory = REPORTS / "p7_m8_t6_review"
    directory.mkdir(exist_ok=True)
    (directory / "pricing_comparison.json").write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
