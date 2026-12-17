"""Audit seeded Armor and Shred diagnostics and collect comparable metrics."""

import argparse
import hashlib
import json
from pathlib import Path
import statistics


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def audit(folder):
    assert read(folder / "summary.json")["pass"], folder
    report = read(folder / "armor_study.json")
    path = Path((folder / "source_path.txt").read_text(encoding="utf-8"))
    assert hashlib.sha256(path.read_bytes()).hexdigest() == report["source_sha256"]
    source = read(path)
    assert report["completed"] == source["completed_contract_count"]
    assert report["points"] == source["build"]["earned_talent_points"]
    if report["band"] == "c10":
        assert report["points"] == 33 and report["completed"] == 9
    assert len(report["seeds"]) == len(set(report["seeds"])) == 6
    return report


def summarize(rows, seeds, hp):
    assert [row["seed"] for row in rows] == seeds
    for row in rows:
        assert row["wins"] == (row["damage"] >= hp)
        assert row["min_armor"] <= row["initial_armor"]
        assert 0 <= row["nonpositive_ms"] <= row["window_ms"]
        assert row["first_nonpositive_ms"] == -1 or 0 <= row["first_nonpositive_ms"] <= row["window_ms"]
    times = [row["first_nonpositive_ms"] for row in rows if row["first_nonpositive_ms"] >= 0]
    return {"dps": round(statistics.mean(r["dps"] for r in rows), 1),
            "wins": sum(r["wins"] for r in rows), "initial_armor": rows[0]["initial_armor"],
            "median_min_armor": statistics.median(r["min_armor"] for r in rows),
            "median_peak_shred": statistics.median(r["peak_shred"] for r in rows),
            "armor_zero_runs": len(times), "median_time_to_zero_ms": statistics.median(times) if times else None,
            "mean_nonpositive_time_pct": round(statistics.mean(100 * r["nonpositive_ms"] / r["window_ms"] for r in rows), 1)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("census", type=Path)
    parser.add_argument("replays", type=Path)
    parser.add_argument("strength", type=Path)
    args = parser.parse_args()
    assert read(args.census / "summary.json")["pass"]
    census = read(args.census / "armor_census.json")
    plan = read(args.census / "armor_plan.json")
    ranges = {}
    for band, bounds in {"c10": (10, 10), "c15_18": (15, 18), "c25_30": (25, 30)}.items():
        for role in ("elite", "boss"):
            sampled = [r for r in census["encounters"] if bounds[0] <= r["level"] <= bounds[1] and r["role"] == role]
            values = [r["armor"] for r in sampled if r["armor"] > 0]
            ranges[f"{band}/{role}"] = {"sampled": len(sampled), "positive": len(values), "min": min(values),
                                        "median": statistics.median(values), "max": max(values)}
    profiles = {}
    for folder in sorted(p for p in args.replays.iterdir() if p.is_dir()):
        d = audit(folder)
        output = {key: d[key] for key in ("band", "primary", "secondary", "points", "completed", "shred_per_stack",
                                          "stack_cap", "armor_bypass", "blood_vile_stock")}
        cases = {}
        for role, case in d["cases"].items():
            original, = [f for f in plan["bands"][d["band"]] if f["role"] == role]
            assert d["completed"] < original["level"]
            assert all(case[key] == original[key] for key in ("level", "armor", "hp", "window_ms", "block", "absorb"))
            assert set(map(float, case["stages"])) == {0, 1, 1.5, 2}
            stages = {}
            for multiplier, stage in case["stages"].items():
                assert abs(stage["armor"] - float(multiplier) * case["armor"]) <= 0.5
                stages[multiplier] = {"armor": stage["armor"],
                                      "arms": {arm: summarize(rows, d["seeds"], case["hp"]) for arm, rows in stage["arms"].items()}}
            cases[role] = {"name": case["case"], "level": case["level"], "fixed_macro": case["fixed"], "stages": stages}
        output["cases"] = cases
        profiles[folder.name] = output
    assert len(profiles) == 9
    strength = {}
    for folder in sorted(p for p in args.strength.iterdir() if p.is_dir()):
        d = audit(folder)
        fixed = read(args.replays / folder.name / "armor_study.json")
        room = d["cases"]["boss"]
        ladder = room["strength_ladder"]
        assert room["fixed"] == fixed["cases"]["boss"]["fixed"]
        assert ladder["100"]["native"] == fixed["cases"]["boss"]["stages"]["1.0"]["arms"]["native"]
        assert ladder["100"]["blood_vile"] == fixed["cases"]["boss"]["stages"]["1.0"]["arms"]["blood_vile"]
        strength[folder.name] = {key: {"per_stack": cell["shred_per_stack"],
                                      **{arm: summarize(cell[arm], d["seeds"], room["hp"]) for arm in ("native", "blood_vile")}}
                                 for key, cell in ladder.items()}
    assert len(strength) == 3
    report = {"offers": census["generated_offers"], "encounters": len(census["encounters"]), "armor_ranges": ranges,
              "profiles": profiles, "virulent_corruption_strength": strength}
    (args.replays / "comparison.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(ranges, indent=2))
    for name, build in profiles.items():
        print(name, build["shred_per_stack"], "per stack", "bypass", build["armor_bypass"])
        for multiplier, stage in sorted(build["cases"]["boss"]["stages"].items(), key=lambda p: float(p[0])):
            print(multiplier, stage["armor"], [(a, row["dps"], row["wins"], row["median_min_armor"], row["median_time_to_zero_ms"])
                                               for a, row in stage["arms"].items()])


if __name__ == "__main__":
    main()
