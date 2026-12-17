"""Audit and summarize the paired Middle/Late Boarceratops adaptation study."""

import argparse
import hashlib
import json
from pathlib import Path
import statistics


PROJECT = Path(__file__).resolve().parents[2] / "project"
FIXTURES = PROJECT / "tests" / "fixtures" / "m8_reference_builds"
PLAYTEST_BUILDS = PROJECT / "data" / "playtest"
PRIMARIES = ("assassin", "bladedancer", "shadow", "thief")
PROFILES = {"live": (60, 60), **{f"{kind}_{value}": (value, 60) if kind == "block" else (60, value)
                               for kind in ("block", "absorb") for value in (120, 250, 500)}}


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def audit(report, bracket, primary, prior):
    assert read(report / "summary.json")["pass"], report
    data = read(report / "boar_adaptation.json")
    assert (data["bracket"], data["primary"], data["points"]) == (bracket, primary, 36 if bracket == "middle" else 45)
    fixture = PLAYTEST_BUILDS / f"{bracket}_{primary}.json"
    assert data["fixture_sha256"] == hashlib.sha256(fixture.read_bytes()).hexdigest()
    for key in ("screen_seed", "tuning_seeds", "holdout_seeds"):
        assert data[key] == prior[key]
    assert set(data["cases"]) == set(PROFILES)
    for key, pair in PROFILES.items():
        case = data["cases"][key]
        assert (case["block"], case["absorb"]) == pair
        for label in ("fixed", "adapted"):
            rows = case[label]
            assert [row["seed"] for row in rows] == prior["holdout_seeds"]
            for row in rows:
                assert (row["clear_ms"] is not None) == (row["damage"] >= 100000)
                assert row["clear_ms"] is None or 0 <= row["clear_ms"] <= 60000
        if case["block_ignored"]:
            assert data["finders_keepers_rank"] == 2 and key.startswith("block_")
            assert case["fixed"] == case["adapted"] == data["cases"]["live"]["fixed"]
    return data


def measure(case):
    fixed, adapted = case["fixed"], case["adapted"]
    a, b = (statistics.mean(row["dps"] for row in rows) for rows in (fixed, adapted))
    times = [[row["clear_ms"] for row in rows if row["clear_ms"] is not None] for rows in (fixed, adapted)]
    paired = [f["clear_ms"] - t["clear_ms"] for f, t in zip(fixed, adapted, strict=True)
              if f["clear_ms"] is not None and t["clear_ms"] is not None]
    return {"fixed_dps": round(a, 1), "adapted_dps": round(b, 1),
            "dps_change_pct": round(100 * (b / a - 1), 2) if a else None,
            "fixed_clears": len(times[0]), "adapted_clears": len(times[1]),
            "paired_median_ms_saved": statistics.median(paired) if paired else None,
            "adapted_macro": case["adapted_names"], "adapted_macro_ids": case["adapted_ids"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    prior = read(FIXTURES / "boarceratops_macros.json")
    summary = {}
    for bracket in ("middle", "late"):
        for primary in PRIMARIES:
            name = f"{bracket}_{primary}"
            data = audit(args.report / name, bracket, primary, prior)
            summary[name] = {"fixture_sha256": data["fixture_sha256"], "candidates": data["candidate_count"],
                             "fixed_macro": data["fixed_names"], "fixed_macro_ids": data["fixed_ids"],
                             "cases": {key: measure(data["cases"][key]) for key in PROFILES}}
            print(name, summary[name]["fixed_macro"], "candidates", data["candidate_count"])
            for key, case in summary[name]["cases"].items():
                print(f"  {key:10} {case['fixed_dps']:8.1f} -> {case['adapted_dps']:8.1f} "
                      f"({case['dps_change_pct']}%), {case['fixed_clears']} -> {case['adapted_clears']} clears, "
                      f"paired median ms saved {case['paired_median_ms_saved']}")
    (args.report / "comparison.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
