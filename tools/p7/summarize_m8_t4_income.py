"""Compare T4's paired native journeys and targeted transactions."""
import json
from pathlib import Path
from statistics import median
import sys

sys.path.insert(0, "tools/p7")
from summarize_m8_journeys import REPORT_NAME, account_for, control_metrics

REPORTS = Path("project/reports")
OUT = REPORTS / "p7_m8_t4_review"


def read_report(name, artifact):
    folder = REPORTS / name
    meta = json.loads((folder / "summary.json").read_text())
    assert meta["pass"], name
    path, = folder.rglob(artifact)
    return json.loads(path.read_text())


def journeys(kind):
    folder = REPORTS / f"p7_m8_t4_{kind}"
    assert json.loads((folder / "summary.json").read_text())["pass"]
    result = {}
    for path in folder.rglob("*.json"):
        if not REPORT_NAME.fullmatch(path.name):
            continue
        row = json.loads(path.read_text())
        assert not row["errors"]
        row["source"] = str(path)
        result[(row["seed"], row["primary"], row["policy"])] = row
    assert len(result) == 6
    accounting = account_for(result.values())
    assert accounting["pass"], accounting["discrepancies"]
    return result


def compare_journeys(current, trial):
    assert set(current) == set(trial)
    rows = []
    for key in sorted(current):
        a, b = current[key], trial[key]
        now = {x["completed_contracts"]: x for x in a["checkpoints"]}
        after = {x["completed_contracts"]: x for x in b["checkpoints"]}
        matching = sorted(set(now) & set(after))
        rows.append({"seed": key[0], "primary": key[1], "policy": key[2],
                     "current_completed": a["final"]["completed_contracts"], "trial_completed": b["final"]["completed_contracts"],
                     "current_outcome": a["outcome"], "trial_outcome": b["outcome"],
                     "stage_pairs": [{"contract": stage, "current": now[stage], "trial": after[stage]} for stage in matching],
                     "current_control_count": len(a["controls"]), "trial_control_count": len(b["controls"])})
    return rows


def table(headers, rows):
    return "\n".join(["| " + " | ".join(headers) + " |", "| " + " | ".join(["---"] * len(headers)) + " |",
                      *["| " + " | ".join(map(str, row)) + " |" for row in rows]])


def main():
    current = journeys("current")
    trial = journeys("trial")
    rows = compare_journeys(current, trial)
    thief_current = read_report("p7_m8_t4_thief_current", "earned_thief_income.json")
    thief_trial = read_report("p7_m8_t4_thief_trial", "earned_thief_income.json")
    farm_trial = read_report("p7_m8_t4_farming_trial", "farming.json")
    farm_current = json.loads(next((REPORTS / "p7_m8_t4_snapshot_b").rglob("farming.json")).read_text())
    report = ["# T4 native economy comparisons",
              "Main journeys are matched by start seed and policy. Each pair can diverge as purchasing power, equipment, or outcomes change. "
              "The runs intentionally stop at ten completed contracts and skip Road calibration. The separate earned thief branches exercise the Road.",
              table(["Seed", "Primary", "Current completions", "Trial completions", "Last shared checkpoint", "Current/trial wallet"],
                    [[r["seed"], r["primary"], r["current_completed"], r["trial_completed"],
                      r["stage_pairs"][-1]["contract"] if r["stage_pairs"] else "—",
                      f'{r["stage_pairs"][-1]["current"]["wallet"]}/{r["stage_pairs"][-1]["trial"]["wallet"]}g'
                      if r["stage_pairs"] else "—"] for r in rows])]
    fields = []
    for stage in (0, 1, 2, 3, 5, 8, 10):
        pairs = [x for r in rows for x in r["stage_pairs"] if x["contract"] == stage]
        if not pairs: continue
        fields.append([stage, len(pairs), *[median(p[mode]["wallet"] for p in pairs) for mode in ("current", "trial")],
                       *[median(-p[mode]["spending"]["potion"] for p in pairs) for mode in ("current", "trial")]])
    report.append(table(["Completed contract", "Paired checkpoints", "Current median wallet", "Trial median wallet",
                         "Current median potion spending", "Trial median potion spending"], fields))
    report.append("## Thief and optional farming\n\nReal earned C1 Assassin/Thief checkpoint and earned C8 Assassin matched-room control. Combat seconds are simulated.")
    details = []
    for name, variant in (("current", thief_current), ("trial", thief_trial)):
        for kind, x in variant["branches"].items():
            details.append([name, kind, x["final"]["completed_contracts"],
                            x["final"]["wallet"] - x["initial"]["wallet"], x["final"]["lives"] - x["initial"]["lives"],
                            x.get("native_seconds", 0)])
    for name, variant in (("current", farm_current), ("trial", farm_trial)):
        for x in variant["observations"]:
            details.append([name, x["kind"], x["final"]["completed_contracts"], x["gold_delta"], x["life_delta"], x["native_seconds"]])
    report.append(table(["Curve", "Branch", "Completed contracts", "Wallet Δ", "Lives Δ", "Combat seconds"], details))
    controls = {mode: control_metrics(cases.values()) for mode, cases in (("current", current), ("trial", trial))}
    report.append("## Harder routes and equipped economic gear")
    report.append(table(["Curve", "Comparison", "Pairs", "Median extra reward gold", "Median additional losses"],
                        [[mode, key, row["pairs"], row["fight_reward_delta"].get("median", "—"),
                          row["losses_delta"].get("median", "—")]
                         for mode, metrics in controls.items() for key, row in metrics.items() if key != "outcomes"]))
    OUT.mkdir(exist_ok=True)
    (OUT / "native_comparison.md").write_text("\n\n".join(report) + "\n", encoding="utf-8")
    (OUT / "matched_journeys.json").write_text(json.dumps(rows, indent=2), encoding="utf-8")
    (OUT / "paired_controls.json").write_text(json.dumps(controls, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
