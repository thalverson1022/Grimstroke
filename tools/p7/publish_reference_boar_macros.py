"""Audit paired Boarceratops reports and save the selected macros for a bracket."""

import argparse
import hashlib
import json
from pathlib import Path
import statistics


PROJECT = Path(__file__).resolve().parents[2] / "project"
FIXTURES = PROJECT / "tests" / "fixtures" / "m8_reference_builds"
PLAYTEST_BUILDS = PROJECT / "data" / "playtest"
PRIMARIES = ("assassin", "bladedancer", "shadow", "thief")
BRACKET_POINTS = {"early": 15, "middle": 36}


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def select_report(directory, primary, bracket):
    assert read(directory / "summary.json")["pass"], directory
    reports = list((directory / "artifacts").rglob("boar_study.json"))
    assert len(reports) == 1, directory
    report = read(reports[0])
    fixture = PLAYTEST_BUILDS / f"{bracket}_{primary}.json"
    build = read(fixture)["build"]
    assert report.get("bracket", "middle") == bracket
    assert report.get("talent_points", 36) == build["earned_talent_points"] == BRACKET_POINTS[bracket]
    assert report["primary"] == primary and report["secondary"] == build["secondary_tree_id"]
    assert report["fixture"] == fixture.name and report["baseline_verified"]
    assert report["fixture_sha256"] == hashlib.sha256(fixture.read_bytes()).hexdigest()
    assert report["basic"]["macro"] == build["rotation_skill_ids"]
    assert 1 <= len(report["tailored"]["macro"]) <= 10
    assert set(report["tailored"]["macro"]) <= set(report["unlocked"])
    seeds = report["holdout_seeds"]
    assert len(seeds) == len(set(seeds)) == 20
    assert set(seeds).isdisjoint([report["screen_seed"], *report["tuning_seeds"]])
    for group in ("basic", "tailored"):
        rows = report[group]["trials"]
        assert [row["seed"] for row in rows] == seeds
        for row in rows:
            assert (row["damage"] >= report["target"]["hp"]) == (row["clear_ms"] is not None)
            assert row["clear_ms"] is None or 0 <= row["clear_ms"] <= report["target"]["window_ms"]
            # Native DPS counts direct and tick damage. Flat health removal also counts toward a clear.
            assert 0 <= row["dps"] <= row["damage"] / (report["target"]["window_ms"] / 1000) + 0.01
    return report


def metrics(rows):
    dps = [row["dps"] for row in rows]
    damage = [row["damage"] for row in rows]
    times = [row["clear_ms"] for row in rows if row["clear_ms"] is not None]
    return {
        "mean_dps": round(statistics.mean(dps), 1),
        "dps_range": [round(min(dps), 1), round(max(dps), 1)],
        "median_window_hp_removed": round(statistics.median(damage), 1),
        "max_window_hp_removed": round(max(damage), 1),
        "clears": len(times),
        "median_clear_ms": statistics.median(times) if times else None,
        "clear_range_ms": [min(times), max(times)] if times else None,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prefix", help="Report prefix shared by the four primary report folders")
    parser.add_argument("--bracket", choices=BRACKET_POINTS, default="middle")
    args = parser.parse_args()
    reports = [select_report(PROJECT / "reports" / f"{args.prefix}_{p}", p, args.bracket) for p in PRIMARIES]
    shared = {key: reports[0][key] for key in ("target", "screen_seed", "tuning_seeds", "holdout_seeds")}
    if args.bracket == "early":
        middle = read(FIXTURES / "boarceratops_macros.json")
        assert all(middle[key] == value for key, value in shared.items())
    profiles = {}
    for report in reports:
        assert all(report[key] == value for key, value in shared.items())
        basic, tailored = report["basic"], report["tailored"]
        pairs = list(zip(basic["trials"], tailored["trials"], strict=True))
        time_saved = [b["clear_ms"] - t["clear_ms"] for b, t in pairs
                      if b["clear_ms"] is not None and t["clear_ms"] is not None]
        profiles[report["primary"]] = {
            "fixture": report["fixture"],
            "fixture_sha256": report["fixture_sha256"],
            "basic_macro": basic["macro"],
            "tailored_macro": tailored["macro"],
            "sequences_screened": report["screened"],
            "finalists_calibrated": report["finalists"],
            "basic_holdout": metrics(basic["trials"]),
            "tailored_holdout": metrics(tailored["trials"]),
            "paired_dps_gains": sum(t["dps"] > b["dps"] for b, t in pairs),
            "paired_new_clears": sum(b["clear_ms"] is None and t["clear_ms"] is not None for b, t in pairs),
            "paired_median_ms_saved_on_shared_clears": statistics.median(time_saved) if time_saved else None,
        }
        if "names" in basic and "names" in tailored:
            profiles[report["primary"]]["basic_names"] = basic["names"]
            profiles[report["primary"]]["tailored_names"] = tailored["names"]
    filename = "boarceratops_macros.json" if args.bracket == "middle" else "boarceratops_early_macros.json"
    destination = FIXTURES / filename
    study = {"bracket": args.bracket, "talent_points": BRACKET_POINTS[args.bracket], **shared, "profiles": profiles}
    destination.write_text(json.dumps(study, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(profiles, indent=2))


if __name__ == "__main__":
    main()
