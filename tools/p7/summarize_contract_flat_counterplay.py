"""Audit the matched contract trials and report damage, wins, and rescued losses."""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import statistics


FIXTURES = Path(__file__).resolve().parents[2] / "project/data/playtest"
PRIMARIES = ("assassin", "bladedancer", "shadow")


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def metrics(rows, control):
    pairs = list(zip(control, rows, strict=True))
    assert all(a["seed"] == b["seed"] for a, b in pairs)
    deltas = [(b["damage"] - a["damage"], a["damage"]) for a, b in pairs]
    original = sum(a for _, a in deltas)
    return {"fights": len(rows), "wins": sum(r["win"] for r in rows),
            "control_wins": sum(r["win"] for r in control),
            "rescued": sum(not a["win"] and b["win"] for a, b in pairs),
            "lost": sum(a["win"] and not b["win"] for a, b in pairs),
            "mean_dps": round(statistics.mean(r["dps"] for r in rows), 2),
            "damage_change_pct": round(100 * sum(d for d, _ in deltas) / original, 2) if original else None,
            "median_paired_damage_change_pct": round(statistics.median(100 * d / a for d, a in deltas if a), 2)
            if any(a for _, a in deltas) else None}


def audit_trials(rows, seeds, case):
    assert [row["seed"] for row in rows] == seeds
    for row in rows:
        assert row["win"] == (row["damage"] >= case["hp"])
        assert abs(row["margin"] - (row["damage"] - case["hp"])) < 0.001


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plan", type=Path)
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    plan = read(args.plan)
    panels = defaultdict(lambda: ([], []))
    records = []
    for band, group in plan["bands"].items():
        for primary in PRIMARIES:
            folder = args.report / f"{band}_{primary}"
            assert read(folder / "summary.json")["pass"], folder
            native = read(folder / "counterplay.json")
            assert (native["band"], native["bracket"], native["primary"]) == (band, group["bracket"], primary)
            fixture = FIXTURES / f"{native['bracket']}_{primary}.json"
            assert native["fixture_sha256"] == hashlib.sha256(fixture.read_bytes()).hexdigest()
            seeds = native["seeds"]
            assert len(seeds) == len(set(seeds)) == 8 and set(seeds).isdisjoint(native["calibration"])
            for case in group["cases"]:
                row = native["cases"][case["id"]]
                audit_trials(row["live"], seeds, case)
                assert {int(value) for value in row["stages"]} == set(case["values"])
                for value, stage in row["stages"].items():
                    arms = stage["arms"]
                    control = arms["fixed"]
                    for arm, trials in arms.items():
                        audit_trials(trials, seeds, case)
                        assert len(control) == len(trials)
                        for fixed, trial in zip(control, trials, strict=True):
                            changed = f"starting_{case['axis']}"
                            other = "starting_absorb" if case["axis"] == "block" else "starting_block"
                            assert fixed[changed] == int(value) and fixed[other] == case[other.removeprefix("starting_")]
                            if arm.endswith("_bomb"):
                                assert fixed[changed] - trial[changed] == {"master_bomb": 25, "epic_bomb": 60, "legendary_bomb": 150}[arm]
                                assert fixed[other] == trial[other]
                    values = {"live": metrics(row["live"], row["live"]),
                              "fixed": metrics(control, row["live"]),
                              **{arm: metrics(trials, control) for arm, trials in arms.items() if arm != "fixed"}}
                    for arm, trials in {"live": row["live"], **arms}.items():
                        if arm == "gear" and row["gear_already_equipped"]:
                            continue
                        comparison = row["live"] if arm in ("fixed", "live") else control
                        for key in ((band, "all", arm), (band, "high" if int(value) == max(case["values"]) else "low", arm),
                                    ("all", case["axis"], arm), ("all", "all", arm)):
                            combined, baseline = panels[key]
                            combined.extend(trials)
                            baseline.extend(comparison)
                    records.append({"band": band, "level": case["level"], "primary": primary, "case": case["id"],
                                    "name": case["name"], "native_value": case[case["axis"]], "trial_value": int(value),
                                    "fixed_macro": row["fixed_macro"], "retuned_macro": stage["retuned_macro"],
                                    "gear": row["gear"], "gear_replaces": row["gear_replaces"], "metrics": values})
    summary = {"panels": {"/".join(key): metrics(*panel) for key, panel in sorted(panels.items())}, "records": records}
    (args.report / "comparison.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    for label in ("c10/high", "c15_18/high", "c25_30/high", "all/all"):
        print(label)
        for arm in ("live", "fixed", "retuned", "master_bomb", "epic_bomb", "legendary_bomb", "speed", "tears", "gear"):
            row = summary["panels"].get(f"{label}/{arm}")
            if row:
                print(f"  {arm:15s} {row['wins']:3d}/{row['fights']:3d} from {row['control_wins']:3d}, "
                      f"+{row['rescued']}/-{row['lost']} clears, median damage {row['median_paired_damage_change_pct']}%")


if __name__ == "__main__":
    main()
