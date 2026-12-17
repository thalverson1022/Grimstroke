"""Summarize T3's five paired evaluation seeds without including calibration."""
import argparse
import json
from collections import defaultdict
from pathlib import Path
from statistics import median


def center(case, metric="net"):
    return median(trial[metric] for trial in case["trials"])


def paired(case, baseline, metric="net"):
    assert [t["seed"] for t in case["trials"]] == [t["seed"] for t in baseline["trials"]]
    ratios = [100 * (after[metric] / before[metric] - 1)
              for after, before in zip(case["trials"], baseline["trials"]) if before[metric] > 0]
    return median(ratios) if ratios else None


def rank_gear_interaction(variants):
    factors = []
    for full, only_gear, only_ranks, neither in zip(
        *(variants[name]["trials"] for name in
          ("fixed_full", "fixed_no_ranks", "fixed_crude", "fixed_crude_no_ranks"))
    ):
        if min(only_gear["net"], only_ranks["net"], neither["net"]) > 0:
            factors.append(full["net"] * neither["net"] / (only_gear["net"] * only_ranks["net"]))
    return median(factors) if factors else None


def value(number):
    return f"{number:,.1f}" if number is not None else "—"


def wins(case):
    return sum(trial["won"] for trial in case["trials"])


def med_victory(case):
    times = [t["victory_ms"] / 1000 for t in case["trials"] if t["won"] and t["victory_ms"] >= 0]
    return value(median(times)) if times else "—"


def table(head, rows):
    return "\n".join(["| " + " | ".join(head) + " |",
                      "| " + " | ".join(["---"] * len(head)) + " |",
                      *["| " + " | ".join(map(str, row)) + " |" for row in rows]])


def render(data):
    result = ["# T3 paired combat measurements",
              f"{data['resolved_attempts']:,} valid measured and calibration resolutions in the earned-checkpoint run. "
              "The Tavern and point curves may come from the separately recorded earlier run. Evaluation uses five matched combat seeds per variant.",
              "## Earned Tavern preparation",
              "Ratios use native health removed relative to the Hired Goon's HP. Each row starts from actual pre-Goon gear and budget earned on seed 3001."]
    early = []
    for row in data["early"]:
        if row["status"] != "earned_goon":
            early.append([row["primary"], row["status"], "—", "—"])
            continue
        variants = row["variants"]
        cells = []
        for key in ("original_policy", "corrected_same_bar", "corrected_bar"):
            variant = variants[key]
            cells.append(f"{value(100 * center(variant) / row['target']['hp'])}% · {wins(variant)}/5")
        early.append([row["primary"], *cells])
    result.append(table(["Primary", "Existing ranks and policy bar", "Corrected ranks and same bar", "Corrected ranks and chosen bar"], early))
    result.extend(["## Talent curves on common gear", "DPS on the same undefended target and the Crude Dagger, after adapting the skill sequence at the displayed budgets. The path spends one legal point at a time. After unlocking the designated secondary, the output also isolates its innate effect at the same rank map."])
    rows = []
    budgets = (0, 3, 6, 9, 12, 18, 25, 36, 45)
    for curve in data["curves"]:
        lookup = {point["points"]: point for point in curve["points"]}
        rows.append([curve["primary"], curve["policy"], *[value(center(lookup[i]["adapted"], "dps")) for i in budgets],
                     value(paired(lookup[9]["secondary_only_fixed"], lookup[9]["no_secondary_fixed"]))])
    result.append(table(["Primary", "Allocation", *map(str, budgets), "Secondary innate % on Stab"], rows))
    result.append("Largest fixed-bar step in each curve. A point can cross a threshold or trigger primary per-point bonuses, so a step is the total effect at that point.")
    steps = []
    for curve in data["curves"]:
        adjacent = zip(curve["points"][1:], curve["points"])
        step, gain = max(((a, paired(a["fixed"], b["fixed"])) for a, b in adjacent
                          if a["points"] != 9), key=lambda pair: pair[1])
        steps.append([curve["primary"], curve["policy"], int(step["points"]), ", ".join(step["rank_purchase"]), value(gain)])
    result.append(table(["Primary", "Allocation", "Budget", "Purchased rank", "Paired DPS gain %"], steps))
    result.extend(["## Earned checkpoints and the next offered boss",
                   "DPS is median native full-window DPS. Damage margin is net health removed divided by the boss's HP. The same boss and seeds are used for each comparison within a row. The offered boss can differ between rows. A completed C10 checkpoint tests its next offered C11 boss. Gear/rank factors use one universally legal Stab bar. An interaction factor above 1 means the combined gain exceeds the product of the two isolated gains; near-zero outcomes make this ratio unstable."])
    rows = []
    grouped = defaultdict(list)
    for row in data["checkpoints"]:
        v = row["variants"]
        best = v["adapted"]
        grouped[row["source"]["completed_contracts"]].append((center(best, "dps"), center(best) / row["boss"]["hp"]))
        rows.append([row["input"], row["boss"]["name"], value(center(v["earned_bar"], "dps")),
                     value(center(best, "dps")), f"{center(best) / row['boss']['hp']:.2f}×, {wins(best)}/5",
                     value(paired(v["fixed_full"], v["fixed_no_ranks"])),
                     value(paired(v["fixed_full"], v["fixed_crude"])),
                     value(rank_gear_interaction(v)),
                     value(paired(best, v["crude_adapted"]))])
    result.append(table(["Earned checkpoint", "Boss", "Existing bar DPS", "Adapted DPS", "Margin and wins",
                         "Ranks on earned gear %", "Gear on same ranks %", "Interaction factor", "Earned vs crude, adapted %"], rows))
    result.append(table(["Completed contracts", "Selected builds", "Adapted DPS span", "Boss margin span"],
                        [[stage, len(pairs), f"{value(min(p[0] for p in pairs))}–{value(max(p[0] for p in pairs))}",
                          f"{min(p[1] for p in pairs):.2f}–{max(p[1] for p in pairs):.2f}×"]
                         for stage, pairs in sorted(grouped.items())]))
    result.extend(["## Preparation and matchup controls",
                   "The Boar comparisons end at lethal. Compare wins and time to victory when variants reach the same health-removal cap. The Smoke Bomb is a conditional Basic consumable unless recorded as purchased from that checkpoint's actual stock. Blessing rows with designated outcomes are conditional inputs. Actual Forge and ritual transactions spend earned resources on detached copies."])
    for row in data["checkpoints"]:
        if "preparation" not in row:
            continue
        s = row["preparation"]
        base = s["variants"]["boar"]
        result.append(f"### {row['input']}")
        result.append(f"Smoke purchased from stock: {s['smoke_purchased_from_actual_stock']}. "
                      f"Forge cost: {s['forge']['cost']}g. "
                      f"Actual blessing: {', '.join(b['id'] for b in s['native_blessings']) or 'none'}.")
        result.append(table(["Variant", "Median net damage", "Wins", "Median winning seconds", "Paired net gain %"],
                            [[name, value(center(case)), f"{wins(case)}/5", med_victory(case),
                              value(paired(case, row["variants"]["adapted"] if not name.startswith("boar") else base))]
                             for name, case in s["variants"].items()]))
    return "\n\n".join(result) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    artifact, = args.report.rglob("power_study.json")
    data = json.loads(artifact.read_text(encoding="utf-8"))
    args.output.write_text(render(data), encoding="utf-8")


if __name__ == "__main__":
    main()
