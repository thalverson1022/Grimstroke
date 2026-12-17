"""Summarize generated room pressure, matched combat, and earned progression."""

from collections import defaultdict
import json
from pathlib import Path
from statistics import median

from summarize_m8_journeys import account_for, load_reports

REPORTS = Path(__file__).resolve().parents[2] / "project/reports"


def artifact(report, filename):
    files = list((REPORTS / report).rglob(filename))
    if not files:
        return None
    path, = files
    return json.loads(path.read_text(encoding="utf-8"))


def matrix(raw):
    groups = defaultdict(list)
    for cell in raw["curve"]:
        groups[cell["depth"], cell["role"]].append(cell)
    census = []
    for (depth, role), cells in sorted(groups.items()):
        census.append({
            "depth": depth, "role": role, "rooms": len(cells), "biomes": sorted({r["biome"] for r in cells}),
            "median_hp": median(r["hp"] for r in cells),
            "median_window_s": median(r["window_ms"] for r in cells) / 1000,
            "median_armor": median(float(r["defenses"].get("armor", 0)) for r in cells),
            "median_required_dps": median(r["hp"] * 1000 / r["window_ms"] for r in cells),
        })
    selections = []
    for cell in raw["budget_trials"]:
        hp = cell["target"]["hp"]
        outcomes = {mode: {"wins": sum(t["won"] for t in trials), "attempts": len(trials),
                           "median_net_over_hp": median(t["net"] / hp for t in trials)}
                    for mode, trials in cell["variants"].items()}
        selections.append({k: v for k, v in cell.items() if k != "variants"} | {"outcomes": outcomes})
    bands = {}
    for low, high in ((1, 3), (8, 11), (18, 20), (25, 30)):
        variants = defaultdict(lambda: {"wins": 0, "attempts": 0})
        for cell in selections:
            if not low <= cell["contract"] <= high:
                continue
            for mode, result in cell["outcomes"].items():
                variants[mode]["wins"] += result["wins"]
                variants[mode]["attempts"] += result["attempts"]
        bands[f"C{low}–C{high}"] = dict(variants)
    return {"rooms": len(raw["curve"]), "selections": len(selections), "resolutions": raw["resolutions"],
            "census": census, "combat": selections, "bands": bands}


def journeys(report):
    path = REPORTS / report
    if not path.is_dir():
        return None
    rows = load_reports([path])
    assert account_for(rows)["pass"]
    return [{
        "seed": r["seed"], "primary": r["primary"], "cleared": r["final"]["completed_contracts"],
        "lives": r["final"]["lives"], "losses": r["losses"], "wallet": r["final"]["wallet"],
        "ending": r["outcome"], "last_monster": r["fights"][-1]["monster"],
        "last_margin": r["fights"][-1]["net_health_loss"] / r["fights"][-1]["max_hp"],
    } for r in rows]


def main():
    output = {}
    for key, report in (("baseline", "p7_m8_t7_baseline_comparisons"), ("trial", "p7_m8_t7_trial_comparisons"),
                        ("late_refinement", "p7_m8_t7_trial_b_late_matrix"),
                        ("flat_counter_trial", "p7_m8_t7_trial_c_counters")):
        raw = artifact(report, "t7_pressure.json")
        if raw:
            output[key] = matrix(raw)
    output["baseline_journeys"] = journeys("p7_m8_t7_baseline_journeys")
    output["trial_journeys"] = journeys("p7_m8_t7_trial_journeys")
    output["early_baseline"] = journeys("p7_m8_t7_early_control")
    output["early_trial"] = journeys("p7_m8_t7_early_trial")
    for label, name in (("road_control", "p7_m8_t7_planned_late_c"),
                        ("refined_planning", "p7_m8_t7_planned_late_verified")):
        plan = artifact(name, "late_planning.json")
        if not plan:
            continue
        branches = plan["road"] if label == "road_control" else {"contracts": plan["contracts"]}
        output[label] = {
            key: {"outcome": row["outcome"], "reached": row["final"]["completed_contracts"],
                  "lives": row["final"]["lives"], "losses": row["losses"],
                  "wallet": row["final"]["wallet"], "attempts": len(row["fights"])}
            for key, row in branches.items()
        }
        output[label]["resumed_generated_room"] = plan["resumed_generated_room"]
    destination = REPORTS / "p7_m8_t7_review"
    destination.mkdir(exist_ok=True)
    (destination / "difficulty_comparison.json").write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")
    for key in ("baseline", "trial", "late_refinement"):
        if key not in output:
            continue
        group = output[key]
        print(key, group["rooms"], "rooms,", group["selections"], "build/target cells")
        print([row for row in group["census"] if row["role"] == "boss" and row["depth"] in (9, 10, 18, 30)])
    for key in ("baseline_journeys", "trial_journeys", "road_control", "refined_planning"):
        print(key, output.get(key))


if __name__ == "__main__":
    main()
